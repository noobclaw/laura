"""Inspect the actual .app produced by Xcode, including its offline WKWebView payload."""
from argparse import ArgumentParser
from html.parser import HTMLParser
from pathlib import Path
import plistlib
import re

LANGUAGES = "en zh-Hant zh-Hans ja ko de fr es pt-BR it".split()
PHOTO_USAGE = "Save the spoiler-free Case Closed dossier card you choose to share."


class Entry(HTMLParser):
    def __init__(self):
        super().__init__()
        self.scripts = []
        self.styles = []

    def handle_starttag(self, tag, attrs):
        fields = dict(attrs)
        if tag == "base" or fields.get("rel") == "modulepreload":
            raise ValueError("The bundled page must load classic local files from web/")
        if tag == "script":
            if fields.get("type", "") not in ("", "text/javascript", "application/javascript"):
                raise ValueError("Expected classic JavaScript")
            self.scripts.append(fields.get("src"))
        if tag == "link" and fields.get("rel") == "stylesheet":
            self.styles.append(fields.get("href"))


def verify_web(web):
    page = Entry()
    page.feed((web / "index.html").read_text("utf8"))
    page.close()
    if page.scripts != ["game.js"] or page.styles != ["style.css"]:
        raise ValueError("Expected one game.js and one style.css beside index.html")
    script = (web / "game.js").read_text("utf8")
    if not script.strip() or re.search(r"(?m)^\s*(?:import|export)\b|\bimport\s*[(.]", script):
        raise ValueError("Expected a self-contained classic game.js")
    if not (web / "style.css").read_text("utf8").strip():
        raise ValueError("Empty stylesheet")


def verify(app, build=None):
    metadata = plistlib.loads((app / "Info.plist").read_bytes())
    if metadata.get("CFBundleIdentifier") != "com.laura.cluegrid":
        raise ValueError("Unexpected bundle ID")
    if metadata.get("ITSAppUsesNonExemptEncryption") is not False:
        raise ValueError("ITSAppUsesNonExemptEncryption must be boolean false")
    if metadata.get("NSPhotoLibraryAddUsageDescription") != PHOTO_USAGE:
        raise ValueError("Missing or incorrect photo usage description")
    if build is not None and metadata.get("CFBundleVersion") != build:
        raise ValueError("Exported build number differs from the requested build")
    if not isinstance(plistlib.loads((app / "PrivacyInfo.xcprivacy").read_bytes()), dict):
        raise ValueError("Invalid privacy manifest")
    for lang in LANGUAGES:
        resource = app / f"{lang}.lproj" / "InfoPlist.strings"
        if not resource.is_file() or not resource.stat().st_size:
            raise ValueError(f"Missing or empty {resource}")
    verify_web(app / "web")


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("--build")
    args = parser.parse_args()
    verify(args.app, args.build)
    print("Verified ClueGrid metadata, PrivacyInfo.xcprivacy, 10 localizations and classic web payload")
