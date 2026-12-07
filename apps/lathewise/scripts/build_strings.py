#!/usr/bin/env python3
"""Build Localizable.xcstrings and InfoPlist.xcstrings from localization/*.py tables.

Each table defines T = {english: [zh-Hant, zh-Hans, ja, ko, de, fr, es, pt-BR, it]}; "=" keeps English.
Keys are the English source strings (format specifiers as Swift exports them: %@, %lld).
The CI gate (check_strings.py) then compares the exported en.xliff against these catalogs.
"""
import glob, json, os, runpy, sys

LANGS = ["zh-Hant", "zh-Hans", "ja", "ko", "de", "fr", "es", "pt-BR", "it"]
here = os.path.dirname(os.path.abspath(__file__))
T = {}
E = {}   # keys whose English text differs from the key: key -> [en, 9 translations]
for path in sorted(glob.glob(os.path.join(here, "..", "localization", "*.py"))):
    mod = runpy.run_path(path)
    for k, row in mod["T"].items():
        if len(row) != 9:
            sys.exit(f"{path}: {k!r} has {len(row)} translations")
        if k in T:
            sys.exit(f"{path}: duplicate key {k!r}")
        T[k] = row
    for k, row in mod.get("E", {}).items():
        if len(row) != 10:
            sys.exit(f"{path}: {k!r} needs English + 9 translations")
        E[k] = row

def entry(source, row):
    loc = {"en": {"stringUnit": {"state": "translated", "value": source}}}
    for lang, text in zip(LANGS, row):
        loc[lang] = {"stringUnit": {"state": "translated", "value": source if text == "=" else text}}
    return {"localizations": loc}

PLIST = {
    "CFBundleDisplayName": "Lathewise",
    "CFBundleName": "Lathewise",
}
plist = {k: entry(src, T[src]) for k, src in PLIST.items()}
loc = {k: entry(k, row) for k, row in T.items()}
for k, row in E.items():
    loc[k] = entry(row[0], row[1:])
    loc[k]["localizations"]["en"]["stringUnit"]["value"] = row[0]

out = os.path.join(here, "..", "Lathewise", "Resources")
for name, strings in (("Localizable.xcstrings", loc), ("InfoPlist.xcstrings", plist)):
    with open(os.path.join(out, name), "w", encoding="utf-8") as fh:
        json.dump({"sourceLanguage": "en", "strings": dict(sorted(strings.items())), "version": "1.0"}, fh, ensure_ascii=False, indent=2)
    print(name, len(strings), "keys ×", len(LANGS) + 1, "languages")
