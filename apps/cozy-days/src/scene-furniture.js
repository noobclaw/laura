import furniture from '../presentation/american-v1/furniture.json' with {type:'json'};
import {resolvePose} from './poses.js';
import {rectangularEnvelope} from './spatial.js';
import {requestLabel} from './requests.js';

const families={porch:'sofa',playroom:'sofa',laundry:'folding-table',garage:'workbench',kitchen:'island',studio:'desk',garden:'garden-table',market:'desk'};
const affinity={sofa:/cushion|plush|book|blanket|toy|phone|bag|clothes|shirt/i,'folding-table':/cloth|towel|shirt|sock|glove|laundry|hanger|pants|apron/i,workbench:/tool|glove|flashlight|drill|tape|car|sports/i,island:/cup|food|bread|fruit|apple|banana|orange|vegetable|potato|tomato|carrot|plate|cooking|kitchen|bottle|milk|soda|oil|syrup/i,desk:/pen|book|tape|paper|cup|folder|stationery|phone|glass|computer|stapler/i,'garden-table':/garden|plant|pot|seed|flower|glove|bottle|cup|basket/i};
export function supportFootprint(row){
 const flat=/book|notebook|folder|plate|tray|card|envelope|newspaper|scissor|knife|pen|tablet|laptop|keyboard/i.test(row.label);
 if(flat)return {...row};
 const w=row.right-row.left,h=row.top-row.bottom;
 return {...row,left:row.left+w*.10,right:row.right-w*.10,top:row.bottom+h*.25};
}
const overlaps=(a,b)=>a.left<b.right&&a.right>b.left&&a.bottom<b.top&&a.top>b.bottom;

// A shared presentation layout puts selected items on a real support surface and
// clears the furniture silhouette of floor clutter. Persisted stage data, IDs,
// rotations and ordering remain intact. All consumers use the resolved locations.
export function sceneFurniture(payload,room,frame){
 const name=families[room],asset=furniture[name];if(!asset)return [];
 const rows=payload.stage.specimens.map((raw,id)=>{
  const token=resolvePose(raw,payload.forms[raw.form],id);
  return {id,form:raw.form,at:token.at,label:requestLabel(raw.group,'en'),...rectangularEnvelope(payload.forms[raw.form].extent,token)};
 });
 if(!rows.length)return [];
 const original=payload.scene.worldFrame;
 const limits=frame.extent.map((size,i)=>[Math.max(frame.center[i]-size/2,original.center[i]-original.extent[i]/2),Math.min(frame.center[i]+size/2,original.center[i]+original.extent[i]/2)]);
 const [fw,fh]=limits.map(([a,b])=>b-a),[cx,cy]=limits.map(([a,b])=>(a+b)/2),[x1,y1,x2,y2]=asset.surface;
 const width=fw*.62,height=width*asset.pixels[1]/asset.pixels[0],margin=fw*.006;
 const propX=cx+fw*.15;
 const at=[propX,cy+fh*.5-height/2-fh*.025],surfaceY=at[1]+(.5-(y1+y2)/2)*height;
 const bounds={left:propX-width/2,right:propX+width/2,bottom:at[1]-height/2,top:at[1]+height/2};
 if(bounds.top>cy+fh/2-8||bounds.bottom<cy-fh/2+8)return [];
 const surface={left:propX+(x1-.5)*width,right:propX+(x2-.5)*width,bottom:at[1]+(.5-y2)*height,top:at[1]+(.5-y1)*height};
 const candidates=[...rows].sort((a,b)=>{
  const score=r=>(affinity[name].test(r.label)?0:2)+Math.abs(r.at[0]-cx)/fw+Math.abs(r.at[1]-surfaceY)/fh;
  return score(a)-score(b)||a.id-b.id;
 });
 const selected=candidates.filter(row=>{
  if(!affinity[name].test(row.label))return false;
  const contact=supportFootprint(row);
  return contact.right-contact.left<=(surface.right-surface.left)/2-2*margin&&contact.top-contact.bottom<=surface.top-surface.bottom-2*margin;
 }).slice(0,2);
 const selectedIds=new Set(selected.map(row=>row.id)),edits=new Map();
 selected.forEach((row,index)=>{
  const contact=supportFootprint(row),targetX=surface.left+(surface.right-surface.left)*(index+.5)/selected.length;
  edits.set(row.id,[targetX-((contact.left+contact.right)/2-row.at[0]),surfaceY-((contact.bottom+contact.top)/2-row.at[1])]);
 });
 // Reserve a rear-side furnishing zone, then distribute the remaining items
 // across the whole usable floor instead of clamping them below a central table.
 const clearance=fw*.012,placed=[];
 const halton=(index,base)=>{let value=0,f=1;while(index){f/=base;value+=f*(index%base);index=Math.floor(index/base);}return value;};
 for(const row of rows.filter(row=>!selectedIds.has(row.id))){
  const halfW=(row.right-row.left)/2,halfH=(row.top-row.bottom)/2;
  const left=cx-fw/2+halfW+12,right=cx+fw/2-halfW-12;
  const bottom=cy-fh/2+halfH+12,top=cy+fh/2-halfH-12;
  let best=null,bestScore=-Infinity;
  for(let sample=1;sample<=360;sample++){
   const x=left+(right-left)*halton(sample,2),y=bottom+(top-bottom)*halton(sample,3);
   const box={left:x-halfW,right:x+halfW,bottom:y-halfH,top:y+halfH};
   if(overlaps(box,{left:bounds.left-clearance,right:bounds.right+clearance,bottom:bounds.bottom-clearance,top:bounds.top+clearance}))continue;
   let separation=1.4;
   for(const other of placed){
    const dx=(x-other.x)/(halfW+other.halfW),dy=(y-other.y)/(halfH+other.halfH);
    separation=Math.min(separation,Math.hypot(dx,dy));
   }
   const originDistance=Math.hypot((x-row.at[0])/fw,(y-row.at[1])/fh);
   const score=separation-originDistance*.18;
   if(score>bestScore){bestScore=score;best=[x,y];}
  }
  if(!best)return [];
  edits.set(row.id,best);placed.push({x:best[0],y:best[1],halfW,halfH});
 }
 for(const row of rows)if(edits.has(row.id))payload.forms[row.form].locations[row.id]=edits.get(row.id);
 return [{name,path:asset.path,extent:[width,height],at,surface:asset.surface,tokenIds:[...selectedIds]}];
}
