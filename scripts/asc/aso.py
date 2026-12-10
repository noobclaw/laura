#!/usr/bin/env python3
"""App Store metadata tool for every app on the account (ASO work, 2026-12-08).

Modes (argv[1]):
  dump               read-only: per app, primary locale, app-info localizations (name/subtitle),
                     newest version state and its localizations (keywords, promo, what's new,
                     description length). Writes $OUT/aso-dump.json + prints a summary.
  apply <spec.json>  for each app in the spec: make sure an editable version exists (create
                     <version> if the newest one is live), set the primary locale, write
                     app-info (name, subtitle) and version localizations (keywords, description,
                     promotionalText, whatsNew) for every locale in the spec, creating missing
                     locales. Attaches build <build> when given and VALID.
  submit <spec.json> for each app in the spec: add its editable version to a review submission
                     and submit it.
Every step prints what it did; anything that failed prints "!!" and the run exits non-zero,
so a skipped step never looks like a successful one.
"""
import json, os, sys, time, urllib.error, urllib.request
import jwt

BASE = "https://api.appstoreconnect.apple.com"
OUT = os.environ.get("OUT", "out"); os.makedirs(OUT, exist_ok=True)
FAILED = []


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                      open(os.environ["ASC_KEY_PATH"]).read(), algorithm="ES256",
                      headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None, ok404=False, quiet=False):
    url = path if path.startswith("http") else BASE + path
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode(errors="replace")
        if ok404 and e.code == 404:
            return None
        if not quiet:
            print(f"!! {method} {path} -> HTTP {e.code}\n{detail[:1500]}")
            FAILED.append(f"{method} {path} {e.code}")
        raise


def pages(path):
    out, nxt = [], path
    while nxt:
        r = call("GET", nxt)
        out += r["data"]
        nxt = r.get("links", {}).get("next")
    return out


