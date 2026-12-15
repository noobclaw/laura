"""Stage offline resources. Native compilation and signing run in the platform jobs."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import struct
import xml.etree.ElementTree as ET
from urllib.parse import urlsplit
sys.dont_write_bytecode = True
from check_l10n import ROOT, check

BRANDS = dict(ios='App Store', android='Google Play', taptap_cn='TapTap', taptap_io='TapTap')
PACKAGE = 'com.laura.meadowhex'
# Apple and TapTap assign numeric listing IDs at publication.
DEFAULT_REVIEW_URLS = {
    'ios': 'https://apps.apple.com/us/search?term=MeadowHex',
    'android': 'https://play.google.com/store/apps/details?id='+PACKAGE,
    'taptap_cn': 'https://www.taptap.cn/search/MeadowHex',
    'taptap_io': 'https://www.taptap.io/search/MeadowHex',
}


def review_url(target):
    key = target.upper()+'_REVIEW_URL'
    url = os.getenv(key, '').strip() or DEFAULT_REVIEW_URLS[target]
    parts = urlsplit(url)
    if parts.scheme != 'https' or not parts.hostname or parts.username or parts.password:
        raise ValueError(f'{key} must be an HTTPS store link')
    return url


def verify_icons():
    # The native runners need no image library to validate the committed PNG headers.
    ios = ROOT/'platforms/ios/Assets.xcassets/AppIcon.appiconset/MeadowHex.png'
    outputs = {ios:1024, ROOT/'store/icon-1024.png':1024, ROOT/'store/icon-512.png':512}
    for density, size in zip(('mdpi','hdpi','xhdpi','xxhdpi','xxxhdpi'), (48,72,96,144,192)):
        outputs[ROOT/f'platforms/android/app/src/main/res/mipmap-{density}/ic_launcher.png'] = size
    for path, size in outputs.items():
        raw = path.read_bytes()
        assert raw[:8] == b'\x89PNG\r\n\x1a\n' and raw[12:16] == b'IHDR', path
        assert struct.unpack('>IIBB', raw[16:26]) == (size, size, 8, 2), path
        offset = 8
        while offset < len(raw):
            assert raw[offset+4:offset+8] != b'tRNS', path
            offset += 12 + int.from_bytes(raw[offset:offset+4], 'big')
        assert offset == len(raw) and raw[-8:-4] == b'IEND', path
    assert ios.read_bytes() == (ROOT/'store/icon-1024.png').read_bytes()
    print('Verified 8 opaque RGB studio icons including 1024x1024 iOS')


def build(target):
    cn = target == 'taptap_cn'
    output = ROOT/'dist'/target
    assert output.resolve().parent == ROOT/'dist'
    if output.exists():
        shutil.rmtree(output)
    base = output/'pkg/meadowhex' if cn else output
    base.mkdir(parents=True)
    brand = BRANDS[target]
    config = dict(target=target, brand=brand, adUnit=os.getenv('TAPTAP_AD_UNIT','') if cn else '',
                  reviewURL=review_url(target),
                  feedbackURL=os.getenv('MEADOW_FEEDBACK','mailto:support@256btc.com'))
    files = {}
    for source in [ROOT/'index.html', *sorted((ROOT/'src').rglob('*'))]:
        if not source.is_file() or source.name == 'bot.js':
            continue
        name = source.relative_to(ROOT).as_posix()
        body = source.read_text('utf8')
        if name == 'src/platform/config.js':
            body = ''.join('export const '+k+'='+json.dumps(v)+'\n' for k,v in config.items())
        if target.startswith('taptap'):
            for old in ['App Store','Google Play','Game Center']:
                body = body.replace(old,brand)
                assert old.casefold() not in body.casefold()
        path = base/name
        path.parent.mkdir(exist_ok=True,parents=True)
        path.write_bytes(body.encode())
        files[name] = hashlib.sha256(path.read_bytes()).hexdigest()
    check(base/'src', [brand,'TapTap'])
    assert all(k in files for k in ['index.html','src/ui/app.js','src/core/engine.js'])
    if target in ['android','taptap_io']:
        manifest = ROOT/'platforms/android/app/src/main/AndroidManifest.xml'
        ET.parse(manifest)
        if target == 'taptap_io':
            tree = ET.parse(ROOT/'platforms/taptap-io/AndroidManifest.xml')
            assert any(p.get('{http://schemas.android.com/apk/res/android}name')=='com.android.vending.BILLING'
                and p.get('{http://schemas.android.com/tools}node')=='remove' for p in tree.findall('uses-permission'))
    manifest = dict(bundle=PACKAGE, target=target, version='1.0.0', entry='index.html', sha256=files)
    (base/'manifest.json').write_text(json.dumps(manifest,indent=2),encoding='utf8')
    print(target, len(files), 'resources', sum((base/k).stat().st_size for k in files), 'bytes', base.relative_to(ROOT))


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--target',choices=BRANDS)
    group.add_argument('--all',action='store_true')
    args = parser.parse_args()
    verify_icons()
    for target in BRANDS if args.all else [args.target]:
        build(target)
