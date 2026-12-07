#!/usr/bin/env python3
"""For every app in the account: live version/state, every written customer review (all territories),
and — when ASC_VENDOR_NUMBER is set — first-time downloads and proceeds from daily sales reports (last 30 days).
Writes $OUT/usage.json and $OUT/usage.md. Anything it could not read is reported as NOT READ, never as zero."""
import datetime as dt, gzip, io, json, os, time, urllib.error, urllib.request
import jwt

BASE = "https://api.appstoreconnect.apple.com"
OUT = os.environ.get("OUT", "out"); os.makedirs(OUT, exist_ok=True)


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1100, "aud": "appstoreconnect-v1"},
                      open(os.environ["ASC_KEY_PATH"]).read(), algorithm="ES256",
                      headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})


def raw(path, accept="application/json"):
    url = path if path.startswith("http") else BASE + path
    req = urllib.request.Request(url, headers={"Authorization": "Bearer " + token(), "Accept": accept})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()


def call(path):
    code, body = raw(path)
    if code >= 400:
        return {"error": code, "detail": body.decode(errors="replace")[:300]}
    return json.loads(body)


def pages(path, cap=400):
    out = []
    while path and len(out) < cap:
        p = call(path)
        if "error" in p:
            return p
        out += p.get("data", [])
        path = p.get("links", {}).get("next")
    return out


apps = pages("/v1/apps?limit=200&fields[apps]=name,bundleId")
result = {"generated": dt.datetime.utcnow().isoformat() + "Z", "apps": [], "sales": None}
for a in apps:
    aid, name = a["id"], a["attributes"]["name"]
    vers = call(f"/v1/apps/{aid}/appStoreVersions?limit=5&fields[appStoreVersions]=versionString,appStoreState,platform,createdDate")
    vs = [] if "error" in vers else [{"v": v["attributes"]["versionString"], "state": v["attributes"]["appStoreState"],
                                      "platform": v["attributes"]["platform"], "created": v["attributes"]["createdDate"]}
                                     for v in vers.get("data", [])]
    revs = pages(f"/v1/apps/{aid}/customerReviews?limit=200&sort=-createdDate&include=response")
    if isinstance(revs, dict):
        reviews = {"NOT READ": revs}
    else:
        reviews = [{"stars": r["attributes"]["rating"], "title": r["attributes"].get("title"), "body": r["attributes"].get("body"),
                    "territory": r["attributes"].get("territory"), "date": r["attributes"].get("createdDate"),
                    "nick": r["attributes"].get("reviewerNickname")} for r in revs]
    result["apps"].append({"id": aid, "name": name, "bundle": a["attributes"]["bundleId"], "versions": vs, "reviews": reviews})

vendor = os.environ.get("ASC_VENDOR_NUMBER", "").strip()
if not vendor:
    result["sales"] = "NOT READ: ASC_VENDOR_NUMBER secret not set"
else:
    units, days_ok, days_missing = {}, 0, []
    for d in range(1, 31):
        day = (dt.date.today() - dt.timedelta(days=d)).isoformat()
        code, body = raw(f"/v1/salesReports?filter[frequency]=DAILY&filter[reportType]=SALES&filter[reportSubType]=SUMMARY"
                         f"&filter[vendorNumber]={vendor}&filter[reportDate]={day}&filter[version]=1_1", "application/a-gzip")
        if code >= 400:
            days_missing.append(f"{day}:{code}"); continue
        days_ok += 1
        rows = gzip.decompress(body).decode().splitlines()
        head = rows[0].split("\t")
        for line in rows[1:]:
            r = dict(zip(head, line.split("\t")))
            key = (r.get("Apple Identifier"), r.get("Title"))
            u = units.setdefault(key, {"title": r.get("Title"), "first_downloads": 0, "updates": 0, "iap_units": 0, "proceeds": 0.0, "countries": set()})
            t, n = r.get("Product Type Identifier", ""), int(float(r.get("Units") or 0))
            if t in ("1", "1F", "1T", "F1"):
                u["first_downloads"] += n; u["countries"].add(r.get("Country Code"))
            elif t in ("7", "7F", "7T", "F7"):
                u["updates"] += n
            elif t.startswith("IA") or t in ("FI1",):
                u["iap_units"] += n
            u["proceeds"] += n * float(r.get("Developer Proceeds") or 0)
    result["sales"] = {"days_read": days_ok, "days_missing": days_missing[:40],
                       "by_app": [dict(v, apple_id=k[0], countries=sorted(c for c in v["countries"] if c)) for k, v in units.items()]}

json.dump(result, open(f"{OUT}/usage.json", "w"), ensure_ascii=False, indent=1, default=list)
md = [f"# ASC usage & reviews — {result['generated']}", ""]
for a in result["apps"]:
    rv = a["reviews"]
    md.append(f"## {a['name']} ({a['bundle']})")
    md.append("versions: " + "; ".join(f"{v['platform']} {v['v']} {v['state']}" for v in a["versions"]))
    if isinstance(rv, dict):
        md.append(f"reviews: NOT READ {rv}")
    else:
        md.append(f"written reviews: {len(rv)}")
        for r in rv[:40]:
            md.append(f"- {r['stars']}★ {r['date'][:10]} {r['territory']} **{r['title']}** — {(r['body'] or '')[:300]}")
    md.append("")
md.append("## Sales (last 30 days)")
s = result["sales"]
if isinstance(s, str):
    md.append(s)
else:
    md.append(f"days read {s['days_read']}/30; missing: {s['days_missing'][:5]}")
    for u in sorted(s["by_app"], key=lambda x: -x["first_downloads"]):
        md.append(f"- {u['title']}: downloads {u['first_downloads']}, updates {u['updates']}, IAP units {u['iap_units']}, proceeds {u['proceeds']:.2f}, countries {','.join(u['countries'][:15])}")
open(f"{OUT}/usage.md", "w").write("\n".join(md))
print("\n".join(md)[:3000])
