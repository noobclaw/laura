#!/usr/bin/env python3
"""Demand scan for the pre-build validation (tool-app-sop step 0, six steps).

  scan.py discover            Reddit r/SomebodyMakeThis + "is there an app" posts and their comments,
                              Google / YouTube autocomplete for "is there an app that ..." seeds.
  scan.py market "kw1|kw2"    App Store top 20 per keyword (ratings, average, last update, price)
                              and the 1-3 star reviews of the most-rated apps.

Writes out/*.json and out/*.md. Standard library only.
"""
import json, os, re, string, sys, time, urllib.parse, urllib.request
import xml.etree.ElementTree as ET
from html import unescape

OUT = os.environ.get("OUT", "out")
UA = {"User-Agent": "Mozilla/5.0 (compatible; laura-demand-scan/1.0)", "Accept": "application/json"}
os.makedirs(OUT, exist_ok=True)


def get(url, tries=3, raw=False):
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
                b = r.read()
                return b if raw else json.loads(b.decode("utf-8", "replace"))
        except Exception as e:  # noqa: BLE001
            err = e
            time.sleep(6 * (i + 1))
    print("!! failed", url, err, file=sys.stderr)
    return None


def write(name, data, md):
    json.dump(data, open(os.path.join(OUT, name + ".json"), "w"), ensure_ascii=False, indent=1)
    open(os.path.join(OUT, name + ".md"), "w").write(md)


# ---------- step 2: what people ask for ----------
PAIN = re.compile(r"(no good app|wish there (was|were)|is there (an|a) app|isn.?t an app|app sucks|hate the app|alternative to|"
                  r"spreadsheet|excel|pen and paper|paper and pen|i('d| would) pay|would pay|take my money|subscription|too expensive)", re.I)


RSS_H = {"User-Agent": "Mozilla/5.0 (laura-demand-scan; research)", "Accept": "application/atom+xml, application/rss+xml, text/xml"}
ATOM = "{http://www.w3.org/2005/Atom}"


def rss(url):
    """Reddit blocks datacenter IPs on .json; its Atom feeds still answer with an Accept header."""
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=RSS_H), timeout=30) as r:
                root = ET.fromstring(r.read())
            time.sleep(9)   # Reddit RSS rate limit
            return root.findall(ATOM + "entry")
        except Exception as e:  # noqa: BLE001
            print("!! rss", url, e, file=sys.stderr)
            time.sleep(60 if "429" in str(e) else 10)
    return []


def text_of(entry):
    html = (entry.findtext(ATOM + "content") or "")
    return re.sub(r"\s+", " ", unescape(re.sub(r"<[^>]+>", " ", html))).strip()


def reddit_listing(url):
    out = []
    for rank, e in enumerate(rss(url), 1):
        link = (e.find(ATOM + "link").get("href") if e.find(ATOM + "link") is not None else "")
        cat = e.find(ATOM + "category")
        out.append({"subreddit": cat.get("term") if cat is not None else "", "title": e.findtext(ATOM + "title") or "",
                    "score": max(0, 101 - rank), "num_comments": 0, "permalink": urllib.parse.urlparse(link).path,
                    "selftext": text_of(e)[:600]})
    return out


def reddit_comments(permalink, limit=40):
    out = []
    for e in rss("https://www.reddit.com" + permalink.rstrip("/") + "/.rss?limit=%d&sort=top" % limit)[1:]:
        body = text_of(e)
        if body:
            out.append({"score": 0, "body": body[:500]})
    return out


def google_suggest(q, hl="en"):
    d = get("https://suggestqueries.google.com/complete/search?client=firefox&hl=%s&q=%s" % (hl, urllib.parse.quote(q)))
    return d[1] if d else []


def youtube_suggest(q, hl="en"):
    d = get("https://suggestqueries.google.com/complete/search?client=firefox&ds=yt&hl=%s&q=%s" % (hl, urllib.parse.quote(q)))
    return d[1] if d else []


