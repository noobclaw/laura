"""Run against HTTP on loopback, no native or store credentials required."""
from pathlib import Path
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import base64
import json
import os
import threading
from io import BytesIO
from urllib.parse import urlsplit
from PIL import Image
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT/'qa/evidence'
OUT.mkdir(exist_ok=True, parents=True)
SAVE = 'meadowhex.v1'
LANGS = ['en','zh-Hant','zh-Hans','ja','ko','de','fr','es','pt-BR','it']


class Server(ThreadingHTTPServer):
    # Chrome opens several connections at once on a cold ES module reload.
    request_queue_size = 64


class Handler(SimpleHTTPRequestHandler):
    extensions_map = {**SimpleHTTPRequestHandler.extensions_map, '.js':'text/javascript'}
    def __init__(self,*args,**kwargs):
        super().__init__(*args,directory=str(ROOT.parents[1]),**kwargs)
    def log_message(self,*args):
        pass


MOCK = """
// Observe actual canvas paint calls without adding test hooks to the game.
const brush=CanvasRenderingContext2D.prototype,paint=brush.fillText,dash=brush.setLineDash
window.paints={bubble:0,second:0,third:0,edge:0,miracle:0,dashed:0}
brush.fillText=function(label,...args){
 if(this.canvas.id==='scene'&&label==='1/3')paints.bubble++
 if(this.canvas.id==='scene'&&label==='2/3')paints.second++
 if(this.canvas.id==='scene'&&label==='3/3')paints.third++
 if(this.canvas.id==='scene'&&label==='+10')paints.edge++
 if(this.canvas.id==='scene'&&label==='+120')paints.miracle++
 return paint.call(this,label,...args)
}
brush.setLineDash=function(pattern){
 if(this.canvas.id==='scene'&&pattern.length)paints.dashed++
 return dash.call(this,pattern)
}
const staged=sessionStorage.getItem('fixture')
if(staged){localStorage.setItem('meadowhex.v1',staged);sessionStorage.removeItem('fixture')}
window.videoEnded=false
window.mirror={}
window.tap={
 getMenuButtonBoundingClientRect:()=>({top:20,left:innerWidth-113,width:99,height:36,bottom:56}),
 getStorageSync:k=>mirror[k],setStorageSync:(k,v)=>mirror[k]=v,
 createRewardedVideoAd:()=>({onClose(f){this.done=f},onError(){},async show(){this.done({isEnded:videoEnded})}})
}
window.messages=[]
window.MeadowNative={postMessage(raw){
 const m=JSON.parse(raw);messages.push(m)
 if(m.type==='products'&&!window.noStore)meadowReceive({type:'products',items:Object.fromEntries(
 ["starter_pack","full_unlock","biome_sakura","hint_pack_s","wild_pack","hint_pack_m","hint_pack_l"].map((k,i)=>['com.laura.meadowhex.'+k,['$1.99','$4.99','$1.99','$0.99','$1.99','$2.99','$6.99'][i]]))})
}}
"""


def snapshot(page,name):
    page.screenshot(path=OUT/(name+'.png'))


def home(page,cn=False):
    assert page.locator('main button:visible').count()<=8
    assert page.locator('main .primary').count()==1
    assert page.locator('.badge').count()==(2 if cn else 3)


def capsule(page):
    assert page.evaluate("""()=>{let a=document.querySelector('#gear').getBoundingClientRect(),b=tap.getMenuButtonBoundingClientRect()
        return a.right<=b.left||a.top>=b.bottom||a.bottom<=b.top}""")


def overflow(page):
    bad=page.evaluate("""()=>[...document.querySelectorAll('button,select,main,header,.panel,nav,label,.hint,.objective,.rule,.rule-goal,.product small')].filter(e=>{
      const b=e.getBoundingClientRect()
      return b.width&&(b.left<-.1||b.right>innerWidth+.1||e.scrollWidth>e.clientWidth+2)
    }).map(e=>e.id||e.className)""")
    assert not bad,bad


def drag(page,x,y):
    tile=page.locator('#tile').bounding_box()
    page.mouse.move(tile['x']+tile['width']/2,tile['y']+tile['height']/2)
    page.mouse.down()
    page.mouse.move(x,y,steps=5)
    page.mouse.up()


