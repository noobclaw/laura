import {apply,newGame,tables,types,combos} from '../core/engine.js'
import {clamp} from '../core/physics.js'
import {utcSeed} from '../core/rng.js'
import {load,commit,products,claim,owns,settle,clock} from '../core/save.js'
import {makeScene,postcard} from '../render/scene.js'
import {marks} from '../render/craft.js'
import {audio} from '../audio/chime.js'
import {icon} from './icons.js'
import {id,cn,send,storage,external,share,video,prices,rate,adUnit} from './platform.js'
const langs=['en','zh-Hant','zh-Hans','ja','ko','de','fr','es','pt-BR','it']
const strings=Object.fromEntries((await (await fetch('./ui/strings.txt')).text()).trim().split(/\r?\n/).map(line=>{
  const [k,...v]=line.split('|');return [k,v]
}))
const d=load(storage)
if(!langs.includes(d.lang)){
  const match=/^zh-(TW|HK|Hant)/i.test(navigator.language)?'zh-Hant':langs.find(l=>l.startsWith(navigator.language.split('-')[0]))
  d.lang=cn?'zh-Hans':match||'en'
  if(navigator.language==='zh-CN'&&!cn)d.lang='zh-Hans'
}
const t=k=>strings[k][langs.indexOf(d.lang)]
const $=q=>document.querySelector(q),canvas=$('canvas'),scene=makeScene(canvas)
const os=matchMedia('(prefers-reduced-motion: reduce)')
const effects=()=>({reducedMotion:d.reducedMotion||os.matches,reducedFlash:d.reducedFlash||os.matches})
const play=audio(d,n=>{if(!send('haptic',{n}))navigator.vibrate?.(n)})
let game=d.game,modal='',speed=2,aim=180,drag=false,table=game?.table||1,shopPrices={},busy=false
let character=0,starter=0,endless=false,variant=0,seed='',noticeTimer,acc=0,last=0,lastSave=0
const full=()=>owns(d,0),pack=()=>owns(d,1)
const access=i=>i===1||full()||(i===2&&pack())
function save(){d.game=game;commit(storage,d)}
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
  const s=game
  $('.pill i').style.width=Math.min(100,s.score*100/s.target)+'%'
  const fmt=n=>n>=1e7?(n/1e6).toFixed(1)+'M':n.toLocaleString('en')
  $('.pill span').textContent=fmt(s.score)+' / '+fmt(s.target)
}
function render(){
  document.documentElement.lang=d.lang
  const s=game,controls=$('#controls')
  if(!s){
    const price=shopPrices[products[0]]
    const promise=price?t('promise').replace('{price}',()=>escapeText(price)):t('banner')
    const badges=(cn?['daily','codex']:['daily','codex','shop']).map(k=>button(k,'<span class="metal">'+icon(k)+'</span>'+t(k))).join('')
    controls.innerHTML=gear()+button('drop',t('drop')+' · '+t('table')+' '+table,'primary')+
      '<div class="badges">'+badges+'</div><p class="promise">'+(cn?t('free'):full()?t('full')+' ✓':promise)+'</p>'
  }else{
    let hint='',tray=''
    if(s.phase==='draft'){
      hint='<span>'+t(tables[s.table-1])+' · '+(s.round%8?t('round')+' '+s.round:t('boss'))+'</span>'
      if(!s.daily&&d.rerolls>0){
        const preview=apply(s,{type:'REROLL'}).state.offers.map(k=>marks[k]).join(' ')
        hint+=button('reroll','↻ '+d.rerolls+' · '+preview)
      }
      tray='<div class="tray">'+s.offers.map(k=>button('pick-'+k,symbol(k)+t(k))).join('')+'</div>'
    }else if(s.phase==='flight')hint='<span>'+t('paddle')+'</span>'+button('skip','▶▶')
    else if(['ready','place','aim'].includes(s.phase)){
      hint='<span>'+t(s.phase==='place'?'place':'aim')+'</span>'
      if(s.phase!=='aim')hint=button('undo')+hint+button('reset')
    }
    controls.innerHTML='<div class="hud"><div class="pill"><i></i><span></span></div><span class="left">'+s.left+'</span>'+
      button('speed',speed+'x')+gear()+'</div><div class="hint">'+hint+'</div>'+tray
    score()
  }
  panel()
}
function escapeText(v){const el=document.createElement('span');el.textContent=v;return el.innerHTML}
const closing=()=>'<button id="close" class="x" aria-label="'+t('close')+'">×</button>'
function panel(){
  const root=$('#overlay')
  if(!modal){root.innerHTML='';return}
  let body='',title=modal,action=closing(),cls=''
  if(modal==='settings'){
    body=row('language',t('language'),t('lang'))+row('privacy')+toggles.map(toggle).join('')+
      (cn?'':row('shop',t('store').replace('#',Object.keys(shopPrices).length)))+
      row('share')+row('rate')+row('feedback')+(cn?'':row('restore'))+(game?row('home'):'')
  }else if(modal==='language'){
    body=langs.map((k,i)=>row('lang-'+k,strings.lang[i],k===d.lang?'✓':'')).join('')
  }else if(modal==='shop'){
    const labels=[t('full'),t('pack'),t('reroll')+' ×5',t('reroll')+' ×20']
    body='<p>'+t('banner')+'</p><p>'+t('includes')+'</p>'+products.map((p,i)=>{
      const bought=i<2&&owns(d,i)
      return row('buy-'+i,labels[i],bought?t('owned'):escapeText(shopPrices[p]||'…'))
        .replace('<button',bought||!shopPrices[p]?'<button disabled':'<button')
    }).join('')+(Object.keys(shopPrices).length<4?row('retry',t('offline'),t('retry')):'')+row('restore')+row('privacy')
  }else if(modal==='codex'){
    const options=(k,list,value)=>'<label class="row">'+t(k)+'<select id="'+k+'">'+list.map((l,i)=>'<option value="'+i+'" '+(i===value?'selected':'')+'>'+l+'</option>').join('')+'</select></label>'
    body='<p>⚙ '+d.badges+' · '+t('score')+' '+d.best.toLocaleString('en')+'</p>'+
      tables.map((k,i)=>row('table-'+(i+1),t(k),!access(i+1)?'🔒':table===i+1?'✓':'›')).join('')+
      options('starter',types.slice(0,Math.min(4,1+Math.floor(d.badges/10))).map(t),starter)+
      (full()?options('hero',['—',t('spark')+' ϟ ×2',t('mint')+' ★ +10%',t('orbit')+' ◎ ×2',t('twins')+' ● ●'],character)+
       row('endless',t('endless'),endless?'✓':'○')+'<label class="row">'+t('seed')+'<input maxlength="24" id="seed"></label>':'')+
      (pack()?options('pack',['—',...Array.from({length:20},(_,j)=>t(types[j%4])+' +'+(1+Math.floor(j/4)))],variant):'')+
      '<p>'+types.map(symbol).join('　')+'<br>'+t('help')+'</p>'+
      Object.entries(combos).map(([k,v])=>'<div class="row"><span>'+k.split('+').map(symbol).join(' + ')+'</span>'+t(v)+'</div>').join('')
  }else if(modal==='daily'){
    const date=utcSeed()
    body='<p>'+date+' · '+t('score')+' '+(d.dailyBest[date]||0)+'</p>'+button('challenge',t('drop'),'primary')
  }else if(modal==='result'){
    title=game.phase;cls=' result'
    action='<button class="x" id="share" aria-label="'+t('share')+'">'+icon('share')+'</button>'
    const available=cn&&adUnit&&game.phase==='lost'&&!game.revived&&!game.daily&&
      Object.keys(d.receipts).filter(k=>k.startsWith('ad:'+utcSeed()+':')).length<6
    body='<p>'+game.total.toLocaleString('en')+' · ×'+game.peak+'</p>'+
      (available?row('watch'):'')+button(game.phase==='clear'?'next':'home',t(game.phase==='clear'?'next':'home'),'primary')
  }
  root.innerHTML='<section role="dialog" aria-modal="true" class="panel'+cls+'">'+action+'<h2>'+t(title)+'</h2>'+body+'</section>'
  if($('#seed'))$('#seed').value=seed
}
function start(daily){
  claim(d,'daily','')
  game=daily?newGame(utcSeed(),1,{daily:true}):newGame(seed||crypto.randomUUID?.()||String(Date.now()),table,{character,starter,endless,variant})
  modal='';save();render()
}
function dispatch(type,args={}){
  if(!game)return
  const before=game.phase
  const result=apply(game,{type,...args})
  game=result.state
  for(const e of result.events){scene.push(e,effects());play(e)}
  if(game.phase!==before){
    if(['clear','lost','won'].includes(game.phase)){
      if(game.phase==='won'&&!effects().reducedMotion){
        modal=''
        const won=game
        setTimeout(()=>{if(game===won){modal='result';panel()}},800)
      }else modal='result'
      if(game.phase==='won' && settle(d,game,Date.now()) && ['android','ios'].includes(id))send('review')
    }
    save();render()
  }else if(type==='STEP')score()
  else if(type==='REROLL'){save();render()}
}
window.arcadeEvent=msg=>{
  if(msg.action==='prices'){
    shopPrices=Object.fromEntries(products.filter(p=>typeof msg.prices?.[p]==='string'&&msg.prices[p].trim()).map(p=>[p,msg.prices[p]]))
    render()
  }else if(msg.action==='purchase'&&products.includes(msg.product)&&msg.token){
    claim(d,'iap',msg.token,Date.now(),msg.product)
    save()
    if(d.receipts['iap:'+msg.token]===msg.product)send('finish',{token:msg.token})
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
  if(key==='drop'||key==='challenge')return start(key==='challenge')
  if(key==='privacy')return external('https://256btc.com/privacy/pegburst/?lang='+d.lang)
  if(key==='rate')return rate()
  if(key==='feedback')return external('mailto:support@256btc.com?subject=PegBurst')
  if(key==='share')return share(postcard(game||newGame('PegBurst',table),t))
  if(key==='retry'||key==='restore'){
    if(!(key==='retry'?prices():send('restore')))notice(t('offline'))
    return
  }
  if(key.startsWith('buy-'))return send('buy',{product:products[+key.slice(4)]})
  if(key.startsWith('pick-')){
    const kind=key.slice(5)
    scene.push({tier:'small',x:66+114*game.offers.indexOf(kind),y:621},effects())
    return dispatch('PICK',{kind})
  }
  if(['undo','reset','skip','next'].includes(key)){modal='';return dispatch(key.toUpperCase())}
  if(key==='reroll'&&game?.phase==='draft'&&!game.daily&&d.rerolls){d.rerolls--;return dispatch('REROLL')}
  if(key==='watch'){
    busy=true
    try{
      if(await video()&&claim(d,'ad',game.seed+'-'+game.shot)){
        modal='';dispatch('REVIVE')
      }
    }catch{notice(t('retry'))}finally{busy=false}
    return
  }
  if(key==='speed')speed=speed===4?1:speed*2
  if(key==='home'){
    if(game.phase==='lost')settle(d,game,Date.now())
    game=null;modal=''
  }
  if(key==='close')modal=modal==='language'?'settings':''
  if(['settings','shop','language','codex','daily'].includes(key)){
    modal=key
    if(key==='shop')prices()
  }
  if(key.startsWith('lang-')){d.lang=key.slice(5);modal='settings'}
  if(key.startsWith('table-')){
    const n=+key.slice(6)
    if(access(n)){table=n;modal=''}
    else if(!cn)modal='shop'
  }
  if(key==='endless')endless=!endless
  if(toggles.includes(key))d[key]=!d[key]
  save();render()
})
function coords(e){
  const r=canvas.getBoundingClientRect()
  return [clamp((e.clientX-r.left)*360/r.width,25,335),(e.clientY-r.top)*780/r.height-96]
}
canvas.onpointerdown=e=>{
  if(!game||modal)return
  const [x,y]=coords(e)
  if(game.phase==='place'){
    const i=game.pegs.findIndex(p=>Math.hypot(x-p.x,y-p.y)<26)
    if(i>=0)dispatch('PLACE',{i})
  }else if(['ready','aim','flight'].includes(game.phase)){
    canvas.setPointerCapture(e.pointerId)
    drag=game.phase
    if(game.phase==='flight')dispatch('PADDLE',{x})
    else{aim=x;play();scene.push({tier:'small',x,y:649},effects())}
  }
}
canvas.onpointermove=e=>{
  if(!drag||!game)return
  const [x]=coords(e)
  if(game.phase==='flight')dispatch('PADDLE',{x})
  else aim=x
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
if(['clear','lost','won'].includes(game?.phase))modal='result'
clock(d,Date.now())
render()
if(!cn)prices()
requestAnimationFrame(frame)