def discover():
    posts = []
    for url in ["https://www.reddit.com/r/SomebodyMakeThis/top.rss?t=year&limit=100",
                "https://www.reddit.com/r/SomebodyMakeThis/top.rss?t=month&limit=50",
                "https://www.reddit.com/search.rss?q=%22is%20there%20an%20app%22&sort=top&t=year&limit=100",
                "https://www.reddit.com/search.rss?q=%22wish%20there%20was%20an%20app%22&sort=top&t=year&limit=100",
                "https://www.reddit.com/r/AppIdeas/top.rss?t=year&limit=50"]:
        for p in reddit_listing(url):
            posts.append({"sub": p.get("subreddit"), "title": p.get("title", ""), "score": p.get("score", 0),
                          "comments": p.get("num_comments", 0), "permalink": p.get("permalink", ""),
                          "text": (p.get("selftext") or "")[:600]})
    seen, uniq = set(), []
    for p in sorted(posts, key=lambda p: -(p["score"] + 3 * p["comments"])):
        if p["permalink"] not in seen:
            seen.add(p["permalink"]); uniq.append(p)
    for p in uniq[:30]:   # read the comment sections of the strongest posts
        cs = reddit_comments(p["permalink"])
        p["top_comments"] = cs[:12]
        p["pain_hits"] = [c for c in cs if PAIN.search(c["body"])][:8]
    seeds = {"en": ["is there an app that", "is there an app to", "is there an app for", "app that can", "i wish there was an app"],
             "zh-TW": ["有沒有一個app可以", "有沒有app可以"], "zh-CN": ["有没有一个app可以", "有没有app可以"]}
    sugg = {}
    for hl, qs in seeds.items():
        for q in qs:
            sugg[q] = {"google": google_suggest(q, hl), "youtube": youtube_suggest(q, hl)}
            if hl == "en" and q == "is there an app that":
                for ch in string.ascii_lowercase:
                    sugg[q + " " + ch] = {"google": google_suggest(q + " " + ch, hl)}
                    time.sleep(0.4)
            time.sleep(0.5)
    data = {"posts": uniq, "suggest": sugg}
    md = ["# Demand scan: discover", "", "## Autocomplete (what people actually type)", ""]
    for q, v in sugg.items():
        md.append(f"- **{q}** → " + "; ".join(v.get("google", [])[:10]) + (("  ·  YT: " + "; ".join(v["youtube"][:6])) if v.get("youtube") else ""))
    empty = [q for q, v in sugg.items() if not v.get("google")]
    md += ["", "## Coverage", "",
           f"- Reddit posts: {len(uniq)}" + ("  **NOT ASSESSED: Reddit returned nothing (blocked or rate-limited); do not read this as 'nobody asks'.**" if not uniq else ""),
           f"- Google autocomplete: {len(sugg) - len(empty)} of {len(sugg)} queries returned suggestions" + (f"; empty: {', '.join(empty)} (Google returns nothing for Chinese; use Baidu/Xiaohongshu)" if empty else ""),
           "- Not covered by this job (need a person's login or have no public API): X, Facebook, Xiaohongshu, TikTok autocomplete."]
    md += ["", "## Strongest posts (feed rank; RSS has no vote counts)", "", "| rank score | comments | sub | title |", "|---:|---:|---|---|"]
    for p in uniq[:80]:
        md.append(f"| {p['score']} | {p['comments']} | {p['sub']} | {p['title'][:110].replace('|','/')} |")
    md += ["", "## Pain lines in comment sections (top 30 posts)", ""]
    for p in uniq[:30]:
        if p.get("pain_hits"):
            md.append(f"### {p['title'][:100]} ({p['score']}↑ {p['comments']}💬) https://reddit.com{p['permalink']}")
            for c in p["pain_hits"][:5]:
                md.append(f"- ({c['score']}↑) " + c["body"].replace("\n", " ")[:300])
    write("discover", data, "\n".join(md) + "\n")
    print("posts", len(uniq), "suggest queries", len(sugg))


