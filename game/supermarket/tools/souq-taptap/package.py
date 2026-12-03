"""Turns the Unity WebGL output into the TapTap H5 upload: one top folder with index.html, ad unit written in.

Usage: python3 package.py <unity WebGL output dir> <version, e.g. V1.0.0> <out dir>
Environment: SOUQ_TAPTAP_PORTRAIT_UNIT = TapTap rewarded-video unit id (portrait). Empty = no video buttons.
"""
import os, pathlib, shutil, sys, zipfile

src, version, out = pathlib.Path(sys.argv[1]), sys.argv[2], pathlib.Path(sys.argv[3])
top = out / 'souq-tycoon'
if top.exists(): shutil.rmtree(top)
shutil.copytree(src, top)
for junk in ('TemplateData',):
    if (top / junk).exists(): shutil.rmtree(top / junk)
index = top / 'index.html'
html = index.read_text(encoding='utf-8')
unit = os.environ.get('SOUQ_TAPTAP_PORTRAIT_UNIT', '').strip()
html = html.replace('__SOUQ_TAP_UNIT__', unit) if unit else html
html = html.replace('<title>', f'<script>window.SOUQ_VERSION={version!r};</script>\n<title>', 1)
index.write_text(html, encoding='utf-8')
for p in top.rglob('*'):
    if not all(ord(ch) < 128 for ch in p.name): sys.exit(f'non-ASCII file name: {p}')
zip_path = out / f'souq-tycoon-taptap-h5-{version}.zip'
with zipfile.ZipFile(zip_path, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for p in sorted(top.rglob('*')):
        if p.is_file(): z.write(p, p.relative_to(out).as_posix())
raw = sum(p.stat().st_size for p in top.rglob('*') if p.is_file())
print(f'{zip_path}: {zip_path.stat().st_size / 1e6:.1f} MB zipped, {raw / 1e6:.1f} MB unpacked, ad unit {"set" if unit else "EMPTY"}')
for p in sorted(top.rglob('*'), key=lambda p: -p.stat().st_size if p.is_file() else 0)[:6]:
    if p.is_file(): print(f'  {p.stat().st_size / 1e6:6.2f} MB  {p.relative_to(top)}')
