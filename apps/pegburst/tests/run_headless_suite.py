import base64, hashlib, json, struct
from browser import APP, session

EVIDENCE=APP/'qa/evidence'
EVIDENCE.mkdir(parents=True,exist_ok=True)
KEY='pegburst.v1'
PLATFORMS=('ios','android','taptap_cn','taptap_io')
SIZES=dict(width=390,height=844)
MOCK="""
window.calls=[]
if(sessionStorage.fixture){localStorage.setItem('pegburst.v1',sessionStorage.fixture);sessionStorage.removeItem('fixture')}
window.Arcade={postMessage(str){calls.push(JSON.parse(str))}}
window.tap={
 getMenuButtonBoundingClientRect(){return {left:280,right:382,top:10,bottom:64}},
 setStorageSync(k,v){window.mirror=v},
 createRewardedVideoAd(){
   return {onClose(fn){this.close=fn},onError(){},load(){},show(){window.shows=(window.shows||0)+1;this.close({isEnded:!!window.complete})}}
 }
}
"""

def capture(p,name):
    p.screenshot(path=EVIDENCE/(name+'.png'))

def saved(p):
    return p.evaluate("JSON.parse(localStorage.getItem('pegburst.v1'))")

def inject(p,record):
    p.evaluate("(d)=>sessionStorage.fixture=JSON.stringify(d)",record)
    p.reload()

def tap(p,s):
    p.locator('#'+s).click()

def assert_unpriced_shop(page):
    rows=page.locator('button[id^="buy-"]')
    assert rows.count()==7 and rows.evaluate_all('els=>els.every(b=>b.disabled)')
    assert rows.locator('strong').all_text_contents()==['…']*7
    assert '.99' not in page.inner_text('#overlay')
    assert page.locator('#retry').is_visible()

def send_prices(page,prices):
    page.evaluate("""values=>{
        const ids=calls.find(m=>m.action==='products').products
        arcadeEvent({action:'prices',prices:Object.fromEntries(values.map((v,i)=>[ids[i],v]))})
    }""",prices)

def home_layout(browser,url):
    # Use the real Home render and the same price callback as the store bridge.
    prices={'en':'$4.99','zh-Hant':'NT$150','zh-Hans':'¥38.00','ja':'¥800','ko':'₩6,600',
            'de':'4,99\u00a0€','fr':'4,99\u00a0€','es':'4,99\u00a0€','pt-BR':'R$\u00a024,90','it':'4,99\u00a0€'}
    page=browser.new_page(viewport=SIZES,locale='en-US',is_mobile=True,has_touch=True)
    page.add_init_script(MOCK)
    page.goto(url+'dist/ios/web/index.html')
    page.wait_for_selector('#drop')
    cdp=page.context.new_cdp_session(page)
    report={}
    for w,h,top,bottom in [(375,667,0,0),(375,667,59,34),(390,844,59,34),(440,956,59,34)]:
        page.set_viewport_size(dict(width=w,height=h))
        cdp.send('Emulation.setSafeAreaInsetsOverride',{'insets':dict(top=top,bottom=bottom)})
        size=f'{w}x{h}_insets_{top}_{bottom}'
        cabinet=page.locator('#cabinet').bounding_box()
        assert cabinet==dict(x=0,y=top,width=w,height=h-top-bottom),(size,cabinet)
        measurements=report[size]={}
        for lang,price in prices.items():
            page.evaluate("""([lang,price])=>{
                for(const id of ['settings','language','lang-'+lang,'close'])
                    document.getElementById(id).click()
                const sku=calls.find(m=>m.action==='products').products.find(p=>p.endsWith('.full_unlock'))
                arcadeEvent({action:'prices',prices:{[sku]:price}})
            }""",[lang,price])
            assert page.locator('html').get_attribute('lang')==lang
            promise=page.locator('.promise').text_content()
            assert price in promise,(lang,promise)
            if lang=='en':assert promise=='Table 1 Free Forever · One-time $4.99 Full Unlock'
            measurements[lang]=measure_home(page,size,lang)
            if top and (lang=='en' or (w==440 and lang=='fr') or (w==375 and lang in ('de','zh-Hans'))):
                capture(page,f'home_priced_{w}x{h}_{lang}')

        # Russian is a long-copy layout fixture, separate from the ten shipped locales.
        page.evaluate("""()=>{
            document.documentElement.lang='ru'
            for(const [id,text] of Object.entries({daily:'Ежедневно',codex:'Справочник',shop:'Магазин'}))
                document.getElementById(id).lastChild.textContent=text
            document.querySelector('.picker').textContent='◆　Солнечный салон　›'
            document.querySelector('#drop').textContent='ИГРАТЬ · Стол 1'
            document.querySelector('.promise').textContent=
                'Стол 1 бесплатен навсегда · Полная версия за 499,00 ₽ одним платежом'
        }""")
        measurements['ru-stress']=measure_home(page,size,'ru-stress')
        if top and w in (375,440):capture(page,f'home_priced_{w}x{h}_ru_stress')
        print(size,'Home gaps in CSS px',measurements['en'],flush=True)
    page.close()
    return report

