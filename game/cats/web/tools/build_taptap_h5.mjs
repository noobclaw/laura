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
const output=path.resolve(web,'../desktop/dist/taptap-h5'),name='cats-taptap-h5-'+version;
fs.mkdirSync(output,{recursive:true});
const tmp=fs.mkdtempSync(path.join(output,'.build-')),root=path.join(tmp,name);
const env=k=>process.env['CATS_TAPTAP_'+k]?.trim()||'';
const config={rewarded:env('REWARDED_UNIT'),interstitial:env('INTERSTITIAL_UNIT'),
  server:env('SERVER_URL'),cdn:'',template:env('SHARE_TEMPLATE'),
  overlookScore:env('SCORE_BOARD'),wins:env('WINS_BOARD'),catches:env('CATCHES_BOARD')};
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
function transform(){
  const js=(file,src)=>esbuild.transformSync(src,{loader:'js',target:'es2017',charset:'utf8',
    minifyWhitespace:file==='vendor/three.min.js',legalComments:'inline',sourcefile:file}).code;
  const read=file=>fs.readFileSync(path.join(root,file),'utf8');
  const write=(file,text)=>fs.writeFileSync(path.join(root,file),text);
  const manifest=JSON.parse(read('maps/manifest.json')),house=manifest.find(e=>e.id==='house');
  const scene=js(house.file,read(house.file));
  write(house.file,scene);
  // Pin the transformed bytes in both packaged copies of the manifest.
  house.bytes=Buffer.byteLength(scene);
  house.sha256=createHash('sha256').update(scene).digest('hex');
  write('maps/manifest.json',JSON.stringify(manifest));
  write('data/maps-manifest.js','(typeof module==="object"?module.exports:window.SG).mapManifest='+JSON.stringify(manifest)+';');
  // Standalone map-loader consumers have no compat script. Verify that their
  // fallback stays identical, then omit the redundant copy from the H5 build.
  const helper=read('src/platform/compat.js').match(/SG\.portableSha256=function\(bytes\)\{[\s\S]*?\n  \};/)[0];
  const standalone='if(!SG.portableSha256)'+helper;
  for(const file of fs.readdirSync(root,{recursive:true})){
    if(!file.endsWith('.js')||file===house.file)continue;
    let src=read(file);
    if(file==='src/render/map-loader.js'){
      if(!src.includes(standalone))throw Error('Standalone SHA-256 helper drift');
      src=src.replace(standalone,'');
    }
    if(file==='src/platform/compat.js')src+='\n'+gzipFallback();
    let code=js(file,src);
    // A minified ternary before a decimal (including GLSL) looks like optional
    // chaining to byte scanners. Spell those fractions with a leading zero.
    if(file==='vendor/three.min.js'||file==='src/render/room.js')
      code=code.replace(/\?\.(?=\d+:)/g,'?0.');
    write(file,code);
  }
  const css=esbuild.transformSync(read('css/ui.css'),{loader:'css',target:['chrome80'],charset:'utf8'});
  if(css.warnings.length)throw Error(JSON.stringify(css.warnings));
  write('css/ui.css',css.code);
}
function validateJS(src,file,inline=false){
  new Script(src,{filename:file});
  const modern=/\?\.|\?\?|\|\|=|&&=/.exec(src);
  if(modern)throw Error(file+' unsupported operator at '+modern.index+': '+modern[0]);
  if(inline&&/=>|\b(?:const|let|async|await)\b|`/.test(src))throw Error(file+' non-ES5 boot');
}
function validateCSS(css){
  if(/:has\(|:is\(|(?:^|[;{\s])inset\s*:/m.test(css))throw Error('Unsupported CSS');
  const lines=css.split('\n').map(line=>line.trim());
  let fallbacks=0;
  lines.forEach((line,i)=>{
    if(!line.includes('dvh'))return;
    if(lines[i-1]!==line.replaceAll('dvh','vh'))throw Error('Missing vh fallback: '+line);
    fallbacks++;
  });
  if(fallbacks<7)throw Error('Missing dynamic viewport rules');
  return fallbacks;
}
function validate(html){
  const external=/<script\b[^>]*\bsrc\s*=\s*["']?\s*(?:https?:|\/\/)/i;
  if(!html.includes('<script src="src/net/tap-battle.js"></script>'))throw Error('Missing TapBattle transport');
  if(!/<script src="src\/platform\/compat.js"><\/script>\s*<script src="src\/platform\/adapter.js/.test(html))throw Error('Boot order');
  if(external.test(html))throw Error('External script');
  for(const [,file] of html.matchAll(/<script\b[^>]*\bsrc=["']([^"'?]+)/gi)){
    if(!fs.existsSync(path.join(root,file)))throw Error('Missing '+file);
  }
}
try{
  for(const dir of ['src','fonts','vendor','css','data','maps','assets/ATTRIBUTION.md','assets/cartoon_city/ATTRIBUTION.md']){
    fs.cpSync(path.join(web,dir),path.join(root,dir),{recursive:true,filter:file=>{
      const n=path.basename(file);
      return !n.startsWith('.')&&!['city_pack.js','world_packs.js'].includes(n)&&
        !(config.cdn&&/^(gallery|garden)\.pack\.json$/.test(n));
    }});
  }
  transform();
  const html=fs.readFileSync(path.join(web,'index.html'),'utf8').replace('<!-- tap-config -->',
    ()=>'<script>window.CATS_TAPTAP='+JSON.stringify(config).replaceAll('<','\\u003c')+';</script>');
  validate(html);fs.writeFileSync(path.join(root,'index.html'),html);
  const file=name+'.zip',zip=path.join(tmp,file);
  execFileSync('zip',['-Xqr',file,name],{cwd:tmp});
  const entries=execFileSync('unzip',['-Z1',zip],{encoding:'utf8'}).trim().split('\n');
  if(!entries.every(e=>e.startsWith(name+'/')&&!e.includes('..')))throw Error('Archive root');
  const unpack=entry=>execFileSync('unzip',['-p',zip,entry],{encoding:'utf8',maxBuffer:32*1024*1024});
  const index=unpack(name+'/index.html');
  validate(index);
  const scripts=entries.filter(e=>e.endsWith('.js'));
  for(const entry of scripts)validateJS(unpack(entry),entry);
  const inline=[...index.matchAll(/<script\b(?![^>]*\bsrc=)[^>]*>([\s\S]*?)<\/script>/gi)];
  inline.forEach((m,i)=>validateJS(m[1],'inline '+i,true));
  const fallbacks=validateCSS(unpack(name+'/css/ui.css'));
  const bytes=fs.readFileSync(zip);
  if(bytes.length>=15*1024*1024)throw Error('ZIP must be under 15 MiB');
  fs.renameSync(zip,path.join(output,file));
  console.log({file,js:scripts.length,inline:inline.length,fallbacks,entries:entries.length,bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex'),
    cloud:config.cdn?'CDN':'bundled on demand',externalScripts:0});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
