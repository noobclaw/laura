// Codex offline extraction adapter; imported APK code is under apk-web. No network calls allowed.
import fs from 'node:fs/promises';
import path from 'node:path';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { gunzipSync, gzipSync } from 'node:zlib';
const packageRoot=fileURLToPath(new URL('../',import.meta.url));
const base=path.join(packageRoot,'apk-web');
globalThis.fetch=async url=>{const rel=String(url).replace(/^\.\.\/assets\//,'assets/');if(!rel.startsWith('assets/')||rel.includes('..'))throw new Error('Offline source path rejected');let bytes;try{bytes=await fs.readFile(path.join(base,rel));}catch(e){if(e.code!=='ENOENT')throw e;bytes=gunzipSync(await fs.readFile(path.join(base,rel+'.gz')));}return {ok:true,json:async()=>JSON.parse(bytes),text:async()=>bytes.toString()};};
const assets=await import(pathToFileURL(path.join(base,'game/src/view/assets.js')));
const catalog=await assets.loadCatalog(null,{enableDelivery:true});
const out=path.join(packageRoot,'derived');await fs.mkdir(out,{recursive:true});
async function writeDoc(name,value){const bytes=Buffer.from(JSON.stringify(value));const stored=bytes.length>256000?name+'.gz':name;await fs.writeFile(path.join(out,stored),stored.endsWith('.gz')?gzipSync(bytes,{mtime:0}):bytes);return stored;}
await writeDoc('resolved-catalog.json',{levels:catalog.levels,types:catalog.types,levelSequence:catalog.levelSequence});
const index=[];
for(let i=0;i<catalog.levels.length;i++){
 const level=catalog.levels[i];let resolved,error=null;try{const marker=assets.selectOutlineGeometry(level,catalog.items);resolved=assets.resolveOutlineGeometry(level,catalog.items,marker);}catch(e){error=e.message;resolved={level,geometryStatus:'unresolved',error};}
 if(!error){const ids=[...new Set(level.content.map(x=>x.id))];resolved={level:resolved.level,shapes:Object.fromEntries(ids.map(id=>[id,resolved.shapes[id]])),rasterFiles:Object.fromEntries(ids.map(id=>[id,resolved.rasterFiles[id]]))};}
 const name=`level-${String(i+1).padStart(3,'0')}.json`;const stored=await writeDoc(name,resolved);
 index.push({geometryStatus:error?'unresolved':'resolved',...(error?{error}:{}),number:i+1,sourceLevel:level.sourceLevel??null,contentId:level.contentId??null,items:resolved.level.content.length,requests:resolved.level.order.length,required:resolved.level.order.reduce((n,x)=>n+x.count,0),file:stored});
}
await fs.writeFile(path.join(out,'levels-index.json'),JSON.stringify({scope:'APK bundled default content, enableDelivery true; offline, no remote experiments',count:index.length,levels:index},null,2));console.log(JSON.stringify({levels:index.length,items:index.reduce((s,x)=>s+x.items,0),requests:index.reduce((s,x)=>s+x.requests,0)}));
