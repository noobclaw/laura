import test from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {applyAmericanArt} from '../src/art.js';
import {balanceStage} from '../src/campaign.js';
import {supportFootprint} from '../src/scene-furniture.js';
import {resolvePose} from '../src/poses.js';
import {rectangularEnvelope} from '../src/spatial.js';
import {requestLabel} from '../src/requests.js';
import {playFrameFor,viewTransform,worldToScreen} from '../src/view.js';

test('furniture supports item footprints and clears floor clutter without changing persisted stage records',async()=>{
 let decorated=0;
 for(let n=1;n<=160;n++){
  const raw=balanceStage(JSON.parse(await readFile(new URL(`../data/stage-${String(n).padStart(3,'0')}.json`,import.meta.url))),n),p=applyAmericanArt(raw);
  assert.deepEqual(p.stage,raw.stage);
  for(const prop of p.scene.decorations){
   decorated++;
   const [w,h]=prop.extent,[x,y]=prop.at,[x1,y1,x2,y2]=prop.surface;
   const surface={left:x+(x1-.5)*w,right:x+(x2-.5)*w,bottom:y+(.5-y2)*h,top:y+(.5-y1)*h};
   p.stage.specimens.forEach((raw,id)=>{
    if(prop.tokenIds.includes(id))return;
    const pose=resolvePose(raw,p.forms[raw.form],id),box=rectangularEnvelope(p.forms[raw.form].extent,pose);
    assert.ok(box.right<=x-w/2||box.left>=x+w/2||box.top<=y-h/2||box.bottom>=y+h/2,`stage ${n}: floor object crosses furniture`);
   });
   for(const id of prop.tokenIds){
    const token=p.stage.specimens[id],pose=resolvePose(token,p.forms[token.form],id);
    const contact=supportFootprint({...rectangularEnvelope(p.forms[token.form].extent,pose),label:requestLabel(token.group,'en')});
    assert.ok(contact.left>=surface.left-1e-7&&contact.right<=surface.right+1e-7&&contact.bottom>=surface.bottom-1e-7&&contact.top<=surface.top+1e-7,`stage ${n}: actual support contact`);
   }
   for(const [width,height] of [[368,662],[320,450],[636,602]]){
    const view=viewTransform(playFrameFor(p),width,height);
    for(const point of [[x-w/2,y-h/2],[x+w/2,y+h/2]]){
     const [sx,sy]=worldToScreen(point,view,width,height);
     assert.ok(sx>=-1e-7&&sx<=width+1e-7&&sy>=-1e-7&&sy<=height+1e-7,`stage ${n}: furniture is not cropped`);
    }
   }
  }
 }
 assert.ok(decorated>=150,`Furniture present in only ${decorated} stages`);
});

// The reported regression was a giant central prop pushing almost every item
// into one dense strip at the bottom. Check distribution independently of poses.
test('dense office stage uses the whole floor instead of a lower pile',async()=>{
 const raw=balanceStage(JSON.parse(await readFile(new URL('../data/stage-008.json',import.meta.url))),8),p=applyAmericanArt(raw),frame=playFrameFor(p);
 const [cx,cy]=frame.center,[w,h]=frame.extent;
 const points=p.stage.specimens.map((raw,id)=>resolvePose(raw,p.forms[raw.form],id).at);
 const bottom=points.filter(([,y])=>y<cy-h/6).length;
 assert.ok(bottom/points.length<.5,'Most items must not be squeezed into the bottom third');
 assert.ok(points.some(([x,y])=>x<cx&&y>cy),'Upper-left floor remains usable');
 assert.ok(points.some(([x,y])=>x>cx&&y<cy),'Lower-right floor remains usable');
 for(const prop of p.scene.decorations){
  assert.ok(prop.extent[0]<w*.75,'Furniture must leave a clear side lane');
  assert.ok(prop.at[1]>cy,'Furniture belongs near the back of the room');
 }
});
