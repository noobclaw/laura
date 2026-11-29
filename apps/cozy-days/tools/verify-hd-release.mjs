// Release gate requested by the user: finish the whole visual refresh before TestFlight.
import {readFile} from 'node:fs/promises';
import {createHash} from 'node:crypto';
const root=new URL('../',import.meta.url);
const manifest=JSON.parse(await readFile(new URL('presentation/american-v1/manifest.json',root)));
const rows=JSON.parse(await readFile(new URL('presentation/american-v1/polish-20261129/technical-report.json',root)));
const reports=new Map(rows.map(row=>[row.key,row]));
const failures=[];
for(const [key,item] of Object.entries(manifest.items)){
 const row=reports.get(key);
 if(!row||!item.path.includes('/polish-20261129/')||Math.max(...row.native)<=1000||Math.max(...item.pixels)!==768){failures.push(`${key}: missing native HD replacement`);continue;}
 const sha=createHash('sha256').update(await readFile(new URL(item.path,root))).digest('hex');
 if(sha!==item.sha256||sha!==row.sha256||row.alpha[0]!==0||row.alpha[1]!==255)failures.push(`${key}: invalid export or manifest`);
}
const replay=JSON.parse(await readFile(new URL('qa/evidence/polish-20261129/report.json',root)));
if(replay.cleared!==160||replay.stages.length!==160)failures.push('All 160 actual-kernel solution replays must pass');
if(failures.length){console.error(JSON.stringify({ready:false,hd:reports.size,target:Object.keys(manifest.items).length,failures},null,2));process.exitCode=1;}
else console.log(JSON.stringify({ready:true,hd:reports.size,stages:160}));
