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
    # Product amounts are supplied by the native bridge, including currency formatting.
    for values in rows.values():
        assert not any(re.search(r'[$€£¥₹₩]|\b(?:USD|EUR|CNY|JPY|KRW)\b', v) for v in values)
    save = (src/'core/save.js').read_text('utf8')
    skus = json.loads(re.search(r'export const products=(.*)', save)[1])
    assert len(set(skus)) == len(skus) == 7
    keys = set(skus + ['starterBundle','fullBundle','smallBundle','wildBundle','mediumBundle','largeBundle'])
    if src == ROOT/'src':
        swift = (ROOT/'platforms/ios/StoreKitBridge.swift').read_text('utf8')
        assert json.loads(re.search(r'let ids = (\[.*?\])',swift)[1]) == skus
        java = ROOT/'platforms/android/app/src'
        main = (java/'main/java/com/laura/meadowhex/MainActivity.kt').read_text('utf8')
        for name, expected in [('entitlements',skus[:3]),('consumables',skus[3:])]:
            line = re.search(r'val '+name+r' = listOf\((.*?)\)',main)[1]
            assert json.loads('['+line+']') == expected
        play = (java/'play/java/com/laura/meadowhex/BillingBridge.kt').read_text('utf8')
        tap = (ROOT/'platforms/taptap-io/src/com/laura/meadowhex/TapTapPaymentsBridge.kt').read_text('utf8')
        assert 'products.map' in play and ' in consumables' in play
        assert 'products.map' in tap and ' in entitlements' in tap
        for doc in ['listing.md','review-notes.md']:
            listing = (ROOT/'store'/doc).read_text('utf8')
            assert all('com.laura.meadowhex.'+sku in listing for sku in skus)
    for file in src.rglob('*'):
        if not file.is_file():
            continue
        body = file.read_text('utf8')
        assert not BANNED.search(body), file
        for brand in BRANDS:
            if brand not in allowed:
                assert brand.casefold() not in body.casefold(), (file, brand)
        if file.suffix == '.js' and file.parent.name in ['ui','render']:
            assert not re.search(r'[$€£¥₹₩]\s*\d|\d+[.,]\d+\s*[$€£¥₹₩]|\b(?:USD|EUR|CNY|JPY|KRW)\b',body),file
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
    print(f'{n} keys x {len(LANGS)} languages, 7 synced SKUs, 0 missing, 0 placeholder errors, 0 hardcoded prices, 0 forbidden names or store-brand leaks')
