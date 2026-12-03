"""Build the TapTap H5 mini-game package (2026-12).

python3 tools/build_taptap.py --godot /path/to/godot [--version V1.0.0] [--no-zip]
Env: TAPTAP_PORTRAIT_UNIT = rewarded-video ad unit id (empty -> no video buttons in game)
     TAPTAP_OUT = output root (default build/taptap)

Result: <out>/lantern-bay/ (one top-level folder with index.html, ASCII paths) and
dist/lantern-bay-taptap-h5-<version>.zip made from <out>, as TapTap requires.
"""
import argparse, json, os, re, shutil, subprocess, sys, zipfile
from pathlib import Path

APP = Path(__file__).resolve().parents[1]
FOLDER = 'lantern-bay'

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--godot', required=True)
    ap.add_argument('--version', default='V1.0.0')
    ap.add_argument('--no-zip', action='store_true')
    args = ap.parse_args()
    unit = os.environ.get('TAPTAP_PORTRAIT_UNIT', '').strip()
    if unit and not re.fullmatch(r'[A-Za-z0-9_\-]{1,64}', unit):
        sys.exit('TAPTAP_PORTRAIT_UNIT has unexpected characters')
    out = Path(os.environ.get('TAPTAP_OUT', APP / 'build/taptap')).resolve()
    game = out / FOLDER
    shutil.rmtree(out, ignore_errors=True)
    game.mkdir(parents=True)
    subprocess.run([args.godot, '--headless', '--path', str(APP), '--export-release', 'Local mobile browser', str(game / 'index.html')], check=True)

    html_path = game / 'index.html'
    html = html_path.read_text(encoding='utf-8')
    bridge = (APP / 'tools/taptap/lantern-tap.js').read_text(encoding='utf-8')
    inject = '<script>window.LANTERN_PLATFORM="taptap";window.LANTERN_AD_UNIT=%s;</script>\n<script>\n%s</script>\n' % (json.dumps(unit), bridge)
    marker = '<script src="index.js"></script>'
    if html.count(marker) != 1:
        sys.exit('index.html: engine script tag not found once')
    html = html.replace(marker, inject + marker)
    html = html.replace('<html lang="zh-CN">', '<html lang="zh-CN" data-platform="taptap">')
    html_path.write_text(html, encoding='utf-8')

    files = sorted(p for p in game.rglob('*') if p.is_file())
    names = [str(p.relative_to(out)) for p in files]
    bad = [n for n in names if not n.isascii() or ' ' in n]
    if bad: sys.exit('non-ASCII or spaced paths: %s' % bad)
    for need in ['index.html', 'index.js', 'index.wasm', 'index.pck']:
        if not (game / need).exists(): sys.exit('missing ' + need)
    if 'window.lanternTap' not in html: sys.exit('bridge not injected')
    total = sum(p.stat().st_size for p in files)
    print('TapTap H5 folder: %s, %d files, %.1f MB unpacked, ad unit %s' % (game, len(files), total / 1e6, 'set' if unit else 'empty (video buttons hidden)'))
    if args.no_zip: return 0
    dist = APP / 'dist'; dist.mkdir(exist_ok=True)
    (dist / '.gdignore').touch()  # keep packages out of Godot's resource import
    zip_path = dist / ('lantern-bay-taptap-h5-%s.zip' % args.version)
    zip_path.unlink(missing_ok=True)
    with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for p in files: z.write(p, str(p.relative_to(out)))
    with zipfile.ZipFile(zip_path) as z:
        tops = {n.split('/')[0] for n in z.namelist()}
    if tops != {FOLDER}: sys.exit('zip must have exactly one top-level folder, got %s' % tops)
    print('TapTap H5 package: %s (%.1f MB zipped)' % (zip_path, zip_path.stat().st_size / 1e6))
    return 0

if __name__ == '__main__':
    sys.exit(main())
