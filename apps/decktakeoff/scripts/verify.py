"""Offline source, resource and privacy gates. Run from the app payload."""
from pathlib import Path
import json
import plistlib
import re
import struct
import xml.etree.ElementTree as ET

app = Path("android/app/src/main")
res = app / "res"
ios = Path("ios/DeckTakeoff")
assets = ios / "Assets.xcassets"
tags = ["en", "zh-Hans", "es", "de", "fr", "ja", "ko", "pt", "it", "zh-Hant"]
folders = ["", "-zh-rCN", "-es", "-de", "-fr", "-ja", "-ko", "-pt", "-it", "-zh-rTW"]


def read(path):
    return path.read_text(encoding="utf-8-sig")


def check_rgb(path, size):
    data = path.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    assert struct.unpack(">IIBB", data[16:26]) == (size, size, 8, 2), path
    assert b"tRNS" not in data, path


kt = "\n".join(map(read, app.rglob("*.kt")))
swift = "\n".join(map(read, ios.glob("*.swift")))
assert not re.search(r"\b(?:func|struct|class)\s+badge\b", swift)
for code in (kt, swift):
    assert "com.laura.decktakeoff.pro_unlock" in code
    assert "https://256btc.com/privacy/decktakeoff/" in code
    assert not re.search(r"\b(?:URLSession|HttpURLConnection|OkHttpClient|WebView)\b", code)
manifest = ET.parse(app / "AndroidManifest.xml")
assert [e.get("{http://schemas.android.com/apk/res/android}name")
        for e in manifest.findall("uses-permission")] == ["com.android.vending.BILLING"]
privacy = plistlib.loads((ios / "PrivacyInfo.xcprivacy").read_bytes())
assert not privacy["NSPrivacyTracking"] and not privacy["NSPrivacyCollectedDataTypes"]
policy = read(Path("privacy/decktakeoff/index.html"))
assert "support@256btc.com" in policy and policy.count("100%") >= 10
assert not re.search(r'(?:src|href)="https?://', policy)
index = dict(re.findall(r'"(\w+)" to R.string.(\w+)', kt))
assert len(index) >= 70
used = set(re.findall(r'\bt\("(\w+)"\)', swift + kt))
assert used <= index.keys(), used - index.keys()
for lang, folder in zip(tags, folders):
    assert f'<section lang="{lang}">' in policy and f'<option value="{lang}">' in policy
    xml = ET.parse(res / ("values" + folder) / "strings.xml")
    android = {node.attrib["name"]: node.text for node in xml.findall("string")}
    strings = read(ios / (lang + ".lproj") / "Localizable.strings")
    apple = dict(re.findall(r'^"(\w+)" = "(.+)";$', strings, re.M))
    assert apple.keys() == index.keys(), lang
    assert android == {index[key]: val for key, val in apple.items()}, lang
for folder, size in zip(["mdpi", "hdpi", "xhdpi", "xxhdpi", "xxxhdpi"], [48, 72, 96, 144, 192]):
    for name in ["ic_launcher.png", "ic_launcher_round.png"]:
        check_rgb(res / ("mipmap-" + folder) / name, size)
check_rgb(assets / "AppIcon.appiconset/AppIcon-1024.png", 1024)
check_rgb(Path("store/icon_google_play_512.png"), 512)
for p in assets.rglob("Contents.json"):
    for image in json.loads(read(p)).get("images", []):
        assert (p.parent / image["filename"]).is_file()
for drawable in set(re.findall(r"R\.drawable\.(\w+)", kt)):
    assert (res / "drawable-nodpi" / (drawable + ".png")).is_file(), drawable
print(f"Verified {len(tags)} languages × {len(index)} strings, icons, privacy and source manifest.")
