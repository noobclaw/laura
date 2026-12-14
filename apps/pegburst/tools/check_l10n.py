from pathlib import Path
import re

ROOT=Path(__file__).resolve().parents[1]
LANGS='en zh-Hant zh-Hans ja ko de fr es pt-BR it'.split()

def check():
    rows={}
    for line in (ROOT/'src/ui/strings.txt').read_text('utf8').splitlines():
        k,*values=line.split('|')
        assert k not in rows and len(values)==10 and all(s.strip() for s in values),k
        assert '$' not in line, f'Hardcoded currency in strings.txt ({k})'
        if k=='promise': assert all(s.count('{price}')==1 for s in values),k
        assert not re.search(r'ballionaire|peglin|balatro|meadowhex|app store|google play',line,re.I),k
        if k=='store': assert all('#' in s for s in values)
        rows[k]=values
    ui=(ROOT/'src/ui/main.js').read_text('utf8')
    assert not re.search(r'\$\s*\d',ui),'Hardcoded dollar price in main.js'
    keys=set(re.findall(r"(?<![\w.])t\('(\w+)'\)",ui))
    keys.update(re.findall(r"(?:row|button)\('(\w+)'\)",ui))
    keys.update('lang settings language shop daily codex drop table privacy sound music haptics reducedMotion reducedFlash store share rate feedback restore retry offline full pack reroll walnut neon brass magma orbital base split crit magnet flame meteor coil solar nova evolution place aim paddle undo reset round clear won lost next home score peak watch endless seed hero starter close boss'.split())
    assert not keys-rows.keys(),keys-rows.keys()
    for k in ('promise','banner','free','includes','privacy','settings','language'):
        assert len(set(rows[k]))>=8,k
    privacy=ROOT.parents[1]/'privacy/pegburst/index.html'
    assert all(f'lang="{lang}"' in privacy.read_text('utf8') for lang in LANGS)
    print(f'{len(rows)} keys x 10 languages, 0 missing, 0 brand leaks, 0 competitor names, 0 hardcoded dollar prices')
    return rows

if __name__=='__main__':check()