def app_info(app_id):
    infos = call("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    # The editable one (PREPARE_FOR_SUBMISSION etc.) is preferred; else the live one.
    live = {"READY_FOR_DISTRIBUTION", "READY_FOR_SALE"}
    editable = [i for i in infos if i["attributes"].get("appStoreState") not in live
                and i["attributes"].get("state") not in live]
    return (editable or infos)[0]


def newest_version(app_id):
    vs = call("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
    return vs[0] if vs else None


def dump():
    res = []
    for a in pages("/v1/apps?limit=200"):
        at = a["attributes"]
        info = app_info(a["id"])
        ilocs = pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations?limit=50")
        v = newest_version(a["id"])
        vlocs = pages(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations?limit=50") if v else []
        row = {"id": a["id"], "bundle": at["bundleId"], "primaryLocale": at.get("primaryLocale"),
               "appInfoState": info["attributes"].get("state") or info["attributes"].get("appStoreState"),
               "version": v and v["attributes"]["versionString"],
               "versionState": v and v["attributes"].get("appStoreState"),
               "info": {l["attributes"]["locale"]: {"name": l["attributes"].get("name"), "subtitle": l["attributes"].get("subtitle")} for l in ilocs},
               "ver": {l["attributes"]["locale"]: {"keywords": l["attributes"].get("keywords"),
                                                    "promo": l["attributes"].get("promotionalText"),
                                                    "descLen": len(l["attributes"].get("description") or ""),
                                                    "desc": (l["attributes"].get("description") or ""),
                                                    "whatsNew": l["attributes"].get("whatsNew"),
                                                    "supportUrl": l["attributes"].get("supportUrl"),
                                                    "shots": {ss["attributes"]["screenshotDisplayType"]: len(call("GET", f"/v1/appScreenshotSets/{ss['id']}/appScreenshots")["data"])
                                                              for ss in call("GET", f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")["data"]}} for l in vlocs}}
        res.append(row)
        print(f"\n## {at['name']} [{at['bundleId']}] id={a['id']} primary={row['primaryLocale']} "
              f"ver={row['version']} {row['versionState']} infoState={row['appInfoState']}")
        for loc, d in sorted(row["info"].items()):
            k = row["ver"].get(loc, {})
            print(f"  {loc:7} name={d['name']!r} sub={d['subtitle']!r} shots={k.get('shots')}\n          kw={k.get('keywords')!r}")
    json.dump(res, open(os.path.join(OUT, "aso-dump.json"), "w"), ensure_ascii=False, indent=1)


def ensure_version(app_id, want):
    v = newest_version(app_id)
    editable = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"}
    if v and v["attributes"].get("appStoreState") in editable:
        if v["attributes"]["versionString"] != want:
            call("PATCH", f"/v1/appStoreVersions/{v['id']}", {"data": {"type": "appStoreVersions", "id": v["id"],
                 "attributes": {"versionString": want}}})
            print(f"  version {v['attributes']['versionString']} renamed to {want}")
        else:
            print(f"  editable version {want} exists ({v['attributes']['appStoreState']})")
        return v["id"]
    r = call("POST", "/v1/appStoreVersions", {"data": {"type": "appStoreVersions",
             "attributes": {"platform": "IOS", "versionString": want},
             "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})
    print(f"  created version {want}")
    return r["data"]["id"]


def upsert(kind, parent_type, parent_rel, parent_id, existing, loc, attrs):
    attrs = {k: v for k, v in attrs.items() if v is not None}
    if not attrs:
        return
    if loc in existing:
        call("PATCH", f"/v1/{kind}/{existing[loc]}", {"data": {"type": kind, "id": existing[loc], "attributes": attrs}})
        print(f"    {kind} {loc} updated: {sorted(attrs)}")
    else:
        try:
            call("POST", f"/v1/{kind}", {"data": {"type": kind, "attributes": {"locale": loc, **attrs},
                 "relationships": {parent_rel: {"data": {"type": parent_type, "id": parent_id}}}}}, quiet=True)
            print(f"    {kind} {loc} created: {sorted(attrs)}")
        except urllib.error.HTTPError as e:
            # Adding an app-info locale makes App Store Connect create the
            # matching version locale on its own, so the POST can collide
            # with one that did not exist a moment ago: update that instead.
            if e.code != 409:
                print(f"!! POST /v1/{kind} {loc} -> HTTP {e.code}")
                FAILED.append(f"POST {kind} {loc} {e.code}")
                raise
            now = {l["attributes"]["locale"]: l["id"] for l in pages(f"/v1/{parent_type}/{parent_id}/{kind}?limit=50")}
            if loc not in now:
                raise
            existing[loc] = now[loc]
            call("PATCH", f"/v1/{kind}/{now[loc]}", {"data": {"type": kind, "id": now[loc], "attributes": attrs}})
            print(f"    {kind} {loc} existed, updated: {sorted(attrs)}")


def apply(spec):
    for bundle, s in spec.items():
        try:
            apps = call("GET", f"/v1/apps?filter[bundleId]={bundle}")["data"]
            app_id = apps[0]["id"]
            print(f"\n## {bundle} ({app_id})")
            vid = ensure_version(app_id, s["version"])
            # Locales first (primary must exist as a localization before it can become primary).
            info = app_info(app_id)
            have_i = {l["attributes"]["locale"]: l["id"] for l in pages(f"/v1/appInfos/{info['id']}/appInfoLocalizations?limit=50")}
            have_v = {l["attributes"]["locale"]: l["id"] for l in pages(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations?limit=50")}
            base = {}
            if "en-US" in have_v:
                a = call("GET", f"/v1/appStoreVersionLocalizations/{have_v['en-US']}")["data"]["attributes"]
                base = {"description": a.get("description"), "supportUrl": a.get("supportUrl"),
                        "marketingUrl": a.get("marketingUrl"), "promo": a.get("promotionalText")}
            order = sorted(s["locales"], key=lambda l: l != "en-US")   # en-US first: others copy from it
            for loc in order:
                m = dict(s["locales"][loc])
                if loc not in have_v:   # a brand-new localization needs the required fields
                    src = base or {}
                    if loc != "en-US" and not src and "en-US" in s["locales"]:
                        src = {"description": s["locales"]["en-US"].get("description"),
                               "supportUrl": s["locales"]["en-US"].get("supportUrl")}
                    for k in ("description", "supportUrl", "marketingUrl", "promo"):
                        if not m.get(k) and src.get(k):
                            m[k] = src[k]
                    if not m.get("description"):
                        print(f"!! {bundle} {loc}: new localization has no description to copy")
                        FAILED.append(f"{bundle} {loc} description")
                        continue
                for t in ("name", "subtitle"):
                    if m.get(t) is not None and len(m[t]) > 30:
                        raise SystemExit(f"{bundle} {loc} {t} > 30: {m[t]}")
                if m.get("keywords") and len(m["keywords"]) > 100:
                    raise SystemExit(f"{bundle} {loc} keywords > 100 ({len(m['keywords'])})")
                upsert("appInfoLocalizations", "appInfos", "appInfo", info["id"], have_i, loc,
                       {"name": m.get("name"), "subtitle": m.get("subtitle"),
                        "privacyPolicyUrl": m.get("privacyPolicyUrl") or s.get("privacyPolicyUrl")})
                upsert("appStoreVersionLocalizations", "appStoreVersions", "appStoreVersion", vid, have_v, loc,
                       {"keywords": m.get("keywords"), "description": m.get("description"),
                        "promotionalText": m.get("promo"), "whatsNew": m.get("whatsNew"),
                        "supportUrl": s.get("supportUrl") or m.get("supportUrl"), "marketingUrl": m.get("marketingUrl")})
                if loc == "en-US" and not base:
                    base = {"description": m.get("description"), "supportUrl": m.get("supportUrl")}
            # Every other existing locale of the new version needs What's New too.
            if s.get("whatsNewOther"):
                for loc, lid in have_v.items():
                    if loc not in s["locales"]:
                        call("PATCH", f"/v1/appStoreVersionLocalizations/{lid}", {"data": {
                            "type": "appStoreVersionLocalizations", "id": lid,
                            "attributes": {"whatsNew": s["whatsNewOther"].get(loc, s["whatsNewOther"].get(loc[:2], s["whatsNewOther"]["en"]))}}})
                        print(f"    what's new {loc} set")
            if s.get("primaryLocale"):
                call("PATCH", f"/v1/apps/{app_id}", {"data": {"type": "apps", "id": app_id,
                     "attributes": {"primaryLocale": s["primaryLocale"]}}})
                print(f"  primary locale -> {s['primaryLocale']}")
            if s.get("build"):
                b = call("GET", f"/v1/builds?filter[app]={app_id}&filter[version]={s['build']}"
                                f"&filter[preReleaseVersion.version]={s['version']}")["data"]
                if not b or b[0]["attributes"]["processingState"] != "VALID":
                    print(f"!! build {s['build']} not VALID yet: {b and b[0]['attributes']['processingState']}")
                    FAILED.append(f"{bundle} build")
                else:
                    call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build",
                         {"data": {"type": "builds", "id": b[0]["id"]}})
                    print(f"  build {s['build']} attached")
        except urllib.error.HTTPError:
            print(f"!! {bundle}: stopped at the failed call above")


def upload_shot(set_id, path):
    import hashlib
    data = open(path, "rb").read()
    r = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots",
             "attributes": {"fileName": os.path.basename(path), "fileSize": len(data)},
             "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}})["data"]
    for op in r["attributes"]["uploadOperations"]:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], data=chunk, method=op["method"],
                                     headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])})
        urllib.request.urlopen(req, timeout=120).read()
    call("PATCH", f"/v1/appScreenshots/{r['id']}", {"data": {"type": "appScreenshots", "id": r["id"],
         "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})


def uploadshots(spec):
    """store-aso/shots/<bundle>/<locale>/NN.jpg -> replaces every screenshot of that locale on the
    editable version with one APP_IPHONE_67 set. A locale folder that is missing is left alone (and said so)."""
    root = os.environ.get("SHOTS_DIR", "store-aso/shots")
    for bundle in spec:
        try:
            app_id = call("GET", f"/v1/apps?filter[bundleId]={bundle}")["data"][0]["id"]
            v = newest_version(app_id)
            print(f"\n## {bundle} {v['attributes']['versionString']} {v['attributes']['appStoreState']}")
            locs = {l["attributes"]["locale"]: l["id"] for l in pages(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations?limit=50")}
            bdir = os.path.join(root, bundle)
            if not os.path.isdir(bdir):
                print(f"!! no screenshots folder {bdir}")
                FAILED.append(f"{bundle} shots missing")
                continue
            for loc in sorted(os.listdir(bdir)):
                files = sorted(f for f in os.listdir(os.path.join(bdir, loc)) if f.endswith((".jpg", ".png")))
                if loc not in locs:
                    print(f"!! {loc}: no such localization on the version"); FAILED.append(f"{bundle} {loc} loc"); continue
                sets = call("GET", f"/v1/appStoreVersionLocalizations/{locs[loc]}/appScreenshotSets")["data"]
                existing = [
                    sh for ss in sets
                    for sh in call("GET", f"/v1/appScreenshotSets/{ss['id']}/appScreenshots")["data"]
                ]
                if existing and spec[bundle].get("preserveScreenshots"):
                    print(f"  {loc}: kept {len(existing)} existing screenshots")
                    continue
                for sh in existing:
                    call("DELETE", f"/v1/appScreenshots/{sh['id']}")
                target = [ss for ss in sets if ss["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"]
                set_id = target[0]["id"] if target else call("POST", "/v1/appScreenshotSets", {"data": {
                    "type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
                    "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": locs[loc]}}}}})["data"]["id"]
                for f in files:
                    upload_shot(set_id, os.path.join(bdir, loc, f))
                print(f"  {loc}: replaced with {len(files)} screenshots")
        except urllib.error.HTTPError:
            print(f"!! {bundle}: screenshots stopped at the failed call above")


def submit(spec):
    for bundle, s in spec.items():
        try:
            app_id = call("GET", f"/v1/apps?filter[bundleId]={bundle}")["data"][0]["id"]
            v = newest_version(app_id)
            print(f"\n## {bundle} version {v['attributes']['versionString']} {v['attributes']['appStoreState']}")
            if v["attributes"]["appStoreState"] in ("WAITING_FOR_REVIEW", "IN_REVIEW"):
                print("  already in review")
                continue
            subs = call("GET", f"/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS"
                               f"&filter[state]=READY_FOR_REVIEW")["data"]
            sub = subs[0] if subs else call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions",
                    "attributes": {"platform": "IOS"},
                    "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
            items = call("GET", f"/v1/reviewSubmissions/{sub['id']}/items")["data"]
            if not items:
                call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
                    "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                    "appStoreVersion": {"data": {"type": "appStoreVersions", "id": v["id"]}}}}})
            call("PATCH", f"/v1/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions",
                 "id": sub["id"], "attributes": {"submitted": True}}})
            print("  submitted")
        except urllib.error.HTTPError:
            print(f"!! {bundle}: not submitted")


def pullshots(bundles):
    """Download every screenshot of the newest version, all locales, to $OUT/shots/<bundle>/<locale>/."""
    for bundle in bundles:
        app_id = call("GET", f"/v1/apps?filter[bundleId]={bundle}")["data"][0]["id"]
        v = newest_version(app_id)
        for l in pages(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations?limit=50"):
            for ss in call("GET", f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")["data"]:
                for i, sh in enumerate(call("GET", f"/v1/appScreenshotSets/{ss['id']}/appScreenshots")["data"]):
                    a = sh["attributes"].get("imageAsset") or {}
                    if not a.get("templateUrl"):
                        continue
                    url = a["templateUrl"].replace("{w}", str(a["width"])).replace("{h}", str(a["height"])).replace("{f}", "png")
                    d = os.path.join(OUT, "shots", bundle, l["attributes"]["locale"], ss["attributes"]["screenshotDisplayType"])
                    os.makedirs(d, exist_ok=True)
                    with urllib.request.urlopen(url, timeout=60) as r, open(os.path.join(d, f"{i+1:02d}.png"), "wb") as f:
                        f.write(r.read())
                    print("  got", bundle, l["attributes"]["locale"], ss["attributes"]["screenshotDisplayType"], i + 1, a["width"], a["height"])


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "dump":
        dump()
    elif mode == "pullshots":
        pullshots(os.environ.get("ONLY", "").split(","))
    else:
        spec = json.load(open(sys.argv[2]))
        only = os.environ.get("ONLY", "").split(",")
        if only != [""]:
            spec = {k: v for k, v in spec.items() if k in only}
        {"apply": apply, "submit": submit, "uploadshots": uploadshots}[mode](spec)
    if FAILED:
        print("\nFAILED STEPS:\n  " + "\n  ".join(FAILED))
        sys.exit(1)
