"""Turn every WebP picture in a mini-game package into an 8-bit palette PNG (alpha kept), for a host that cannot
decode WebP. Used by minigame/build.mjs when MINIGAME_IMAGES=png. About 2x the bytes of the lossy WebP.
    python3 tools/minigame-png.py <package dir>
"""
import sys
from pathlib import Path
from PIL import Image

root = Path(sys.argv[1])
before = after = 0
for path in sorted(root.rglob('*.webp')):
    before += path.stat().st_size
    with Image.open(path) as image:
        image = image.convert('RGBA')
        quantized = image.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)
        target = path.with_suffix('.png')
        quantized.save(target, optimize=True)
    after += target.stat().st_size
    path.unlink()
print(f'WebP -> palette PNG: {before / 1e6:.1f} MB -> {after / 1e6:.1f} MB')
