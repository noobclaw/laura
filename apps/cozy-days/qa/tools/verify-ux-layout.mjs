// Codex visual refresh QA. Uses Claude's rule mirror only to search, then checks every result on the real kernel.
// Never changes stage records, tuning order, prices, requests, rewards or save data.
import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {applyAmericanArt} from '../../src/art.js';
import {balanceStage,CAMPAIGN_EDITION} from '../../src/campaign.js';
import {SortingSession,model,initial,pick,destination} from './mirror.mjs';
const output=new URL('../evidence/ux-20261129/',import.meta.url);await mkdir(output,{recursive:true});
let prior={};try{prior=JSON.parse(await readFile(new URL('solutions.json',output),'utf8'));}catch{}
for(let n=21;n<=160;n++){const r=JSON.parse(await readFile(new URL(`../evidence/tuning-6/stage-${String(n).padStart(3,'0')}.json`,import.meta.url)));prior[n]={path:r.solution};}
const solutions={},report=[];
function replay(p,path){const r=new SortingSession(p.stage,p.forms,{});for(const tokenId of path)r.dispatch({kind:'collect',tokenId});return r.inspect().phase;}
function greedy(p){const r=new SortingSession(p.stage,p.forms,{}),path=[];while(r.inspect().phase==='live'){
 const s=r.inspect(),id=[...s.board].reverse().find(t=>s.bays.some(b=>b.available&&b.group===r.tokenInfo(t).group&&b.filled<b.required)&&!r.isObstructed(t));if(id===undefined)break;r.dispatch({kind:'collect',tokenId:id});path.push(id);
}return path;}
function search(p,number){const m=model(p);m.over=Array.from({length:m.N},()=>[]);m.occ.forEach((list,u)=>list.forEach(o=>m.over[o].push(u)));
 let seed=number*9817;const rnd=()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/2**32),start=performance.now();
 for(let attempt=0;attempt<3000&&performance.now()-start<12000;attempt++){
  const s=initial(m),path=[];
  while(s.phase==='live'){
   const free=[],deliver=[];for(let t=0;t<m.N;t++)if(s.on[t]&&!m.obstructed(t,s.on)){free.push(t);if(destination(s,m.group[t])>=0)deliver.push(t);}if(!free.length)break;
   let candidates=deliver;
   if(deliver.length){const onTop=deliver.filter(t=>m.over[t].some(u=>s.on[u]));if(onTop.length&&rnd()<.65)candidates=onTop;}
   else{
    const open=new Set(s.bays.filter(b=>b.open&&b.group!==-1).map(b=>b.group));const blockers=new Set();
    for(let u=0;u<m.N;u++)if(s.on[u]&&open.has(m.group[u])&&m.obstructed(u,s.on))for(const o of m.occ[u])if(s.on[o]&&!m.obstructed(o,s.on))blockers.add(o);
    candidates=[...blockers];if(!candidates.length||rnd()>.85){const soon=m.schedule.slice(s.cursor,s.cursor+4).map(x=>x.group);candidates=free.filter(t=>soon.includes(m.group[t]));if(!candidates.length||rnd()>.8)candidates=free;}
   }
   const t=candidates[Math.floor(rnd()*candidates.length)];if(!pick(m,s,t))break;path.push(t);
  }
  if(s.phase==='done'&&replay(p,path)==='done')return {path,attempt:attempt+1};
 }return null;
}
for(let n=1;n<=160;n++){
 const raw=JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))),p=applyAmericanArt(balanceStage(raw,n,CAMPAIGN_EDITION));
 let path=prior[n]?.path??(n<=20?greedy(p):JSON.parse(await readFile(new URL(`../evidence/tuning/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))).solution);
 const originalPhase=replay(p,path);let found=null;
 if(originalPhase!=='done'){found=search(p,n);if(found){path=found.path;solutions[n]=found;}else solutions[n]={failed:true};console.log(JSON.stringify({stage:n,prior:originalPhase,found:!!found,attempt:found?.attempt}));}
 else if(prior[n])solutions[n]=prior[n];
 report.push({stage:n,phase:replay(p,path),newSolution:!!solutions[n],originalPhase});
 await writeFile(new URL('solutions.json',output),JSON.stringify(solutions,null,2));
 await writeFile(new URL('report.json',output),JSON.stringify({edition:CAMPAIGN_EDITION,cleared:report.filter(x=>x.phase==='done').length,stages:report},null,2));
}
console.log(JSON.stringify({cleared:report.filter(x=>x.phase==='done').length,failed:report.filter(x=>x.phase!=='done').map(x=>x.stage),newSolutions:Object.keys(solutions).length}));
if(report.some(x=>x.phase!=='done'))process.exitCode=1;
