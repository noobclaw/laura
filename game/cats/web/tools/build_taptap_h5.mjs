import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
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
function validate(html){
  const external=/<script\b[^>]*\bsrc\s*=\s*["']?\s*(?:https?:|\/\/)/i;
  if(!html.includes('<script src="src/net/tap-battle.js"></script>'))throw Error('Missing TapBattle transport');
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
  const html=fs.readFileSync(path.join(web,'index.html'),'utf8').replace('<!-- tap-config -->',
    ()=>'<script>window.CATS_TAPTAP='+JSON.stringify(config).replaceAll('<','\\u003c')+';</script>');
  validate(html);fs.writeFileSync(path.join(root,'index.html'),html);
  const file=name+'.zip',zip=path.join(tmp,file);
  execFileSync('zip',['-Xqr',file,name],{cwd:tmp});
  const entries=execFileSync('unzip',['-Z1',zip],{encoding:'utf8'}).trim().split('\n');
  if(!entries.every(e=>e.startsWith(name+'/')&&!e.includes('..')))throw Error('Archive root');
  for(const entry of entries.filter(e=>e.endsWith('.html')))validate(execFileSync('unzip',['-p',zip,entry],{encoding:'utf8'}));
  const bytes=fs.readFileSync(zip);
  fs.renameSync(zip,path.join(output,file));
  console.log({file,entries:entries.length,bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex'),
    cloud:config.cdn?'CDN':'bundled on demand',externalScripts:0});
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