def state(page):
    return page.evaluate("JSON.parse(localStorage.getItem('meadowhex.v1'))")


def check_rate(page,target):
    configured=page.evaluate("async()=>(await import('./src/platform/config.js')).reviewURL")
    override=os.getenv(target.upper()+'_REVIEW_URL','').strip()
    if override:
        assert configured==override
    else:
        domains={'ios':'apps.apple.com','android':'play.google.com',
                 'taptap_cn':'www.taptap.cn','taptap_io':'www.taptap.io'}
        parts=urlsplit(configured)
        assert parts.scheme=='https' and parts.hostname==domains[target]
        assert 'meadowhex' in configured.lower()
    offset=page.evaluate('messages.length')
    page.click('.settings #rate')
    assert page.evaluate('i=>messages.slice(i)',offset)==[dict(type='open',data=configured)]


def share_png(page,selector):
    count=page.evaluate("messages.filter(m=>m.type==='share').length")
    page.click(selector)
    page.wait_for_function("n=>messages.filter(m=>m.type==='share').length===n+1",arg=count)
    uri=page.evaluate("messages.findLast(m=>m.type==='share').data")
    assert uri.startswith('data:image/png;base64,')
    png=base64.b64decode(uri.split(',',1)[1],validate=True)
    with Image.open(BytesIO(png)) as image:
        assert image.size==(1080,1350) and image.format=='PNG'
        image.verify()
    return png


def shop_privacy(page):
    assert page.locator('.shop #restore + #privacy:last-child').is_visible()
    lang=page.locator('html').get_attribute('lang')
    offset=page.evaluate('messages.length')
    page.click('.shop #privacy')
    url='https://256btc.com/privacy/meadowhex/?lang='+lang
    assert page.evaluate('i=>messages.slice(i)',offset)==[dict(type='open',data=url)]


def inject(page,chapter,loss=False):
    page.evaluate("""async ([chapter,loss])=>{
      const {newGame}=await import('./src/core/engine.js')
      const data=JSON.parse(localStorage.getItem('meadowhex.v1'))
      data.chapter=chapter
      const s=newGame({chapter})
      if(loss){s.tiles=1;data.hints=0;data.redraws=0;data.wilds=0;data.rescues=0}
      data.games.chapter=s
      sessionStorage.setItem('fixture',JSON.stringify(data))
      if(window.mirror)mirror['meadowhex.v1']=JSON.stringify(data)
    }""",[chapter,loss])
    page.reload()
    page.click('#play')


def slot(page,center=False):
    return page.evaluate("""async center=>{
      const {layout}=await import('./src/render/board.js'),{frontier}=await import('./src/core/hex.js')
      const {inspect}=await import('./src/core/engine.js')
      const s=JSON.parse(localStorage.getItem('meadowhex.v1')).games.chapter
      const v=layout(s,innerWidth,innerHeight,{x:0,y:0,zoom:1})
      if(center)return v.project(0,0)
      return frontier(s.board).filter(p=>inspect(s.board,...p,s.active).valid).map(p=>v.project(...p))
        .find(([x,y])=>x>10&&x<innerWidth-10&&y>160&&y<innerHeight*.78)
    }""",center)


def finish_chapter(p,offline=False):
    """Use exactly the same rotation and drag controls as a player."""
    p.evaluate("""async()=>{
      const {choose}=await import('/apps/meadowhex/src/core/bot.js')
      const {mulberry32}=await import('./src/core/rng.js')
      const {layout}=await import('./src/render/board.js')
      const rng=mulberry32(87121)
      window.chooseMove=()=>{
        const s=JSON.parse(localStorage.getItem('meadowhex.v1')).games.chapter
        const m=choose(s,rng,true)
        const v=layout(s,innerWidth,innerHeight,{x:0,y:0,zoom:.78})
        return [m.turns,...v.project(m.q,m.r)]
      }
    }""")
    if offline:
        p.context.set_offline(True)
    p.dispatch_event('#scene','wheel',dict(deltaY=165.64))
    for turn in range(45):
        s=state(p)['games']['chapter']
        if s['status']!='playing':
            assert s['status']=='won'
            return
        turns,x,y=p.evaluate('chooseMove()')
        p.wait_for_timeout(480)
        for _ in range(turns):
            p.click('#rotate')
        drag(p,x,y)
        assert state(p)['games']['chapter']['index']==s['index']+1,(turn,x,y)
    raise AssertionError('Chapter did not finish')


