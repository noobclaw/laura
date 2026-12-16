import {puzzle,scope,clues,nextStep,I,G} from '../core/logic.js'
import {apply,start,conflicts} from '../core/engine.js'
import {read,commit,tick,checkIn,dayKey,win,products,purchase,reward,adsToday} from '../core/save.js'
import {languages,describe} from './i18n.js'
import {desk,wax,portrait,icon} from '../render/art.js'
import {audio} from '../audio/feedback.js'
import {clock,dossier} from '../render/share.js'
import {cn,safeArea,store,send,external,share,video} from './platform.js'
const $=s=>document.querySelector(s),app=$('#app')
const data=read(store),cfg=data.settings
const preferred=navigator.language
const defaultLang=/^zh-(TW|HK|Hant)/.test(preferred)?'zh-Hant':/^zh/.test(preferred)?'zh-Hans':preferred.split('-')[0]==='pt'?'pt-BR':preferred.split('-')[0]
let lang=Object.hasOwn(languages,cfg.lang)?cfg.lang:cn?'zh-Hans':languages[defaultLang]?defaultLang:'en',t=languages[lang]
let game=null,modal='',target=0,pencil=false,focus=0,coach=null,prices={},tab=0,pending='',toastTimer
let last=performance.now(),zoom=1
let wallStart=Date.now(),monoStart=performance.now(),checkingTime=false
const owned=n=>cn||data.owned[products[n].id]
const practice=()=>game?.p.key==='practice'
const solved=()=>Object.keys(game.board.marks).length
const complete=()=>game&&solved()===game.p.cells.length
const escapeText=s=>String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
const button=(key,html=icon(key),attr='')=>`<button data-a="${key}" aria-label="${t[key]||html.replace(/<[^>]+>/g,'')}" ${attr}>${html}</button>`
const row=(key,value='›')=>button(key,`<span>${t[key]}</span><span>${value}</span>`,'class="row"')
const primary=k=>button(k,t[k],'class="primary"')
const title=k=>`<h2>${t[k]}</h2>`
const seasons=['free','train','harbor','museum']
function persist(){
  if(game&&!practice()){
    const {p,wallet,...rest}=game
    data.wallet=wallet
    data.active=complete()?null:{key:p.key,...rest}
  }
  commit(store,data)
}
function syncDate(){
  const drift=Math.abs((Date.now()-wallStart)-(performance.now()-monoStart))
  if(drift<300000&&tick(data))return
  if(checkingTime)return
  checkingTime=true
  setTimeout(()=>checkingTime=false,60000)
  // A large wall-clock discontinuity requires independent time.
  if(!send('time')){
    fetch('https://256btc.com/privacy/cluegrid/',{method:'HEAD',cache:'no-store'}).then(r=>{
      const ms=Date.parse(r.headers.get('Date'))
      if(Number.isFinite(ms)&&r.ok)receive({type:'time',ms})
    }).catch(()=>{})
  }
}
function toast(msg){
  clearTimeout(toastTimer)
  $('#toast').textContent=msg
  toastTimer=setTimeout(()=>$('#toast').textContent='',1850)
}
function home(){
  const day=dayKey(data),caseNo=Math.floor(Date.parse(day)/86400000)%1000
  const badges=['archive','calendar',...(cn?[]:['shop'])]
  const resume=data.active?.key
  return `<section class="screen home">
    <header class="spread">${button('guide','<span>?</span>','class="guide"')}${button('settings')}</header>
    <section class="hero">${desk}
      <div class="brand"><h1>ClueGrid</h1><div class="ornament">❦</div></div>
      <div class="file"><div class="paper"><div class="frame">
      <h2>${resume&&resume!==day?t.archive:t.today}</h2><strong>${resume&&resume!==day?resume.replace('free',t.free).replace('archive',t.archive):'#'+caseNo+' · '+t[seasons[1+caseNo%3]]}</strong>
      <small>${day}　${data.wins[day]?'✓':t.daily}</small>
      </div>${wax}</div></div>${primary('solve')}
    </section><nav>${badges.map(k=>button(k,icon(k)+t[k])).join('')}</nav></section>`
}
function board(){
  const {p,board:{marks,notes},past,future,strikes,wallet}=game
  const active=clues(p,marks),n=solved(),step=Math.min(3,n+1)
  focus=Math.max(0,Math.min(focus,active.length-1))
  const shown=coach?.proof||[active[focus]],refs=shown.flatMap(a=>scope(p,a))
  const bad=conflicts(p,game.board)
  const cells=p.cells.map(c=>{
    const i=c.id,v=marks[i],note=notes[i]
    const cls=['cell',v?'marked':'',refs.includes(i)?'gold':'',coach?.id===i?'focus':'',bad.includes(i)?'bad':''].join(' ')
    return `<button class="${cls}" data-a="cell" data-id="${i}"><span class="picture">${portrait(c)}</span><b>${c.name}</b><small>${t[c.role]}</small>
    ${v?`<span class="stamp ${v}">${t[v]}</span>`:note?`<span class="note ${note}">${note===I?'✓':'×'}</span>`:''}</button>`
  }).join('')
  const tools=(practice()?['pencil','hint','check']:['pencil','hint','check','reveal','shield']).map((k,i)=>{
    const key=k+'s',on=k==='shield'&&game.shield||k==='pencil'&&pencil
    const label=k==='shield'?('♥'.repeat(strikes)):t[k]
    return button(k,icon(k)+label+(i&&!practice()?`<sup>${wallet[key]}</sup>`:''),on?'class="selected"':'')
  }).join('')
  return `<section class="screen play">
  <header>${button('back')}<div class="progress"><div class="spread"><b>${n} / ${p.cells.length}</b><small>${icon('time')}<span id="time">${clock(game.elapsed)}</span></small></div>
  <div class="track" role="progressbar" aria-valuenow="${n}" aria-valuemax="${p.cells.length}"><div style="width:${100*n/p.cells.length}%"></div></div></div>
  ${button('undo',icon('undo'),past.length?'':'disabled')}${button('redo',icon('redo'),future.length?'':'disabled')}${button('settings')}</header>
  ${practice()?`<b class="practice">${step} / 3　${t['step'+step]}</b>`:''}
  <div class="field"><div class="grid ${p.cols===3?'small':''}" style="--cols:${p.cols};--rows:${p.rows}">${cells}</div></div>
  <div class="tray paper"><div class="clue">${button('prev','‹')}
  <button class="text" data-a="clue"><small>${coach?t.hint+' · '+p.cells[coach.id].name:`◆　${focus+1} / ${active.length}　◆`}</small>
  ${shown.map(a=>describe(p,a,lang)).join(' + ')}
  ${Object.keys(notes).length?buttonClear():''}</button>${button('next','›')}</div>
  <div class="tools">${tools}</div></div></section>`
}
function buttonClear(){return `<span class="clear" data-a="revert">↶ ${t.revert}</span>`}
function settings(){
  return title('settings')+`<label class="row">${t.lang}<select id="lang">${Object.entries(languages).map(([v,obj])=>`<option value="${v}" ${v===lang?'selected':''}>${obj.language}</option>`).join('')}</select></label>`+
    row('privacy')+['sound','music','haptics','dark','motion','flash'].map(k=>`<label class="row">${t[k]}<input type="checkbox" data-setting="${k}" ${cfg[k]?'checked':''}></label>`).join('')+
    (cn?'':button('shop',t.store+': '+Object.keys(prices).length+' '+t.items,'class="row"'))+
    row('share',icon('share'))+row('rate')+row('feedback')+(cn?'':row('restore'))
}
function shop(){
  const offline=products.some(s=>!prices[s.id])
  return title('shop')+`<div class="banner">${t.banner}</div>`+
   (offline?`<div class="spread offline">${t.offline}${button('retry',t.retry)}</div>`:'')+
   products.map(({id,grant},i)=>{
    const details=i===1?t.archiveInfo:i===2?t.dark:Object.entries(grant).filter(([,v])=>v).map(([k,v])=>v+' '+t[k]).join(' · ')
    const price=data.owned[id]?t.owned:escapeText(prices[id]||'…')
    return `<button data-a="buy" data-id="${i}" class="row product ${!i&&!data.owned[id]?'featured':''}" ${data.owned[id]||!prices[id]?'disabled':''}><span><b>${t[id.split('.').at(-1)]}</b><small>${details}</small></span><strong>${price}</strong></button>`
   }).join('')+row('restore')+row('privacy')
}
function archive(){
  const buttons=seasons.map((k,i)=>button('tab',(i&&!owned(1)?'◆ ':'')+t[k],`data-id="${i}" class="tab ${i===tab?'selected':''}"`)).join('')
  const files=Array.from({length:tab?100:30},(_,i)=>{
    const n=tab?(tab-1)*100+i+1:i+1,key=(tab?'archive-':'free-')+n
    const size=tab?25:10,part=Math.floor(i/size)
    const chapter=tab?t[seasons[tab]+part]:t[['teach','test','combine'][part]]
    const show=!tab||part===0||Array.from({length:size},(_,j)=>data.wins['archive-'+(n-size+j)]).every(Boolean)
    const heading=i%size?'':`<div class="chapter">${tab?'★'.repeat(part+1):['Ⅰ','Ⅱ','Ⅲ'][part]} · ${show?chapter:'◇◇◇'}</div>`
    return heading+button('file',n+(data.wins[key]?' ✓':''),`class="${data.wins[key]?'won':''}" data-key="${key}"`)
  }).join('')
  return title('archive')+`<div class="flex" style="flex-wrap:wrap">${buttons}</div><div class="files">${files}</div>`
}
function content(){
  switch(modal){
    case 'settings':return settings()
    case 'guide':return title('guide')+`<p class="banner">${t.goal}</p>`+
      ['read','stamp','boost'].map((k,i)=>`<div class="row rule">${icon(['check','pencil','hint'][i])}<span>${t[k]}</span></div>`).join('')+primary('practice')
    case 'choice':{
      const c=game.p.cells[target]
      return portrait(c)+`<b>${c.name} · ${t[c.role]}</b><p>“${t['q'+target]}”</p>
      <div class="flex">${[I,G].map(k=>button(k,(pencil?'✎ ':'')+t[k],`class="verdict ${k}"`)).join('')}</div>`+
      button('pencil','✎ '+t.pencil,`class="mode ${pencil?'selected':''}"`)
    }
    case 'shop':return shop()
    case 'out':return title('out')+button('rescue',`+ ${t.rescue} · +3 ${t.strikes} (${game.wallet.shields})`,'class="primary"')+row('retry')+row('home')
    case 'video':return title('video')+button('watch',t.video+' · +1 '+t[pending],'class="primary"')
    case 'result':return button('share',icon('share'),'class="corner"')+title('closed')+
      `<div class="matrix" style="grid-template-columns:repeat(${game.p.cols},auto)">${game.p.cells.map(c=>`<i class="${game.board.marks[c.id]}"></i>`).join('')}</div>
      <b>${clock(game.elapsed)} ${game.errors?'':' · ✦ '+t.clean}</b>`+primary('home')
    case 'archive':return archive()
    case 'calendar':return title('calendar')+`<label class="row">${t.daily}<input id="date" type="date" value="${dayKey(data)}" max="${dayKey(data)}"></label>`+button('openDay',t.solve,'class="primary"')
    default:return ''
  }
}
function draw(){
  t=languages[lang]
  document.documentElement.lang=lang
  document.documentElement.classList.toggle('night',!!cfg.dark)
  const x=['out','result'].includes(modal)?'':button('close',icon('close'),'class="dismiss"')
  app.innerHTML=(game?board():home())+(modal?`<div class="veil"><section class="modal paper ${modal}" role="dialog" aria-modal="true">${x}${content()}</section></div>`:'')
  $('.screen').inert=!!modal
  if(game){
    for(const el of app.querySelectorAll('.stamp,.cell small,.tools button')){
      let size=parseFloat(getComputedStyle(el).fontSize)
      while(el.scrollWidth>el.clientWidth+1&&size>8)el.style.fontSize=--size+'px'
    }
  }
}
function openCase(key,reset=false){
  const saved=data.active
  const p=puzzle(key)
  game=start(p,data.wallet)
  if(!reset&&saved?.key===key)Object.assign(game,saved)
  modal=game.strikes?'':'out';coach=null;pencil=false
  focus=Math.max(0,clues(p,game.board.marks).length-1)
  if(!solved())focus=0
  last=performance.now()
  persist();draw()
}
function leave(){
  persist();game=null;modal='';coach=null
  data.trained=true
  syncDate();persist();draw()
}
function animate(kind,id){
  const small=cfg.motion||cfg.flash||matchMedia('(prefers-reduced-motion: reduce)').matches
  const cell=$('[data-id="'+id+'"].cell')
  if(small)return
  if(kind==='mistake'||kind==='unproven'||kind==='saved'){
    cell?.animate([{translate:'-4px'},{translate:'4px'},{translate:'0'}],{duration:165,iterations:2})
    return
  }
  if(kind==='coach'||kind==='paper'){
    app.querySelectorAll('.gold').forEach((el,i)=>el.animate([{boxShadow:'0 0 18px #ea9a07'},{boxShadow:'0 0 3px #eaa413'}],{duration:600,delay:i*65}))
    return
  }
  const large=kind!=='stamp',r=(cell||app).getBoundingClientRect(),base=app.getBoundingClientRect()
  if(!large){
    const stamp=cell?.querySelector('.stamp')
    stamp?.animate([{scale:'2.2',opacity:0},{scale:'.94',offset:.55},{scale:'.94',offset:.72},{scale:'1'}],{duration:205})
  }else{
    app.animate([{translate:'0 -2px'},{translate:'0 2px'},{translate:'0'}],180)
    const seal=document.createElement('b');seal.className='medal'
    seal.textContent=kind==='closed'?t.closed:'✦　+5　✦'
    $('#fx').append(seal)
    seal.animate([{scale:'2.5',opacity:0},{scale:'.94',opacity:1,offset:.26},{scale:'1',opacity:1,offset:.8},{opacity:0}],750).onfinish=()=>seal.remove()
  }
  for(let i=0;i<(large?36:10);i++){
    const e=document.createElement('i'),a=i*2.4
    Object.assign(e.style,{left:r.x-base.x+r.width/2+'px',top:r.y-base.y+r.height/2+'px',
      background:large?['#d09827','#a93323','#e9bf53'][i%3]:game.board.marks[id]===G?'#b12e22':'#236e54',height:large?'14px':'5px'})
    $('#fx').append(e)
    const x=Math.cos(a)*(large?215:50),y=Math.sin(a)*(large?270:45)
    e.animate([{}, {transform:`translate(${x}px,${y}px) rotate(130deg)`,offset:.6},{transform:`translate(${x*1.2}px,${y+70}px) rotate(270deg)`,opacity:0}],large?990:470).onfinish=()=>e.remove()
  }
}

