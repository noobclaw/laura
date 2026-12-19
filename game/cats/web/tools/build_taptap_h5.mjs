import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {createRequire} from 'node:module';
import {Script} from 'node:vm';
const require=createRequire(import.meta.url);
const modules='/Users/taogege/.gemini/antigravity/scratch/chibi-delta-gold-extract/node_modules';
const fallback=createRequire(path.join(modules,'esbuild/lib/main.js'));
let esbuild;
try{esbuild=require('esbuild');}
catch{esbuild=require(path.join(modules,'esbuild/lib/main.js'));}
const web=path.resolve(import.meta.dirname,'..'),version=process.argv[2];
if(!/^V\d+\.\d+\.\d+$/.test(version))throw Error('Usage: node tools/build_taptap_h5.mjs V1.0.0');
const output=path.join(process.env.HOME,'Desktop','猫躲狗找'),name='cats-taptap-h5-'+version;
fs.mkdirSync(output,{recursive:true});
const tmp=fs.mkdtempSync(path.join(output,'.build-')),root=path.join(tmp,name);
const env=k=>process.env['CATS_TAPTAP_'+k]?.trim()||'';
const config={rewarded:env('REWARDED_UNIT'),interstitial:env('INTERSTITIAL_UNIT'),
  server:env('SERVER_URL'),cdn:'',template:env('SHARE_TEMPLATE'),
  overlookScore:env('SCORE_BOARD')||'l1ugp4bg9zkxu0mu90',
  wins:env('WINS_BOARD')||'3ci8kp0j5ndwj6qybv',catches:env('CATCHES_BOARD')};
for(const [field,protocol] of [['server',/^wss?:$/],['cdn',/^https?:$/]]){
  if(!config[field])continue;
  const url=new URL(config[field]);
  if(!protocol.test(url.protocol)||url.username||url.password||url.search||url.hash)throw Error('Invalid '+field+' URL');
  if(field==='server'&&url.pathname==='/')url.pathname='/ws';
  config[field]=url.href;
}

