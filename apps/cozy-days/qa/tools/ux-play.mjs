import { createRequire } from 'node:module';
import { readFile } from 'node:fs/promises';
const R='/home/claude/laura/apps/cozy-days/';
const { SortingSession } = await import(R+'src/session.js');
const { applyAmericanArt } = await import(R+'src/art.js');
const { balanceStage, CAMPAIGN_EDITION } = await import(R+'src/campaign.js');
const require = createRequire('/opt/npm-tools/node_modules/');
const { chromium } = require('playwright');
const OUT='/tmp/ux/'; const KEY='sorting-playthrough-v1';
const b = await chromium.launch({ executablePath: '/usr/bin/google-chrome', args: ['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader'] });
const ctx = await b.newContext({ viewport:{width:390,height:844}, deviceScaleFactor:2, locale:'zh-TW', hasTouch:true, isMobile:true });
const p = await ctx.newPage(); const errs=[]; p.on('pageerror',e=>errs.push(String(e).slice(0,150))); p.on('console',m=>{if(m.type()==='error')errs.push(m.text().slice(0,150))});
const w=ms=>new Promise(r=>setTimeout(r,ms)); const shot=n=>p.screenshot({path:OUT+n+'.jpg',type:'jpeg',quality:60});
const log=(...a)=>console.log(...a);
const modal=()=>p.evaluate(()=>document.querySelector('#modal')?.open?document.querySelector('#modal-content').innerText.replace(/\s+/g,' ').slice(0,260):(document.querySelector('.result')?.innerText.replace(/\s+/g,' ').slice(0,260)??null));
const payload=async n=>applyAmericanArt(balanceStage(JSON.parse(await readFile(R+`data/stage-${String(n).padStart(3,'0')}.json`,'utf8')),n,CAMPAIGN_EDITION));
async function play(n,{mode='good',max=400,shots=[]}={}){
  await p.focus('#play-board'); const pl=await payload(n); const r=new SortingSession(pl.stage,pl.forms,{}); let focus=null,picks=0;
  while(r.inspect().phase==='live'&&picks<max){
    const st=r.inspect(); const ch=st.board.filter(id=>!r.isObstructed(id));
    const nd=new Set(st.bays.filter(x=>x.available&&x.group!==-1&&x.filled<x.required).map(x=>x.group));
    const good=[...ch].reverse().find(id=>nd.has(r.tokenInfo(id).group));
    const tg = mode==='bad' ? (ch.find(id=>!nd.has(r.tokenInfo(id).group)) ?? ch[0]) : (good ?? ch[ch.length-1]);
    let idx=ch.indexOf(focus); if(idx<0){await p.keyboard.press('ArrowRight');idx=0;}
    while(idx!==ch.indexOf(tg)){await p.keyboard.press('ArrowRight');idx=(idx+1)%ch.length;}
    const left=st.board.length; await p.keyboard.press('Enter'); focus=tg; r.dispatch({kind:'collect',tokenId:tg}); picks++;
    await p.waitForFunction(k=>{const m=document.querySelector('#content')?.innerText.match(/剩餘\s*(\d+)/);return !m||Number(m[1])<k||document.querySelector('#modal')?.open||document.querySelector('.result');},left,{timeout:6000}).catch(()=>{});
    if(shots.includes(picks)) await shot(`s${n}-pick${picks}`);
  }
  return {phase:r.inspect().phase,picks};
}
await p.goto('http://127.0.0.1:18771/index.html?shell=app'); await w(3500);
await p.tap('.play-button'); await p.waitForSelector('#play-board'); await w(3000);
log('s1', await play(1)); await w(600); await shot('v1-a'); await w(2500); await shot('v1-b'); log('victory', await modal());
// set frontier 21
const save=JSON.parse(await p.evaluate(k=>localStorage.getItem(k),KEY));
const find=o=>{if(o&&typeof o==='object'){if('frontier'in o&&'cursor'in o)return o;for(const v of Object.values(o)){const f=find(v);if(f)return f;}}return null;};
const pl=find(save); pl.frontier=21; pl.cursor=21; pl.attempt=null; pl.power=5; for(let i=1;i<21;i++)pl.ratings[i]=3;
await p.evaluate(([k,v])=>localStorage.setItem(k,v),[KEY,JSON.stringify(save)]); await p.reload(); await w(3500); await shot('home-21');
await p.tap('.play-button'); await p.waitForSelector('#play-board'); await w(3500); await shot('s21-start');
log('s21 good 12', await play(21,{max:12,shots:[12]}));
// tool taps on stage 21
for(const [nm,x] of [['fill',55],['return',150],['hint',245],['erase',335]]){ await p.touchscreen.tap(x,810); await w(1200); await shot('s21-tool-'+nm); log('tool',nm, await modal(), '|', await p.evaluate(()=>document.querySelector('#toast')?.textContent)); await p.evaluate(()=>document.querySelector('#modal')?.close?.()); await w(300); }
// keep stashing wrong items until the round is lost
log('s21 bad', await play(21,{mode:'bad',max:0}));
await p.keyboard.press('Escape');
await b.close(); log('errs',errs.slice(0,5)); process.exit(0);