function action(type,id,truth){
  const result=apply(game,{type,id,truth})
  game=result.state;coach=null;modal=''
  for(const e of result.events){
    switch(e.kind){
      case 'coach':coach=e;break
      case 'empty':
        pending=e.key
        if(cn&&adsToday(data)>=6){toast(t.cap);modal=game.strikes?'':'out'}
        else modal=cn?'video':'shop'
        break
      case 'stamp':
        focus=clues(game.p,game.board.marks).length-1
        if(cfg.haptics&&!send('haptic'))navigator.vibrate?.(14)
        break
      case 'out':modal='out';break
      case 'closed':
        if(!practice()){
          data.wallet=game.wallet
          checkIn(data)
          if(win(data,game))send('review')
        }
        modal='result';break
      case 'line':case 'rescued':break
      case 'paper':
        if(type==='undo'||type==='redo')focus=Math.max(0,clues(game.p,game.board.marks).length-1)
        break
      case 'mistake':if(!practice())data.xp++;toast(t.mistake);break
      default:toast(t[e.kind])
    }
  }
  persist();draw()
  for(const e of result.events){
    if(['paper','stamp','line','closed','coach','mistake','unproven','saved'].includes(e.kind)){
      audio(cfg,e.kind);animate(e.kind,e.id)
    }
  }
}

