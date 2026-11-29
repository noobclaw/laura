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
const hud=()=>p.evaluate(()=>document.querySelector('#content').innerText.replace(/\s+/g,' ').slice(0,160));
const log=(...a)=>console.log(...a);
await p.goto('http://127.0.0.1:18771/index.html?shell=app'); await w(3500);
await p.tap('.play-button'); await p.waitForSelector('#play-board'); await w(3500);
// --- stage 1 by real taps, as a first-time player
const taps=[['bear',207,158],['pen(wrong)',83,148],['book',57,438],['blocked?bear-under-book',220,620],['empty floor',300,500]];
for(const [name,x,y] of taps){ await p.touchscreen.tap(x,y); await w(180); await shot('s1-'+name.replace(/\W+/g,'_')+'-a'); await w(700); await shot('s1-'+name.replace(/\W+/g,'_')+'-b'); log(name, await hud()); }
// tap locked tool & magnifier
await p.touchscreen.tap(205,810); await w(900); await shot('s1-tool-locked'); log('tool tap modal', await p.evaluate(()=>document.querySelector('#modal')?.open?document.querySelector('#modal-content').innerText.replace(/\s+/g,' ').slice(0,200):document.querySelector('#toast')?.textContent));
await p.evaluate(()=>document.querySelector('#modal')?.close?.());
await p.touchscreen.tap(360,96); await w(900); await shot('s1-magnifier'); log('magnifier', await p.evaluate(()=>document.querySelector('#modal')?.open?document.querySelector('#modal-content').innerText.replace(/\s+/g,' ').slice(0,200):document.querySelector('#toast')?.textContent));
await p.evaluate(()=>document.querySelector('#modal')?.close?.());
// pause
await p.touchscreen.tap(372,30); await w(900); await shot('s1-pause'); log('pause', await p.evaluate(()=>document.querySelector('#modal-content')?.innerText.replace(/\s+/g,' ').slice(0,200)));
await b.close(); log('errs',errs.slice(0,5));
