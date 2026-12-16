import {apply,newGame,practiceGame,tables,types,combos} from '../core/engine.js'
import {clamp} from '../core/physics.js'
import {utcSeed} from '../core/rng.js'
import {load,commit,products,skus,grants,boosters,useBooster,canDaily,adCount,claim,owns,settle,clock} from '../core/save.js'
import {makeScene,postcard} from '../render/scene.js'
import {marks} from '../render/craft.js'
import {audio} from '../audio/chime.js'
import {icon} from './icons.js'
import {id,cn,send,storage,external,share,video,prices,rate,adUnit} from './platform.js'
const langs=['en','zh-Hant','zh-Hans','ja','ko','de','fr','es','pt-BR','it']
let strings,scene
function parseStrings(text){
  const rows=Object.fromEntries(text.trim().split(/\r?\n/).map(line=>{
    const [key,...values]=line.split('|')
    if(!key||values.length!==langs.length||values.some(v=>!v.trim()))throw Error('Incomplete language row')
    return [key,values]
  }))
  if(!rows.lang||!rows.drop||!rows.replays)throw Error('Incomplete language table')
  return rows
}
async function loadStrings(){
  if(window.platform.inlineStrings)return parseStrings(window.platform.inlineStrings)
  const controller=new AbortController()
  const timeout=setTimeout(()=>controller.abort(),3500)
  try{
    const response=await fetch('./ui/strings.txt',{signal:controller.signal})
    if(!response.ok)throw Error('Language table HTTP '+response.status)
    return parseStrings(await response.text())
  }catch(error){
    if(!window.platform.fallbackStrings)throw error
    console.warn('Using the packaged translation backup',error)
    return parseStrings(window.platform.fallbackStrings)
  }finally{
    clearTimeout(timeout)
  }
}
const d=load(storage)
if(!langs.includes(d.lang)){
  const match=/^zh-(TW|HK|Hant)/i.test(navigator.language)?'zh-Hant':langs.find(l=>l.startsWith(navigator.language.split('-')[0]))
  d.lang=cn?'zh-Hans':match||'en'
  if(navigator.language==='zh-CN'&&!cn)d.lang='zh-Hans'
}
const t=k=>strings[k][langs.indexOf(d.lang)]
const $=q=>document.querySelector(q),canvas=$('canvas')
const os=matchMedia('(prefers-reduced-motion: reduce)')
const effects=()=>({reducedMotion:d.reducedMotion||os.matches,reducedFlash:d.reducedFlash||os.matches})
const play=audio(d,n=>{if(!send('haptic',{n}))navigator.vibrate?.(n)})
let game=d.game,modal='',speed=2,aim=180,drag=false,table=game?.table||1,shopPrices={},busy=false
let character=0,starter=0,endless=false,variant=0,seed='',noticeTimer,acc=0,last=0,lastSave=0
let newSelection=false,era=table>5?1:0,returnModal='',afterPractice=null
const full=()=>owns(d,'full_unlock')
const access=i=>i===1||full()||(i===2&&d.legacyPack)
const icons={guides:'🎯',rerolls:'🔀',multiballs:'⚡',rescues:'➕'}
function save(){
  if(game&&!game.practice)d.game=game
  commit(storage,d)
}
function notice(str){
  const out=$('output')
  out.textContent=str;out.hidden=false
  clearTimeout(noticeTimer)
  noticeTimer=setTimeout(()=>out.hidden=true,2100)
}
const button=(key,label=t(key),cls='')=>'<button id="'+key+'" class="'+cls+'">'+label+'</button>'
const gear=()=>'<button class="gear" id="settings" aria-label="'+t('settings')+'">'+icon('settings')+'</button>'
const row=(k,label=t(k),right='›')=>button(k,'<span>'+label+'</span><strong>'+right+'</strong>','row')
const toggle=k=>'<button class="row" role="switch" aria-checked="'+d[k]+'" id="'+k+'">'+t(k)+'<i></i></button>'
const symbol=k=>'<b class="symbol '+k+'">'+marks[k]+'</b>'
const toggles=['sound','music','haptics','reducedMotion','reducedFlash']

