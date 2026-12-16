"""Exercise the shipped files in Chromium. Inject store responses only on the host boundary."""
import hashlib
import json
import os
from pathlib import Path
import sys
from PIL import Image
from playwright.sync_api import sync_playwright

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
from build_platform import ROOT, PLATFORMS, PRODUCTS, SRC, bundle
from verify_ios_bundle import verify_web

CHROME = Path(r"C:\Program Files\Google\Chrome\Application\chrome.exe")
EVIDENCE = ROOT/"qa/evidence"
LANGS = json.loads((SRC/"ui/locales.json").read_text("utf8"))
IDS = [p["id"] for p in PRODUCTS]
HOST = """
window.calls=[];
window.ClueNative={postMessage:s=>calls.push(JSON.parse(s))};
window.paused=0;
window.videoDone=true;
window.tap={
 getMenuButtonBoundingClientRect:()=>({left:265,top:9,width:120,bottom:54}),
 getStorageSync:k=>localStorage.getItem('tap.'+k),
 setStorageSync:(k,v)=>localStorage.setItem('tap.'+k,v),
 createRewardedVideoAd:()=>({
  onClose(f){this.cb=f},onError(){},offClose(){},offError(){},
  show(){this.cb({isEnded:videoDone});return Promise.resolve()}
 })
}
"""
passed=[]
images=[]


def check(condition, name):
    if not condition:
        raise AssertionError(name)
    passed.append(name)


def shot(page, name):
    page.wait_for_timeout(260)
    path=EVIDENCE/(name+".png")
    page.screenshot(path=str(path),animations="disabled")
    images.append(path)


def click(page, key):
    page.locator(f'[data-a="{key}"]').last.click()


def cell(page, i):
    page.locator(f'.cell[data-id="{i}"]').click()


def file_for(key):
    out=ROOT/"dist"/key
    manifest=json.loads((out/"manifest.json").read_text())
    for path,digest in manifest["sha256"].items():
        assert hashlib.sha256((out/path).read_bytes()).hexdigest()==digest, path
    return (out/("pkg/cluegrid" if key=="taptap_cn" else "web")/"index.html").as_uri()


def game_source(page):
    page.evaluate("()=>{const modules={};"+bundle("core/bot.js")+
                  "; window.bot=modules['core/bot.js']; window.logic=modules['core/logic.js'];"
                  "window.save=()=>JSON.parse(localStorage.getItem((document.querySelector('nav')?.children.length===2||localStorage.getItem('tap.cluegrid.1')?'tap.':'')+'cluegrid.1'));"
                  "window.solution=k=>logic.solveByLogic(logic.puzzle(k)).steps}")


def layout(page, key):
    check(page.evaluate("""()=>{
        const cells=[...document.querySelectorAll('.cell')],box=document.querySelector('.tray').getBoundingClientRect()
        return cells.length===20 && document.documentElement.scrollHeight<=innerHeight &&
          box.bottom<=innerHeight && box.top>0 && cells.every(c=>{
            const r=c.getBoundingClientRect()
            return r.bottom<=box.top && r.top>=document.querySelector('header').getBoundingClientRect().bottom &&
              r.width>=44 && r.height>=44 && r.left>=0 && r.right<=innerWidth &&
              c.querySelector('.picture').clientHeight>18
          })
    }"""),key+" full-grid")


def set_lang(page, lang):
    page.select_option("#lang",lang)
    check(page.locator("html").get_attribute("lang")==lang,"live "+lang)


def finish(page, steps):
    for s in steps:
        cell(page,s["id"])
        click(page,s["truth"])
    page.wait_for_selector(".result")
    page.wait_for_timeout(950)


def core(page):
    for test in ("runSolverAudit()","runUndoStressTest(1000)","runStateTests()",
                 "runEconomy30DaySim([199,499,199,99,199,299,699])"):
        results=page.evaluate("bot."+test)
        print(test,results,flush=True)
    check(page.evaluate("solution('practice').slice(0,2).map(x=>x.truth)")==["INNOCENT","GUILTY"],"intro verdicts")
    check(page.evaluate("""()=>{
      const p=logic.puzzle('practice')
      p.initial=[]
      return !logic.solveByLogic(p).unique && !logic.forced(p,{},0)
    }"""),"ambiguous negative control")
    check(page.evaluate("""()=>{
      const p=logic.puzzle('practice')
      return logic.scope(p,{type:'NEIGHBOR_COUNT',id:4}).join()==='1,3,5,7' &&
        logic.scope(p,{type:'CORNERS_COUNT'}).join()==='0,2,6,8'
    }"""),"scope")


