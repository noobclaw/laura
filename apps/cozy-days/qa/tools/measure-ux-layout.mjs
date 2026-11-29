import {readFile,writeFile,mkdir} from 'node:fs/promises';
import {applyAmericanArt} from '../../src/art.js';import {balanceStage} from '../../src/campaign.js';import {resolvePose} from '../../src/poses.js';import {rectangularEnvelope} from '../../src/spatial.js';import {playFrameFor,viewTransform} from '../../src/view.js';
const results=[];
for(const n of [21,30,60,100,160]){
 const p=applyAmericanArt(balanceStage(JSON.parse(await readFile(new URL(`../../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))),n));
 const f=playFrameFor(p),view=viewTransform(f,368,662),boxes=p.stage.specimens.map((t,id)=>rectangularEnvelope(p.forms[t.form].extent,resolvePose(t,p.forms[t.form],id)));
 let floor=0,covered=0;
 for(let y=0;y<120;y++)for(let x=0;x<80;x++){
  const wx=f.center[0]+(x/79-.5)*368/view.zoom,wy=f.center[1]+(y/119-.5)*662/view.zoom;
  if(wy>p.scene.floorTop+12/view.zoom)continue;
  if((p.scene.decorations??[]).some(d=>Math.abs(wx-d.at[0])<d.extent[0]/2&&Math.abs(wy-d.at[1])<d.extent[1]/2))continue;
  floor++;if(boxes.some(b=>wx>=b.left&&wx<=b.right&&wy>=b.bottom&&wy<=b.top))covered++;
 }
 const lengths=boxes.map(b=>Math.max(b.right-b.left,b.top-b.bottom)*view.zoom).sort((a,b)=>a-b);
 results.push({stage:n,count:boxes.length,phone:[390,844],board:[368,662],minimumLongEdge:lengths[0],medianLongEdge:lengths[Math.floor(lengths.length/2)],floorBoundingBoxCoverage:covered/floor});
}
await mkdir(new URL('../evidence/ux-20261129/',import.meta.url),{recursive:true});await writeFile(new URL('../evidence/ux-20261129/metrics.json',import.meta.url),JSON.stringify(results,null,2));console.log(JSON.stringify(results));

if(results.some(r=>r.minimumLongEdge<44||r.floorBoundingBoxCoverage<.70))throw Error('UX-01 readability/coverage gate failed');