function score(){
  const s=game,bar=$('.pill')
  bar.querySelector('i').style.width=Math.min(100,s.score*100/s.target)+'%'
  const fmt=n=>n>=1e6?(n/1e6).toFixed(1)+'M':n.toLocaleString('en')
  bar.querySelector('span').textContent=fmt(s.score)+' / '+fmt(s.target)
  bar.setAttribute('aria-valuenow',Math.min(s.score,s.target))
}
function booster(k){
  const active=k==='guides'?game.guide:game.armed
  return '<button class="boost'+(active?' active':'')+'" id="'+k+'" title="'+t(k)+'" aria-label="'+t(k)+'">'+icons[k]+' '+(active?'✓':d[k])+'</button>'
}
function render(){
  document.documentElement.lang=d.lang
  $('#cabinet').classList.toggle('gold',d.gold&&owns(d,'table_pack_1'))
  const s=game,controls=$('#controls')
  if(!s){
    const price=shopPrices[products[skus.indexOf('full_unlock')]]
    const promise=price?t('promise').replace('{price}',()=>escapeText(price)):t('banner')
    const badges=(cn?['daily','codex']:['daily','codex','shop']).map(k=>button(k,'<span class="metal">'+icon(k)+'</span>'+t(k))).join('')
    controls.innerHTML='<button id="guide" aria-label="'+t('guide')+'">?</button>'+gear()+
      button('tables','◆　'+t(tables[table-1])+'　›','picker')+
      button('drop',!newSelection&&d.game&&d.game.table===table?t('resume'):t('drop')+' · '+t('table')+' '+table,'primary')+
      '<div class="badges">'+badges+'</div><p class="promise">'+(cn?t('free'):full()?t('full')+' ✓':promise)+'</p>'
  }else{
    let hint='',tray='',coach=''
    if(s.practice){
      const instruction=s.phase==='place'?'fuse':'step'+s.practice
      coach='<div class="coach"><b>'+[1,2,3].map(i=>i<=s.practice?'●':'○').join(' ')+'</b> '+t(instruction)+'</div>'
    }
    if(s.phase==='draft'){
      hint='<span>'+t(tables[s.table-1])+(s.round%10?'':' · '+t('boss'))+'</span>'
      if(!s.daily&&!s.practice){
        const preview=apply(s,{type:'REROLL'}).state.offers.map(k=>marks[k]).join(' ')
        hint+='<button id="reroll" title="'+t('rerolls')+'">🔀 '+d.rerolls+' · '+preview+'</button>'
      }
      tray='<div class="tray">'+s.offers.map(k=>button('pick-'+k,symbol(k)+t(k),s.practice&&k==='flame'?'focus':'')
        .replace('<button',s.practice&&k!=='flame'?'<button disabled':'<button')).join('')+'</div>'
    }else if(s.phase==='flight')hint='<span>'+t('paddle')+'</span>'+(s.practice?'':button('skip','▶▶'))
    else if(['ready','place','aim'].includes(s.phase)){
      hint='<span>'+t(s.phase==='place'?'place':'aim')+'</span>'
      if(!s.practice&&(s.phase==='place'||s.before))hint=button('undo')+hint+button('reset')
      if(!s.practice&&!s.daily&&s.phase!=='place'){
        tray='<div class="boosters">'+booster('guides')+booster('multiballs')+'</div>'
      }
    }
    controls.innerHTML='<div class="hud"><div class="round">R'+s.round+'/10</div>'+
      '<div role="progressbar" aria-label="'+t('rent')+'" aria-valuemax="'+s.target+'" class="pill"><i></i><span></span></div>'+
      '<span class="left">'+s.left+'</span>'+button('speed',speed+'x')+(s.practice?button('exit','×'):gear())+
      '</div>'+coach+'<div class="hint">'+hint+'</div>'+tray
    score()
  }
  panel()
}
function escapeText(v){const el=document.createElement('span');el.textContent=v;return el.innerHTML}
const closing=()=>'<button id="close" class="x" aria-label="'+t('close')+'">×</button>'
function tablePanel(){
  return '<div class="tabs">'+['classic','master'].map((name,i)=>button('era-'+i,t(name),era===i?'selected':'')).join('')+'</div>'+
    tables.slice(era*5,era*5+5).map((name,i)=>{
      const n=era*5+i+1,rec=d.records[n]||{best:0,stars:0}
      return row('table-'+n,'<b class="num">'+String(n).padStart(2,'0')+'</b><span>'+t(name)+
        '<small>'+'★'.repeat(rec.stars)+'☆'.repeat(3-rec.stars)+'　'+t('score')+' '+rec.best.toLocaleString('en')+'</small></span>',
        !access(n)?'🔒':(rec.stars?'✓ ':'')+(table===n?'◆':'›'))
    }).join('')+'<p>'+t('free')+'</p>'
}
function shopPanel(){
  const offers=products.map((p,i)=>{
    const sku=skus[i],bought=i<3&&owns(d,sku)
    const contents=sku==='full_unlock'?t('includes'):grants[sku].map((n,j)=>n?icons[boosters[j]]+' ×'+n:'').filter(Boolean).join('　')
    return row('buy-'+i,t(sku)+(contents?'<small>'+contents+'</small>':''),bought?t('owned'):escapeText(shopPrices[p]||'…'))
      .replace('<button',bought||!shopPrices[p]?'<button disabled':'<button')
      .replace('class="row"','class="row'+(!i&&!bought?' featured':'')+'" data-sku="'+sku+'"')
  })
  if(owns(d,'starter_pack'))offers.push(offers.shift())
  return '<p>'+t('banner')+'</p>'+offers.join('')+
    (Object.keys(shopPrices).length<products.length?row('retry',t('offline'),t('retry')):'')+row('restore')+row('privacy')
}
function panel(){
  const root=$('#overlay')
  if(!modal){root.innerHTML='';return}
  let body='',title=modal,action=closing(),cls=' '+modal
  if(modal==='settings'){
    body=row('language',t('language'),t('lang'))+row('privacy')+toggles.map(toggle).join('')+
      (cn?'':row('shop',t('store').replace('#',Object.keys(shopPrices).length)))+
      row('share')+row('rate')+row('feedback')+(cn?'':row('restore'))+(game?row('guide')+row('home'):'')
  }else if(modal==='language'){
    body=langs.map((k,i)=>row('lang-'+k,strings.lang[i],k===d.lang?'✓':'')).join('')
  }else if(modal==='guide'){
    body='<p class="goal">'+t('goal')+'</p>'+
      '<div class="lesson"><b>✧ ↓</b>'+t('rule1')+'</div>'+
      '<div class="lesson"><b>'+symbol('split')+' + '+symbol('flame')+'</b>'+t('rule2')+'</div>'+
      '<div class="lesson"><b>⚡</b><div>'+t('boost')+'<small>'+boosters.map(k=>icons[k]+' '+t(k)).join('<br>')+'</small></div></div>'+
      button('practice',t('practice'),'primary')
  }else if(modal==='tables'){
    body=tablePanel()
  }else if(modal==='shop'){
    body=shopPanel()
  }else if(modal==='codex'){
    const options=(k,list,value)=>'<label class="row">'+t(k)+'<select id="'+k+'">'+list.map((l,i)=>'<option value="'+i+'" '+(i===value?'selected':'')+'>'+l+'</option>').join('')+'</select></label>'
    body='<p>⚙ '+d.badges+' · '+t('score')+' '+d.best.toLocaleString('en')+'</p>'+row('tables')+
      options('starter',types.slice(0,Math.min(4,1+Math.floor(d.badges/10))).map(t),starter)+
      (full()?options('hero',['—',t('spark')+' ϟ ×2',t('mint')+' ★ +10%',t('orbit')+' ◎ ×2',t('twins')+' ● ●'],character)+
       row('endless',t('endless'),endless?'✓':'○')+'<label class="row">'+t('seed')+'<input maxlength="24" id="seed"></label>':'')+
      (owns(d,'table_pack_1')?row('gold',t('table_pack_1'),d.gold?'✓':'○'):'')+
      (d.legacyPack?options('pack',['—',...Array.from({length:20},(_,j)=>t(types[j%4])+' +'+(1+Math.floor(j/4)))],variant):'')+
      '<p>'+types.map(symbol).join('　')+'<br>'+t('help')+'</p>'+
      Object.entries(combos).map(([k,v])=>'<div class="row"><span>'+k.split('+').map(symbol).join(' + ')+'</span>'+t(v)+'</div>').join('')
  }else if(modal==='daily'){
    const date=utcSeed()
    body='<p>'+date+' · '+t('score')+' '+(d.dailyBest[date]||0)+'</p>'+
      (canDaily(d)?button('challenge',t('drop'),'primary'):cn?'<p>✓</p>':button('shop','🔒 '+t('replays'),'primary'))
  }else if(modal==='result'){
    title=game.practice?'clear':game.phase
    action=game.practice?'':'<button class="x" id="share" aria-label="'+t('share')+'">'+icon('share')+'</button>'
    body='<p>'+game.total.toLocaleString('en')+' · ×'+game.peak+'</p>'
    if(game.practice)body+=button('finishPractice',t(afterPractice==='guide'?'home':'next'),'primary')
    else if(game.phase==='lost'){
      if(!game.daily)body+=button('rescue','+ '+t('rescues')+' ('+d.rescues+')','rescue')
      body+='<div class="again">'+(!game.daily||canDaily(d)?button('again',t('retry'),'primary'):'')+button('home')+'</div>'
    }else body+=button(game.phase==='clear'?'next':'home',t(game.phase==='clear'?'next':'home'),'primary')
  }
  root.innerHTML='<section role="dialog" aria-modal="true" class="panel'+cls+'">'+action+'<h2>'+t(title)+'</h2>'+body+'</section>'
  if($('#seed'))$('#seed').value=seed
}