def measure_home(page,size,lang):
    boxes=page.evaluate("""()=>{
        const rect=el=>el.getBoundingClientRect().toJSON()
        const labels=Array.from(document.querySelectorAll('.badges button'),button=>{
            const range=document.createRange()
            range.selectNodeContents(button.lastChild)
            return range.getBoundingClientRect().toJSON()
        })
        return {labels,rows:['#cabinet','.picker','#drop','.badges','.promise'].map(q=>rect(document.querySelector(q)))}
    }""")
    cabinet,picker,drop,badges,promise=boxes['rows']
    labels=boxes['labels']
    detail=(size,lang,boxes)
    assert picker['bottom'] < drop['top'],detail
    assert drop['bottom'] < badges['top'],detail
    assert badges['bottom']+6 <= promise['top'],detail
    # An overflowing text node can extend beyond the parent box.
    assert len(labels)==3 and max(r['bottom'] for r in labels)+6 <= promise['top'],detail
    assert all(a['right'] < b['left'] for a,b in zip(labels,labels[1:])),detail
    for r in boxes['rows'][1:]+labels:
        assert cabinet['left'] <= r['left'] < r['right'] <= cabinet['right'],detail
        assert cabinet['top'] <= r['top'] < r['bottom'] <= cabinet['bottom'],detail
    return dict(pickerToDrop=drop['top']-picker['bottom'],dropToBadges=badges['top']-drop['bottom'],
                badgesToPromise=promise['top']-badges['bottom'],
                labelsToPromise=promise['top']-max(r['bottom'] for r in labels))

def kernel(browser,url):
    page=browser.new_page()
    page.goto(url)
    report=page.evaluate("async()=> (await import('./tests/kernel.js')).verify()")
    fixture=page.evaluate("async()=> (await import('./src/core/engine.js')).newGame('qa')")
    page.close()
    print(json.dumps(report,indent=2),flush=True)
    return report,fixture

def ios_startup(browser,url):
    web=APP/'dist/ios/web'
    shell=(APP/'platforms/ios/App/PegBurst.swift').read_text('utf8')
    logger=shell.split('static let diagnostics = """',1)[1].split('"""',1)[0]
    cases=['classic','offline_file','invalid_inline','diagnostics']
    for case in cases:
        offline=case=='offline_file'
        page=browser.new_page(viewport=SIZES,locale='en-US',offline=offline)
        requests=[]
        page.on('request',lambda r:requests.append(r.url))
        page.add_init_script("""
            window.signals=[]
            window.diagnostics=[]
            window.fetches=[]
            window.fetch=(url)=>{fetches.push(url);throw Error('unexpected fetch')}
            window.webkit={messageHandlers:{arcade:{postMessage({action,text}){
                if(action==='diag'){diagnostics.push(text);return}
                const c=document.querySelector('canvas')
                const painted=c.getContext('2d').getImageData(c.width/2,c.height/2,1,1).data[3]>0
                signals.push({action,painted,home:!!document.querySelector('#drop')})
            }}}};
        """+logger)
        if case=='invalid_inline':
            script=(web/'bundle.js').read_text('utf8').replace('window.platform.inlineStrings=',
                    'window.platform.inlineStrings="bad";void ',1)
            page.route('**/bundle.js',lambda r:r.fulfill(content_type='text/javascript',body=script))
        page.goto((web/'index.html').as_uri() if offline else url+'dist/ios/web/index.html')
        page.wait_for_function('signals.length>0',timeout=10000)
        signals=page.evaluate('signals')
        assert page.evaluate("Array.from(document.scripts,s=>[s.getAttribute('src'),s.type])")==[['./bundle.js','']]
        assert [r.split('/')[-1] for r in requests if r.endswith('.js')]==['bundle.js'],requests
        assert not any('strings.txt' in r for r in requests) and not page.evaluate('fetches')
        if case=='invalid_inline':
            assert [s['action'] for s in signals]==['startupFailed'],signals
            assert any('console.error PegBurst startup failed' in d for d in page.evaluate('diagnostics'))
        else:
            assert signals[0]==dict(action='ready',home=True,painted=True),signals
            assert [s['action'] for s in signals]==['ready','products'],signals
            assert page.evaluate("document.documentElement.dataset.pegburstReady==='1'")
            assert page.evaluate('platform.inlineStrings')==(web/'ui/strings.txt').read_text('utf8')
            assert not page.evaluate('diagnostics')
            if case=='diagnostics':
                page.evaluate("""()=>{
                    console.error('test console')
                    setTimeout(()=>{throw Error('test exception')},0)
                    Promise.reject(Error('test rejection'))
                }""")
                page.wait_for_function('diagnostics.length>=3',timeout=5000)
                logs=page.evaluate('diagnostics')
                for tag in ('window.onerror','console.error','unhandledrejection'):
                    assert any(line.startswith(tag) for line in logs),logs
        page.close()
    print('iOS web startup',len(cases),'cases passed',flush=True)
    return cases