def guide_step(p,number):
    p.wait_for_selector(f'main[data-guide="{number}"]')
    p.click('#gear')
    for language in LANGS:
        p.select_option('#language',language)
        overflow(p)
        assert p.locator('.hint').inner_text()
    p.select_option('#language','en')
    p.click('#close')


def onboarding(p):
    def xy(q,r):
        return p.evaluate("""async pos=>{
          const {layout}=await import('./src/render/board.js')
          const s=JSON.parse(localStorage.getItem('meadowhex.v1')).games.chapter
          return layout(s,innerWidth,innerHeight,{x:0,y:0,zoom:1}).project(...pos)
        }""",[q,r])

    def saved():
        return state(p)['games']['chapter']

    p.wait_for_selector('main[data-guide="1"] #hand')
    p.wait_for_function('paints.bubble>0 && paints.dashed>=12')
    assert p.locator('.stack canvas:visible').count()==2
    p.wait_for_timeout(1080)
    snapshot(p,'onboarding_step1')
    guide_step(p,1)
    before=saved()
    assert {k:set(t['edges']).pop() for k,t in before['board'].items()}=={'0,0':'wheat','0,1':'village','1,-1':'forest'}
    assert all(len(set(t['edges']))==1 for t in before['board'].values())
    assert p.locator('.meter').get_attribute('aria-valuenow')=='0'
    assert p.locator('.objective').is_visible()
    drag(p,180,764)
    assert before==saved()
    # Start outside the active canvas, on the left edge of the tray.
    tray=p.locator('.tray').bounding_box()
    p.mouse.move(tray['x']+11,tray['y']+tray['height']/2)
    p.mouse.down()
    first=xy(1,0)
    p.mouse.move(*first,steps=9)
    assert p.locator('#points').inner_text()=='+15'
    p.wait_for_function('paints.edge>0')
    p.mouse.up()
    assert saved()['score']==15
    p.wait_for_timeout(460)
    p.click('#undo')
    assert saved()==before
    p.touchscreen.tap(*first)
    assert p.locator('#points').inner_text()=='+15' and p.locator('#confirm').is_visible()
    assert before==saved() and p.locator('#hand').is_hidden()
    p.touchscreen.tap(*first)
    assert saved()['score']==15 and saved()['active']==before['next']
    p.wait_for_function('paints.second>0')
    guide_step(p,2)
    assert p.locator('#rotate.pulse').is_visible()
    pill=p.locator('#preview')
    target=pill.get_attribute('data-slot')
    assert p.locator('#points').inner_text()=='+15'
    p.tap('#rotate')
    assert saved()['active']==before['next'][-1:]+before['next'][:-1]
    assert not p.locator('#rotate.pulse').count()
    assert pill.get_attribute('data-slot')==target and p.locator('#points').inner_text()=='+25'
    p.tap('#confirm')
    assert saved()['score']==40 and saved()['active']==before['next2']
    p.set_viewport_size(dict(width=320,height=568))
    guide_step(p,3)
    tiles=saved()['tiles']
    p.touchscreen.tap(*xy(2,0))
    assert p.locator('#points').inner_text()=='+25'
    assert p.evaluate("""async()=>{
        const {questBadges,layout}=await import('./src/render/board.js')
        const s=JSON.parse(localStorage.getItem('meadowhex.v1')).games.chapter
        const [bubble]=questBadges(s,layout(s,innerWidth,innerHeight,{x:0,y:0,zoom:1}))
        const rect=document.querySelector('#preview').getBoundingClientRect()
        return rect.left>bubble.x+24 || rect.right<bubble.x-24 || rect.bottom<bubble.y-24 || rect.top>bubble.y+24
    }""")
    p.tap('#confirm')
    p.set_viewport_size(dict(width=390,height=844))
    game=saved()
    assert game['tiles']==tiles-1+5 and game['landmarks']['0,0']=='windmill'
    assert p.locator('.meter').get_attribute('aria-valuenow')=='65'
    p.wait_for_function('paints.third>0')
    assert not game['quests'] and state(p)['guideDone']
    p.wait_for_timeout(1800)
    snapshot(p,'gameplay_en')
    p.reload()
    p.click('#play')
    assert saved()==game and p.locator('main').get_attribute('data-guide')==''
    p.click('#gear')
    p.click('#replayGuide')
    p.wait_for_selector('main[data-guide="1"] #hand')
    p.click('#back')
    assert saved()==game and p.locator('main').get_attribute('data-guide')==''
    print('PASS tray drag, tap/confirm, edge labels, +15 / +15 to +25 / +25, 3 steps x10 languages, windmill +5, replay',flush=True)