function practice(origin){
  if(game){save();table=game.table;newSelection=false}
  afterPractice=origin
  game=practiceGame();aim=180;modal='';drag=false
  render()
}
function openShop(){
  if(cn)return
  returnModal=modal
  modal='shop';prices();panel()
}
function start(daily){
  if(daily&&!canDaily(d))return openShop()
  if(!daily&&!access(table))return openShop()
  claim(d,'daily','')
  if(daily){
    if(!clock(d,Date.now()))return notice(t('retry'))
    claim(d,'play')
  }
  game=daily?newGame(utcSeed(),1,{daily:true}):newGame(seed||crypto.randomUUID?.()||String(Date.now()),table,{character,starter,endless,variant})
  newSelection=false;aim=180;modal='';save();render()
}
function dispatch(type,args={}){
  if(!game)return
  const before=game.phase
  const result=apply(game,{type,...args})
  game=result.state
  for(const e of result.events){
    if(e.type==='EVOLUTION'&&!game.practice)claim(d,'wonder',e.kind)
    scene.push(e,effects());play(e)
  }
  if(game.phase!==before){
    if(game.practice===3)aim=153
    if(['clear','lost','won'].includes(game.phase)){
      if(game.phase==='won'&&!effects().reducedMotion){
        modal=''
        const won=game
        setTimeout(()=>{if(game===won){modal='result';panel()}},800)
      }else modal='result'
      if(game.phase==='won' && !game.practice && settle(d,game,Date.now()) && ['android','ios'].includes(id))send('review')
    }
    save();render()
  }else if(type==='STEP')score()
}
async function activate(k){
  if(!game||game.practice||game.daily)return
  if(!d[k]&&!(k==='guides'&&game.guide)&&!(k==='multiballs'&&game.armed)){
    if(!cn)return openShop()
    if(adCount(d)>=6)return notice(t('limit'))
    if(!adUnit||!window.tap?.createRewardedVideoAd)return notice(t('retry'))
    busy=true
    try{
      if(await video()&&claim(d,'ad',String(adCount(d)),Date.now(),k)){
        save();render();notice(icons[k]+' +2')
      }
    }catch{notice(t('retry'))}finally{busy=false}
    return
  }
  game=useBooster(d,game,k)
  if(k==='guides'&&game.guide)aim=game.guide.x
  if(k==='rescues'&&game.phase==='ready')modal=''
  save();render()
}
window.arcadeEvent=msg=>{
  if(msg.action==='prices'){
    shopPrices=Object.fromEntries(products.filter(p=>typeof msg.prices?.[p]==='string'&&msg.prices[p].trim()).map(p=>[p,msg.prices[p]]))
    render()
  }else if(msg.action==='purchase'&&products.includes(msg.product)&&msg.token){
    claim(d,'iap',msg.token,Date.now(),msg.product)
    save()
    if(d.receipts['iap:'+msg.token]===msg.product||(products.indexOf(msg.product)<3&&owns(d,skus[products.indexOf(msg.product)])))send('finish',{token:msg.token})
    render()
  }else if(msg.action==='error')notice(t('offline'))
}
document.addEventListener('input',e=>{
  const v=e.target.value
  switch(e.target.id){
    case 'starter':starter=+v;break
    case 'hero':character=+v;break
    case 'pack':variant=+v;break
    case 'seed':seed=v;break
  }
})
document.addEventListener('click',async e=>{
  const key=e.target.closest('button')?.id
  if(!key||busy)return
  play()
  if(key==='drop'&&!newSelection&&d.game&&table===d.game.table){game=d.game;modal='';render();return}
  if(key==='drop'||key==='challenge'){
    if(!d.trained)return practice(key)
    return start(key==='challenge')
  }
  if(key==='practice')return practice('guide')
  if(key==='exit'||key==='finishPractice'){
    if(key==='finishPractice')d.trained=true
    game=null;modal='';aim=180
    if(afterPractice!=='guide'&&d.trained)return start(afterPractice==='challenge')
    save();render();return
  }
  if(key==='again'){
    const daily=game.daily
    settle(d,game,Date.now());d.game=null
    return start(daily)
  }
  if(key==='privacy')return external('https://256btc.com/privacy/pegburst/?lang='+d.lang)
  if(key==='rate')return rate()
  if(key==='feedback')return external('mailto:support@256btc.com?subject=PegBurst')
  if(key==='share')return share(postcard(game||newGame('PegBurst',table),t))
  if(key==='retry'||key==='restore'){
    if(!(key==='retry'?prices():send('restore')))notice(t('offline'))
    return
  }
  if(key.startsWith('buy-')){
    const product=products[+key.slice(4)]
    if(!cn&&shopPrices[product])send('buy',{product})
    return
  }
  if(key.startsWith('pick-')){
    const kind=key.slice(5)
    scene.push({tier:'small',x:66+114*game.offers.indexOf(kind),y:621},effects())
    return dispatch('PICK',{kind})
  }
  if(['undo','reset','skip','next'].includes(key)){modal='';return dispatch(key.toUpperCase())}
  if(['guides','multiballs','reroll','rescue'].includes(key))return activate(({reroll:'rerolls',rescue:'rescues'})[key]||key)
  if(key==='speed')speed=speed===4?1:speed*2
  if(key==='home'){
    table=game.table
    if(game.phase==='lost')settle(d,game,Date.now())
    if(['won','lost'].includes(game.phase))d.game=null
    else save()
    game=null;modal=''
  }
  if(key==='close')modal=modal==='language'?'settings':modal==='shop'?returnModal:''
  if(key==='shop')return openShop()
  if(['settings','language','codex','daily','guide','tables'].includes(key)){
    modal=key
    if(key==='tables')era=table>5?1:0
  }
  if(key.startsWith('lang-')){d.lang=key.slice(5);modal='settings'}
  if(key.startsWith('era-'))era=+key.slice(4)
  if(key.startsWith('table-')){
    const n=+key.slice(6)
    if(access(n)){table=n;newSelection=true;modal=''}
    else if(!cn)return openShop()
  }
  if(key==='endless'){endless=!endless;newSelection=true}
  if(key==='gold')d.gold=!d.gold
  if(toggles.includes(key))d[key]=!d[key]
  save();render()
})
function coords(e){
  const r=canvas.getBoundingClientRect()
  const y=(e.clientY-r.top)*780/r.height-96
  return [clamp((e.clientX-r.left)*360/r.width,25,335),game?.practice?(y-32)/.95:y]
}
canvas.onpointerdown=e=>{
  if(!game||modal||busy)return
  const [x,y]=coords(e)
  if(game.phase==='place'){
    const i=game.pegs.findIndex(p=>Math.hypot(x-p.x,y-p.y)<26)
    if(i>=0)dispatch('PLACE',{i})
  }else if(['ready','aim','flight'].includes(game.phase)){
    canvas.setPointerCapture(e.pointerId)
    drag=game.phase
    if(game.phase==='flight')dispatch('PADDLE',{x})
    else{aim=game.practice===3?153:x;play();scene.push({tier:'small',x,y:649},effects())}
  }
}
canvas.onpointermove=e=>{
  if(!drag||!game)return
  const [x]=coords(e)
  if(game.phase==='flight')dispatch('PADDLE',{x})
  else aim=game.practice===3?153:x
}
canvas.onpointerup=e=>{
  if(drag&&game&&!modal&&['aim','ready'].includes(game.phase)&&game.phase===drag)dispatch('DROP',{x:aim})
  drag=false
}
canvas.onpointercancel=()=>drag=false
function frame(now){
  const delta=Math.min(100,now-last)
  last=now
  if(!document.hidden){
    if(game?.phase==='flight'&&!modal&&!scene.stopped()){
      acc+=delta*60/1000*(game.balls.length>40?4:speed)
      const n=Math.floor(acc)
      acc-=n
      if(n)dispatch('STEP',{count:n})
      if(now-lastSave>800){save();lastSave=now}
    }
    scene.draw(game,now,effects(),aim,drag,t)
  }
  requestAnimationFrame(frame)
}
document.addEventListener('visibilitychange',()=>{last=performance.now();drag=false;save()})
window.addEventListener('pagehide',save)
async function boot(){
  strings=await loadStrings()
  scene=makeScene(canvas)
  if(['clear','lost','won'].includes(game?.phase))modal='result'
  clock(d,Date.now())
  render()
  scene.draw(game,performance.now(),effects(),aim,drag,t)
  document.documentElement.dataset.pegburstReady='1'
  send('ready')
  requestAnimationFrame(frame)
}
boot().then(()=>{
  if(!cn)prices()
},error=>{
  console.error('PegBurst startup failed',error)
  if(window.webkit?.messageHandlers?.arcade){send('startupFailed');return}
  const retry=document.createElement('button')
  retry.className='primary'
  retry.textContent='↻ PegBurst'
  retry.onclick=()=>location.reload()
  $('#overlay').replaceChildren(retry)
})
