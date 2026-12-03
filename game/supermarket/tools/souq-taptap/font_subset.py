"""Bold Simplified Chinese font for the TapTap WebGL build (WebGL cannot use the phone's fonts).

Usage: python3 font_subset.py <NotoSansSC[wght].ttf> <out.ttf>
Pins the variable font at weight 700 and keeps ASCII, the 3,755 level-1 GB2312 characters (so a typed store name
mostly works) and every character in Scripts/Game/LocCn.cs. Noto Sans SC is under the SIL Open Font License 1.1.
"""
import pathlib, re, sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from fontTools import subset

src, out = sys.argv[1], sys.argv[2]
here = pathlib.Path(__file__).resolve().parent
cn = (here / '../../unity/Assets/Scripts/Game/LocCn.cs').read_text(encoding='utf-8')
template = (here / '../../unity/Assets/WebGLTemplates/SouqTap/index.html').read_text(encoding='utf-8')
chars = set(chr(c) for c in range(0x20, 0x7f))
chars |= set('，。！？：；、“”‘’（）《》【】·…—～％＋－×÷￥¥')
for hi in range(0xB0, 0xD8):                       # GB2312 level 1 (most common characters)
    for lo in range(0xA1, 0xFF):
        try: chars.add(bytes([hi, lo]).decode('gb2312'))
        except UnicodeDecodeError: pass
chars |= set(cn) | set(template)
chars = {c for c in chars if c.isprintable()}

font = TTFont(src)
if 'fvar' in font:
    font = instancer.instantiateVariableFont(font, {'wght': 700})
opts = subset.Options(); opts.layout_features = ['*']; opts.name_IDs = ['*']; opts.notdef_outline = True
sub = subset.Subsetter(opts); sub.populate(text=''.join(sorted(chars))); sub.subset(font)
font.save(out)
missing = [c for c in set(re.sub(r'\s', '', cn)) if ord(c) > 0x7f and ord(c) not in font.getBestCmap()]
print(f'{out}: {pathlib.Path(out).stat().st_size // 1024} KB, {len(chars)} characters, missing from LocCn: {"".join(sorted(missing)) or "none"}')
if missing: sys.exit(1)
