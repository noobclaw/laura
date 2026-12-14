"""Audit the locale matrix and the literal translation calls used by the game."""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]
LANGS = ['en','zh-Hant','zh-Hans','ja','ko','de','fr','es','pt-BR','it']
BANNED = re.compile(r'dorfromantik|land\s*builder', re.I)
BRANDS = ['App Store', 'Google Play', 'Game Center', 'TapTap']


def check(src, allowed=()):
    doc = (src/'i18n/locales.js').read_text('utf8')
    names = json.loads(re.search(r'export const names=(.*)', doc)[1])
    assert list(names) == LANGS
    rows = json.loads(re.search(r'const rows=(\{.*?\n\})', doc, re.S)[1])
    tokens = lambda v: sorted(re.findall(r'\{[^}]*\}', v))
    for key, values in rows.items():
        assert len(values) == len(names) and all(v.strip() for v in values), key
        assert all(tokens(v) == tokens(values[0]) for v in values), key
    keys = set()
    for file in src.rglob('*'):
        if not file.is_file():
            continue
        body = file.read_text('utf8')
        assert not BANNED.search(body), file
        for brand in BRANDS:
            if brand not in allowed:
                assert brand.casefold() not in body.casefold(), (file, brand)
        if file.suffix == '.js' and file.parent.name in ['ui','render']:
            keys.update(re.findall(r"""\bt\(['"]([\w_]+)['"]\s*[,)]""", body))
            keys.update(re.findall(r"""action\('[^']+',\s*'(\w+)'""", body))
            assert not re.search(r'>[A-Za-z][^<>]*</', body), file
    assert keys <= rows.keys(), keys-rows.keys()
    return len(rows)


if __name__ == '__main__':
    n = check(ROOT/'src', ['App Store','TapTap'])
    for target, allowed in [('ios',['App Store','TapTap']), ('android',['Google Play','TapTap']),
                            ('taptap_io',['TapTap']), ('taptap_cn/pkg/meadowhex',['TapTap'])]:
        src = ROOT/'dist'/target/'src'
        if src.exists():
            check(src, allowed)
    print(f'{n} keys x {len(LANGS)} languages, 0 missing, 0 placeholder errors, 0 forbidden names or store-brand leaks')
