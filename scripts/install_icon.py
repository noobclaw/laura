#!/usr/bin/env python3
"""Install an app's designed icon everywhere it is used.

Usage: python3 scripts/install_icon.py apps/<name> [more apps...]

Source: <app>/design/ui/icon-1024.png (1024x1024, sRGB). Writes every iOS
AppIcon size the asset catalog's Contents.json names, the Android launcher
mipmaps and store/icon-512.png. All outputs are RGB with no alpha channel:
App Store Connect rejects an icon that merely has alpha (ITMS-90717).
"""
import json, os, sys
from PIL import Image

ANDROID = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}

def install(app):
    src = Image.open(os.path.join(app, "design/ui/icon-1024.png")).convert("RGB")
    assert src.size == (1024, 1024), src.size
    def put(path, px):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        (src if px == 1024 else src.resize((px, px), Image.LANCZOS)).save(path, "PNG", optimize=True)
    n = 0
    cat = os.path.join(app, "ios/Runner/Assets.xcassets/AppIcon.appiconset")
    if os.path.exists(os.path.join(cat, "Contents.json")):
        for im in json.load(open(os.path.join(cat, "Contents.json")))["images"]:
            fn = im.get("filename")
            if not fn:
                continue
            pt = float(im["size"].split("x")[0])
            px = round(pt * int(im["scale"].rstrip("x")))
            put(os.path.join(cat, fn), px)
            n += 1
    for d, px in ANDROID.items():
        res = os.path.join(app, f"android/app/src/main/res/mipmap-{d}")
        if os.path.isdir(res):
            put(os.path.join(res, "ic_launcher.png"), px)
            n += 1
    if os.path.isdir(os.path.join(app, "store")):
        put(os.path.join(app, "store/icon-512.png"), 512)
        n += 1
    print(f"{app}: {n} icon files")

if __name__ == "__main__":
    for a in sys.argv[1:]:
        install(a.rstrip("/"))
