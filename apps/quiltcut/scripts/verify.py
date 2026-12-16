"""Release checks for the offline app payload. Standard library only."""
import json
from pathlib import Path
import plistlib
import re
import struct
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
android = root / "android/app/src/main"
ios = root / "ios/QuiltCut"
policy = (root / "privacy/quiltcut/index.html").read_text(encoding="utf-8")
locales = "en zh-Hans es de fr ja ko pt it zh-Hant".split()
keys = None
for locale in locales:
    ar = json.loads((android / f"assets/{locale}.json").read_text(encoding="utf-8"))
    apple = (ios / f"{locale}.lproj/Localizable.strings").read_text(encoding="utf-8")
    ir = dict(re.findall(r'^"(\w+)" = "([^"]+)";$', apple, re.M))
    keys = keys or ar.keys()
    assert ir == ar and ar.keys() == keys and all(ar.values()), locale
    section = policy.split(f'<article id="{locale}"', 1)[1].split("</article>", 1)[0]
    assert "mailto:support@256btc.com" in section
print(f"Verified {len(keys)} strings x {len(locales)} languages on both platforms, including privacy sections.")

def icon(file, size):
    data = file.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    assert struct.unpack(">IIBB", data[16:26]) == (size, size, 8, 2), file
    assert b"tRNS" not in data

icon(root / "icon_google_play_512.png", 512)
icon(ios / "Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png", 1024)
for density, size in zip(["mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"], [48, 72, 96, 144, 192]):
    for suffix in ["", "_round"]:
        icon(android / f"res/mipmap-{density}/ic_launcher{suffix}.png", size)
for asset in (ios / "Assets.xcassets").glob("*.imageset"):
    name = asset.stem + ".png"
    assert (asset / name).read_bytes() == (android / "res/drawable-nodpi" / name).read_bytes()
print("Verified 12 RGB icons and matching artwork.")
for file in (root / "android/app/src").rglob("*.xml"):
    ET.parse(file)
manifest = ET.parse(android / "AndroidManifest.xml")
attr = "{http://schemas.android.com/apk/res/android}name"
assert [p.get(attr) for p in manifest.findall("uses-permission")] == ["com.android.vending.BILLING"]
privacy = plistlib.loads((ios / "PrivacyInfo.xcprivacy").read_bytes())
assert not privacy["NSPrivacyTracking"] and not privacy["NSPrivacyCollectedDataTypes"]
assert not re.search(r"\b(?:func|struct)\s+badge\b", "\n".join(f.read_text(encoding="utf-8") for f in ios.glob("*.swift")))
print("Verified manifest, privacy metadata and Swift naming.")
