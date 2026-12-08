#!/usr/bin/env python3
"""App Store Connect release automation for Lathewise (same flow as Rootpass).

  asc_release.py setup    -> register bundle ID; once the app record exists, create the $3.99 / ¥28 non-consumable
                              (Family Sharing on), its 10 localizations, price and availability.
  asc_release.py meta     -> listing (10 locales), categories, content rights, age rating (copied from an
                              existing app of this account), review contact (copied too), price (free),
                              screenshots, IAP review screenshot, build selection.
  asc_release.py submit   -> review submission (reuses an open draft).

App Privacy ("Data Not Collected") and territory availability are done in the web UI.
Env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, BUILD_NUMBER.
"""
import hashlib, json, os, sys, time, urllib.parse, urllib.request, urllib.error
import jwt

BUNDLE_ID = "com.laura.lathewise"
PRODUCT_ID = "com.laura.lathewise.pro_unlock"
HERE = os.path.dirname(os.path.abspath(__file__))
STORE = os.path.join(HERE, "..", "store")
BASE = "https://api.appstoreconnect.apple.com"
PRIVACY_URL = "https://256btc.com/privacy/lathewise/"
SUPPORT_URL = "https://256btc.com/support/"

sys.path.insert(0, STORE)
from listing import EN_DESC, LOCALES, SHOT_DIRS, REVIEW_NOTES, IAP_REVIEW_NOTE  # noqa: E402


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                      open(os.environ["ASC_KEY_PATH"]).read(), algorithm="ES256",
                      headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def call(method, path, body=None, ok404=False):
    url = path if path.startswith("http") else BASE + path
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode()
        if ok404 and e.code == 404:
            return None
        print(f"!! {method} {path} -> HTTP {e.code}\n{detail[:2000]}")
        raise


def all_pages(path):
    out = []
    while path:
        page = call("GET", path)
        out += page.get("data", [])
        path = page.get("links", {}).get("next")
    return out