def hint_checks(p):
    original=state(p)
    assert p.locator('#hint').inner_text()==str(original['hints'])
    p.tap('#hint')
    assert state(p)['hints']==original['hints']-1
    spot=p.get_attribute('#preview','data-slot')
    p.wait_for_selector('#confirm')
    p.wait_for_timeout(380)
    snapshot(p,'gameplay_hint_en')
    p.tap('#rotate')
    p.tap('#hint')
    assert state(p)['hints']==original['hints']-1 and p.get_attribute('#preview','data-slot')==spot
    p.tap('#confirm')
    assert state(p)['games']['chapter']['index']==4
    p.wait_for_timeout(510)
    p.click('#undo')
    p.click('#hint')
    assert state(p)['hints']==original['hints']-1
    p.click('#redraw')
    assert state(p)['redraws']==original['redraws']-1
    empty=state(p)
    empty['hints']=0
    for data in [empty,original]:
        p.evaluate("d=>sessionStorage.setItem('fixture',JSON.stringify(d))",data)
        p.reload()
        p.click('#play')
        if not data['hints']:
            p.tap('#hint')
            p.wait_for_selector('.shop')
            p.click('#hint_pack_s')
            p.evaluate("""()=>{
              const grant={type:'grant',sku:'com.laura.meadowhex.hint_pack_s',transaction:'pack'}
              meadowReceive(grant);meadowReceive(grant)
            }""")
            assert state(p)['hints']==10 and state(p)['redraws']==data['redraws']+5
    print('PASS Hint, free refocus and undo, redraw, empty Shop and duplicate grant',flush=True)


def booster_checks(p):
    inject(p,3,True)
    for tool in ('wild','redraw'):
        p.click('#'+tool)
        p.wait_for_selector('.shop')
        p.click('#close')
    # Preserve the center for a Wild miracle after the rescue.
    edge=p.evaluate("""async()=>{
        const {layout}=await import('./src/render/board.js')
        const s=JSON.parse(localStorage.getItem('meadowhex.v1')).games.chapter
        return layout(s,innerWidth,innerHeight,{x:0,y:0,zoom:1}).project(0,2)
    }""")
    drag(p,*edge)
    p.wait_for_selector('#rescue')
    p.click('#rescue')
    p.wait_for_selector('.shop')
    p.evaluate("""()=>{
        for(const transaction of ['starter','starter-restore'])
          meadowReceive({type:'grant',sku:'com.laura.meadowhex.starter_pack',transaction})
    }""")
    assert [state(p)[k] for k in ('hints','redraws','wilds','rescues')]==[10,10,3,3]
    assert p.is_disabled('#starter_pack') and not p.locator('.featured').count()
    p.click('#close')
    p.wait_for_selector('output',state='hidden')
    snapshot(p,'rescue_modal_en')
    before=state(p)['games']['chapter']
    p.click('#rescue')
    game=state(p)['games']['chapter']
    assert game['tiles']==5 and game['status']=='playing' and state(p)['rescues']==2
    assert game['board']==before['board']
    p.tap('#wild')
    p.tap('#wild')
    assert state(p)['wilds']==2 and state(p)['games']['chapter']['active']==['wild']*6
    p.touchscreen.tap(*slot(p,True))
    p.wait_for_selector('#confirm')
    p.wait_for_timeout(350)
    pill=p.locator('#preview').bounding_box()
    assert pill['y']+pill['height']<slot(p,True)[1]-41
    snapshot(p,'gameplay_wild_en')
    p.tap('#confirm')
    assert state(p)['games']['chapter']['board']['0,0']['edges']==['wild']*6
    print('PASS 7 SKUs, offline shop, 4 x 25 chapters, Wild, Rescue, starter restore',flush=True)