def paid(page,key):
    click(page,"shop")
    check(page.locator(".product:disabled").count()==7 and page.locator(".product strong").all_text_contents()==["…"]*7,key+" offline")
    if key=="ios":
        shot(page,"shop_offline_en")
    click(page,"retry")
    check(page.evaluate("calls.filter(x=>x.type==='catalog').length")>=2,key+" retry")
    page.evaluate("ids=>clueReceive({type:'prices',prices:Object.fromEntries(ids.map((k,i)=>[k,new Intl.NumberFormat('en-US',{style:'currency',currency:'USD'}).format([199,499,199,99,199,299,699][i]/100)]))})",IDS)
    check(page.locator(".product:enabled").count()==7,key+" catalog")
    if key=="ios":
        shot(page,"shop_ios")
    click(page,"privacy")
    check(page.evaluate("calls.at(-1).url")=="https://256btc.com/privacy/cluegrid/?lang=en",key+" shop privacy")
    click(page,"restore")
    check(page.evaluate("calls.at(-1).type")=="restore",key+" restore")
    page.locator(".product").first.click()
    check(page.evaluate("calls.at(-1).id")==IDS[0],key+" purchase")
    click(page,"close")


def cn_tests(page):
    check(page.locator("nav button").count()==2 and not page.locator('[data-a="shop"]').count(),"hidden CN")
    check(page.evaluate("""()=>{const [a,b]=[...document.querySelectorAll('nav button')].map(x=>x.getBoundingClientRect())
      return Math.abs((a.left+b.right)/2-innerWidth/2)<1&&document.querySelector('header').getBoundingClientRect().top>=54}"""),"capsule")
    check(page.evaluate("!!localStorage.getItem('tap.cluegrid.1')"),"Tap storage")
    shot(page,"home_taptap_cn")


def rewards(page):
    page.add_init_script("""{const k='tap.cluegrid.1',d=JSON.parse(localStorage.getItem(k));d.wallet.hints=0;localStorage.setItem(k,JSON.stringify(d))}""")
    page.reload()
    game_source(page)
    click(page,"solve")
    page.evaluate("videoDone=false")
    click(page,"hint")
    click(page,"watch")
    check(page.evaluate("save().wallet.hints===0"),"video cancelled")
    page.evaluate("videoDone=true")
    for i in range(6):
        click(page,"hint")
        click(page,"watch")
        check(page.evaluate("save().wallet.hints") == 1,"video credit")
        click(page,"hint")
        step=page.evaluate("solution(save().active.key)")[i]
        cell(page,step["id"])
        click(page,step["truth"])
    click(page,"hint")
    check(page.locator(".video").count()==0 and page.evaluate("Object.keys(save().receipts).filter(k=>k.startsWith('ad:')).length===6"),"video cap")


def rewarded_rescue(browser):
    tab=browser.new_page(viewport={"width":360,"height":740},reduced_motion="no-preference")
    tab.set_default_timeout(4000)
    tab.add_init_script(HOST)
    tab.add_init_script("""localStorage.setItem('tap.cluegrid.1',JSON.stringify({
      schemaVersion:1,trained:true,wallet:{shields:0},settings:{lang:'en'}
    }))""")
    tab.goto(file_for("taptap_cn"))
    game_source(tab)
    click(tab,"solve")
    step=tab.evaluate("solution(save().active.key)[0]")
    for _ in range(3):
        cell(tab,step["id"])
        click(tab,"GUILTY" if step["truth"]=="INNOCENT" else "INNOCENT")
    click(tab,"rescue")
    click(tab,"watch")
    check(tab.evaluate("save().active.strikes===3&&save().wallet.shields===0"),"rewarded rescue")
    check(tab.evaluate("Object.keys(save().receipts).filter(k=>k.startsWith('ad:')).length===1"),"one rescue receipt")
    cell(tab,step["id"])
    click(tab,step["truth"])
    check(tab.locator(".marked").count()==1 and tab.locator("#fx i").count()>=8,"ink animation")
    tab.wait_for_timeout(1200)
    check(not tab.locator("#fx i").count(),"ink cleanup")
    tab.close()