def upload(reserve_path, rel_key, rel_type, rel_id, file_path, res_type):
    data = open(file_path, "rb").read()
    res = call("POST", reserve_path, {"data": {"type": res_type,
        "attributes": {"fileName": os.path.basename(file_path), "fileSize": len(data)},
        "relationships": {rel_key: {"data": {"type": rel_type, "id": rel_id}}}}})["data"]
    for op in res["attributes"]["uploadOperations"]:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        req = urllib.request.Request(op["url"], method=op["method"], data=chunk,
                                     headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])})
        urllib.request.urlopen(req).read()
    call("PATCH", f"{reserve_path}/{res['id']}", {"data": {"type": res_type, "id": res["id"],
         "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    return res["id"]


def editable(items, key="appStoreState"):
    for it in items:
        st = it["attributes"].get(key) or it["attributes"].get("state")
        if st in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "WAITING_FOR_REVIEW", None):
            return it
    return items[0]


def meta(app_id):
    for folder in set(SHOT_DIRS.values()):   # never delete store screenshots unless the new ones are here
        d = os.path.join(STORE, "screenshots", folder)
        if not os.path.isdir(d) or not [f for f in os.listdir(d) if f.endswith(".jpg")]:
            raise SystemExit("missing store screenshots in " + d + " (run scripts/store_shots.py and commit)")
    if not os.path.exists(os.path.join(STORE, "review", "lathewise-tour.mp4")):
        raise SystemExit("missing store/review/lathewise-tour.mp4 (the review notes promise a recording)")
    # Reference app of the same account (for age rating + review contact).
    ref = None
    for a in all_pages("/v1/apps?limit=50"):
        if a["id"] != app_id:
            vers = call("GET", f"/v1/apps/{a['id']}/appStoreVersions?filter[platform]=IOS&limit=5")["data"]
            live = [v for v in vers if v["attributes"].get("appStoreState") in ("READY_FOR_SALE", "READY_FOR_DISTRIBUTION")]
            if live:
                ref = (a, live[0]); break
    print("reference app:", ref[0]["attributes"]["name"] if ref else None)

    call("PATCH", f"/v1/apps/{app_id}", {"data": {"type": "apps", "id": app_id,
         "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}})
    print("content rights set")

    info = editable(call("GET", f"/v1/apps/{app_id}/appInfos")["data"], "appStoreState")
    call("PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": {"data": {"type": "appCategories", "id": "UTILITIES"}},
        "secondaryCategory": {"data": {"type": "appCategories", "id": "PRODUCTIVITY"}}}}})
    print("categories set")

    have = {l["attributes"]["locale"]: l["id"] for l in call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations?limit=50")["data"]}
    for loc, (name, sub, _, _, _) in LOCALES.items():
        attrs = {"name": name, "subtitle": sub, "privacyPolicyUrl": PRIVACY_URL}
        if loc in have:
            call("PATCH", f"/v1/appInfoLocalizations/{have[loc]}", {"data": {"type": "appInfoLocalizations", "id": have[loc], "attributes": attrs}})
        else:
            call("POST", "/v1/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": {"locale": loc, **attrs},
                 "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}}}})
        print("app info", loc)

    # Age rating: copy the reference app's answers (both are 4+ utility/music apps with no objectionable content).
    decl = call("GET", f"/v1/appInfos/{info['id']}/ageRatingDeclaration")["data"]
    if ref:
        rinfo = call("GET", f"/v1/apps/{ref[0]['id']}/appInfos")["data"][0]
        rdecl = call("GET", f"/v1/appInfos/{rinfo['id']}/ageRatingDeclaration")["data"]
        attrs = {k: v for k, v in rdecl["attributes"].items() if v is not None}
        # The reference may be a game: answer every content question for a plain utility (no content, no features).
        for k, v in list(attrs.items()):
            if isinstance(v, bool):
                attrs[k] = False
            elif v in ("INFREQUENT_OR_MILD", "FREQUENT_OR_INTENSE", "INFREQUENT", "FREQUENT"):
                attrs[k] = "NONE"
            elif k.startswith("ageRatingOverride"):
                attrs[k] = "NONE"
        print("age rating answers:", json.dumps(attrs, sort_keys=True))
        if "ageRatingOverrideV2" in attrs:
            attrs.pop("ageRatingOverride", None)   # v1 and v2 overrides cannot both be sent
        call("PATCH", f"/v1/ageRatingDeclarations/{decl['id']}", {"data": {"type": "ageRatingDeclarations", "id": decl["id"], "attributes": attrs}})
        print("age rating copied:", len(attrs), "answers")

    ver = editable(call("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS")["data"])
    vid = ver["id"]
    print("version", ver["attributes"]["versionString"], ver["attributes"].get("appStoreState"))
    for _ in range(50):   # wait up to ~25 min for the upload to appear and finish processing
        builds = call("GET", f"/v1/builds?filter[app]={app_id}&filter[version]={os.environ['BUILD_NUMBER']}")["data"]
        if builds and builds[0]["attributes"]["processingState"] == "VALID":
            break
        print("waiting for build", os.environ["BUILD_NUMBER"], builds[0]["attributes"]["processingState"] if builds else "not uploaded yet")
        time.sleep(30)
    if not builds:
        raise SystemExit("build not found")
    print("build", builds[0]["attributes"]["version"], builds[0]["attributes"]["processingState"])
    call("PATCH", f"/v1/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid,
         "attributes": {"copyright": "2026 Laura", "releaseType": "AFTER_APPROVAL"},
         "relationships": {"build": {"data": {"type": "builds", "id": builds[0]["id"]}}}}})
    print("build attached, copyright set")

    vhave = {l["attributes"]["locale"]: l["id"] for l in call("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations?limit=50")["data"]}
    for loc, (name, sub, kw, promo, desc) in LOCALES.items():
        attrs = {"description": desc or EN_DESC, "keywords": kw, "supportUrl": SUPPORT_URL,
                 "promotionalText": promo}
        if loc in vhave:
            call("PATCH", f"/v1/appStoreVersionLocalizations/{vhave[loc]}", {"data": {"type": "appStoreVersionLocalizations", "id": vhave[loc], "attributes": attrs}})
        else:
            r = call("POST", "/v1/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": {"locale": loc, **attrs},
                     "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
            vhave[loc] = r["data"]["id"]
        print("version text", loc)

    for loc, folder in SHOT_DIRS.items():
        lid = vhave[loc]
        sets = call("GET", f"/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets")["data"]
        s = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
        if s:
            for shot in call("GET", f"/v1/appScreenshotSets/{s['id']}/appScreenshots")["data"]:
                call("DELETE", f"/v1/appScreenshots/{shot['id']}")
            sid = s["id"]
        else:
            sid = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets",
                       "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
                       "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": lid}}}}})["data"]["id"]
        d = os.path.join(STORE, "screenshots", folder)
        for f in sorted(os.listdir(d)):
            upload("/v1/appScreenshots", "appScreenshotSet", "appScreenshotSets", sid, os.path.join(d, f), "appScreenshots")
        print("screenshots", loc, len(os.listdir(d)))

    # Review contact copied from the reference app.
    if ref:
        rd = call("GET", f"/v1/appStoreVersions/{ref[1]['id']}/appStoreReviewDetail", ok404=True)
        contact = {k: rd["data"]["attributes"].get(k) for k in ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")} if rd and rd.get("data") else {}
    else:
        contact = {}
    attrs = {**{k: v for k, v in contact.items() if v}, "demoAccountRequired": False, "notes": REVIEW_NOTES}
    mine = call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail", ok404=True)
    if mine and mine.get("data"):
        call("PATCH", f"/v1/appStoreReviewDetails/{mine['data']['id']}", {"data": {"type": "appStoreReviewDetails", "id": mine["data"]["id"], "attributes": attrs}})
    else:
        call("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": attrs,
             "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
    print("review detail set; contact fields:", sorted(k for k, v in contact.items() if v))

    # Screen recording for App Review (avoids a Guideline 2.1 "Information Needed" round trip).
    video = os.path.join(STORE, "review", "lathewise-tour.mp4")
    rdid = (mine["data"]["id"] if mine and mine.get("data") else
            call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail")["data"]["id"])
    if os.path.exists(video):
        old = call("GET", f"/v1/appStoreReviewDetails/{rdid}/appStoreReviewAttachments")["data"]
        if not any(a["attributes"].get("fileName") == os.path.basename(video) for a in old):
            print("attachment uploaded", upload("/v1/appStoreReviewAttachments", "appStoreReviewDetail",
                  "appStoreReviewDetails", rdid, video, "appStoreReviewAttachments"))

    # Free app.
    sched = call("GET", f"/v1/apps/{app_id}/appPriceSchedule", ok404=True)
    if not sched or not sched.get("data"):
        pts = call("GET", f"/v1/apps/{app_id}/appPricePoints?filter[territory]=USA&limit=10")["data"]
        free = next(p["id"] for p in pts if float(p["attributes"]["customerPrice"]) == 0)
        call("POST", "/v1/appPriceSchedules", {"data": {"type": "appPriceSchedules", "relationships": {
            "app": {"data": {"type": "apps", "id": app_id}},
            "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
            "manualPrices": {"data": [{"type": "appPrices", "id": "${p0}"}]}}},
            "included": [{"type": "appPrices", "id": "${p0}", "attributes": {"startDate": None},
                          "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free}}}}]})
        print("price: free")
    else:
        print("price schedule exists")

    iap = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={PRODUCT_ID}")["data"][0]
    shot = call("GET", f"/v2/inAppPurchases/{iap['id']}/appStoreReviewScreenshot", ok404=True)
    if not shot or not shot.get("data"):
        upload("/v1/inAppPurchaseAppStoreReviewScreenshots", "inAppPurchaseV2", "inAppPurchases", iap["id"],
               os.path.join(STORE, "screenshots", "iap-review.jpg"), "inAppPurchaseAppStoreReviewScreenshots")
        print("IAP review screenshot uploaded")
    call("PATCH", f"/v2/inAppPurchases/{iap['id']}", {"data": {"type": "inAppPurchases", "id": iap["id"],
         "attributes": {"reviewNote": IAP_REVIEW_NOTE}}})
    print("IAP state:", iap["attributes"].get("state"))


def submit(app_id):
    ver = editable(call("GET", f"/v1/apps/{app_id}/appStoreVersions?filter[platform]=IOS")["data"])
    # Reuse the open draft (the first non-consumable IAP was added there in the web UI).
    subs = call("GET", f"/v1/reviewSubmissions?filter[app]={app_id}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW")["data"]
    if subs:
        sub = subs[0]
        print("reusing draft", sub["id"])
    else:
        sub = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                   "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        print("new draft", sub["id"])
    items = call("GET", f"/v1/reviewSubmissions/{sub['id']}/items?include=appStoreVersion")["data"]
    has_ver = any((it.get("relationships", {}).get("appStoreVersion") or {}).get("data") for it in items)
    kinds = (["appStoreVersion"] if has_ver else []) + (["inAppPurchaseV2"] if len(items) > int(has_ver) else [])
    print("draft items:", len(items), kinds)
    if "appStoreVersion" not in kinds:
        call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
            "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
            "appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
        print("version added")
    if "inAppPurchaseV2" not in kinds:
        iap = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={PRODUCT_ID}")["data"][0]
        try:
            call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
                "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sub["id"]}},
                "inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iap["id"]}}}}})
            print("IAP added")
        except urllib.error.HTTPError:
            # Never submit the version alone: the reviewer could not test the purchase.
            raise SystemExit("!! IAP could not be added to the draft. Press 'Add for Review' on the in-app purchase "
                             "in App Store Connect (it creates a draft with the IAP), then run submit again.")
    r = call("PATCH", f"/v1/reviewSubmissions/{sub['id']}", {"data": {"type": "reviewSubmissions", "id": sub["id"], "attributes": {"submitted": True}}})
    print("SUBMITTED:", r["data"]["attributes"].get("state"))


IAP_NAMES = {  # (display name <= 30, description <= 45)
    "en-US": ("Lathewise Pro", "Programs, nose comp and thread limits"),
    "es-MX": ("Lathewise Pro", "Programas, compensación y tolerancias"),
    "zh-Hant": ("車工寶 Pro", "程式生成、刀尖補償、螺紋公差"),
    "zh-Hans": ("车工宝 Pro", "程序生成、刀尖补偿、螺纹公差"),
    "ja": ("Lathewise Pro", "プログラム、ノーズR補正、ねじ公差"),
    "ko": ("Lathewise Pro", "프로그램, 노즈 R 보정, 나사 공차"),
    "de-DE": ("Lathewise Pro", "Programme, SRK und Gewindetoleranzen"),
    "fr-FR": ("Lathewise Pro", "Programmes, compensation, tolérances"),
    "pt-BR": ("Lathewise Pro", "Programas, compensação e tolerâncias"),
    "it": ("Lathewise Pro", "Programmi, compensazione e tolleranze"),
}


def ensure_bundle():
    found = call("GET", f"/v1/bundleIds?filter[identifier]={BUNDLE_ID}")["data"]
    found = [b for b in found if b["attributes"]["identifier"] == BUNDLE_ID]
    if found:
        print("bundle id exists", found[0]["id"])
        return
    b = call("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": {
        "identifier": BUNDLE_ID, "name": "Lathewise", "platform": "IOS"}}})["data"]
    print("bundle id registered", b["id"])


def setup(app_id):
    existing = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={PRODUCT_ID}")["data"]
    if existing:
        iap = existing[0]
        print("IAP exists", iap["id"], iap["attributes"].get("state"))
        if not iap["attributes"].get("familySharable"):
            call("PATCH", f"/v2/inAppPurchases/{iap['id']}", {"data": {"type": "inAppPurchases", "id": iap["id"],
                 "attributes": {"familySharable": True}}})
            print("family sharing on")
    else:
        iap = call("POST", "/v2/inAppPurchases", {"data": {"type": "inAppPurchases", "attributes": {
            "name": "Lathewise Pro", "productId": PRODUCT_ID, "inAppPurchaseType": "NON_CONSUMABLE",
            "familySharable": True, "reviewNote": IAP_REVIEW_NOTE},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        print("IAP created", iap["id"])
    iid = iap["id"]
    have = {l["attributes"]["locale"]: l["id"] for l in
            call("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations?limit=50")["data"]}
    for loc, (name, desc) in IAP_NAMES.items():
        assert len(name) <= 30 and len(desc) <= 45, (loc, len(desc))
        if loc in have:
            call("PATCH", f"/v1/inAppPurchaseLocalizations/{have[loc]}", {"data": {"type": "inAppPurchaseLocalizations",
                 "id": have[loc], "attributes": {"name": name, "description": desc}}})
        else:
            call("POST", "/v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations",
                 "attributes": {"locale": loc, "name": name, "description": desc},
                 "relationships": {"inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iid}}}}})
        print("IAP locale", loc)
    sched = call("GET", f"/v2/inAppPurchases/{iid}/iapPriceSchedule", ok404=True)
    if sched and sched.get("data"):
        print("IAP price schedule exists")
    else:
        pts = all_pages(f"/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=USA&limit=200")
        pp = next(p["id"] for p in pts if abs(float(p["attributes"]["customerPrice"]) - 3.99) < 0.001)
        manual = [("${p0}", pp)]
        cn = all_pages(f"/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=CHN&limit=200")
        cnp = next((p["id"] for p in cn if abs(float(p["attributes"]["customerPrice"]) - 28) < 0.001), None)
        if cnp:
            manual.append(("${p1}", cnp))
        else:
            print("WARNING: no CNY 28 price point; China follows equalisation")
        call("POST", "/v1/inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules", "relationships": {
            "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iid}},
            "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
            "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": k} for k, _ in manual]}}},
            "included": [{"type": "inAppPurchasePrices", "id": k, "attributes": {"startDate": None},
                          "relationships": {"inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": v}}}}
                         for k, v in manual]})
        print("IAP price: USD 3.99" + (", CNY 28" if cnp else "") + " (others follow Apple's equalisation)")
    av = call("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseAvailability", ok404=True)
    if av and av.get("data"):
        print("IAP availability exists")
    else:
        terr = all_pages("/v1/territories?limit=200")
        call("POST", "/v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities",
             "attributes": {"availableInNewTerritories": True}, "relationships": {
                 "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iid}},
                 "availableTerritories": {"data": [{"type": "territories", "id": t["id"]} for t in terr]}}}})
        print("IAP availability:", len(terr), "territories")
    print("APP_STORE_ID", app_id)


def check(app_id):
    info = editable(call("GET", f"/v1/apps/{app_id}/appInfos")["data"], "appStoreState")
    print("age rating:", json.dumps(call("GET", f"/v1/appInfos/{info['id']}/ageRatingDeclaration")["data"]["attributes"], sort_keys=True))
    print("app prices:", [p["attributes"] for p in call("GET", f"/v1/appPriceSchedules/{app_id}/manualPrices?include=appPricePoint&limit=5").get("included", [])])
    iap = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2?filter[productId]={PRODUCT_ID}")["data"][0]
    print("IAP:", iap["attributes"].get("state"), iap["attributes"].get("familySharable"))
    loc = call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations?limit=50")["data"]
    print("privacy urls:", sorted({l["attributes"].get("privacyPolicyUrl") for l in loc}))


def certs(app_id):
    """Signing certificates of the team, with the SHA-1 fingerprint and RSA public key the China ICP (APP 备案) form asks for."""
    import base64, hashlib
    from cryptography import x509
    for c in all_pages("/v1/certificates?limit=200"):
        a = c["attributes"]
        content = a.get("certificateContent")
        if not content:
            print("cert", a.get("certificateType"), a.get("name"), "(no content)"); continue
        der = base64.b64decode(content)
        cert = x509.load_der_x509_certificate(der)
        pub = cert.public_key()
        modulus = format(pub.public_numbers().n, "X") if hasattr(pub, "public_numbers") else ""
        print("CERT", a.get("certificateType"), "|", a.get("displayName") or a.get("name"), "| expires", a.get("expirationDate"))
        print("  SHA-1:", hashlib.sha1(der).hexdigest().upper())
        print("  public key modulus (hex, " + str(len(modulus) * 4) + " bit):", modulus)


TESTER_EMAILS = ["284726777@qq.com"]


def testers(app_id):
    """Internal TestFlight group with every build, plus the team's testers."""
    groups = call("GET", f"/v1/apps/{app_id}/betaGroups")["data"]
    group = next((g for g in groups if g["attributes"].get("isInternalGroup")), None)
    if group is None:
        group = call("POST", "/v1/betaGroups", {"data": {"type": "betaGroups", "attributes": {
            "name": "Internal", "isInternalGroup": True, "hasAccessToAllBuilds": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        print("created internal group", group["id"])
    else:
        print("internal group", group["id"], group["attributes"]["name"])
    ids = []
    for email in TESTER_EMAILS:
        found = call("GET", f"/v1/betaTesters?filter[email]={urllib.parse.quote(email)}")["data"]
        if found:
            ids.append(found[0]["id"])
            print("tester", email, found[0]["id"])
        else:
            print("!! no tester record for", email)
    # One at a time: a tester without access to this app makes a batch request fail as a whole.
    for i in ids:
        try:
            call("POST", f"/v1/betaGroups/{group['id']}/relationships/betaTesters",
                 {"data": [{"type": "betaTesters", "id": i}]})
            print("tester added", i)
        except urllib.error.HTTPError as e:
            print("!! add tester", i, e.code)


def reviews():
    """Read-only: every app on the account, its live state and all customer reviews (all territories)."""
    out = []
    for a in all_pages("/v1/apps?limit=200"):
        at = a["attributes"]
        vers = call("GET", f"/v1/apps/{a['id']}/appStoreVersions?limit=5")["data"]
        states = [(v["attributes"]["versionString"], v["attributes"].get("appStoreState")) for v in vers]
        revs = all_pages(f"/v1/apps/{a['id']}/customerReviews?sort=-createdDate&limit=200&include=response")
        rows = [{"rating": r["attributes"]["rating"], "title": r["attributes"].get("title"),
                 "body": r["attributes"].get("body"), "territory": r["attributes"].get("territory"),
                 "date": r["attributes"].get("createdDate"), "nick": r["attributes"].get("reviewerNickname"),
                 "replied": bool((r.get("relationships", {}).get("response", {}) or {}).get("data"))} for r in revs]
        out.append({"id": a["id"], "name": at["name"], "bundle": at["bundleId"], "versions": states, "reviews": rows})
        print(f"{a['id']} {at['name']} [{at['bundleId']}] versions={states} reviews={len(rows)}")
        for r in rows:
            print(f"   {r['date'][:10]} {r['territory']} ★{r['rating']} {'(replied) ' if r['replied'] else ''}{r['title']!r}: {(r['body'] or '')[:400]!r}")
    with open("ci-asc/reviews.json", "w") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    if sys.argv[1] == "reviews":
        reviews()
        raise SystemExit(0)
    if sys.argv[1] == "setup":
        ensure_bundle()
    apps = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    if not apps:
        raise SystemExit("NO_APP_RECORD: create the app in App Store Connect (My Apps > + > New App, bundle " + BUNDLE_ID + "), then run setup again")
    app = apps[0]
    print("app", app["id"], app["attributes"]["name"])
    {"setup": setup, "check": check, "meta": meta, "submit": submit, "testers": testers, "certs": certs}[sys.argv[1]](app["id"])
