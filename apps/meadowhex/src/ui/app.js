import {newGame,apply,placement,wonders} from '../core/engine.js'
import {key} from '../core/hex.js'
import {readSave,commit,clock,claim,collect,checkIn,adCount,rescue,products,prefix,grantPurchase} from '../core/save.js'
import {names,translator,language} from '../i18n/locales.js'
import * as host from '../platform/bridge.js'
import {audio} from '../audio/sfx.js'
import {home} from '../render/valley.js'
import {layout,closest,tappedSlot,questBadges,tray,board,postcard} from '../render/board.js'
import {icon} from './icons.js'
import {lesson,hand} from './guide.js'

const $=selector=>document.querySelector(selector)
const main=$('main'),overlay=$('#overlay'),canvas=$('#scene'),ctx=canvas.getContext('2d')
const data=readSave(host.storage),settings=data.settings,sound=audio(settings)
const reduced=matchMedia('(prefers-reduced-motion: reduce)')
const still=()=>settings.motion||reduced.matches
data.lang=language(data.lang||(host.cn?'zh-Hans':navigator.language))
const t=(k,n)=>translator(data.lang)(k,n)
let game=null,panel='',fx,ghost,time=0,last=0,locked=0,prices={},toastTimer
let guide,replay,preview
const cam={x:0,y:0,zoom:1}
let lastMap,viewKey,camera
function view(){
  const key=[innerWidth,innerHeight,cam.x,cam.y,cam.zoom].join()
  if(lastMap!==game.board||viewKey!==key){
    camera=layout(game,innerWidth,innerHeight,cam)
    lastMap=game.board
    viewKey=key
  }
  return camera
}
const epoch=Date.now()-performance.now()
let trusted=false
function today(){
  const now=Date.now()
  // After a long absence quarantine rewards until a stable minute of foreground time.
  const verified=trusted||time>=60
  const day=clock(data,now,verified?epoch+performance.now():undefined)
  if(day){trusted=true;checkIn(data,day)}
  return day
}
function toast(text){
  const out=$('output')
  out.textContent=text;out.hidden=false
  clearTimeout(toastTimer)
  toastTimer=setTimeout(()=>out.hidden=true,1900)
}
function save(){
  if(game&&!replay)data.games[game.mode]=game
  try{commit(host.storage,data);return true}catch{toast(t('failed'));return false}
}
function button(id,label=id,extra=''){
  return '<button id="'+id+'" class="icon '+extra+'" aria-label="'+t(label)+'">'+icon(id==='close'?'close':label)+'</button>'
}
function action(id,label,cls='row'){
  return '<button id="'+id+'" class="'+cls+'">'+t(label)+(cls==='row'?icon('back'):'')+'</button>'
}
function logo(){
  return '<svg class="logo" viewBox="0 0 380 107" role="img" aria-label="'+t('title')+'"><defs><path id="arc" d="M16 85 Q190 48 364 85"/></defs>'+
    [[9,14,'#502d18'],[5,13,'#784422'],[0,10,'#a96634'],[2,4,'#683915'],[0,1,'#fff0c5']].map(([dy,w,color])=>
    '<text transform="translate(0 '+dy+')" stroke="'+color+'" stroke-width="'+w+'" fill="#fff1cb"><textPath href="#arc" textLength="347" lengthAdjust="spacingAndGlyphs">'+t('title')+'</textPath></text>').join('')+'</svg>'
}
function render(){
  document.documentElement.lang=data.lang
  guide=lesson(game,!data.guideDone||replay)
  main.dataset.guide=guide?.step||''
  main.classList.toggle('still',still())
  if(!game){
    const badges=['daily','atlas',...(host.hasRealMoneyShop()?['shop']:[])]
    main.innerHTML=logo()+button('gear','settings','cream gear')+'<nav><button class="primary" id="play">'+t('play',data.chapter)+'</button><div class="badges">'+badges.map(k=>
      '<button class="badge" id="'+k+'"><span>'+icon(k)+'</span>'+t(k)+'</button>').join('')+'</div></nav>'
  }else{
    const s=game,zen=s.mode==='zen'
    const q=s.quests[0]
    const hint=guide?.step===2&&!guide.turn&&ghost?t('guidePlace'):
      guide?t('guide'+guide.step):s.level===3&&!s.miracles?t('six'):
      s.active.some(e=>['rail','river'].includes(e))?t('route'):
      q?.kind==='exact'?t('exact',q.goal+' · '+t(q.type)):q?t('quest',t(q.type)):''
    main.innerHTML='<header class="cream">'+button('back')+
      '<span aria-label="'+t('score')+'">'+icon('score')+s.score+(zen?'':' / '+s.goal)+'</span><span aria-label="'+t('tiles')+'">'+icon('tiles')+(zen?'∞':s.tiles)+'</span>'+button('gear','settings')+
      '</header><div class="hint" aria-live="polite">'+hint+'</div>'+
      '<div class="steps" aria-hidden="true"><i></i><i></i><i></i></div>'+
      '<footer><div class="tray cream"><div class="stack"><canvas id="next"></canvas><canvas id="next2"></canvas></div>'+
      '<canvas id="tile" aria-label="'+t('rotate')+'"></canvas>'+button('rotate','rotate',guide?.turn?'pulse':'')+
      '</div>'+button('undo','undo','cream')+(s.tiles<=4&&!zen&&data.redraws?button('redraw','redraw','cream'):'')+'</footer>'+
      '<div id="preview" hidden><span id="points"></span><button id="confirm" aria-label="'+t('confirm')+'">✓</button></div>'+
      (guide?.step===1?hand:'')+
      (replay&&!guide?action('endGuide','back','cream finish-guide'):'')
    tray($('#tile'),s.active,s.biome)
    tray($('#next'),s.next,s.biome)
    tray($('#next2'),s.next2,s.biome)
    if(guide?.turn&&!ghost)ghost={...guide.target,suggested:true}
    showPreview(ghost)
    positionHelp()
    $('#undo').disabled=!game.history.length
  }
  modal(panel)
}
function showPreview(slot){
  ghost=slot
  const pill=$('#preview')
  if(!pill)return
  preview=null
  if(slot&&!slot.free){
    const check=placement(game.board,slot.q,slot.r,game.active)
    preview={...slot,valid:check.valid}
    $('#points').textContent=check.valid?'+'+check.points:''
    $('#confirm').hidden=!!slot.suggested||!!drag?.tile||!check.valid
    pill.dataset.slot=key(slot.q,slot.r)
    pill.dataset.valid=check.valid
    pill.hidden=!check.valid
    if(check.valid&&!still())pill.animate([{opacity:.6,marginTop:'5px'},{opacity:1,marginTop:'0'}],{duration:150})
  }else pill.hidden=true
  positionHelp()
}
function positionHelp(){
  if(!game)return
  const {project,z}=view()
  const hint=$('.hint')
  if(hint){
    hint.style.fontSize=''
    if(hint.scrollWidth>hint.clientWidth){
      hint.style.fontSize=(parseFloat(getComputedStyle(hint).fontSize)*hint.clientWidth/hint.scrollWidth-.1)+'px'
    }
  }
  const pointer=$('#hand')
  if(pointer&&guide?.target){
    pointer.toggleAttribute('hidden',!!ghost)
    const [x,y]=project(guide.target.q,guide.target.r),b=$('#tile').getBoundingClientRect()
    pointer.style.left=x+'px';pointer.style.top=y+'px'
    pointer.style.setProperty('--dx',b.x+b.width/2-x+'px')
    pointer.style.setProperty('--dy',b.y+b.height/2-y+'px')
  }
  if(preview?.valid){
    const [x,y]=project(preview.q,preview.r),pill=$('#preview')
    const half=pill.offsetWidth/2+4
    const clamp=u=>Math.max(half,Math.min(innerWidth-half,u))
    let left=clamp(x),top=y-z*42-26
    // Keep the confirmation control clear of the HUD and the quest it will finish.
    const ceiling=hint.getBoundingClientRect().bottom+26
    if(top<ceiling)top=y+z*42+26
    for(const badge of questBadges(game,view())){
      if(Math.abs(badge.y-top)>53||Math.abs(badge.x-left)>half+27)continue
      const side=clamp(badge.x+Math.sign(x-badge.x||1)*(half+27))
      if(Math.abs(side-badge.x)>=half+24)left=side
      else top=y+z*42+26
    }
    pill.style.left=left+'px'
    pill.style.top=Math.max(28,Math.min(innerHeight-30,top))+'px'
  }
}
function toggle(k){
  return '<button class="row" id="'+k+'" role="switch" aria-checked="'+settings[k]+'">'+t(k)+'<span class="switch"></span></button>'
}
function modal(name=''){
  panel=name
  overlay.hidden=!name
  main.inert=!!name
  if(!name){overlay.innerHTML='';return}
  let title=name,html='',corner=button('close','back')
  if(name==='settings'){
    html='<label>'+t('language')+'<select id="language">'+Object.entries(names).map(([k,v])=>
      '<option value="'+k+'" '+(data.lang===k?'selected':'')+'>'+v+'</option>').join('')+'</select></label>'+
      action('privacy','privacy')+Object.keys(settings).map(toggle).join('')+
      '<small>'+t('items',Object.keys(prices).length)+'</small>'+action('share','share')+
      action('replayGuide','replayGuide')+action('rate','rate')+action('feedback','feedback')+
      (host.hasRealMoneyShop()?action('restore','restore'):'')+
      (game?.mode==='chapter'&&!replay?action('reset','reset'):'')
  }else if(name==='shop'){
    html='<small>'+host.brand+'</small>'+products.map(k=>{
      const owned=k===products[0]&&data.full||k===products[1]&&data.sakura
      const price=prices[prefix+k]
      return '<button class="product" id="'+k+'" '+(!price||owned?'disabled':'')+'>'+t(k)+'<b>'+(owned?'✓':price?'':'…')+'</b></button>'
    }).join('')+(Object.keys(prices).length<4?'<small>'+t('unavailable')+'</small>'+action('retryStore','retry','primary'):'')+
      action('restore','restore')+action('privacy','privacy')
  }else if(name==='atlas'){
    html='<small>★ '+data.stars+'　·　'+t('redraw')+' × '+data.redraws+'</small>'+
      [...wonders,'gold'].map(w=>'<div class="row">'+t(w)+'<b>'+(data.receipts['atlas:'+w]?'★':'◇')+'</b></div>').join('')+
      action('chapters','chapters')+(host.cn?'':action('zen','zen'))+
      ((data.sakura||data.full)?action('skin','biome_sakura')+(data.skin?'✓':''):'')
  }else if(name==='chapters'){
    for(let i=0;i<4;i++){
      html+='<small>'+t('b'+i)+'</small><div class="grid">'
      for(let n=i*10+1;n<=i*10+10;n++)html+='<button data-level="'+n+'" '+(n>data.chapter?'disabled':'')+'>'+n+'</button>'
      html+='</div>'
    }
  }else if(name==='result'){
    const won=game.status==='won',daily=game.mode==='daily'
    title=game.status;corner=button('share')
    const final=daily&&!data.full||won&&game.chapter===40
    const ad=!won&&!data.full&&host.canWatch()&&adCount(data,today())<6
    html='<div>'+t('score')+' '+game.score+' · '+(won?'★★★':'★')+'</div>'+
      (ad?action('ad','ad',''):'')+'<div>'+action(final?'back':'continue',final?'home':won&&!daily?'next':'retry','primary')+'</div>'+
      action(final?'atlas':'back',final?'atlas':'home','')
  }
  overlay.innerHTML='<section class="panel '+name+'" role="dialog" aria-modal="true">'+corner+'<h2>'+t(title)+'</h2>'+html+'</section>'
  if(name==='shop')for(const k of products){
    const b=$('#'+k+' b')
    if(!b.textContent)b.textContent=prices[prefix+k]
  }
}
function openShop(){
  if(!host.hasRealMoneyShop())return
  modal('shop');host.send('products')
}
function start(mode,chapter=data.chapter,fresh=false){
  if(!data.full&&!host.cn&&(mode==='zen'||mode==='chapter'&&chapter>3))return openShop()
  const day=today()
  let old=data.games[mode]
  if(mode==='daily'){
    if(!day)return toast(t('clock'))
    if(old?.day!==day)old=null
    if(!data.full&&data.receipts['play:'+day]&&(!old||old.status!=='playing'||fresh))return toast(t('tomorrow'))
    claim(data,'play:'+day,()=>{})
  }
  if(mode==='chapter'&&old?.chapter!==chapter)old=null
  const resume=!fresh&&old&&old.status==='playing'
  game=resume?old:newGame({mode,chapter:mode==='chapter'?chapter:1,day:mode==='daily'?day:undefined,biome:data.skin&&mode!=='daily'?4:undefined})
  sound.setBiome(game.biome)
  Object.assign(cam,{x:0,y:0,zoom:1})
  ghost=fx=null;panel='';locked=0;save();render()
}
function replayGuide(){
  // A practice run has its own board. It cannot overwrite a saved game or grant rewards.
  if(!replay)replay={game,cam:{...cam}}
  game=newGame()
  sound.setBiome(game.biome)
  Object.assign(cam,{x:0,y:0,zoom:1})
  panel='';locked=0;ghost=fx=null;render()
}
function leave(){
  if(replay){
    game=replay.game
    Object.assign(cam,replay.cam)
    replay=null;panel='';ghost=fx=null;locked=0
    sound.setBiome(game?.biome??0)
    render()
    return
  }
  save();game=fx=ghost=lastMap=null;panel='';sound.setBiome(0);render()
}
function burst(p,tier,label='',kind=''){
  fx={...p,id:key(p.q,p.r),start:time,age:0,tier,label,dim:settings.flash||still(),still:still()}
  sound.play(tier,kind)
}
function act(action){
  if(!game||time<locked||replay&&game.index>=3&&action.type!=='UNDO')return
  const result=apply(game,action)
  if(game===result.state)return
  game=result.state
  if(action.type!=='ROTATE')ghost=null
  if(action.type==='ROTATE'&&ghost)ghost.suggested=false
  const events=result.events
  if(action.type==='PLACE'){
    const miracle=events.some(e=>e.type==='GOLDEN_MIRACLE'),wonder=events.find(e=>e.type==='WONDER')
    const closed=events.filter(e=>e.type==='CLUSTER_CLOSED')
    const completed=events.filter(e=>e.type==='QUEST_COMPLETE')
    const expired=events.some(e=>e.type==='QUEST_EXPIRED')
    const bonus=[...closed,...completed].reduce((n,e)=>n+e.bonus,0)
    const tier=miracle||wonder||game.status==='won'?2:closed.length||events[0].hits>=3?1:0
    const label=miracle?'+120|'+t('gold'):wonder?t(wonder.wonder)+'|'+t('bonus',bonus):
      closed.length?t('closed')+'|+'+50*closed.length+' · '+t('bonus',bonus):'+'+events[0].points
    if(wonder)sound.play(1)
    if(expired)toast(t('expired'))
    if(closed.length&&wonder)toast(t('closed')+' +'+50*closed.length)
    burst(wonder?game.board[wonder.site]:action,tier,label)
    if(wonder)fx.wonder=true
    locked=time+(tier===2?.36:.19)
    if(game.starter&&game.index>=3)data.guideDone=true
    if(!replay)collect(data,game)
    if(game.status==='won'&&data.last-data.installed>=259200000&&data.last-data.reviewed>=2592000000&&!host.cn){
      if(host.send('review'))data.reviewed=data.last
    }
  }else{fx=null;sound.play()}
  save();render()
  if(action.type==='ROTATE'&&!still())$('#tile').animate([{transform:'rotate(-60deg)'},{transform:'rotate(4deg)'},{transform:'rotate(0)'}],{duration:235})
}
document.addEventListener('change',e=>{
  if(e.target.id==='language'){data.lang=e.target.value;save();render()}
})
document.addEventListener('click',async e=>{
  const b=e.target.closest('button')
  if(!b)return
  const id=b.id
  if(b.dataset.level)return start('chapter',Number(b.dataset.level))
  if(Object.hasOwn(settings,id)){
    settings[id]=!settings[id];save();sound.update();main.classList.toggle('still',still())
    b.setAttribute('aria-checked',settings[id]);return
  }
  if(products.includes(id))return host.send('buy',prefix+id)
  switch(id){
    case 'play':return start('chapter')
    case 'zen':case 'daily':return start(id)
    case 'atlas':case 'chapters':return modal(id)
    case 'skin':data.skin=!data.skin;save();return modal('atlas')
    case 'shop':case 'retryStore':return openShop()
    case 'gear':return modal('settings')
    case 'close':return modal(game&&game.status!=='playing'?'result':'')
    case 'back':case 'endGuide':return leave()
    case 'replayGuide':return replayGuide()
    case 'confirm':if(preview?.valid)act({type:'PLACE',q:preview.q,r:preview.r});return
    case 'rotate':return act({type:'ROTATE'})
    case 'undo':return act({type:'UNDO'})
    case 'redraw':if(data.redraws&&time>=locked){data.redraws--;act({type:'REDRAW'})}return
    case 'reset':return start('chapter',game.chapter,true)
    case 'continue':return start(game.mode,game.chapter+(game.status==='won'?1:0),true)
    case 'privacy':return host.external('https://256btc.com/privacy/meadowhex/?lang='+encodeURIComponent(data.lang))
    case 'feedback':return host.external(host.feedbackURL)
    case 'rate':return host.reviewURL?host.external(host.reviewURL):toast(t('unavailable'))
    case 'restore':if(!host.send('restore'))toast(t('unavailable'));return
    case 'share':{
      const village=game||data.games.chapter||newGame({mode:'chapter',chapter:data.chapter})
      try{await host.share(postcard(village,t))}
      catch(error){if(error.name!=='AbortError')toast(t('failed'))}
      return
    }
    case 'ad':{
      b.disabled=true
      const before=game,day=today(),id=crypto.randomUUID?.()||String(Date.now())
      const done=await host.watchRewardedAd()
      b.disabled=false
      if(before===game&&day===today()){
        game=rescue(data,game,day,id,done)
        if(game!==before){panel='';save();render();sound.play(1)}
      }
    }
  }
})
window.meadowReceive=({type,items,sku,transaction})=>{
  if(type==='products'){
    prices=Object.fromEntries(Object.entries(items||{}).filter(([k,v])=>products.some(p=>prefix+p===k)&&typeof v==='string'&&v))
    if(panel==='shop'||panel==='settings')modal(panel)
  }else if(type==='grant'&&sku?.startsWith(prefix)&&transaction&&products.includes(sku.slice(prefix.length))){
    const added=grantPurchase(data,sku.slice(prefix.length),transaction)
    if(save()){host.send('finish',transaction);if(added){toast(t('saved'));render()}}
  }else if(type==='back'){if(panel&&panel!=='result')modal();else if(game)leave()}
  else if(type==='error')toast(t('failed'))
}

