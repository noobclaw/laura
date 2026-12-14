// Run from this checkout with Node, Playwright and local Chrome. No remote assets.
// P2 input stays in git. Without history, reuse verified optimized legacy packages.
import fs from 'node:fs';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {gzipSync,gunzipSync} from 'node:zlib';
import {createHash} from 'node:crypto';
import {fileURLToPath} from 'node:url';
const require=createRequire(import.meta.url);
const {chromium}=require('playwright');
process.chdir(fileURLToPath(new URL('../',import.meta.url)));
const scenes='src/render/unity_scenes/', plans=scenes+'plans.js';
const version='20261214p3',manifest=[],extra={};
const sha=data=>createHash('sha256').update(data).digest('hex');
const b64=b=>Buffer.from(b).toString('base64');
const raw=s=>Buffer.from(s.split(',').pop(),'base64');
const fields={xyz:12,normals:3,uv:8,tint:4,faces:4};
fs.mkdirSync('maps/thumbs',{recursive:true});
function record(id,triangles,pack){
  const file=id==='house'?scenes+'house.js':'maps/'+id+'.pack.json';
  if(pack)fs.writeFileSync(file,JSON.stringify(pack));
  const data=fs.readFileSync(file);
  manifest.push({id,builtin:!extra[id],version,file,thumb:'maps/thumbs/'+id+'.webp',bytes:data.length,sha256:sha(data),triangles});
  console.log(id,triangles,data.length,pack&&raw(pack.atlas).length);
}
// Byte planes put the zero high bytes together. Delta-code indices in triangle order.
function packMesh(p){
  const header=Buffer.from(JSON.stringify({chunks:p.chunks,side:p.side,vertices:p.xyz.length/12}));
  const size=Buffer.alloc(4);size.writeUInt32LE(header.length);
  const parts=[size,header];
  for(const [key,stride] of Object.entries(fields)){
    const b=p[key],out=Buffer.alloc(b.length);
    if(key==='faces'){
      const f=new Uint32Array(b.buffer,b.byteOffset,b.length/4);
      for(let i=f.length-1;i>0;i--)f[i]-=f[i-1];
    }
    let j=0;
    for(let k=0;k<stride;k++)for(let i=k;i<b.length;i+=stride)out[j++]=b[i];
    parts.push(out);
  }
  return b64(gzipSync(Buffer.concat(parts),{level:9}));
}
function optimize(p){
  const src={},out={},seen=new Map(),chunks=[];
  for(const key in fields){
    src[key]=raw(p[key]);out[key]=Buffer.alloc(src[key].length);
  }
  const f=new Uint32Array(src.faces.buffer,src.faces.byteOffset,src.faces.length/4);
  const v=new Int32Array(src.xyz.buffer,src.xyz.byteOffset,src.xyz.length/4);
  const ids=new Uint32Array(v.length/3),keys=['xyz','normals','uv','tint'];
  let count=0;
  function add(i){
    if(ids[i])return ids[i]-1;
    let key='';
    for(const k of keys)key+=src[k].toString('latin1',i*fields[k],(i+1)*fields[k]);
    if(!seen.has(key)){
      for(const k of keys)src[k].copy(out[k],seen.size*fields[k],i*fields[k],(i+1)*fields[k]);
      seen.set(key,seen.size);
    }
    ids[i]=seen.get(key)+1;
    return ids[i]-1;
  }
  for(const [lo,hi,...bounds] of p.chunks){
    const start=count;
    for(let i=lo;i<hi;i+=3){
      const a=3*f[i],b=3*f[i+1],c=3*f[i+2];
      const x=v[b]-v[a],y=v[b+1]-v[a+1],z=v[b+2]-v[a+2];
      const u=v[c]-v[a],w=v[c+1]-v[a+1],t=v[c+2]-v[a+2];
      if(y*t===z*w&&z*u===x*t&&x*w===y*u)continue;
      for(let j=0;j<3;j++)out.faces.writeUInt32LE(add(f[i+j]),4*count++);
    }
    if(count>start)chunks.push([start,count,...bounds]);
  }
  for(const key in fields)out[key]=out[key].subarray(0,(key==='faces'?count:seen.size)*fields[key]);
  console.log('vertices',ids.length,seen.size,'faces',f.length/3,count/3,'chunks',p.chunks.length,chunks.length);
  return {...out,side:p.side,chunks};
}
async function legacy(page,id){
  let source;
  try{
    source=execFileSync('git',['show','04a39c0:game/cats/web/'+scenes+id+'.js'],{maxBuffer:24000000,encoding:'utf8'});
  }catch{
    const old=JSON.parse(fs.readFileSync('maps/manifest.json')).find(m=>m.id===id);
    if(sha(fs.readFileSync(old.file))!==old.sha256)throw Error('Missing P2 sources and invalid '+id);
    return record(id,old.triangles);
  }
  const [img,mesh]=source.match(/"[^"]+"/g).filter(s=>s.length>200).map(s=>JSON.parse(s));
  const p=optimize(JSON.parse(gunzipSync(raw(mesh))));
  const atlas=await page.evaluate(async ([src,id])=>{
    const image=new Image();image.src=src;await image.decode();
    const c=document.createElement('canvas');c.width=c.height=id==='market'?3072:image.width;
    const ctx=c.getContext('2d');ctx.imageSmoothingQuality='high';
    ctx.drawImage(image,0,0,c.width,c.height);
    return c.toDataURL('image/webp',.93);
  },[img,id]);
  record(id,p.faces.length/12,{atlas,format:'planes1',mesh:packMesh(p)});
}
// Sixteen tile cells. Keep repeatable floor materials separate from framed prints.
function textureSheet(garden){
  const cv=document.createElement('canvas'),g=cv.getContext('2d');
  cv.width=cv.height=2048;
  let seed=314159;
  const rand=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296);
  const colors=garden?['#d53532','#ffb3c9','#ffc64c','#538d60','#287573','#292f47']:
    ['#fa5250','#ff8ba2','#ffbd22','#2bc9ac','#397eee','#423266'];
  function rect(c,...args){g.fillStyle=c;g.fillRect(...args);}
  function disc(c,x,y,r){g.fillStyle=c;g.beginPath();g.arc(x,y,r,0,7);g.fill();}
  for(let i=0;i<16;i++){
    g.save();g.translate(i%4*512,Math.floor(i/4)*512);
    g.beginPath();g.rect(0,0,512,512);g.clip();
    rect('#fff',0,0,512,512);
    if(i===1){
      rect(garden?'#b6c9c2':'#fff5e6',0,0,512,512);
      for(let k=0;k<1600;k++){
        g.save();g.translate(rand()*512,rand()*512);g.rotate(rand()*6);
        rect(garden?'#45596016':colors[k%6]+'45',0,0,1+rand()*7,1+rand()*6);g.restore();
      }
      if(garden)for(let x=0;x<512;x+=128)for(let y=0;y<512;y+=128){
        rect('#72918c',x,y,512,3);rect('#72918c',x,y,3,128);
        rect('#ffffff80',x+3,y+3,125,3);
      }
    }
    if(i===2||i===3){
      rect('#996143',0,0,512,512);
      for(let x=-512;x<1024;x+=256)for(let y=-512;y<1024;y+=64){
        g.save();g.translate(x,y);
        if(i===3){g.translate(y%256,0);if((x/256)%2)g.transform(-1,0,0,1,256,0);g.transform(1,(x/256)%2?.5:-.5,0,1,0,0);}
        rect(['#edb578','#f7c78f','#efbd86','#efad77'][Math.floor(rand()*4)],1,1,254,62);
        for(let k=0;k<30;k++)rect(k%2?'#99513523':'#fff3',rand()*200,rand()*64,rand()*110,rand()*2);
        g.restore();
      }
    }
    if(i===4)for(let x=0;x<512;x+=64)for(let y=0;y<512;y+=64)disc(colors[(x+y)/64%4],x+32,y+32,14);
    if(i===5||i===6)for(let x=0;x<512;x+=64)rect(i===5?colors[x/64%4]:'#ffffff',x,0,32,512);
    if(i===7)for(let x=0;x<512;x+=64)for(let y=0;y<512;y+=64)if((x+y)%128)rect('#e0a15b',x,y,64,64);
    if(i===8){
      rect('#58cfce',0,0,512,512);
      for(let k=0;k<100;k++){g.beginPath();g.ellipse(rand()*512,rand()*512,42,16,0,0,Math.PI);g.strokeStyle='#fff7';g.lineWidth=3;g.stroke();}
      for(let k=0;k<4;k++){
        g.save();g.translate(110+k%2*264,108+Math.floor(k/2)*240);g.rotate(k*2.3);
        g.scale(.55,1);disc('#fff5db',0,0,53);disc('#ff553b',0,-23,25);disc('#fd9132',8,25,16);
        for(let j of [-1,1])disc('#fff',17*j,60,21);g.restore();
      }
    }
    if(i===9)for(let k=0;k<512;k+=64){rect('#b79067',0,k,512,4);rect('#b79067',k,0,4,512);}
    if(i>=10){
      const c=j=>colors[(i+j)%6];
      rect(c(1),0,0,512,512);disc('#fff3cf',260,254,206);
      if(i%2){
        for(let k=0;k<6;k++){disc(c(k),160+k*40,280+30*Math.sin(k*1.5),105-k*9);}
        disc('#fff',316,244,24);disc('#27273c',318,249,13);
        for(let k=0;k<9;k++)disc(c(4),k*64,450,40);
      }else{
        for(let k=0;k<2;k++){
          g.save();g.translate(137+k*238,146);g.rotate(k?.58:-.58);rect(c(3),-52,-78,104,160);g.restore();
        }
        disc(c(3),256,280,170);
        for(let x of [190,322]){disc('#fff',x,263,44);disc('#25223b',x+5,267,27);disc('#fff',x+13,258,8);}
        disc(c(0),256,324,20);
        for(let k=0;k<3;k++)for(let x of [102,345])rect('#fff',x,315+17*k,65,6);
      }
    }
    g.restore();
  }
  return cv.toDataURL('image/webp',.93);
}
function world(id){
  const garden=id==='garden',X=garden?14:13,Z=garden?12:11;
  const xyz=[],uv=[],normals=[],faces=[],tint=[],chunks=[],boxes=[],names=new Set();
  const plan=extra[id]={bounds:{x0:-X,x1:X,z0:-Z,z1:Z},seed:[0,8],target:[0,3,0],boxes,fbx:[],textures:['studio']};
  const red=0xed4740,ink=0x353455,cream=0xfff5da,gold=0xffbe38,mint=0x42cdb2,blue=0x4387ed,
    pink=0xff93af,wood=0xb9673e,white=0xffffff,palette=[red,gold,mint,blue,pink,ink];
  function point(x,y,z,n,u,v,color,tile){
    xyz.push(...[x,y,z].map(a=>Math.round(a*1000)));
    normals.push(...n.map(a=>Math.round(a*127)));
    uv.push(u,v);tint.push(color>>16,color>>8&255,color&255,tile);
    return xyz.length/3-1;
  }
  function end(start,x,y,z,w,h,d){
    chunks.push([start,faces.length,x-w/2,y-h/2,z-d/2,x+w/2,y+h/2,z+d/2].map(a=>+a.toFixed(4)));
  }
  function solid(x,y,z,w,h,d,kind){
    names.add(kind);
    boxes.push([x-w/2,y-h/2,z-d/2,x+w/2,y+h/2,z+d/2].map(a=>+a.toFixed(5)).concat(kind));
  }
  // Cyclic axes give a consistent winding. Printed cells stay upright on the front.
  function box(x,y,z,w,h,d,color,tile=0,kind='',angle=0){
    if(kind)solid(x,y,z,w,h,d,kind);
    const sizes=[w,h,d],start=faces.length,c=Math.cos(angle),s=Math.sin(angle);
    const rotate=([a,b,f])=>[a*c-b*s,b*c+a*s,f];
    for(let k=0;k<3;k++)for(let sign of [-1,1]){
      const i=(k+1)%3,j=(k+2)%3,n=[0,0,0],a=xyz.length/3;
      n[k]=sign;
      const scale=v=>tile>=10||tile===5?1:Math.max(1,Math.round(v/(tile===8?4:2.5)));
      for(const [u,v] of [[0,0],[1,0],[1,1],[0,1]]){
        const p=[0,0,0];p[k]=sizes[k]*sign/2;p[i]=sizes[i]*(u-.5)*sign;p[j]=sizes[j]*(v-.5);
        const [dx,dy,dz]=rotate(p);
        const U=.004+u*(scale(sizes[i])-.008),V=.004+v*(scale(sizes[j])-.008);
        if(k===0&&tile>=10)point(x+dx,y+dy,z+dz,rotate(n),sign===1?1-V:V,sign===1?U:1-U,color,tile);
        else point(x+dx,y+dy,z+dz,rotate(n),U,V,color,tile);
      }
      faces.push(a,a+1,a+2,a,a+2,a+3);
    }
    end(start,x,y,z,angle?w+h:w,angle?w+h:h,d);
  }
  function turn(x,y,z,r,h,d,color,profile,steps=12,tile=0){
    const start=faces.length;
    for(let j=0;j<profile.length;j++){
      const [a,b]=profile[j],lo=profile[Math.max(0,j-1)],hi=profile[Math.min(profile.length-1,j+1)];
      const rise=(hi[1]-lo[1])*h,dr=(lo[0]-hi[0])*r;
      for(let i=0;i<=steps;i++){
        const t=i*2*Math.PI/steps,c=Math.cos(t),s=Math.sin(t);
        const n=[rise*c,dr,rise*s*r/d],len=Math.hypot(...n)||1;
        const k=point(x+r*a*c,y+h*b,z+d*a*s,n.map(v=>v/len),i/steps,j/(profile.length-1),color,tile);
        if(i&&j){
          const m=k-steps-1;
          if(lo[0])faces.push(m-1,k-1,m);
          if(a)faces.push(m,k-1,k);
        }
      }
    }
    end(start,x,y,z,2*r,h,2*d);
  }
  const sphere=Array.from({length:8},(_,i)=>[i===0||i===7?0:Math.sin(i*Math.PI/7),-.5*Math.cos(i*Math.PI/7)]);
  const ball=(x,y,z,r,color,h=r,d=r,n=12)=>turn(x,y,z,r,h*2,d,color,sphere,n);
  function drum(x,y,z,r,h,color,tile=0,n=12){
    turn(x,y,z,r,h,r,color,[[0,-.5],[.92,-.5],[1,-.42],[1,.42],[.92,.5],[0,.5]],n,tile);
  }
  function bench(x,z){
    solid(x,.32,z,2.5,.64,.84,'bench');
    for(let u of [-.92,.92])box(x+u,.24,z,.21,.48,.67,ink);
    for(let k=-1;k<=1;k++)box(x,.55,z+.28*k,2.5,.17,.25,white,2);
  }
  const deck=garden?2.2:2.25,front=garden?-1.15:-5.45,back=front-3.5;
  box(0,-.1,0,X*2,.2,Z*2,white,1);
  box(0,deck-.11,front-1.75,8,.22,3.5,white,2,'deck');
  for(const x of [-3.7,3.7,-1.35,1.35])box(x,1,back+.25,.24,2,.24,garden?red:mint,0,'pillar');
  for(const sign of [-1,1]){
    const x=sign*2.9;
    box(x,1,front-.25,.28,2,.28,ink,0,'pillar');
    for(let i=0;i<10;i++){
      const h=deck*(10-i)/10,z=front+.42*(i+.5);
      box(x,h/2,z,2.2,h,.42,garden?wood:palette[i%5],0,'stair');
      box(x,h-.025,z,2.22,.055,.43,white,2);
    }
  }
  function rail(z,w){
    solid(0,deck+.44,z,w,.88,.12,'rail');
    for(let x=-w/2;x<=w/2+.01;x+=w/12)box(x,deck+.4,z,.08,.8,.08,garden?red:mint);
    box(0,deck+.85,z,w+.12,.13,.16,garden?ink:gold);
  }
  rail(front,3.45);rail(back,8);
  for(let x of [-3.95,3.95]){
    box(x,deck+.85,front-1.75,.12,.12,3.5,garden?ink:gold);
    solid(x,deck+.42,front-1.75,.12,.84,3.5,'rail');
    for(let i=0;i<=7;i++)box(x,deck+.4,front-.5*i,.08,.8,.08,garden?red:mint);
  }
  if(!garden){
    for(const s of [-1,1]){
      box(0,2.45,s*11.08,26,4.9,.16,cream);
      box(s*13.08,2.45,0,.16,4.9,22,cream);
      for(const y of [.22,4.55]){
        box(0,y,s*10.94,26,.32,.1,white,5);
        box(s*12.94,y,0,.1,.32,22,mint);
      }
      for(let i=-2;i<=2;i++){
        const x=i*5;
        box(x,3.36,s*10.83,4.1,1.82,.16,ink,0,'window');
        box(x,3.36,s*10.74,3.97,1.7,.05,0xc6f7ff,9);
        for(let k of [-1,1])box(x+k*2.15,2.4,s*10.91,.16,4.8,.18,white,2);
        const z=i*4.25;
        box(s*12.86,2.4,z,.16,3.02,3.02,palette[i+2]);
        box(s*12.76,2.4,z,.06,2.75,2.75,white,12+i);
      }
      for(let k=-1;k<=1;k++){
        box(0,4.82,k*6,25.9,.13,.24,white,2);
        for(let x of [2,6,10]){drum(s*x,4.62,k*6,.26,.34,palette[x%5]);drum(s*x,4.43,k*6,.21,.05,white);}
      }
    }
    for(let x of [-8,8])for(let z of [-5.75,5.75]){
      box(x,.01,z,7,.02,7,white,3);
      for(let a of [-1,1])box(x+a*3.5,.025,z,.12,.018,7,palette[(x>0?1:0)+(z>0?2:0)]);
    }
    // Colour inlays lead from the atrium to the stair landings.
    for(let j=0;j<22;j++){
      const a=j*2*Math.PI/22;
      drum(3.5*Math.cos(a),.019,3.05+3.5*Math.sin(a),.18,.016,palette[j%5]);
    }
    for(const x of [-1.5,1.5]){
      box(x,4.862,0,.14,.045,21.9,cream);
      for(let j=-2;j<=2;j++){
        box(x,4.877,j*4,2.86,.03,3.75,0xc5f3ff,9);
        box(x,4.82,j*4,2.98,.07,.12,white,2);
      }
    }
    // Print studio, framed easels and open paint tins.
    for(let i=0;i<4;i++){
      const x=-10.5+i*1.58,z=-7+Math.sin(i*1.5);
      solid(x,1.22,z,1.42,2.44,.59,'easel');
      for(let s of [-1,1])box(x+.41*s,1.15,z,.11,2.3,.16,wood,0,'',s*.14);
      box(x,1.65,z+.1,1.42,1.52,.16,ink);
      box(x,1.65,z+.2,1.29,1.39,.05,white,10+i);
      box(x,.84,z+.15,1.5,.1,.32,gold);
      for(let j=0;j<2;j++){
        const u=x+j*.65,v=z+1.65;
        drum(u,.35,v,.32,.7,cream);drum(u,.38,v,.326,.44,palette[i+j]);
        drum(u,.72,v,.29,.035,palette[i+j]);solid(u,.36,v,.64,.72,.64,'tin');
      }
    }
    // Stacking blocks, arch and a large toy bear on a plinth.
    for(let x of [6.2,10.2])for(let i=0;i<4;i++)
      box(x,.5+i,-6,1,1,1,palette[i],i===2?7:0,'block');
    box(8.2,3.65,-6,3,.72,1,white,5,'canopy');
    for(let i=0;i<4;i++)for(let j=0;j<=i;j++)
      box(6+i*1.3,.43+j*.86,-9,1.2,.86,1.2,palette[(i+j)%5],0,'block');
    drum(7.8,.35,-2,.99,.7,blue);solid(7.8,1.7,-2,1.94,3.4,1.8,'figure');
    ball(7.8,1.47,-2,.85,red);ball(7.8,2.65,-2,.89,gold);
    for(const s of [-1,1]){
      ball(7.8+s*.7,3.24,-2,.31,gold);ball(7.8+s*.33,2.73,-1.18,.094,ink);
      ball(7.8+s*.82,1.62,-2,.34,gold);
    }
    ball(7.8,2.39,-1.22,.38,cream,.27,.21);ball(7.8,2.5,-1,.11,ink);
    // Glazed ceramics in alternating silhouettes.
    for(let j=0;j<3;j++){
      const h=1.45-.42*j,z=3+1.4*j;
      box(-8,h/2,z,5.6,h,1.4,j===0?blue:cream,j===1?7:0,'plinth');
      for(let i=0;i<4;i++){
        const x=-10.05+1.36*i,H=.98+.27*((i+j)%3),c=palette[(i+j)%5];
        turn(x,h+H/2,z,.51,H,.51,c,[[0,-.5],[.54,-.5],[.94,-.31],[1,0],[.46,.26],[.4,.42],[.56,.5],[0,.5]],20,i%2?4:0);
        drum(x,h+H,z,.29,.065,gold);drum(x,h+H+.035,z,.2,.01,ink);
        solid(x,h+H/2,z,.92,H,.92,'vase');
      }
    }
    for(let i=0;i<6;i++)for(let j=0;j<3;j++){
      const x=5.6+i*1.12,y=.55+j*1.1;
      box(x,y,9.45,1.09,1.08,1,palette[(i+j)%5],0,'gift');
      box(x,y,9.45,.18,1.09,1.02,cream);box(x,y,9.45,1.1,.18,1.03,cream);
      for(let s of [-1,1])ball(x+.16*s,y+.56,9.45,.19,gold,.1,.12,8);
    }
    box(8,.65,6,6,1.3,1.4,white,5,'counter');box(8,1.34,6,6.08,.12,1.46,ink);
    for(let i=0;i<5;i++){drum(6+i,1.71,6,.31,.62,palette[i],4);solid(6+i,1.7,6,.6,.62,.6,'tin');}
    bench(-8,8);bench(8,2);
    for(let x of [-3,3])for(let i=0;i<3;i++){
      const y=3.45+.28*i;
      ball(x+.44*(i-1),y,-7,.4,palette[i],.53);
      box(x+.44*(i-1),(y+deck)/2,-7,.02,y-deck,.02,ink);
    }
  }else{
    // Distant hills outside the playable area, behind the fence.
    for(let i=0;i<22;i++){
      const a=i*2*Math.PI/22;
      ball(Math.sin(a)*29,-2,Math.cos(a)*29,9,i%2?0x83ccba:0x66a6ab,7+3*Math.sin(i*4.2),9,12);
    }
    // Cedar viewing pavilion with a vermilion gate.
    for(let x of [-2.35,2.35]){
      drum(x,3.92,-1.8,.2,3.45,red);drum(x,2.45,-1.8,.26,.52,ink);
      solid(x,3.92,-1.8,.42,3.45,.42,'pillar');
      box(x,3.42,-4,.2,2.45,.2,wood,0,'pillar');
    }
    box(0,5,-1.8,6.12,.2,.28,red,0,'canopy');
    box(0,5.53,-1.8,6.68,.36,.48,red,0,'canopy');
    box(0,5.78,-1.8,7.12,.2,.66,ink);
    box(0,5.19,-1.53,.69,1,.1,gold);box(0,5.19,-1.46,.52,.81,.06,ink);
    for(let i=0;i<3;i++)box(0,4.66+i*.21,-3.64,6.3-i*.8,.23,2.13-i*.56,i===0?red:ink,0,'canopy');
    for(let s of [-1,1]){
      box(0,.57,Z*s,28,1.14,.15,white,9);box(X*s,.57,0,.15,1.14,24,white,9);
      for(let i=-13;i<=13;i++){
        box(i,1,Z*s,.11,2,.13,wood);box(i,1.21,Z*s,1,.14,.2,wood);
        if(Math.abs(i)<12){box(X*s,1,i,.11,2,.13,wood);box(X*s,1.21,i,.2,.14,1,wood);}
      }
    }
    function tree(x,z,k){
      drum(x,1.85,z,.32,3.7,wood,2);
      solid(x,2,z,.68,4,.68,'tree');
      for(let s of [-1,1])box(x+s*.61,2.46,z,.32,2,.35,wood,0,'',-s*.73);
      for(let i=0;i<7;i++){
        const a=k+i*2.39,r=i<5?1.54:.54;
        ball(x+r*Math.cos(a),3.72+.27*i,z+r*Math.sin(a),1.55,[0xff84a7,0xffabc3,0xffc4d8,0xffdfed][Math.floor(i/2)],1.15,1.5,10);
      }
      solid(x,4.43,z,4.9,2.84,4.9,'canopy');
    }
    for(const [i,[x,z]] of [[-11,-9],[-6,-9],[-11,-3],[-8,1],[-12,9],[11,-9],[12,1],[6,10],[1,-10]].entries())tree(x,z,i);
    for(let i=0;i<5;i++){
      const x=-5.8-i*1.4,z=-5+1.25*(i%2);
      solid(x,.97,z,.81,1.94,.81,'lantern');
      drum(x,.45,z,.24,.9,0x808e8d);drum(x,.86,z,.46,.22,ink,0,6);
      box(x,1.24,z,.54,.57,.54,0xffde86,9);
      turn(x,1.69,z,.61,.46,.61,0x516579,[[0,-.5],[1,-.5],[.31,.32],[0,.5]],6);
      ball(x,1.99,z,.13,gold);
    }
    bench(-8,-1.25);bench(-7,-6.75);
    // Flowering verges keep a clear path to both sets of steps.
    for(const x of [-13.65,13.65])for(let j=0;j<7;j++){
      const z=-7+j*2;
      ball(x,.37,z,.65,0x86be54,.42,.81,9);
      solid(x,.38,z,.7,.76,1.48,'shrub');
      for(let k=0;k<3;k++)ball(x-.3+.29*k,.76,z+.28*(k-1),.16,k===1?cream:pink,.13,.15,7);
    }
    // Festival stalls and hanging paper lanterns.
    for(let i=0;i<3;i++){
      const x=6.55+2.59*i,z=-5+i*.46,c=[red,mint,gold][i];
      box(x,.55,z,2.54,1.1,1.55,white,2,'counter');
      box(x,1.1,z,2.58,.13,1.68,ink);
      for(let s of [-1,1])box(x+s*1.18,1.86,z-.55,.14,2.18,.14,wood,0,'pillar');
      box(x,2.84,z,2.59,.26,2.3,c,0,'canopy');
      for(let j=0;j<8;j++){
        const u=x+(j-3.5)*2.59/8;
        box(u,2.94,z,.324,.21,2.31,j%2?cream:c);
        box(u,2.64,z+1.1,.324,.44,.14,j%2?cream:c);
        ball(u,2.44,z+1.1,.162,j%2?cream:c,.16,.075,8);
        ball(u,1.35,z,.16,palette[j%5],.17,.16,8);
      }
      for(let u of [x-.89,x+.89]){
        ball(u,2.03,z+.66,.28,red,.39);drum(u,1.7,z+.66,.16,.09,ink);
        drum(u,2.43,z+.66,.1,.2,ink);
      }
    }
    // Flush pond and stepping stones, with a crossable curb on every side.
    box(-8,.012,6.6,7.6,.024,5.6,white,8);
    for(let s of [-1,1]){
      box(-8+s*3.8,.095,6.6,.32,.19,5.9,0x9d9693,0,'curb');
      box(-8,.095,6.6+s*2.8,7.3,.19,.32,0xb5ada6,0,'curb');
    }
    for(let i=0;i<6;i++){
      const x=-10.94+1.16*i,z=6.6+Math.cos(i);
      drum(x,.1,z,.51,.2,cream,0,8);solid(x,.1,z,.89,.2,.89,'island');
    }
    for(let i=0;i<9;i++){
      const x=-12+i*1.06,z=10.66;
      ball(x,.54,z,.71,i%2?0x7bae55:0x4ba574,.6);
      ball(x,.23,z-.47,.44,0x6d8085,.32,.39,8);solid(x,.55,z,1.15,1.1,1.35,'shrub');
    }
    // Daruma, patterned balls, cushions and pinwheels.
    box(8,.29,6,6.7,.58,4.5,white,2,'island');
    for(let i=0;i<3;i++){
      const x=5.9+i*2.1;
      box(x,.72,5,1.82,.28,1.65,palette[i],7,'seat');
      ball(x,1.65,5,.79,[red,gold,mint][i],.87);
      ball(x,1.83,5.57,.64,cream,.48,.24);
      solid(x,1.7,5,1.44,1.63,1.5,'doll');
      for(let s of [-1,1]){
        ball(x+s*.245,1.88,5.8,.105,ink);
        box(x+s*.23,2.08,5.8,.31,.064,.04,ink,0,'',s*.29);
      }
      for(let j=0;j<3;j++){
        const u=x+(j-1)*.63;
        turn(u,.9,7,.31,.62,.31,palette[i+j],sphere,10,4);solid(u,.9,7,.6,.64,.6,'toy');
      }
    }
    for(let x of [5,8,11]){
      drum(x,1.6,2,.09,3.2,wood);solid(x,1.6,2,.21,3.2,.21,'slender');
      for(let j=0;j<4;j++){
        const a=j*Math.PI/2+.27;
        box(x+.46*Math.cos(a),3+.46*Math.sin(a),2.1,.91,.37,.085,palette[j],0,'',a+.28);
      }
      ball(x,3,2.19,.16,gold);
    }
  }
  plan.triangles=faces.length/3;plan.meshes=chunks.length;plan.fbx=[...names];
  if(plan.triangles<20000||plan.triangles>55000)throw Error(id+' '+plan.triangles);
  return packMesh({side:4,chunks,xyz:Buffer.from(Int32Array.from(xyz).buffer),uv:Buffer.from(Float32Array.from(uv).buffer),
    normals:Buffer.from(Int8Array.from(normals).buffer),tint:Buffer.from(tint),faces:Buffer.from(Uint32Array.from(faces).buffer)});
}
async function build(page){
  record('house',require('../'+plans).layouts.house.triangles);
  for(const id of ['market','street'])await legacy(page,id);
  for(const id of ['gallery','garden']){
    const mesh=world(id),atlas=await page.evaluate(textureSheet,id==='garden');
    record(id,extra[id].triangles,{atlas,format:'planes1',mesh});
  }
  const base=fs.readFileSync(plans,'utf8').split('// P3')[0].trimEnd();
  fs.writeFileSync(plans,base+'\n// P3\nObject.assign((typeof module==="object"?module.exports:window.SG).layouts,'+JSON.stringify(extra)+');\n');
  fs.writeFileSync('maps/manifest.json',JSON.stringify(manifest,null,2)+'\n');
  fs.writeFileSync('data/maps-manifest.js','(typeof module==="object"?module.exports:window.SG).mapManifest='+JSON.stringify(manifest)+';\n');
}
const browser=await chromium.launch({channel:'chrome'});
try{
  const page=await browser.newPage({viewport:{width:1280,height:720}});
  if(!process.argv.includes('--thumbs'))await build(page);
  if(!process.argv.includes('--packs'))await thumbnails(page);
}finally{await browser.close();}