def ios_game(page):
    steps=page.evaluate("solution(save().active.key)")
    check(page.evaluate("save().wallet.hints===3&&save().wallet.checks===2&&save().wallet.reveals===1&&save().wallet.shields===1"),"starter")
    cell(page,steps[0]["id"])
    click(page,steps[0]["truth"])
    click(page,"undo")
    check(page.locator(".marked").count()==0,"undo")
    click(page,"redo")
    check(page.locator(".marked").count()==1,"redo")
    click(page,"settings")
    seen=set()
    for lang in LANGS:
        set_lang(page,lang)
        seen.add(page.locator(".text").text_content())
        check(page.locator(".marked").count()==1,"preserve "+lang)
    check(len(seen)>=8,"translated clue")
    set_lang(page,"en")
    click(page,"close")
    click(page,"hint")
    click(page,"hint")
    check(page.evaluate("save().wallet.hints===2") and page.locator(".focus").count()==1,"coach cost")
    click(page,"pencil")
    cell(page,steps[1]["id"])
    click(page,"GUILTY" if steps[1]["truth"]=="INNOCENT" else "INNOCENT")
    click(page,"check")
    check(page.locator(".bad").count()==1 and page.evaluate("save().wallet.checks===1"),"contradiction")
    click(page,"back")
    snapshot=page.evaluate("save().active.board")
    click(page,"guide")
    click(page,"practice")
    cell(page,0)
    click(page,"INNOCENT")
    click(page,"back")
    page.reload()
    game_source(page)
    click(page,"solve")
    check(page.evaluate("save().active.board")==snapshot,"practice isolation")
    click(page,"revert")
    check(not page.locator(".note").count(),"clear theory")
    for s in steps[1:8]:
        cell(page,s["id"])
        click(page,s["truth"])
    page.wait_for_timeout(1600)
    layout(page,"stamped")
    shot(page,"gameplay_4x5_en")
    finish(page,steps[8:])
    check(page.locator(".result").bounding_box()["height"]<=844*.45+.1,"result 45%")
    check(page.locator(".result .primary").count()==1 and page.locator(".matrix i").count()==20,"summary")
    shot(page,"gameplay_closed_en")
    click(page,"share")
    import base64
    png=page.evaluate("calls.at(-1).png")
    path=EVIDENCE/"share_card.png"
    path.write_bytes(base64.b64decode(png.split(",")[1]))
    images.append(path)
    check(Image.open(path).size==(1080,1350),"share PNG")
    click(page,"home")
    click(page,"archive")
    check(page.locator(".files button").count()==30,"30 free")
    page.locator(".tab").nth(1).click()
    check(page.locator(".modal.shop").count()==1,"locked")
    page.evaluate("id=>clueReceive({type:'grant',id,token:'receipt-test'})",IDS[1])
    click(page,"close")
    click(page,"archive")
    for i in range(1,4):
        page.locator(".tab").nth(i).click()
        check(page.locator(".files button").count()==100,"season "+str(i))
    page.locator(".files button").first.click()
    click(page,"reveal")
    check(page.locator(".marked").count()==1 and page.evaluate("save().wallet.reveals===0"),"reveal")
    click(page,"reveal")
    check(page.locator(".shop").count()==1,"empty shop")
    click(page,"close")
    click(page,"back")
    click(page,"archive")
    page.locator(".tab").first.click()
    page.locator(".files button").first.click()
    s=page.evaluate("solution('free-1')[0]")
    for _ in range(3):
        cell(page,s["id"])
        click(page,"GUILTY" if s["truth"]=="INNOCENT" else "INNOCENT")
    check(page.locator(".out").count()==1,"out")
    click(page,"rescue")
    check(page.evaluate("save().active.strikes===3&&save().wallet.shields===0"),"rescue")


def policy_test(browser):
    tab=browser.new_page()
    path=(ROOT.parents[1]/"privacy/cluegrid/index.html").as_uri()
    for lang,copy in LANGS.items():
        tab.goto(path+"?lang="+lang)
        check(tab.locator("article:visible h1").inner_text()==copy["privacy"] and
              tab.locator("html").get_attribute("lang")==lang,"privacy "+lang)
    tab.close()