const pointers=new Map()
let drag,span=0
const distance=()=>{const [a,b]=[...pointers.values()];return Math.hypot(a.x-b.x,a.y-b.y)}
function zoom(n){
  cam.zoom=Math.max(.55,Math.min(3.5,n))
  positionHelp()
}
function dropSlot(x,y){
  return y<document.querySelector('footer').getBoundingClientRect().top?closest(game,view(),x,y):null
}
document.addEventListener('pointerdown',e=>{
  if(!game||panel||game.status!=='playing'||e.target.closest('button')||time<locked)return
  const x=e.clientX,y=e.clientY
  pointers.set(e.pointerId,{x,y})
  if(pointers.size===2){span=distance();drag=null;showPreview(null);return}
  if(pointers.size>2)return
  drag={x,y,tile:!!e.target.closest('.tray')}
  e.target.setPointerCapture?.(e.pointerId)
})
document.addEventListener('pointermove',e=>{
  const p=pointers.get(e.pointerId)
  if(!p||!game)return
  const x=e.clientX,y=e.clientY
  pointers.set(e.pointerId,{x,y})
  if(pointers.size===2){
    const next=distance()
    if(span)zoom(cam.zoom*next/span)
    span=next;return
  }
  if(!drag)return
  if(Math.hypot(x-drag.x,y-drag.y)>7)drag.moved=true
  if(!drag.moved)return
  if(drag.tile){
    const next=dropSlot(x,y)
    if(next&&next.q===ghost?.q&&next.r===ghost?.r&&!ghost.suggested)return
    if(next)sound.play()
    showPreview(next||{free:true,x,y})
  }else{
    cam.x+=x-p.x;cam.y+=y-p.y
    positionHelp()
  }
})
document.addEventListener('pointercancel',e=>{
  pointers.delete(e.pointerId);drag=null;showPreview(null)
})
document.addEventListener('pointerup',e=>{
  if(!pointers.delete(e.pointerId))return
  const from=drag
  drag=null
  if(!from||!game||panel)return
  const x=e.clientX,y=e.clientY
  if(from.moved||Math.hypot(x-from.x,y-from.y)>7){
    if(from.tile){
      const slot=dropSlot(x,y)
      showPreview(null)
      if(slot)act({type:'PLACE',...slot})
    }
    return
  }
  if(from.tile){act({type:'ROTATE'});return}
  const slot=tappedSlot(game,view(),x,y)
  if(slot){
    if(preview?.valid&&!preview.suggested&&slot.q===preview.q&&slot.r===preview.r){
      act({type:'PLACE',...slot})
    }else{
      sound.play()
      showPreview(slot)
    }
    return
  }
  showPreview(null)
  const p=closest(game,view(),x,y,false)
  if(p){
    const id=key(p.q,p.r),kind=game.landmarks[id]||game.board[id].edges.find(k=>['rail','river'].includes(k))
    if(kind)burst(p,1,'',kind==='rail'?'steam_station':kind)
  }
})
canvas.addEventListener('wheel',e=>{if(game&&!panel)zoom(cam.zoom*Math.exp(-e.deltaY*.0015))},{passive:true})
function resize(){
  host.capsule()
  const d=Math.min(devicePixelRatio,2.5)
  canvas.width=innerWidth*d;canvas.height=innerHeight*d
  ctx.setTransform(d,0,0,d,0,0)
  positionHelp()
}
function frame(ms){
  requestAnimationFrame(frame)
  if(document.hidden||ms-last<1000/61)return
  time+=Math.min(.1,(ms-last)/1000);last=ms
  const t=still()?0:time
  if(!game)home(ctx,innerWidth,innerHeight,t)
  else{
    if(fx)fx.age=time-fx.start
    ctx.save()
    if(fx?.tier===2&&!fx.still&&fx.age<.22)ctx.translate(Math.sin(fx.age*90)*1.6,0)
    board(ctx,innerWidth,innerHeight,game,view(),t,ghost,fx,guide)
    ctx.restore()
    if(!panel&&game.status!=='playing'&&(!fx||fx.age>.92))modal('result')
  }
}
reduced.addEventListener('change',()=>main.classList.toggle('still',still()))
addEventListener('resize',resize)
canvas.addEventListener('contextlost',e=>e.preventDefault())
canvas.addEventListener('contextrestored',resize)
document.addEventListener('visibilitychange',()=>{
  pointers.clear();drag=null;showPreview(null)
  if(document.hidden)save()
  else{today();resize();last=performance.now()}
})
today();save();resize();render()
requestAnimationFrame(ms=>{frame(ms+20);host.send('ready');if(host.hasRealMoneyShop())host.send('products')})