async function thumbnails(page){
  const service=(await import('../../server/room-server.js')).createRoomServer();
  const {port}=await service.listen(0,'127.0.0.1');
  try{
    page.on('pageerror',console.error);
    page.on('console',m=>{if(m.type()==='error')console.error(m.text());});
    await page.goto('http://127.0.0.1:'+port+'/?seed=7');
    await page.waitForFunction(()=>window.__ready||window.__error);
    for(const entry of JSON.parse(fs.readFileSync('maps/manifest.json'))){
      const data=await page.evaluate(async id=>{
        if(window.__error)throw Error(window.__error);
        await SG.mapLoader.ensureMap(id);
        const [eye,look,fov]=SG.mapViews[id],scene=new THREE.Scene();
        scene.environment=SG.scene.environment;
        const room=SG.buildRoom(scene,{map:id}),cam=new THREE.PerspectiveCamera(fov,16/9,.045,160);
        cam.layers.enable(1);cam.position.set(...eye);cam.lookAt(...look);
        SG.post.render(scene,cam,0);
        const c=document.createElement('canvas');c.width=576;c.height=324;
        c.getContext('2d').drawImage(SG.post.renderer.domElement,0,0,c.width,c.height);
        room.dispose();
        let q=.94,data;
        do{data=c.toDataURL('image/webp',q);q-=.04;}while(data.length>59900&&q>.42);
        return data;
      },entry.id);
      fs.writeFileSync(entry.thumb,raw(data));
      console.log(entry.id,raw(data).length);
    }
  }finally{await service.close();}
}