def smoke(browser,key):
    errors=[]
    page=browser.new_page(viewport={"width":390,"height":844},locale="en-US",reduced_motion="reduce")
    page.set_default_timeout(4500)
    page.on("pageerror",lambda error: errors.append(str(error)))
    page.add_init_script(HOST)
    if key=="ios":
        verify_web(ROOT/"dist/ios/web")
        page.add_init_script("""window.webkit = {messageHandlers: {clue: {postMessage(msg) {
            if (msg.type === 'ready') {
                window.readyScreen = document.querySelector('#app > .screen')?.className
                window.readyFlag = document.documentElement.dataset.cluegridReady
            }
            window.calls.push(msg)
        }}}}""")
    page.goto(file_for(key))
    if key=="ios":
        page.wait_for_function("window.readyFlag === '1'")
        check(page.evaluate("readyScreen.includes('play') && calls.filter(m=>m.type==='ready').length===1"),
              "practice ready after first layout")
        check(page.evaluate("""location.protocol==='file:' &&
            document.querySelector('link[href="style.css"]').sheet &&
            getComputedStyle(document.documentElement).getPropertyValue('--paper').trim().toLowerCase()==='#f6efe2' &&
            getComputedStyle(document.querySelector('.screen')).display==='flex' &&
            document.scripts.length===1 && document.scripts[0].src.endsWith('/game.js') &&
            document.scripts[0].type===''"""),"iOS classic file resources")
    game_source(page)
    check(page.locator(".cell").count()==9,key+" first run")
    if key=="ios":
        core(page)
        shot(page,"onboarding_step1")
        finish(page,page.evaluate("solution('practice')"))
        click(page,"home")
        check(page.evaluate("calls.filter(m=>m.type==='ready').length===1"),"one handshake per launch")
        page.reload()
        page.wait_for_function("window.readyFlag === '1'")
        check(page.evaluate("readyScreen.includes('home') && calls.filter(m=>m.type==='ready').length===1"),
              "returning player home ready")
        game_source(page)
        shot(page,"home_en")
        click(page,"guide")
        check(page.eval_on_selector_all(".rule span","els=>els.length===3&&els.every(e=>e.clientWidth>160&&e.scrollHeight<=e.clientHeight+1)"),"guide text fits")
        shot(page,"guide_modal_en")
        click(page,"close")
    else:
        click(page,"back")
    check(page.locator(".primary").count()==1 and page.locator("button").count()<=8,key+" minimal home")
    if key=="taptap_cn":
        cn_tests(page)
    else:
        paid(page,key)
    click(page,"settings")
    check(page.locator(".row").first.locator("select").count()==1 and page.locator(".row").nth(1).get_attribute("data-a")=="privacy",key+" row order")
    if key=="ios":
        shot(page,"settings_en")
    click(page,"share")
    check(page.evaluate("calls.at(-1).png.startsWith('data:image/png')"),key+" home share")
    click(page,"rate")
    check(page.evaluate("calls.at(-1).type==='open'&&calls.at(-1).url.startsWith('https://')&&!calls.some(x=>x.type==='review')"),key+" external rate")
    if key=="ios":
        for lang in ("de","ja","zh-Hans"):
            set_lang(page,lang)
            click(page,"close")
            shot(page,"home_"+lang.lower().replace("-","_"))
            click(page,"settings")
    set_lang(page,"en")
    click(page,"close")
    click(page,"solve")
    for w,h in [(320,568),(360,740),(390,844)]:
        page.set_viewport_size({"width":w,"height":h})
        layout(page,key+str(w))
    if key=="ios":
        page.evaluate("clueReceive({type:'pause'})")
        before=page.locator("#time").inner_text()
        page.wait_for_timeout(1100)
        check(page.locator("#time").inner_text()==before,"pause timer")
        page.evaluate("clueReceive({type:'resume'})")
        page.wait_for_timeout(1300)
        check(page.locator("#time").inner_text()!=before,"resume timer")
        ios_game(page)
    if key=="taptap_cn":
        rewards(page)
    check(not errors,key+" JS errors "+str(errors))
    print(key,"PASS",flush=True)
    page.close()


if __name__=="__main__":
    EVIDENCE.mkdir(exist_ok=True,parents=True)
    with sync_playwright() as pw:
        path=os.getenv("CHROME_PATH") or (str(CHROME) if CHROME.exists() else None)
        print("Browser",path or "Playwright Chromium")
        browser=pw.chromium.launch(executable_path=path,headless=True,args=["--disable-gpu"])
        policy_test(browser)
        rewarded_rescue(browser)
        for target in PLATFORMS:
            smoke(browser,target)
        browser.close()
    check(len(images)==13,"all captures")
    print(len(passed),"checks passed, 4/4 platforms,",len(images),"screenshots")
    for path in images:
        print(path.relative_to(ROOT.parents[1]).as_posix())
