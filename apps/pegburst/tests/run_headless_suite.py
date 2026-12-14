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
    assert rows.count()==4 and rows.evaluate_all('els=>els.every(b=>b.disabled)')
    assert rows.locator('strong').all_text_contents()==['…']*4
    assert '.99' not in page.inner_text('#overlay')
    assert page.locator('#retry').is_visible()

def send_prices(page,prices):
    page.evaluate("""values=>{
        const ids=calls.find(m=>m.action==='products').products
        arcadeEvent({action:'prices',prices:Object.fromEntries(values.map((v,i)=>[ids[i],v]))})
    }""",prices)

def kernel(browser,url):
    page=browser.new_page()
    page.goto(url)
    report=page.evaluate("async()=> (await import('./tests/kernel.js')).verify()")
    page.close()
    print(json.dumps(report,indent=2),flush=True)
    return report

def platform(browser,url,name):
    root=APP/'dist'/name
    manifest=json.loads((root/'manifest.json').read_text())
    for rel,digest in manifest['sha256'].items():
        assert hashlib.sha256((root/rel).read_bytes()).hexdigest()==digest
    cn=name=='taptap_cn'
    bundle=root/('pkg/pegburst' if cn else 'web')
    assert '$' not in (bundle/'ui/strings.txt').read_text('utf8'),name
    page=browser.new_page(viewport=SIZES,locale='en-US')
    page.set_default_timeout(12000)
    errors=[]
    page.on('pageerror',lambda e:errors.append(str(e)))
    page.add_init_script(MOCK)
    if cn:
        page.route('**/config.js',lambda route:route.fulfill(content_type='text/javascript',
            body=(root/'pkg/pegburst/config.js').read_text()+';platform.adUnit="test"'))
    page.goto(url+'dist/'+name+('/pkg/pegburst/' if cn else '/web/'))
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
        if name=='ios':capture(page,'shop_ios')
        assert page.locator('.row').last.get_attribute('id')=='privacy'
        tap(page,'privacy')
        assert 'privacy/pegburst/?lang=en' in page.evaluate("calls.at(-1).url")
        tap(page,'retry')
        send_prices(page,[])
        assert_unpriced_shop(page)
        prices=['5,49 €','2,49 €','1,09 €','3,49 €']
        send_prices(page,[prices[0],'  '])
        assert page.locator('#buy-0').is_enabled()
        assert page.locator('button[id^="buy-"]:disabled strong').all_text_contents()==['…']*3
        send_prices(page,prices)
        assert page.locator('button[id^="buy-"]:enabled strong').all_text_contents()==prices
        assert not page.locator('#retry').count()
        tap(page,'buy-2')
        assert page.evaluate("calls.at(-1).action")=='buy'
        page.evaluate("""()=>{let msg={...calls.at(-1),action:'purchase',token:'sample'};arcadeEvent(msg);arcadeEvent(msg)}""")
        assert saved(page)['rerolls']==5 and page.evaluate("calls.at(-1).action")=='finish'
        tap(page,'restore')
        assert page.evaluate("calls.at(-1).action")=='restore'
        tap(page,'close')
        assert page.inner_text('.promise')==f'Table 1 Free Forever · One-time {prices[0]} Full Unlock'
        send_prices(page,[])
        assert page.inner_text('.promise')=='Table 1 Free Forever · One-Time Unlock'
    if name=='ios':
        for lang in ['de','ja','zh-Hans','en']:
            tap(page,'settings');tap(page,'language');tap(page,'lang-'+lang);tap(page,'close')
            if lang!='en':capture(page,'home_'+lang.lower().replace('-','_'))
        tap(page,'daily');tap(page,'challenge')
        daily=saved(page)['game']
        assert daily['daily'] and page.locator('#reroll').count()==0
        for lang in ['de','fr','es','pt-BR','it','ko','ja','zh-Hant','zh-Hans','en']:
            tap(page,'settings');tap(page,'language');tap(page,'lang-'+lang);tap(page,'close')
            assert saved(page)['game']==daily
            assert page.locator('.tray button').evaluate_all("els=>els.every(b=>b.scrollWidth<=b.clientWidth&&b.scrollHeight<=b.clientHeight)")
        tap(page,'settings');tap(page,'home')
        tap(page,'daily');tap(page,'challenge')
        assert saved(page)['game']==daily
        tap(page,'settings');tap(page,'home')
    tap(page,'drop')
    assert page.locator('.tray button').count()==3
    assert page.locator('#scene').bounding_box()['height']*.78>=844*.72
    if cn:assert page.locator('.hud').bounding_box()['y']>64
    if cn:assert page.evaluate('JSON.parse(mirror).game.round')==1
    record=saved(page)
    record['game']=page.evaluate("async()=> (await import('./core/engine.js')).newGame('qa')")
    inject(page,record)
    page.wait_for_selector('#pick-flame')
    page.locator('#pick-flame').click()
    def point(x,y):
        r=page.locator('canvas').bounding_box()
        return (r['x']+x*r['width']/360,r['y']+(96+y)*r['height']/780)
    page.mouse.click(*point(153,112))
    assert saved(page)['game']['pegs'][7]['kind']=='meteor'
    tap(page,'undo')
    assert saved(page)['game']==record['game']
    tap(page,'pick-flame')
    page.mouse.click(*point(153,112))
    page.wait_for_timeout(1100)
    if name=='ios':capture(page,'gameplay_en')
    tap(page,'speed');tap(page,'speed')
    assert page.inner_text('#speed')=='1x'
    page.mouse.click(*point(180,649))
    page.wait_for_selector('#skip')
    page.mouse.click(*point(83,568))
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
    if cn:
        record=saved(page)
        record['game'].update(phase='lost',left=0)
        inject(page,record)
        tap(page,'watch')
        assert saved(page)['game']['phase']=='lost' and not page.evaluate('window.complete||false')
        page.evaluate("window.complete=true")
        tap(page,'watch')
        assert saved(page)['game']['left']==1 and saved(page)['game']['revived']
        for i in range(5):
            record=saved(page)
            record['game'].update(phase='lost',revived=False,shot=i+10,left=0)
            inject(page,record)
            page.evaluate("window.complete=true")
            tap(page,'watch')
        record=saved(page)
        assert sum(k.startswith('ad:') for k in record['receipts'])==6
        record['game'].update(phase='lost',revived=False,left=0)
        inject(page,record)
        page.wait_for_selector('.result')
        assert not page.locator('#watch').count()
    assert not errors,errors
    page.close()
    print(name,'smoke passed',flush=True)
    return link['url']

if __name__=='__main__':
    assert '$' not in (APP/'src/ui/strings.txt').read_text('utf8')
    with session() as (browser,url):
        print('Chrome',browser.version,flush=True)
        report=kernel(browser,url)
        report['external']= {name:platform(browser,url,name) for name in PLATFORMS}
        report['chrome']=browser.version
        (EVIDENCE/'report.json').write_text(json.dumps(report,indent=2)+'\n')
