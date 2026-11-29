import furniture from '../presentation/american-v1/furniture.json' with {type:'json'};
import {resolvePose} from './poses.js';
import {rectangularEnvelope} from './spatial.js';
import {requestLabel} from './requests.js';

const families={porch:'sofa',playroom:'sofa',laundry:'folding-table',garage:'workbench',kitchen:'island',studio:'desk',garden:'garden-table',market:'desk'};
const affinity={sofa:/cushion|plush|book|blanket|toy|phone|bag|clothes|shirt/i,'folding-table':/cloth|towel|shirt|sock|glove|laundry|hanger|pants|apron/i,workbench:/tool|glove|flashlight|drill|tape|car|sports/i,island:/cup|food|bread|fruit|vegg|plate|cooking|kitchen|bottle|milk|soda|bag/i,desk:/pen|book|tape|paper|cup|folder|stationery|phone|glass|computer|stapler/i,'garden-table':/garden|plant|pot|seed|flower|glove|bottle|cup|basket/i};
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
 const [fw,fh]=frame.extent,[cx,cy]=frame.center,[x1,y1,x2,y2]=asset.surface;
 const width=fw*.86,height=width*asset.pixels[1]/asset.pixels[0],margin=fw*.006;
 const surfaceY=cy+fh*.20,at=[cx,surfaceY-(.5-(y1+y2)/2)*height];
 const bounds={left:cx-width/2,right:cx+width/2,bottom:at[1]-height/2,top:at[1]+height/2};
 if(bounds.top>cy+fh/2-8||bounds.bottom<cy-fh/2+8)return [];
 const surface={left:cx+(x1-.5)*width,right:cx+(x2-.5)*width,bottom:at[1]+(.5-y2)*height,top:at[1]+(.5-y1)*height};
 const candidates=[...rows].sort((a,b)=>{
  const score=r=>(affinity[name].test(r.label)?0:2)+Math.abs(r.at[0]-cx)/fw+Math.abs(r.at[1]-surfaceY)/fh;
  return score(a)-score(b)||a.id-b.id;
 });
 const selected=candidates.filter(row=>{
  const contact=supportFootprint(row);
  return contact.right-contact.left<=(surface.right-surface.left)/3-2*margin&&contact.top-contact.bottom<=surface.top-surface.bottom-2*margin;
 }).slice(0,3);
 if(!selected.length)return [];
 const selectedIds=new Set(selected.map(row=>row.id)),edits=new Map();
 selected.forEach((row,index)=>{
  const contact=supportFootprint(row),targetX=surface.left+(surface.right-surface.left)*(index+.5)/selected.length;
  edits.set(row.id,[targetX-((contact.left+contact.right)/2-row.at[0]),surfaceY-((contact.bottom+contact.top)/2-row.at[1])]);
 });
 const clearance=fw*.018;
 const affected=rows.filter(row=>!selectedIds.has(row.id)&&overlaps(row,{left:bounds.left-clearance,right:bounds.right+clearance,bottom:bounds.bottom-clearance,top:bounds.top+clearance})).sort((a,b)=>b.at[1]-a.at[1]||a.id-b.id);
 for(const [index,row] of affected.entries()){
  const half=(row.top-row.bottom)/2,low=cy-fh/2+half+12,high=bounds.bottom-half-clearance;
  if(low>high)return []; // Do not leave a partially applied or impossible layout.
  const depth=affected.length<2?0:index/(affected.length-1)*Math.min(fh*.22,high-low);
  const y=high-depth;
  edits.set(row.id,[row.at[0],y]);
 }
 for(const row of rows)if(edits.has(row.id))payload.forms[row.form].locations[row.id]=edits.get(row.id);
 return [{name,path:asset.path,extent:[width,height],at,surface:asset.surface,tokenIds:[...selectedIds]}];
}