def point(page,x,y):
    r=page.locator('canvas').bounding_box()
    return (r['x']+x*r['width']/360,r['y']+(96+y)*r['height']/780)

def train(page,first=False):
    tap(page,'drop' if first else 'practice')
    page.wait_for_selector('.coach')
    if first:capture(page,'onboarding_step1')
    page.mouse.click(*point(page,180,649))
    page.wait_for_selector('#pick-flame.focus')
    assert page.locator('.tray button:disabled').count()==2
    tap(page,'pick-flame')
    page.mouse.click(*point(page,153,32+112*.95))
    page.mouse.click(*point(page,153,649))
    page.wait_for_selector('#finishPractice')
    assert page.locator('.pill i').evaluate("e=>e.style.width")=='100%'
    tap(page,'finishPractice')

def platform(browser,url,name,fixture):
    root=APP/'dist'/name
    manifest=json.loads((root/'manifest.json').read_text())
    for rel,digest in manifest['sha256'].items():
        assert hashlib.sha256((root/rel).read_bytes()).hexdigest()==digest
    cn=name=='taptap_cn'
    bundle=root/('pkg/pegburst' if cn else 'web')
    assert '$' not in (bundle/'ui/strings.txt').read_text('utf8'),name
    page=browser.new_page(viewport=SIZES,locale='en-US')
    page.set_default_timeout(20000)
    errors=[]
    page.on('pageerror',lambda e:errors.append(str(e)))
    page.add_init_script(MOCK)
    if cn:
        page.route('**/config.js',lambda route:route.fulfill(content_type='text/javascript',
            body=(root/'pkg/pegburst/config.js').read_text()+';platform.adUnit="test"'))
    page.goto(url+'dist/'+name+('/pkg/pegburst/' if cn else '/web/')+'index.html')
    page.wait_for_selector('#drop')
    page.wait_for_timeout(350)
    assert page.locator('button.primary').count()==1
    assert page.locator('.badges button').count()==(2 if cn else 3)
    assert page.locator('button').count()<=8
    assert .68<page.locator('#drop').bounding_box()['width']/390<.72
    if cn:
        assert page.locator('#shop').count()==0
        assert page.locator('.gear').bounding_box()['y']>64
        a,b=page.locator('.badges button').all()
        assert abs(a.bounding_box()['x']+b.bounding_box()['x']+b.bounding_box()['width']-390)<2
        capture(page,'home_taptap_cn')
    else:
        assert page.inner_text('.promise')=='Table 1 Free Forever · One-Time Unlock'
    if name=='ios':
        capture(page,'home_en')
        images=set()
        for _ in range(2):
            images.add(hash(page.evaluate('document.querySelector("canvas").toDataURL()')))
            page.wait_for_timeout(5100)
        assert len(images)==2
        # Compare actual pixel data, including balls moving after ten seconds.
        assert page.evaluate("""async()=>{let c=document.querySelector("canvas")
          let a=c.toDataURL();await new Promise(r=>setTimeout(r,350));return a!==c.toDataURL()}""")
        assert page.inner_text('.promise')=='Table 1 Free Forever · One-Time Unlock'
    assert page.locator('#guide').bounding_box()['x']<page.locator('.gear').bounding_box()['x']-40
    tap(page,'guide')
    assert page.locator('.lesson').count()==3
    if name=='ios':capture(page,'guide_modal_en')
    tap(page,'close')
    tap(page,'tables')
    assert page.locator('[id^="table-"]').count()==5
    if name=='ios':capture(page,'tables_en')
    tap(page,'era-1')
    assert page.locator('#table-10').count()==1
    tap(page,'close')
    tap(page,'settings')
    assert page.locator('.row').evaluate_all('els=>els.slice(0,2).map(e=>e.id)')==['language','privacy']
    if cn:
        assert not page.locator('#restore,#shop').count()
        tap(page,'language');tap(page,'lang-en')
    if name=='ios':capture(page,'settings_en')
    tap(page,'share')
    raw=page.evaluate("calls.find(c=>c.action==='share').png")
    card=base64.b64decode(raw.split(',')[1])
    assert card.startswith(b'\x89PNG') and struct.unpack('>II',card[16:24])==(1080,1350)
    tap(page,'rate')
    link=page.evaluate("calls.at(-1)")
    assert link['action']=='external' and link['url'].startswith('https://')
    assert not page.evaluate("calls.some(c=>c.action==='review')")
    tap(page,'privacy')
    assert page.evaluate("calls.at(-1).url")=='https://256btc.com/privacy/pegburst/?lang=en'
    for key in ['sound','music','haptics','reducedMotion','reducedFlash']:
        tap(page,key);a=saved(page)[key];tap(page,key);assert a!=saved(page)[key]
    tap(page,'close')
    if not cn:
        tap(page,'shop')
        assert_unpriced_shop(page)
        if name=='ios':capture(page,'shop_offline_en')
        assert page.locator('.row').last.get_attribute('id')=='privacy'
        tap(page,'privacy')
        assert 'privacy/pegburst/?lang=en' in page.evaluate("calls.at(-1).url")
        tap(page,'retry')
        send_prices(page,[])
        assert_unpriced_shop(page)
        prices=['2,49 €','5,49 €','2,29 €','1,09 €','2,19 €','3,49 €','7,49 €']
        send_prices(page,[prices[0],'  '])
        assert page.locator('#buy-0').is_enabled()
        assert page.locator('button[id^="buy-"]:disabled strong').all_text_contents()==['…']*6
        send_prices(page,prices)
        assert page.locator('button[id^="buy-"]:enabled strong').all_text_contents()==prices
        assert not page.locator('#retry').count()
        if name=='ios':capture(page,'shop_ios')
        tap(page,'buy-3')
        assert page.evaluate("calls.at(-1).action")=='buy'
        page.evaluate("""()=>{let msg={...calls.at(-1),action:'purchase',token:'sample'};arcadeEvent(msg);arcadeEvent(msg)}""")
        assert saved(page)['rerolls']==7 and page.evaluate("calls.at(-1).action")=='finish'
        tap(page,'restore')
        assert page.evaluate("calls.at(-1).action")=='restore'
        tap(page,'close')
        assert page.inner_text('.promise')==f'Table 1 Free Forever · One-time {prices[1]} Full Unlock'
        send_prices(page,[])
        assert page.inner_text('.promise')=='Table 1 Free Forever · One-Time Unlock'
    if name=='ios':
        for lang in ['de','ja','zh-Hans','en']:
            tap(page,'settings');tap(page,'language');tap(page,'lang-'+lang);tap(page,'close')
            if lang!='en':capture(page,'home_'+lang.lower().replace('-','_'))
    train(page,True)
    assert saved(page)['trained']
    original=saved(page)['game']
    tap(page,'settings');tap(page,'home')
    if name=='ios':
        tap(page,'guide');train(page)
        assert saved(page)['game']==original
        tap(page,'daily');tap(page,'challenge')
        daily=saved(page)['game']
        assert daily['daily'] and page.locator('#reroll').count()==0
        for lang in ['de','fr','es','pt-BR','it','ko','ja','zh-Hant','zh-Hans','en']:
            tap(page,'settings');tap(page,'language');tap(page,'lang-'+lang);tap(page,'close')
            assert saved(page)['game']==daily
            assert page.locator('.tray button').evaluate_all("els=>els.every(b=>b.scrollWidth<=b.clientWidth&&b.scrollHeight<=b.clientHeight)")
        tap(page,'settings');tap(page,'home')
        tap(page,'daily')
        assert page.locator('#challenge').count()==0
        tap(page,'close')
        page.evaluate("""()=>arcadeEvent({action:'purchase',product:'com.laura.pegburst.full_unlock',token:'full'})""")
        tap(page,'daily');tap(page,'challenge')
        assert saved(page)['game']==daily
        tap(page,'settings');tap(page,'home')
        tap(page,'tables');tap(page,'era-1');tap(page,'table-10')
    tap(page,'drop')
    assert page.locator('.tray button').count()==3
    assert page.locator('#scene').bounding_box()['height']*.78>=844*.72
    if cn:assert page.locator('.hud').bounding_box()['y']>64
    if cn:assert page.evaluate('JSON.parse(mirror).game.round')==1
    record=saved(page)
    record['game']=fixture.copy()
    inject(page,record)
    page.wait_for_selector('#pick-flame')
    page.locator('#pick-flame').click()
    page.mouse.click(*point(page,153,112))
    assert saved(page)['game']['pegs'][7]['kind']=='meteor'
    tap(page,'undo')
    assert saved(page)['game']==record['game']
    tap(page,'pick-flame')
    page.mouse.click(*point(page,153,112))
    page.wait_for_timeout(1100)
    assert page.locator('.round').inner_text()=='R1/10'
    assert page.locator('#controls button').count()<=6
    if name=='ios':capture(page,'gameplay_en')
    counts=saved(page)
    for k in ('guides','multiballs'):
        tap(page,k);tap(page,k)
        assert saved(page)[k]==counts[k]-1
    assert saved(page)['game']['armed'] and saved(page)['game']['guide']
    if name=='ios':capture(page,'gameplay_multiball_en')
    tap(page,'speed');tap(page,'speed')
    assert page.inner_text('#speed')=='1x'
    page.mouse.click(*point(page,180,649))
    page.wait_for_selector('#skip')
    page.mouse.click(*point(page,83,568))
    if name=='ios':
        page.wait_for_function("document.querySelector('.pill span').textContent.split(' /')[0].replaceAll(',','')*1>=4500")
        page.wait_for_timeout(85)
        capture(page,'gameplay_burst_en')
    tap(page,'skip')
    page.wait_for_selector('.result')
    assert page.locator('.result').bounding_box()['height']<=844*.45
    assert page.locator('.result .primary').count()==1
    tap(page,'share')
    if name=='ios':
        data=page.evaluate("calls.at(-1).png")
        (EVIDENCE/'share_card.png').write_bytes(base64.b64decode(data.split(',')[1]))
    tap(page,'next')
    assert saved(page)['game']['round']==2
    page.reload()
    page.wait_for_selector('.tray')
    assert saved(page)['game']['round']==2
    record=saved(page)
    record['game'].update(phase='lost',left=0,score=250)
    inject(page,record)
    page.wait_for_selector('#rescue')
    if name=='ios':capture(page,'rescue_modal_en')
    tap(page,'rescue')
    assert saved(page)['game']['phase']=='ready' and saved(page)['game']['left']==3 and saved(page)['rescues']==0
    record=saved(page)
    record['game'].update(phase='lost',left=0)
    inject(page,record)
    if not cn:
        tap(page,'rescue');page.wait_for_selector('#buy-0');tap(page,'close')
        assert page.locator('#rescue').is_visible()
    else:
        tap(page,'rescue')
        assert saved(page)['game']['phase']=='lost' and saved(page)['rescues']==0
        page.evaluate("window.complete=true")
        tap(page,'rescue')
        assert saved(page)['rescues']==2
        tap(page,'rescue')
        assert saved(page)['game']['left']==3
        for k in ['guides','multiballs','reroll','guides','multiballs','guides']:
            record=saved(page)
            record['game'].update(phase='draft' if k=='reroll' else 'ready',guide=None,armed=False)
            field='rerolls' if k=='reroll' else k
            record[field]=0
            count=sum(key.startswith('ad:') for key in record['receipts'])
            inject(page,record)
            page.wait_for_selector('.hud')
            page.evaluate("window.complete=true")
            tap(page,k)
            assert saved(page)[field]==(2 if count<6 else 0)
            if count==6:assert not page.evaluate('window.shows||0')
        assert sum(k.startswith('ad:') for k in saved(page)['receipts'])==6
    assert not errors,errors
    page.close()
    print(name,'smoke passed',flush=True)
    return link['url']

if __name__=='__main__':
    assert '$' not in (APP/'src/ui/strings.txt').read_text('utf8')
    with session() as (browser,url):
        print('Chrome',browser.version,flush=True)
        layout=home_layout(browser,url)
        startup=ios_startup(browser,url)
        report,fixture=kernel(browser,url)
        report['homeLayout']=layout
        report['iosWebStartup']=startup
        report['external']= {name:platform(browser,url,name,fixture) for name in PLATFORMS}
        report['chrome']=browser.version
        required='home_en guide_modal_en onboarding_step1 gameplay_en gameplay_multiball_en rescue_modal_en tables_en shop_ios shop_offline_en'.split()
        report['screenshots']=[n+'.png' for n in required]
        for file in report['screenshots']:
            png=(EVIDENCE/file).read_bytes()
            assert png.startswith(b'\x89PNG') and struct.unpack('>II',png[16:24])==(390,844)
        print('Build 2 evidence',len(required),'screenshots')
        (EVIDENCE/'report.json').write_text(json.dumps(report,indent=2)+'\n')