def smoke(browser,target,url):
    p=browser.new_page(viewport=dict(width=390,height=844),device_scale_factor=1,has_touch=True,locale='en-US')
    errors=[]
    p.on('pageerror',lambda err: errors.append(str(err)))
    p.set_default_timeout(25000)
    p.add_init_script(MOCK)
    cn=target=='taptap_cn'
    if cn:
        p.route('**/platform/config.js',lambda route:route.fulfill(content_type='text/javascript',body=
            '\n'.join("export const adUnit='mock'" if 'const adUnit=' in line else line for line in
            (ROOT/'dist/taptap_cn/pkg/meadowhex/src/platform/config.js').read_text('utf8').splitlines())))
    p.goto(url)
    p.wait_for_function("messages.some(m=>m.type==='ready')")
    assert not errors,errors
    home(p,cn)
    overflow(p)
    assert p.locator('#guide').is_visible()
    if cn:
        assert p.locator('#guide').bounding_box()['y']>=56
    assert [state(p)[k] for k in ('hints','redraws','wilds','rescues')]==[3,2,1,1]
    p.click('#guide')
    assert p.locator('.guide .rule').count()==3 and p.locator('.guide .primary').count()==1
    if target=='ios':
        snapshot(p,'guide_modal_en')
    before=state(p)
    p.click('#practice')
    p.wait_for_selector('main[data-guide="1"] #hand')
    p.click('#hint')
    p.wait_for_selector('#confirm')
    p.tap('#confirm')
    p.wait_for_selector('main[data-guide="2"]')
    p.click('#back')
    assert state(p)==before
    home(p,cn)
    p.click('#gear')
    assert p.locator('.settings #share.row').is_visible()
    check_rate(p,target)
    if target=='ios':
        snapshot(p,'settings_en')
        before=state(p)
        assert 'chapter' not in before['games']
        initial_card=share_png(p,'.settings #share')
        assert state(p)==before
    p.click('#close')
    if cn:
        assert p.locator('html').get_attribute('lang')=='zh-Hans'
        assert not p.locator('#shop').count()
        capsule(p)
        snapshot(p,'home_taptap_cn')
        assert p.evaluate("""async()=>{
          const b=await import('./src/platform/bridge.js'),s=await import('./src/core/save.js')
          const d=s.repair(),day=s.clock(d,Date.now())
          if(b.hasRealMoneyShop()||!mirror['meadowhex.v1']||s.adReward(d,day,'a',await b.watchRewardedAd()))return false
          videoEnded=true
          for(let i=0;i<6;i++)if(!s.adReward(d,day,'x'+i,await b.watchRewardedAd()))return false
          return !s.adReward(d,day,'x6',true)&&s.adCount(s.repair(d),day)===6
        }""")
        inject(p,1,True)
        capsule(p)
        p.click('#hint')
        assert state(p)['hints']==0
        p.evaluate('videoEnded=true')
        p.click('#hint')
        assert state(p)['hints']==2 and p.locator('.shop').count()==0
        assert p.evaluate("JSON.parse(mirror['meadowhex.v1']).hints===2")
        for tool in ('redraw','wild'):
            p.click('#'+tool)
            assert state(p)[tool+'s']==2
        drag(p,*slot(p))
        p.wait_for_selector('#rescue')
        assert p.locator('.result').bounding_box()['height']<=844*.45
        assert p.locator('.result .primary').count()==1
        p.evaluate('videoEnded=false')
        p.click('#rescue')
        assert state(p)['games']['chapter']['tiles']==0
        p.evaluate('videoEnded=true')
        p.click('#rescue')
        p.wait_for_selector('#rescue',state='hidden')
        assert state(p)['games']['chapter']['tiles']==5
    else:
        if target=='ios':
            snapshot(p,'home_en')
            initial=p.locator('#scene').screenshot()
            p.wait_for_timeout(750)
            assert p.locator('#scene').screenshot()!=initial
        p.click('#shop')
        assert p.locator('.product:enabled').count()==7
        shop_privacy(p)
        if target=='ios':
            assert '10 Hints + 5 Redraws' in p.inner_text('#hint_pack_s')
            assert '100 Hints · 60 Redraws · 10 Wilds · 10 Rescues' in p.inner_text('#hint_pack_l')
            assert p.locator('.shopBody button:first-child.featured').get_attribute('id')=='starter_pack'
            assert p.locator('.product b').all_text_contents()==['$1.99','$4.99','$1.99','$0.99','$1.99','$2.99','$6.99']
            p.evaluate("meadowReceive({type:'products',items:{...Object.fromEntries([...document.querySelectorAll('.product')].map(b=>['com.laura.meadowhex.'+b.id,b.querySelector('b').textContent])), 'com.laura.meadowhex.wild_pack':'1,89 €'}})")
            assert p.inner_text('#wild_pack b')=='1,89 €'
            p.click('#close')
            p.click('#shop')
            overflow(p)
            assert p.locator('.product b').evaluate_all("""tags=>tags.every(tag=>
                tag.scrollWidth<=tag.clientWidth+1 && tag.clientHeight<40)""")
            snapshot(p,'shop_ios')
            p.evaluate("window.noStore=true;meadowReceive({type:'products',items:{}})")
            p.wait_for_selector('#retryStore')
            assert p.locator('.product b').all_text_contents()==['…']*7
            snapshot(p,'shop_offline_en')
            assert '$' not in p.inner_text('.shop') and p.locator('.product:enabled').count()==0
            assert p.locator('.shopBody').evaluate("""e=>{
                e.scrollTop=e.scrollHeight
                return e.querySelector('#hint_pack_l').getBoundingClientRect().bottom<=e.getBoundingClientRect().bottom+1
            }""")
            shop_privacy(p)
            p.evaluate("window.noStore=false")
            p.click('#retryStore')
            assert p.locator('.product:enabled').count()==7
        assert {'ios':'App Store','android':'Google Play','taptap_io':'TapTap'}[target] in p.locator('.panel').inner_text()
        p.click('#close')
        if target=='ios':
            for lang in LANGS:
                p.click('#gear')
                p.select_option('#language',lang)
                overflow(p)
                assert p.locator('#privacy').bounding_box()['y']<422
                p.click('#close')
                home(p)
                overflow(p)
                p.click('#guide')
                overflow(p)
                p.click('#close')
                p.click('#shop')
                overflow(p)
                p.click('#close')
                if lang in ['ja','de','zh-Hans']:
                    snapshot(p,'home_'+lang.lower().replace('-','_'))
            p.click('#gear')
            p.select_option('#language','en')
            p.click('#privacy')
            assert p.evaluate('messages.at(-1).data')=='https://256btc.com/privacy/meadowhex/?lang=en'
            p.click('#close')
        p.click('#play')
        assert p.evaluate("document.querySelector('header').innerText.match(/[0-9]+/g).length")<=4
        assert p.locator('footer button').count()<=6
        if target=='ios':
            onboarding(p)
            hint_checks(p)
            for n in (1,2):
                finish_chapter(p)
                p.wait_for_selector('.result')
                assert state(p)['games']['chapter']['chapter']==n
                p.click('#continue')
            assert state(p)['receipts']['atlas:windmill']
            blocked=p.evaluate("""async()=>{
                const {layout}=await import('./src/render/board.js')
                const s=JSON.parse(localStorage.getItem('meadowhex.v1')).games.chapter
                return layout(s,innerWidth,innerHeight,{x:0,y:0,zoom:1}).project(2,-2)
            }""")
            p.touchscreen.tap(*blocked)
            assert p.locator('#preview[data-valid="false"]').count()==1
            assert p.locator('#confirm').is_hidden()
            p.touchscreen.tap(*slot(p,True))
            p.wait_for_function('paints.miracle>0')
            assert p.inner_text('#points')=='+185'
            p.tap('#confirm')
            p.wait_for_timeout(335)
            snapshot(p,'gameplay_miracle_en')
            s=state(p)['games']['chapter']
            assert s['miracles']==1 and s['score']==185
            p.click('#gear')
            for lang in LANGS:
                p.select_option('#language',lang)
                overflow(p)
                assert state(p)['games']['chapter']==s
            p.select_option('#language','en')
            active_card=share_png(p,'.settings #share')
            assert active_card!=initial_card
            p.click('#close')
            p.click('#back')
            p.click('#gear')
            assert share_png(p,'.settings #share')==active_card
            assert state(p)['games']['chapter']==s
            p.click('#close')
            p.reload()
            p.click('#play')
            assert state(p)['games']['chapter']==s
            finish_chapter(p,offline=True)
            p.wait_for_selector('.result #share')
            assert p.locator('.result .primary').count()==1
            assert p.locator('.result').bounding_box()['height']<=844*.45
            png=share_png(p,'.result #share')
            p.context.set_offline(False)
            for n in (4,5):
                p.click('#continue')
                assert state(p)['games']['chapter']['chapter']==n
                finish_chapter(p)
                p.wait_for_selector('.result')
            assert state(p)['receipts']['milestone:5']
            p.click('#continue')
            p.wait_for_selector('.panel.shop')
            shop_privacy(p)
            p.click('#full_unlock')
            assert p.evaluate("messages.at(-1).type==='buy'")
            p.evaluate("""()=>{
              const purchase={type:'grant',sku:'com.laura.meadowhex.full_unlock',transaction:'test-tx'}
              meadowReceive(purchase);meadowReceive(purchase)
            }""")
            assert state(p)['full']
            p.click('#close')
            p.click('#continue')
            assert state(p)['games']['chapter']['chapter']==6
            p.click('#back')
            p.click('#atlas')
            p.click('#chapters')
            p.wait_for_selector('output',state='hidden')
            snapshot(p,'atlas_chapters_en')
            for i in range(4):
                p.click('[data-biome="'+str(i)+'"]')
                overflow(p)
                assert p.locator('[data-level]').all_text_contents()==list(map(str,range(25*i+1,25*i+26)))
            p.click('#close')
            p.click('#atlas')
            p.click('#zen')
            assert state(p)['games']['zen']['status']=='playing'
            (OUT/'share_card.png').write_bytes(png)
            booster_checks(p)
        if target=='android':
            p.click('#back')
            p.click('#daily')
            started=state(p)['games']['daily']
            p.click('#back')
            p.click('#daily')
            assert started==state(p)['games']['daily']
            p.evaluate("""()=>{
              const s=JSON.parse(localStorage.getItem('meadowhex.v1'))
              s.games.daily.status='won'
              sessionStorage.setItem('fixture',JSON.stringify(s))
            }""")
            p.reload()
            p.click('#daily')
            assert p.locator('#play').is_visible() and p.locator('output').is_visible()
    assert not errors,errors
    p.close()
    print('PASS',target,flush=True)