# ---------- steps 3-5: App Store top 20 and what the reviews say ----------
def market(keywords, country="us"):
    rows, reviews = {}, {}
    for kw in [k.strip() for k in keywords.split("|") if k.strip()]:
        d = get("https://itunes.apple.com/search?" + urllib.parse.urlencode({"term": kw, "country": country, "entity": "software", "limit": 20}))
        res = []
        for i, a in enumerate((d or {}).get("results", []), 1):
            res.append({"rank": i, "name": a.get("trackName"), "id": a.get("trackId"), "seller": a.get("sellerName"),
                        "price": a.get("formattedPrice"), "ratings": a.get("userRatingCount", 0),
                        "avg": round(a.get("averageUserRating", 0) or 0, 2), "updated": (a.get("currentVersionReleaseDate") or "")[:10],
                        "released": (a.get("releaseDate") or "")[:10], "genre": a.get("primaryGenreName")})
        rows[kw] = res
        time.sleep(2)
        # Step 4: many ratings + low score or stale → read where it gets stuck.
        for a in sorted(res, key=lambda a: -a["ratings"])[:3]:
            if a["id"] in reviews:
                continue
            got = []
            for page in (1, 2, 3):
                r = get(f"https://itunes.apple.com/{country}/rss/customerreviews/page={page}/id={a['id']}/sortby=mostrecent/json")
                ents = (r or {}).get("feed", {}).get("entry", []) or []
                if isinstance(ents, dict):  # one-entry feeds come back as an object, not a list
                    ents = [ents]
                for e in ents[1 if page == 1 else 0:]:
                    try:
                        got.append({"stars": int(e["im:rating"]["label"]), "title": e["title"]["label"], "text": e["content"]["label"][:600],
                                    "version": e.get("im:version", {}).get("label", "")})
                    except Exception:  # noqa: BLE001
                        pass
                time.sleep(1)
            reviews[a["id"]] = {"name": a["name"], "ratings": a["ratings"], "avg": a["avg"], "reviews": got}
    md = ["# Demand scan: market (App Store %s)" % country.upper(), ""]
    for kw, res in rows.items():
        md += [f"## {kw}", "", "| # | App | Seller | Price | Ratings | Avg | Last update | Released |", "|---:|---|---|---|---:|---:|---|---|"]
        for a in res:
            md.append(f"| {a['rank']} | {(a['name'] or '')[:40]} | {(a['seller'] or '')[:22]} | {a['price']} | {a['ratings']:,} | {a['avg']} | {a['updated']} | {a['released']} |")
        md.append("")
    empty = [kw for kw, res in rows.items() if not res]
    if empty:
        md += ["**NOT ASSESSED: the App Store returned no results for: " + ", ".join(empty) + "**", ""]
    md += ["## Low-star reviews of the most-rated apps (1–3★, newest first)", ""]
    for aid, v in reviews.items():
        low = [r for r in v["reviews"] if r["stars"] <= 3]
        md.append(f"### {v['name']} ({v['ratings']:,} ratings, ★{v['avg']}) — {len(low)} of {len(v['reviews'])} recent reviews are 1–3★")
        for r in low[:15]:
            md.append(f"- {r['stars']}★ v{r['version']} **{r['title'][:60]}** — " + r["text"].replace("\n", " ")[:260])
        md.append("")
    write("market", {"rows": rows, "reviews": reviews}, "\n".join(md) + "\n")
    print("keywords", len(rows), "apps with reviews", len(reviews))


def reviews_for(ids, country="us"):
    """Step 4/5 for chosen apps: newest reviews (up to 10 pages), star histogram, low-star texts."""
    md = ["# Demand scan: reviews (%s)" % country.upper(), ""]
    data = {}
    for aid in [i.strip() for i in ids.split("|") if i.strip()]:
        meta = (get(f"https://itunes.apple.com/lookup?id={aid}&country={country}") or {}).get("results", [{}])
        meta = meta[0] if meta else {}
        got = []
        for page in range(1, 11):
            r = get(f"https://itunes.apple.com/{country}/rss/customerreviews/page={page}/id={aid}/sortby=mostrecent/json")
            entries = ((r or {}).get("feed", {}).get("entry", []) or [])
            if isinstance(entries, dict):
                entries = [entries]
            if isinstance(entries, dict):
                entries = [entries]
            for e in entries:
                if "im:rating" not in e:
                    continue
                got.append({"stars": int(e["im:rating"]["label"]), "title": e["title"]["label"], "text": e["content"]["label"][:700],
                            "version": e.get("im:version", {}).get("label", ""), "date": e.get("updated", {}).get("label", "")[:10]})
            if not entries:
                break
            time.sleep(1)
        data[aid] = {"name": meta.get("trackName"), "price": meta.get("formattedPrice"), "ratings": meta.get("userRatingCount"),
                     "avg": meta.get("averageUserRating"), "updated": (meta.get("currentVersionReleaseDate") or "")[:10], "reviews": got}
        hist = {k: sum(1 for g in got if g["stars"] == k) for k in range(1, 6)}
        md.append(f"## {meta.get('trackName')} ({meta.get('formattedPrice')}, {meta.get('userRatingCount'):,} ratings, ★{round(meta.get('averageUserRating') or 0, 2)}, updated {(meta.get('currentVersionReleaseDate') or '')[:10]})")
        md.append(("**NOT ASSESSED: no reviews returned**" if not got else f"Recent reviews read: {len(got)} · stars 1–5: {hist}"))
        for g in [g for g in got if g["stars"] <= 3][:40]:
            md.append(f"- {g['stars']}★ {g['date']} v{g['version']} **{g['title'][:60]}** — " + g["text"].replace("\n", " ")[:300])
        md.append("")
    write("reviews", data, "\n".join(md) + "\n")
    print("apps", len(data))


if __name__ == "__main__":
    if sys.argv[1] == "discover":
        discover()
    elif sys.argv[1] == "reviews":
        reviews_for(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "us")
    else:
        market(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "us")
