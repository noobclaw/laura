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
    keys.update('lang settings language shop daily codex drop table privacy sound music haptics reducedMotion reducedFlash store share rate feedback restore retry offline full reroll sunlit copper velvet clockwork royal sakura alpine starlight oasis celestial guides rerolls multiballs rescues guide practice tables goal step1 step2 step3 fuse boost rent classic master limit replays base split crit magnet flame meteor coil solar nova evolution place aim paddle undo reset round clear won lost next home score peak endless seed hero starter close boss'.split())
    keys-=set('exit gold again rescue finishPractice'.split())  # Controls with explicit labels
    sku='starter_pack full_unlock table_pack_1 reroll_pack_s multiball_pack reroll_pack_m reroll_pack_l'.split()
    keys.update(sku)
    save=(ROOT/'src/core/save.js').read_text('utf8')
    assert re.findall(r'^  (\w+):\[\d+,\d+,\d+,\d+\]',save,re.M)==sku,'Unexpected grant catalog'
    assert 'products.map(' in ui and 'sku=skus[i]' in ui and 't(sku)' in ui
    for file in ['platforms/ios/App/PegBurst.swift','platforms/android/app/src/android/java/Store.kt',
                 'platforms/android/app/src/taptap_io/java/Store.kt','store/aso.md','store/review-notes.md','store/listing.md']:
        ids=re.findall(r'com\.laura\.pegburst\.(\w+)',(ROOT/file).read_text('utf8'))
        assert ids==sku,(file,ids)
    for file in [*(ROOT/'src/ui').glob('*.js'),ROOT/'src/ui/strings.txt']:
        assert not re.search(r'(?:[$€£¥]|USD)\s*\d|\d+[.,]\d\d\s*(?:[$€£¥]|USD)',file.read_text('utf8')),file
    assert not keys-rows.keys(),keys-rows.keys()
    for k in ('promise','banner','free','includes','privacy','settings','language'):
        assert len(set(rows[k]))>=8,k
    privacy=ROOT.parents[1]/'privacy/pegburst/index.html'
    assert all(f'lang="{lang}"' in privacy.read_text('utf8') for lang in LANGS)
    print(f'{len(rows)} keys x 10 languages, 0 missing, 0 brand leaks, 0 competitor names, 0 hardcoded prices, 7/7 synced SKUs')
    return rows

if __name__=='__main__':check()
