"""Generate self-contained offline web payloads and native resources."""
import argparse
import hashlib
import json
import os
import posixpath
import re
import shutil
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "src"
PLATFORMS = ("ios", "android", "taptap_cn", "taptap_io")
ICON = ROOT / "assets" / "studio-icon-source.jpg"
PRODUCTS = json.loads((SRC / "core/products.json").read_text("utf8"))
RATE = dict(ios="https://apps.apple.com/us/search?term=ClueGrid",
            android="https://play.google.com/store/apps/details?id=com.laura.cluegrid",
            taptap_cn="https://www.taptap.cn/search/ClueGrid",
            taptap_io="https://www.taptap.io/search/ClueGrid")


def write(file, text):
    file.parent.mkdir(exist_ok=True, parents=True)
    file.write_text(text, encoding="utf8", newline="\n")


def bundle(entry):
    """Link this project's named imports and JSON modules into a file:// script."""
    order = {}
    public = {}

    def visit(name):
        if name in order:
            return
        source = (SRC / name).read_text("utf8")
        if name.endswith(".json"):
            order[name] = json.dumps(json.loads(source), ensure_ascii=False)
            public[name] = set()
            return

        def resolve(match):
            fields, path = match.groups()
            dep = posixpath.normpath(posixpath.join(posixpath.dirname(name), path))
            visit(dep)
            if fields.startswith("{"):
                missing = set(k.strip() for k in fields[1:-1].split(",")) - public[dep]
                if missing:
                    raise ValueError(f"{name} imports missing bindings {missing} from {dep}")
            return f'const {fields}=modules["{dep}"];'

        source = re.sub(r"^import (.+?) from '([^']+)'", resolve, source, flags=re.M)
        exports = re.findall(r"^export (?:async )?(?:function|const) (\w+)", source, re.M)
        for group in re.findall(r"^export \{(.+?)\}", source, re.M):
            exports.extend(group.split(","))
        source = re.sub(r"^export \{.+?\}", "", source, flags=re.M)
        source = re.sub(r"^export ", "", source, flags=re.M)
        public[name] = set(exports)
        order[name] = "(()=>{\n"+source+"\nreturn {"+",".join(exports)+"}\n})()"

    visit(entry)
    return "\n".join(f'modules["{name}"]={body};' for name, body in order.items())


def icons():
    source = ROOT.parents[1] / "spec/studio-icon-source.jpg"
    if source.exists():
        ICON.parent.mkdir(exist_ok=True)
        shutil.copyfile(source, ICON)
    image = Image.open(ICON).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)

    def save(path, size):
        path.parent.mkdir(exist_ok=True, parents=True)
        image.resize((size, size), Image.Resampling.LANCZOS).save(path)
        with Image.open(path) as check:
            if check.mode != "RGB" or check.size != (size, size):
                raise ValueError(path)

    ios = ROOT / "platforms/ios/App/Assets.xcassets"
    write(ios/"Contents.json", '{"info":{"author":"xcode","version":1}}')
    ios /= "AppIcon.appiconset"
    save(ios/"AppIcon.png", 1024)
    write(ios/"Contents.json", '{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}')
    for dpi, size in zip(("mdpi","hdpi","xhdpi","xxhdpi","xxxhdpi"), (48,72,96,144,192)):
        save(ROOT / f"platforms/android/app/src/main/res/mipmap-{dpi}/ic_launcher.png", size)
    for key, size in (("android",512),("taptap_cn",1024),("taptap_io",1024)):
        save(ROOT / f"assets/{key}.png", size)
    print("Studio source -> 9/9 opaque RGB icons, iOS 1024x1024")


def native_catalog():
    ids = ",\n    ".join(json.dumps(p["id"]) for p in PRODUCTS)
    consumables = ",\n    ".join(json.dumps(p["id"]) for p in PRODUCTS if p["consumable"])
    write(ROOT/"platforms/ios/App/Catalog.swift", "let catalogIDs = [\n    "+ids+"\n]\n")
    write(ROOT/"platforms/android/app/src/main/java/Catalog.kt",
          "package com.laura.cluegrid\n\nval catalogIDs = listOf(\n    "+ids+"\n)\nval consumables = setOf(\n    "+consumables+"\n)\n")


def build(key):
    out = ROOT / "dist" / key
    web = out / ("pkg/cluegrid" if key=="taptap_cn" else "web")
    web.mkdir(parents=True, exist_ok=True)
    config = dict(platform=key,rate=os.environ.get(key.upper()+"_STORE_URL") or RATE[key],
                  feedback=os.environ.get("CLUEGRID_FEEDBACK") or "support@256btc.com")
    write(web/"game.js", "'use strict';\n(()=>{\nconst CONFIG="+json.dumps(config)+", modules={};\n"+bundle("ui/app.js")+"\n})();\n")
    entry = (ROOT/"index.html").read_text("utf8").replace('<base href="./dist/ios/web/">', '')
    write(web/"index.html", entry)
    for path in [SRC/"render/style.css",SRC/"render/grain.svg"]:
        shutil.copyfile(path,web/path.name)
    shutil.copyfile(ROOT/"assets"/("taptap_cn.png" if key=="ios" else key+".png"),web/"icon.png")
    hashes = {p.relative_to(out).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
              for p in sorted(web.rglob("*")) if p.is_file()}
    write(out/"manifest.json", json.dumps(dict(platform=key,sha256=hashes),indent=2))
    print(key, len(hashes), "SHA-256", web)


if __name__=="__main__":
    ap=argparse.ArgumentParser()
    group=ap.add_mutually_exclusive_group(required=True)
    group.add_argument("--all",action="store_true")
    group.add_argument("--platform",choices=PLATFORMS)
    args=ap.parse_args()
    icons()
    native_catalog()
    for platform in PLATFORMS if args.all else [args.platform]:
        build(platform)
