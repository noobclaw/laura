# 把遊戲用到的字做成子集字型，直接嵌進 shell.html（玩家電腦上沒裝這些字型也會一樣）
import re, base64, io, glob
from fontTools import subset
from fontTools.ttLib import TTFont
src = ''.join(open(f, encoding='utf-8', errors='ignore').read() for f in ['i18n/zh-Hans.json','i18n/en.json','i18n/ja.json','i18n/ko.json','shell.html','v2.js','osim.js','odata.js','core.js','ometa.js','icons.js','models.js','lmmodels.js'] + glob.glob('src/ui.js') + glob.glob('src/render.js'))
src = re.sub(r"data:[a-z/+-]+;base64,[A-Za-z0-9+/=]+", '', src)
cjk = sorted({c for c in src if ord(c) > 0x2E00} | set('，。！？：；「」（）、·—…％＋−×→←↑↓★☆◆●▲▼✓✕％'))
latin = ''.join(chr(i) for i in range(0x20, 0x7F)) + '×÷·–—…°±−→'
def sub(path, text, num=0):
    o = subset.Options(); o.flavor = 'woff'; o.layout_features = ['*']; o.name_IDs = [1, 2]; o.notdef_outline = True; o.font_number = num
    f = subset.load_font(path, o); s = subset.Subsetter(o); s.populate(text=text); s.subset(f); b = io.BytesIO(); subset.save_font(f, b, o); return base64.b64encode(b.getvalue()).decode()
# NotoSansCJK-Black.ttc 裡第 3 個是 TC
idx = 0
from fontTools.ttLib import TTCollection
tc = TTCollection('/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc')
for i, f in enumerate(tc.fonts):
    if 'CJK TC' in f['name'].getDebugName(1): idx = i
css = []
b = sub('/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc', ''.join(cjk) + latin, idx)
css.append('@font-face{font-family:"Noto Sans TC";font-weight:100 900;font-display:block;src:url(data:font/woff;base64,%s) format("woff")}' % b)
a = sub('/usr/share/fonts/truetype/google-fonts/ofl/anton/Anton-Regular.ttf', latin)
css.append('@font-face{font-family:Anton;font-display:block;src:url(data:font/woff;base64,%s) format("woff")}' % a)
k = sub('/usr/share/fonts/truetype/google-fonts/ofl/archivoblack/ArchivoBlack-Regular.ttf', latin)
for nm in ('Bungee', '"Bungee Inline"'): css.append('@font-face{font-family:%s;font-display:block;src:url(data:font/woff;base64,%s) format("woff")}' % (nm, k))
block = '/*FONTS-BEGIN*/' + ''.join(css) + '/*FONTS-END*/'
sh = open('shell.html', encoding='utf-8').read()
if '/*FONTS-BEGIN*/' in sh: sh = re.sub(r"/\*FONTS-BEGIN\*/.*?/\*FONTS-END\*/", lambda m: block, sh, flags=re.S)
else: sh = sh.replace('<style>', '<style>\n' + block + '\n', 1)
open('shell.html', 'w', encoding='utf-8').write(sh)
print('cjk glyphs', len(cjk), 'kb', len(b) // 1024, len(a) // 1024, len(k) // 1024)
