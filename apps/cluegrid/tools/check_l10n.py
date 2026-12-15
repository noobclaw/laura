"""Fail closed on inconsistent copy, parameters, product grants or native catalogs."""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT/"src"
LANGS = "en zh-Hant zh-Hans ja ko de fr es pt-BR it".split()
AST = {
    "ROW_COUNT":"row truth count", "COL_COUNT":"col truth count",
    "NEIGHBOR_COUNT":"name truth count", "ALL_ROLE_IN_ROW":"row role truth",
    "ALL_ROLE":"role truth", "PAIR_SAME":"a b", "PAIR_DIFF":"a b",
    "CORNERS_COUNT":"truth count"
}
CATALOG = {
    "starter_pack": (199,3,10,10,3),
    "full_archive": (499,0,0,0,0),
    "season_pack_2": (199,0,0,0,0),
    "hint_pack_s": (99,0,10,5,0),
    "reveal_pack": (199,8,0,0,4),
    "hint_pack_m": (299,3,35,20,3),
    "hint_pack_l": (699,10,100,60,10)
}


def read(p):
    return p.read_text("utf8")


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def main():
    translations=json.loads(read(SRC/"ui/locales.json"))
    products=json.loads(read(SRC/"core/products.json"))
    listing=read(ROOT/"store/listing.md")
    aso=read(ROOT/"store/aso.md")
    policy=read(ROOT.parents[1]/"privacy/cluegrid/index.html")
    require(set(translations)==set(LANGS),"Locale set mismatch")
    base=set(translations["en"])
    roles="baker doctor guard artist pilot chef tailor botanist".split()
    required=set(roles+["INNOCENT","GUILTY","language","guide","step1","step2","step3","goal","privacy","banner","offline","retry","restore"])
    require(required<=base,"Missing "+str(required-base))
    for lang,t in translations.items():
        require(set(t)==base and all(v.strip() for v in t.values()),f"{lang} key mismatch {base^set(t)}")
        require(len({t[r] for r in roles})==8 and t["GUILTY"]!=t["INNOCENT"],"ambiguous "+lang)
        for key,fields in AST.items():
            template=t[key]
            params=re.findall(r"\{(\w+)\}",template)
            require(sorted(params)==sorted(fields.split()),f"{lang} {key} {params}")
            rendered=template.format(**{k:"[["+k+"]]" for k in params})
            require(not re.search("[{}]",rendered) and all(rendered.count("[["+k+"]]")==1 for k in params),template)
        require(f'<article lang="{lang}"' in policy and t["privacy"] in policy,lang+" privacy")
        require(f"| {lang} |" in aso and f"## {lang} ·" in listing,lang+" store")
        section=listing.split(f"## {lang} ·",1)[1].split("\n## ",1)[0]
        for i,(key,values) in enumerate(CATALOG.items()):
            grants=" · ".join(str(v)+" "+t[k] for k,v in zip(("reveals","hints","checks","shields"),values[1:]) if v)
            text=t["archiveInfo"] if i==1 else t["dark"] if i==2 else grants
            require(t[key]+" — "+text in section,f"{lang} {key} listing")
        require((ROOT/f"platforms/ios/App/{lang}.lproj/InfoPlist.strings").is_file(),lang+" iOS")
    print(f"10/10 languages, {len(base)} keys each, 0 missing keys, 80/80 AST templates (100%)")
    ids=["com.laura.cluegrid."+k for k in CATALOG]
    require([p["id"] for p in products]==ids,"JS catalog")
    for i,(id,values) in enumerate(zip(ids,CATALOG.values())):
        p=products[i]
        require(p["grant"]==dict(zip(("reveals","hints","checks","shields"),values[1:])) and
                p["consumable"]==(i>=3),id+" grant")
        require("| "+id+" | "+" | ".join(map(str,values))+" |" in listing,id+" reference")
    android=ROOT/"platforms/android/app/src"
    swift=ROOT/"platforms/ios/App"
    for path in [swift/"Catalog.swift",android/"main/java/Catalog.kt"]:
        found=re.findall(r'"(com\.laura\.cluegrid\.\w+)"',read(path))
        require(found==(ids+ids[3:] if path.suffix==".kt" else ids),str(path))
    for path in [swift/"ClueGrid.swift",android/"android/java/Store.kt",android/"taptap_io/java/Store.kt"]:
        require("catalogIDs" in read(path),str(path))
    print("7/7 SKUs, 70/70 localized offers, 10/10 privacy sections and iOS resources")
    files=[ROOT/"index.html",ROOT.parents[1]/"privacy/cluegrid/index.html"]
    for folder in [SRC,ROOT/"platforms",ROOT/"store"]:
        files += [p for p in folder.rglob("*") if p.suffix in {".swift",".kt",".strings",".json",".css",".js",".md",".xml"} and "build" not in p.parts]
    forbidden=r"(?:Murdle|Clues\s*by\s*Sam|MeadowHex|PegBurst|com\.laura\.(?!cluegrid))"
    prices=r"[$€£¥￥₩]\s*\d|\d[.,]\d\d\s*[$€£¥￥₩]|\b(?:USD|EUR|CNY|JPY|KRW)\s*\d"
    for file in files:
        content=read(file)
        require(not re.search(prices,content,re.I),str(file)+" literal price")
        require(not re.search(forbidden,content,re.I),str(file)+" brand leak")
    tap=read(android/"taptap_io/java/Store.kt")+read(SRC/"ui/locales.json")
    require("finishPurchaseAsync" in tap and not re.search("Google Play|App Store",tap,re.I),"TapTap isolation")
    print("0 hardcoded prices, 0 brand leaks, 0 competitor names")


if __name__=="__main__":
    main()