// room.js decodes even the first scene via gzip. Bundle the local Three.js
// distribution's MIT-licensed fflate decoder for shells predating Chrome 80.
function gzipFallback(){
  const lib='three/examples/jsm/libs/fflate.module.js';
  let file;
  try{file=require.resolve(lib);}catch{file=fallback.resolve(lib);}
  const contents=`import {gunzipSync} from './fflate.module.js';
    window.__gunzipSync = gunzipSync;
    if (!window.DecompressionStream) {
      Object.defineProperty(window,'DecompressionStream',{configurable:true,writable:true,
        value:function(format){
          if(format!=='gzip')throw new TypeError('Unsupported compression');
          const chunks=[];
          return new TransformStream({
            transform(chunk){chunks.push(chunk);},
            async flush(controller){
              const buffer=await new Response(new Blob(chunks)).arrayBuffer();
              controller.enqueue(gunzipSync(new Uint8Array(buffer)));
            }
          });
        }
      });
    }`;
  const license=`/*! fflate 0.8.2 - MIT License
Copyright (c) 2023 Arjun Barrett

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE. */`;
  return esbuild.buildSync({stdin:{contents,resolveDir:path.dirname(file)},bundle:true,banner:{js:license},
    write:false,target:'es2017',format:'iife',legalComments:'inline'}).outputFiles[0].text;
}
// Use the installed parser, or the Acorn shipped with the standalone Node runtime.
function parser(){
  try{return require('acorn');}catch{
    const source=process.binding('natives')['internal/deps/acorn/acorn/dist/acorn'];
    if(!source)throw Error('Install acorn to validate the package');
    const exports={};
    new Script(source).runInNewContext({exports,module:{exports}});
    return exports;
  }
}
const acorn=parser();
const read=file=>fs.readFileSync(path.join(web,file),'utf8');
function write(file,body){
  const dest=path.join(root,file);
  fs.mkdirSync(path.dirname(dest),{recursive:true});
  fs.writeFileSync(dest,body);
}
function validateJS(src,file,inline=false){
  acorn.parse(src,{ecmaVersion:inline?5:2017,sourceFile:file});
  new Script(src,{filename:file});
}
const options={loader:'js',target:'es2017',charset:'utf8',minifyWhitespace:true,minifySyntax:true,legalComments:'none'};
const js=(source,extra={})=>esbuild.transformSync(source,{...options,...extra}).code.replace(/\?\.(?=\d)/g,'?0.');
function validateCSS(css){
  if(/:has\(|:is\(|(?:^|[;{\s])inset\s*:/m.test(css))throw Error('Unsupported CSS');
  const parts=css.split(/[{};]/).map(s=>s.trim());
  let fallbacks=0;
  parts.forEach((line,i)=>{
    if(!line.includes('dvh'))return;
    if(parts[i-1]!==line.replaceAll('dvh','vh'))throw Error('Missing vh fallback: '+line);
    fallbacks++;
  });
  if(fallbacks<7)throw Error('Missing dynamic viewport rules');
  return fallbacks;
}
const inlineScripts=html=>[...html.matchAll(/<script\b(?![^>]*\bsrc=)[^>]*>([\s\S]*?)<\/script>/gi)];
function transform(){
  const configScript='<script>window.CATS_TAPTAP='+JSON.stringify(config).replaceAll('<','\\u003c')+';</script>';
  // Only the source/legacy client ships SushiTC. Remove its entire boot wait here.
  const html=read('index.html')
    .replace(/^  var f = document\.fonts .*SushiTC.*\n  var done = .*\n  f\.then\(.*$/m,'  go();')
    .replace('<!-- tap-config -->',()=>configScript)
    .replace('if (window.__ready || window.__error)',"if (document.getElementById('tap-gate') || window.__ready || window.__error)");
  const inline=inlineScripts(html);
  inline.forEach((m,i)=>validateJS(m[1],'inline '+i,true));
  const tags=[...html.matchAll(/<script(?: src="([^"?]+)(?:\?[^"]*)?")?>([\s\S]*?)<\/script>/g)];
  const start=tags.findIndex(m=>m[1]==='src/platform/compat.js');
  const last=tags.findIndex(m=>m[1]==='src/game.js');
  const files=tags.map(m=>m[1]).filter(Boolean);
  if(start<0||last<=start||!files.includes('src/net/tap-battle.js')||!files.includes('vendor/three.min.js'))throw Error('Boot order');
  const sources=new Map();
  for(const dir of ['src','data','vendor']){
    for(const name of fs.readdirSync(path.join(web,dir),{recursive:true})){
      if(!name.endsWith('.js'))continue;
      const file=dir+'/'+name,source=read(file);
      validateJS(js(source),file);
      sources.set(file,source);
    }
  }
  if(sources.size!==31||inline.length!==5)throw Error('Review input script inventory');
  const three='vendor/three.min.js';
  write(three,'/*! '+read('vendor/THREE-LICENSE.txt')+' */\n'+js(sources.get(three)));
  const gzip=gzipFallback(),license=gzip.match(/\/\*![\s\S]*?\*\//)[0];
  const manifest=JSON.parse(read('maps/manifest.json'));
  const house=manifest.find(e=>e.id==='house');
  // The house is already initialized in the bundle. Keep its resource metadata
  // relative to the packaged module, without a self-referential bundle digest.
  house.file='app.min.js';house.embedded=true;
  delete house.bytes;delete house.sha256;
  sources.set('data/maps-manifest.js','window.SG.mapManifest='+JSON.stringify(manifest)+';');
  write('maps/manifest.json',JSON.stringify(manifest));
  const parts=[];
  for(const [,file,body] of tags.slice(start,last+1)){
    if(file===three)continue;
    if(file&&!sources.has(file))throw Error('Missing '+file);
    parts.push(file?sources.get(file):body);
    if(file==='src/platform/compat.js')parts.push(gzip);
  }
  const app=js('(function(){\n'+parts.join('\n;\n')+'\n})();',{minify:true,minifyIdentifiers:true});
  write('app.min.js',license+'\n'+app);
  const scripts='<script src="vendor/three.min.js"></script><script src="app.min.js"></script>';
  const page=html.slice(0,tags[start].index)+scripts+html.slice(tags[last].index+tags[last][0].length);
  write('index.html',page.replace(/<!--[\s\S]*?-->/g,'').replace(/>\s+</g,'><').trim());
  const ui=read('css/ui.css').replace(/@font-face\s*\{\s*font-family:\s*"SushiTC";[^}]*\}/,'');
  const css=esbuild.transformSync(ui,{loader:'css',target:'chrome80',charset:'utf8',legalComments:'none',minifyWhitespace:true});
  if(css.warnings.length)throw Error(JSON.stringify(css.warnings));
  write('css/ui.css',css.code);
  return {sourceJS:sources.size,sourceInline:inline.length};
}
try{
  fs.cpSync(path.join(web,'maps'),path.join(root,'maps'),{recursive:true,filter:f=>!path.basename(f).startsWith('.')});
  const counts=transform();
  const file=name+'.zip',zip=path.join(tmp,file);
  execFileSync('zip',['-Xqr',file,name],{cwd:tmp});
  const entries=execFileSync('unzip',['-Z1',zip],{encoding:'utf8'}).trim().split('\n');
  const allowed=/^(?:index\.html|app\.min\.js|vendor\/(?:three\.min\.js)?|css\/(?:ui\.css)?|maps\/.*)?$/;
  if(!entries.every(e=>e.startsWith(name+'/')&&!e.includes('..')&&allowed.test(e.slice(name.length+1))))throw Error('Unexpected archive entry');
  const unpack=entry=>execFileSync('unzip',['-p',zip,entry],{encoding:'utf8',maxBuffer:32*1024*1024});
  const index=unpack(name+'/index.html');
  const scripts=entries.filter(e=>e.endsWith('.js'));
  if(scripts.length!==2||!/<script>window.CATS_TAPTAP=.*?<\/script><script src="vendor\/three.min.js"><\/script><script src="app.min.js"><\/script>/.test(index)
    ||(index.match(/<script\b/g)||[]).length!==5)throw Error('Unexpected script order');
  for(const entry of scripts)validateJS(unpack(entry),entry);
  const inline=inlineScripts(index);
  inline.forEach((m,i)=>validateJS(m[1],'inline '+i,true));
  const css=unpack(name+'/css/ui.css');
  if(/@font-face|NotoSansTC/i.test(css)||/document\.fonts|SushiTC/.test(index))throw Error('Unexpected font dependency');
  const fallbacks=validateCSS(css);
  const maps=JSON.parse(unpack(name+'/maps/manifest.json'));
  if(maps.length!==5||maps.some(m=>!entries.includes(name+'/'+m.file)||!entries.includes(name+'/'+m.thumb)))
    throw Error('Missing map or thumbnail');
  const bytes=fs.readFileSync(zip);
  if(bytes.length>=4.5*1024*1024)throw Error('ZIP must be under 4.5 MiB');
  fs.renameSync(zip,path.join(output,file));
  console.log({file,...counts,js:scripts.length,inline:inline.length,fallbacks,entries:entries.length,bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex'),
    cloud:'bundled on demand',externalScripts:0});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