function catalog(){
  prices={}
  send('catalog',{ids:products.map(p=>p.id)})
}
function receive(msg){
  if(msg.type==='prices'){
    prices=Object.fromEntries(products.filter(p=>typeof msg.prices?.[p.id]==='string'&&msg.prices[p.id]).map(p=>[p.id,msg.prices[p.id]]))
  }else if(msg.type==='grant'){
    if(cn||!products.some(p=>p.id===msg.id)||!msg.token)return
    purchase(data,msg.id,msg.token)
    if(game&&!practice())game.wallet=data.wallet
    persist()
    send('finish',{token:msg.token})
  }else if(msg.type==='time'&&Number.isSafeInteger(msg.ms)){
    tick(data,msg.ms,true);checkingTime=false;persist()
  }else if(msg.type==='error')toast(t.offline)
  else if(msg.type==='pause'||msg.type==='resume'){lifecycle(msg.type==='pause');return}
  draw()
}
window.clueReceive=receive
function close(){
  modal=game&&!game.strikes?'out':complete()?'result':''
  draw()
}
app.addEventListener('click',ev=>{
  const el=ev.target.closest('[data-a]')
  if(!el)return
  const {a,id,key}=el.dataset
  audio(cfg,'paper')
  switch(a){
    case 'back':case 'home':return leave()
    case 'close':return close()
    case 'practice':return openCase('practice')
    case 'solve':return openCase(data.active?.key||dayKey(data))
    case 'openDay':{
      const day=$('#date').value
      if(!day||day>dayKey(data))return
      if(day!==dayKey(data)&&!owned(1))modal='shop'
      else return openCase(day)
      break
    }
    case 'file':return openCase(key)
    case 'tab':if(+id&&!owned(1))modal='shop';else tab=+id;break
    case 'cell':
      target=+id
      if(game.board.marks[target]){
        toast(t['q'+id])
        coach=null
        focus=clues(game.p,game.board.marks).indexOf(game.p.cells[target].clueAST)
      }else modal='choice'
      break
    case I:case G:return action(pencil?'pencil':'mark',target,a)
    case 'pencil':pencil=!pencil;break
    case 'prev':case 'next':case 'clue':{
      const length=clues(game.p,game.board.marks).length
      coach=null;focus=(focus+length+(a==='prev'?-1:1))%length
      draw();animate('paper');return
    }
    case 'shield':case 'rescue':case 'hint':case 'check':case 'undo':case 'redo':case 'revert':case 'reveal':return action(a)
    case 'retry':if(modal==='out')return openCase(game.p.key,true)
      catalog();break
    case 'buy':send('buy',{id:products[id].id});return
    case 'watch':{
      const grant=pending
      video(ok=>{
        if(ok&&reward(data,grant)){
          if(game&&!practice())game.wallet=data.wallet
          persist()
          if(!game?.strikes&&game&&grant==='shields')return action('rescue')
        }else if(!ok)toast(t.offline)
        close()
      })
      return
    }
    case 'share':return share(dossier(complete()?game:null,t))
    case 'privacy':return external('https://256btc.com/privacy/cluegrid/?lang='+lang)
    case 'feedback':return external('mailto:'+CONFIG.feedback+'?subject=ClueGrid')
    case 'rate':return external(CONFIG.rate)
    case 'restore':if(!send('restore'))toast(t.offline);return
    case 'settings':case 'guide':case 'shop':case 'calendar':case 'archive':modal=a;break
  }
  draw()
})
app.addEventListener('change',e=>{
  const input=e.target,k=input.dataset.setting
  if(input.id==='lang')cfg.lang=lang=input.value
  else if(k){
    if(k==='dark'&&!owned(2)){modal='shop';draw();return}
    cfg[k]=input.checked
    audio(cfg)
  }else return
  persist();draw()
})
let press,pinch
app.addEventListener('pointerdown',e=>{
  const b=e.target.closest('.cell')
  if(!b)return
  clearTimeout(press)
  press=setTimeout(()=>{pencil=!pencil;draw();toast(t.pencil+(pencil?' ✓':' ×'))},550)
})
for(const k of ['pointerup','pointercancel','pointermove'])app.addEventListener(k,()=>clearTimeout(press))
app.addEventListener('contextmenu',e=>e.preventDefault())
const distance=e=>Math.hypot(e.touches[0].clientX-e.touches[1].clientX,e.touches[0].clientY-e.touches[1].clientY)
app.addEventListener('touchstart',e=>{
  if(e.touches.length!==2||!e.target.closest('.field'))return
  clearTimeout(press)
  const r=$('.grid').getBoundingClientRect()
  pinch=distance(e)
  $('.grid').style.transformOrigin=`${e.touches[0].clientX-r.left}px ${e.touches[0].clientY-r.top}px`
},{passive:true})
app.addEventListener('touchmove',e=>{
  if(pinch&&e.touches.length===2){
    e.preventDefault();zoom=Math.min(2,Math.max(1,distance(e)/pinch))
    $('.grid').style.scale=zoom
  }
},{passive:false})
app.addEventListener('touchend',()=>{pinch=0;if($('.grid'))$('.grid').style.scale=1})
let paused=false
function advance(){
  const now=performance.now()
  if(game&&!modal&&!paused){
    game.elapsed+=now-last
    if($('#time'))$('#time').textContent=clock(game.elapsed)
  }
  last=now
}
function lifecycle(hidden){
  advance();paused=hidden
  audio(cfg,undefined,paused)
  if(!paused)syncDate()
  persist()
  if(!game&&!modal)draw()
}
document.addEventListener('visibilitychange',()=>lifecycle(document.hidden))
window.addEventListener('pagehide',persist)
window.addEventListener('resize',safeArea)
setInterval(advance,500)
setInterval(()=>{if(!paused){const day=dayKey(data);syncDate();persist();if(!game&&day!==dayKey(data))draw()}},60000)
safeArea()
syncDate()
if(!data.trained)openCase('practice')
else {persist();draw()}
// Let WebKit paint the first board or desk before acknowledging this launch.
requestAnimationFrame(()=>requestAnimationFrame(()=>{
  const screen=app.querySelector('.screen')
  if(!screen?.offsetHeight||!document.querySelector('link[href="style.css"]')?.sheet){
    console.error('ClueGrid initial layout or stylesheet missing')
    return
  }
  document.documentElement.dataset.cluegridReady='1'
  window.webkit?.messageHandlers?.clue?.postMessage({type:'ready'})
}))
if(!cn)catalog()
