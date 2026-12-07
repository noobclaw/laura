"""Re-encode the TapTap package's WebP pictures as lossy WebP (quality 82, alpha kept, same size in pixels).

The source pictures are lossless; for a phone screen lossy is visually the same and about 4-6x smaller,
which shortens TapTap's package download and the decode before a round. Only the copy in the package is
changed. A file is replaced only when the result is smaller.
    python3 tools/taptap-recompress.py <package dir>
"""
import sys
from pathlib import Path
from PIL import Image

root = Path(sys.argv[1])
before = after = count = 0
for path in sorted(root.rglob('*.webp')):
    data = path.read_bytes()
    with Image.open(path) as image:
        image.load()
        size = image.size
        tmp = path.with_suffix('.tmp.webp')
        image.save(tmp, 'WEBP', quality=82, method=6, alpha_quality=90)
    with Image.open(tmp) as check:
        assert check.size == size, path
    new = tmp.stat().st_size
    before += len(data)
    if new < len(data):
        tmp.replace(path)
        after += new
        count += 1
    else:
        tmp.unlink()
        after += len(data)
print(f'recompressed {count} WebP: {before / 1e6:.1f} MB -> {after / 1e6:.1f} MB')