def run():
    server=Server(('127.0.0.1',0),Handler)
    threading.Thread(target=server.serve_forever,daemon=True).start()
    host='http://127.0.0.1:'+str(server.server_port)
    base=host+'/apps/meadowhex/'
    with sync_playwright() as pw:
        chrome=Path(r'C:\Program Files\Google\Chrome\Application\chrome.exe')
        browser=pw.chromium.launch(headless=True,**({'executable_path':str(chrome)} if chrome.exists() else {}))
        page=browser.new_page()
        page.goto(base+'tests/')
        report=page.evaluate("async()=>(await import('./kernel.js')).run()")
        (OUT/'simulation.json').write_text(json.dumps(report,indent=2),encoding='utf8')
        assert report['undo']==1000
        rows=report['chapters']['rows']
        assert len(rows)==100 and report['chapters']['trials']==6
        assert report['chapters']['pass'],[r for r in rows if r['greedy']<1 or r['gap']<.30]
        assert all(p['pass'] for p in report['economy'])
        print('PASS rules, saves, clock, undo x1000, 100 chapters, min greedy',min(r['greedy'] for r in rows),
              'min gap',min(r['gap'] for r in rows),'economy x2, moves',report['economy'][0]['firstMoves'],flush=True)
        page.goto(host+'/privacy/meadowhex/?lang=zh-Hant')
        assert page.locator('html').get_attribute('lang')=='zh-Hant'
        for lang in LANGS:
            page.select_option('select',lang)
            assert page.locator('html').get_attribute('lang')==lang
            assert page.locator('article p').count()==3
        page.close()
        print('PASS privacy page x10',flush=True)
        for target in ('ios','android','taptap_cn','taptap_io'):
            smoke(browser,target,base+'dist/'+target+('/pkg/meadowhex/' if target=='taptap_cn' else '/'))
        browser.close()
    server.shutdown()


if __name__=='__main__':
    run()
