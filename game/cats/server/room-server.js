import http from 'http';
import crypto from 'crypto';
import fs from 'fs';
import path from 'path';
import { URL } from 'url';
import {require} from './server.js';
const bundled=fs.existsSync(path.resolve(import.meta.dirname,'../index.html'));
const Core=bundled?require('../src/core/rules.js'):require('../web/src/core/rules.js');
const D=bundled?require('../src/render/maps.js'):require('../web/src/render/maps.js');
const defaults=bundled?require('../data/rules.json'):require('../web/data/rules.json');
const WEB=path.resolve(import.meta.dirname,bundled?'..':'../web');
const {PROTO_VERSION,regions}=require(bundled?'../src/platform/adapter.js':'../web/src/platform/adapter.js');
const hashPassword=value=>crypto.createHash('sha256').update(value).digest();
const reject=(ws,reason)=>ws.send({type:'error',proto:PROTO_VERSION,reason,
  text:reason==='version'?'Incompatible version. Update the game.':reason});
const MAX = 12 * 1024 * 1024;
const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const random = () => crypto.randomBytes(18).toString('hex');
const clamp = (x,a,b,d=a) => Number.isFinite(x) ? Math.min(b,Math.max(a,x)) : d;
const clean = (s,n) => typeof s==='string' ? s.replace(/[<>&\x00-\x1f]/g,'').trim().slice(0,n) : '';
const decode = buf => new TextDecoder('utf8',{fatal:true}).decode(buf);

// RFC 6455, no extensions. Control frames can interrupt a fragmented message.
function peer(socket, head, receive, departed) {
  let buffer=Buffer.alloc(8192), input=buffer.subarray(0,0), parts=[], kind=0, size=0, ended=false, alive=true;
  let count=0, bytes=0, since=Date.now();
  function write(op,data) {
    if (ended || socket.destroyed) return;
    if (socket.writableLength>48*1024*1024) return socket.destroy();
    const n=data.length, h=Buffer.alloc(n<126?2:n<=65535?4:10);
    h[0]=128|op;
    if(n<126) h[1]=n;
    else if(n<=65535){h[1]=126;h.writeUInt16BE(n,2);}
    else {h[1]=127;h.writeBigUInt64BE(BigInt(n),2);}
    socket.write(Buffer.concat([h,data]));
  }
  function stop(code=1000,reply) {
    if(ended) return;
    const b=Buffer.alloc(2); b.writeUInt16BE(code);
    write(8,reply||b); ended=true; socket.end(); socket.setTimeout(1500,()=>socket.destroy());
  }
  const client={send:msg=>write(1,Buffer.from(JSON.stringify(msg))),stop,
    ping(){if(!alive) return socket.destroy(); alive=false;write(9,Buffer.alloc(0));}};
  function read(chunk) {
    if(Date.now()-since>1000){since=Date.now(); count=bytes=0;}
    if((bytes+=chunk.length)>36*1024*1024) return stop(1009);
    if(ended)return;
    // Compact once per TCP read. Grow geometrically for a PNG spanning many reads.
    const needed=input.length+chunk.length;
    if(needed>buffer.length)buffer=Buffer.allocUnsafe(Math.max(needed,buffer.length*2));
    input.copy(buffer,0);chunk.copy(buffer,input.length);input=buffer.subarray(0,needed);
    while(!ended && input.length>=2) {
      const a=input[0],op=a&15,fin=a&128,b=input[1],tag=b&127;
      if((a&112)||!(b&128)||![0,1,2,8,9,10].includes(op)||
        (op>=8 && (!fin||tag>125)) || (op<8 && !!op===!!kind)) return stop(1002);
      let n=tag, i=n<126?2:n===126?4:10;
      if(input.length<i+4) return;
      if(i===4) {n=input.readUInt16BE(2);if(n<126)return stop(1002);}
      if(i===10) {if(input[2]&128)return stop(1002);n=Number(input.readBigUInt64BE(2));if(n<=65535)return stop(1002);}
      if(n+(op<8?size:0)>MAX) return stop(1009);
      if(input.length<i+4+n) return;
      const data=input.subarray(i+4,i+4+n);
      for(let j=0;j<n;j++) data[j]^=input[i+(j&3)];
      input=input.subarray(i+4+n);
      if(op===8) {
        if(n===1) return stop(1002);
        if(n>=2){
          const code=data.readUInt16BE();
          if(code<1000||[1004,1005,1006].includes(code)||(code>1014&&code<3000)||code>=5000)return stop(1002);
          try{decode(data.subarray(2));}catch{return stop(1007);}
        }
        return stop(1000,data);
      }
      if(op===9){write(10,data);continue;}
      if(op===10){alive=true;continue;}
      kind=kind||op; parts.push(Buffer.from(data));size+=n;
      if(parts.length>4096)return stop(1009);
      if(!fin)continue;
      const payload=Buffer.concat(parts,size);parts=[];size=kind=0;
      if(++count>180)return stop(1008);
      let str,msg;
      try{str=decode(payload);}catch{return stop(1007);}
      try{msg=JSON.parse(str);}catch{continue;}
      if(msg && typeof msg.type==='string'){
        if(msg.type!=='skin'&&payload.length>128*1024)return stop(1009);
        try{receive(client,msg);}catch(error){console.error('Invalid room message',error.message);return stop(1008);}
      }
    }
  }
  socket.setNoDelay(true);
  socket.on('error',()=>socket.destroy()).on('end',()=>socket.destroy())
    .on('close',()=>departed(client)).on('data',read);
  if(head.length) queueMicrotask(()=>read(head));
  return client;
}

function options(o) {
  const s={name:clean(o.name,22)||'Paw Club',public:o.public!==false,bots:!!o.bots,
    map:o.map==='random'?D.maps[crypto.randomInt(D.maps.length)]:D.maps.includes(o.map)?o.map:D.maps[0],
    mode:['infection','basic','double','reverse','team'].includes(o.mode)?o.mode:'infection'};
  for(const [k,min,max,d] of [['maxPlayers',2,16,6],['dogs',1,3,1],['ammo',1,99,5],
    ['prep',5,999999,60],['seek',10,999999,300],['reveal',5,999999,30],
    ['meowEvery',defaults.cat.forcedMeowMinSec,600,defaults.cat.forcedMeowSec],['boardEvery',1,600,30],['fHorror',0,3,0],['fMosaic',0,3,0]])
    s[k]=Math.round(clamp(o[k],min,max,d));
  for(const k of ['night','breedEyes','paintAids','knockNoise','board','unlimited','fMono'])s[k]=!!o[k];
  s.forcedMeow=o.forcedMeow!==false && o.forcedMeow!==0 && o.meowEvery!==0;
  if(!s.forcedMeow)s.meowEvery=0;
  if(s.mode==='reverse')s.seek=90;
  return s;
}
const breeds=['mochi','tofu','azuki','daifuku','muscle','origami','octopus'];
const poses='stand crouch tuck splits handstand starfish prone tpose squat kneel facepalm point bothUp pawsup akimbo flamingo leanBack bend crossLeg wallSplat'.split(' ');
function body(x,z,yaw=0){return {x,y:0,z,yaw,pitch:0,speed:0,pose:'stand',amount:1,eye:1.16,height:1};}
function resetStamina(p) {
  p.stamina=1; p.exhausted=false; p.staminaDelay=0;
}
// Measure accepted horizontal displacement on the server clock, never the reported speed.
function updateStamina(p,dt,speed,walkSpeed) {
  if(!p.exhausted && speed>walkSpeed+.45){
    p.staminaDelay=.38;
    p.stamina-=dt/2.4;
    if(p.stamina<=1e-9){p.stamina=0;p.exhausted=true;}
  }else{
    const rest=Math.max(0,dt-p.staminaDelay);
    p.staminaDelay=Math.max(0,p.staminaDelay-dt);
    p.stamina=Math.min(1,p.stamina+rest*(speed > .01 ? .34 : .42));
    if(p.stamina>=.35)p.exhausted=false;
  }
}
function movement(old,v,dt,plan,hider,sealed=false) {
  if(!v || ![v.x,v.y,v.z,v.yaw].every(Number.isFinite))return old;
  const dist=Math.hypot(v.x-old.x,v.y-old.y,v.z-old.z);
  const {x0,x1,z0,z1}=plan.bounds;
  const step=defaults.move.stepUp,restore=hider&&D.restoreSweep(old,v,step);
  if(dist>Math.min(2,dt)*9+.55 && !restore || v.x<x0||v.x>x1||v.z<z0||v.z>z1||v.y<-.1||v.y>plan.ceiling)return old;
  const vec=a=>Array.isArray(a)&&a.length===3&&a.every(x=>Number.isFinite(x)&&Math.abs(x)<=1.001);
  const cling=vec(v.cling?.n)&&vec(v.cling?.f)?{n:v.cling.n,f:v.cling.f}:null;
  const radius=(hider?defaults.cat:defaults.dog).bodyRad-.002;
  if(v.cling){
    if(!cling)return old;
    const [nx,ny,nz]=cling.n;
    if(Math.abs(nx)+Math.abs(ny)+Math.abs(nz)!==1||![nx,ny,nz].every(Number.isInteger))return old;
    const x=v.x-nx*.015,y=v.y-ny*.015,z=v.z-nz*.015;
    if(!plan.blocks.some(p=>!p.noClimb && x>p.x0&&x<p.x1&&z>p.z0&&z<p.z1&&y>p.y0&&y<p.y1 &&
        (ny ? ny===-1&&!p.noTop&&Math.abs(p.y0-v.y)<.02 :
          v.y<=p.maxClimbY+.001&&Math.abs(nx?v.x-p[nx>0?'x1':'x0']:v.z-p[nz>0?'z1':'z0'])<.02)))return old;
  }
  // Sweep at sub-radius intervals. Climb coordinates are surface contacts,
  // so offset them to the outside of the face before testing the path.
  const center=(a,c)=>[a.x+(c?.n[0]||0)*(radius+.004),a.y,a.z+(c?.n[2]||0)*(radius+.004)];
  const a=center(old,old.cling),b=center(v,cling),out=[];
  const count=Math.max(1,Math.ceil(Math.hypot(...b.map((x,i)=>x-a[i]))/.09));
  const height=clamp(v.height,hider ? .18 : .6,2.6,1);
  for(let i=1;i<=count;i++){
    const [x,y,z]=a.map((u,j)=>u+(b[j]-u)*i/count);
    const bodyHeight=restore&&i<count?old.height:height;
    if(sealed&&D.pushOut(plan.gates,x,z,radius,y+step,y+bodyHeight,out,null,null,step))return old;
    if(!cling&&!v.air && plan.blocks.some(p=>p.noTop&&Math.abs(y-p.y1)<.025&&
       Math.hypot(Math.max(0,p.x0-x,x-p.x1),Math.max(0,p.z0-z,z-p.z1))<radius))return old;
    if(cling||(old.cling && i<count)){
      // A ceiling attachment or a mantle is not a standing capsule.
      if(plan.blocks.some(p=>x>p.x0&&x<p.x1&&z>p.z0&&z<p.z1&&y>p.y0+.001&&y<p.y1-.001))return old;
    }else if(D.pushOut(plan.blocks,x,z,radius,y+step,y+bodyHeight,out,null,null,step))return old;
  }
  return {x:v.x,y:v.y,z:v.z,yaw:v.yaw%(Math.PI*2),pitch:clamp(v.pitch,-1.56,1.56,0),
    speed:clamp(v.speed,0,6),pose:poses.includes(v.pose)?v.pose:'stand',amount:clamp(v.amount,0,1,1),
    flat:!!v.flat,air:!!v.air,cling,eye:clamp(v.eye,.76,1.34,1.16),height:clamp(v.height,.09,2.6,1)};
}
// Validate container and declared dimensions before retaining a client snapshot.
export function validSkin(s){
  const limit=2.5*1024*1024;
  if(typeof s!=='string'||s.length>Math.ceil(limit/3)*4+23)return false;
  const prefix=/^data:image\/(png|webp);base64,/.exec(s);
  if(!prefix)return false;
  const body=s.slice(prefix[0].length);
  if(body.length%4||!/^[A-Za-z0-9+/]+={0,2}$/.test(body))return false;
  const b=Buffer.from(body,'base64'),n=b.length;
  const square=(w,h)=>w===h&&(w===512||w===1024);
  const tag=i=>b.toString('latin1',i,i+4);
  if(n>limit||n<25)return false;
  if(prefix[1]==='png'){
    return n>=45&&b.toString('hex',0,8)==='89504e470d0a1a0a'&&b.readUInt32BE(8)===13&&
      tag(12)==='IHDR'&&square(b.readUInt32BE(16),b.readUInt32BE(20))&&tag(n-8)==='IEND';
  }
  if(tag(0)!=='RIFF'||b.readUInt32LE(4)!==n-8||tag(8)!=='WEBP')return false;
  let frame=false,canvas=0;
  for(let i=12;i<n;){
    if(i+8>n)return false;
    const kind=tag(i),len=b.readUInt32LE(i+4),p=i+8;
    i=p+len+(len&1);
    if(i>n)return false;
    let w,h;
    if(kind==='VP8X'){
      if(p!==20||len!==10||(b[p]&0xc3))return false;
      w=b.readUIntLE(p+4,3)+1;h=b.readUIntLE(p+7,3)+1;canvas=w;
    }else if(kind==='VP8 '){
      if(frame||len<10||b[p]&1||b.readUIntBE(p+3,3)!==0x9d012a)return false;
      w=b.readUInt16LE(p+6)&16383;h=b.readUInt16LE(p+8)&16383;frame=true;
    }else if(kind==='VP8L'){
      if(frame||len<5||b[p]!==47||b[p+4]&224)return false;
      const bits=b.readUInt32LE(p+1);
      w=(bits&16383)+1;h=((bits>>>14)&16383)+1;frame=true;
    }else if(!canvas||kind==='ANIM'||kind==='ANMF')return false;
    else continue;
    if(!square(w,h)||canvas&&canvas!==w)return false;
  }
  return frame;
}
function validOps(ops){
  const triple=a=>Array.isArray(a)&&a.length===3&&a.every(x=>Number.isFinite(x)&&Math.abs(x)<=255);
  return Array.isArray(ops)&&ops.length<=128&&ops.every(op=>{
    if(!op||!['fill','undo','dab','stamp','end'].includes(op.kind))return false;
    if(op.kind==='undo'||op.kind==='end')return true;
    if(!triple(op.rgb)||![op.rough,op.metal,op.size,op.opacity,op.hard].every(x=>Number.isFinite(x)&&x>=0&&x<=1))return false;
    if(op.kind==='fill')return !op.parts||Object.keys(op.parts).every(k=>/^\d{1,3}$/.test(k)&&op.parts[k]===true);
    if(!triple(op.point))return false;
    if(op.kind==='stamp')return triple(op.u)&&triple(op.v)&&typeof op.id==='string'&&/^[a-zA-Z0-9]{1,20}$/.test(op.id);
    return !op.pattern||triple(op.dir)&&triple(op.perp)&&triple(op.rgb2);
  })&&JSON.stringify(ops).length<80000;
}
function aim(o,t){
  const delta=t.map((x,i)=>x-o[i]),distance=Math.hypot(...delta)||.001;
  return {distance,dir:delta.map(x=>x/distance)};
}
// The browser and room server consume identical walkable surfaces and cover.
function clear(o,t,map){
    // Segment vs shared boxes, including the sides and undersides of elevated surfaces.
    for(const {x0,y0,z0,x1,y1,z1,kind} of map.blocks){
      if(kind==='limit'||kind==='rail')continue;
      let lo=0,hi=1;
      for(const [i,min,max] of [[0,x0,x1],[1,y0,y1],[2,z0,z1]]){
        const v=t[i]-o[i];
        if(Math.abs(v)<1e-8){
          if(o[i]<=min||o[i]>=max){hi=-1;break;}
        }else{
          const a=(min-o[i])/v,b=(max-o[i])/v;
          lo=Math.max(lo,Math.min(a,b));hi=Math.min(hi,Math.max(a,b));
          if(lo>=hi)break;
        }
      }
      if(lo<hi)return false;
    }
    return true;
}
function center(b){return [b.x,b.y+(b.cling?0:b.height*.5),b.z];}
function eye(b){return [b.x,b.y+b.eye,b.z];}
function projection(o,d,b,map){
  const t=center(b),{distance,dir}=aim(o,t),cos=dir.reduce((a,x,i)=>a+x*d[i],0);
  return {distance,cos,off:distance*Math.sqrt(Math.max(0,1-cos*cos)),visible:clear(o,t,map)};
}
function room(code,opts,remove){
  const {reserved,region:requested}=opts;
  const region=requested==='lan'||regions.slice(1).includes(requested)?requested:'asia-east';
  const digest=typeof opts.password==='string'&&opts.password?hashPassword(opts.password):null;
  const metadata={proto:PROTO_VERSION,region,locked:!!digest};
  const settings=options(opts),rules=structuredClone(defaults);
  // Legacy protocol 2 clients do not send a partyPass.
  const passCount=value=>value===undefined?undefined:Math.round(clamp(value,-1,999,0));
  let pass=passCount(opts.partyPass),sponsor='';
  opts=null; // Never retain the raw creation payload.
  function configure(){
    Object.assign(rules.round,{prepSec:settings.prep,seekSec:settings.seek,revealSec:settings.reveal});
    Object.assign(rules.dog,{startAmmo:settings.ammo,unlimited:settings.unlimited});
    rules.overlooked.boardEverySec=settings.boardEvery;
    return {map:settings.map,mode:settings.mode,prepSec:settings.prep,seekSec:settings.seek,
      meowEvery:settings.meowEvery,ammoText:settings.unlimited?'無限彈':'限彈 '+settings.ammo+' 發',
      filters:[settings.fMono&&'單色',settings.fHorror&&'恐怖',settings.fMosaic&&'馬賽克'].filter(Boolean)};
  }
  let summary=configure();
  const created=Date.now();
  const members=new Map(),reserve=random();
  let host=null,seed=0,seq=0,st,deadline=Date.now()+30000,last=Date.now(),scoreAt=0,callAt=0;
  const all=()=>[...members.values()], humans=()=>all().filter(p=>!p.bot&&p.ws);
  const info=()=>({...metadata,code,name:settings.name,host:members.get(host)?.name||'Host',players:humans().length,
    maxPlayers:settings.maxPlayers,...summary,phase:st.phase,age:Math.floor((Date.now()-created)/1000)});
  function player(ws,bot=false){
    const id='p'+(++seq),p={id,ws,bot,name:(bot?'Bot ':'Player ')+seq,token:random(),breed:breeds[0],dog:'shiba',size:1};
    members.set(id,p);
    if(ws){ws.p=p;ws.room=api;}
    reset(p);return p;
  }
  function spawnDog(i){
    const [x,z,y]=D.dogPad(i,settings.map);
    return {...body(x,z,D.layouts[settings.map].dogYaw),y};
  }
  function respawnHunter(p,i){
    const v=spawnDog(i);
    Object.assign(v,D.hunterSpawn(layout,layout.blocks,v.x,v.z,v.y,v.yaw,rules.dog.bodyRad));
    p.hunter=v;p.hunterSpawn={...v};p.moved=Date.now();
  }
  function reset(p){
    resetStamina(p);
    const i=all().indexOf(p);
    Object.assign(p,{v:spawnDog(i),spawn:spawnDog(0),hunterSpawn:null,unstuckAt:0,
      team:'cat',preview:false,ready:false,mat:false,skin:null,clones:[],cool:[0,0],likes:0,liked:false,hunter:null,moved:0,wp:0,nextShot:0,practice:0,dogSeed:null,dogSkin:null});
  }
  let layout;
  function layoutForRound(roundSeed){
    seed=roundSeed;
    const base=D.layouts[settings.map];
    const props=D.randomClusters(settings.map,seed);
    layout={...base,blocks:base.blocks.concat(props.map(p=>p.block))};
    if(seed&&settings.bots){
      const nav=D.roundNav(base,props,rules.dog.bodyRad+.035);
      layout.patrol=base.tour.flatMap((cell,i,tour)=>D.path(nav,cell,tour[(i+1)%tour.length])||[]);
    }
  }
  function lobby(){
    for(const p of all())if(!p.ws)members.delete(p.id);else reset(p);
    if(host&&!members.has(host))migrate();
    st=Core.createState(all(),rules,Math.random,'basic');layoutForRound(0);
  }
  // No hider-derived transforms, clones or paint are present on a hunter's wire in prep.
  function visible(to,p){
    return to===p||st.phase!=='prep'||p.team==='dog'||(to.team==='cat'&&st.mode!=='double');
  }
  function send(msg,source,except){
    for(const t of humans())if(t!==except&&(!source||visible(t,source)))t.ws.send(msg);
  }
  function sync(events=[],full=false,only=null){
    for(const t of only?[only]:humans()){
      const actors=all().filter(p=>visible(t,p)).map(p=>({
        id:p.id,name:p.name,bot:p.bot,breed:p.breed,dog:p.dog,size:p.size,team:p.team,v:p.v,hunter:p.hunter,
        endurance:full&&t===p&&p.team==='cat'&&!st.players[p.id].hunter
          ?{stamina:p.stamina,exhausted:p.exhausted,staminaDelay:p.staminaDelay}:undefined,
        preview:p.preview,ready:p.ready,mat:p.mat,likes:p.likes,clones:p.clones.map(({slot,v,breed,size})=>({slot,v,breed,size}))}));
      t.ws.send({type:'state',code,me:t.id,host,roomSeed:seed,settings,summary,st,events,actors,full});
      if(full)for(const p of all())if(visible(t,p)){
        if(p.dogSkin)t.ws.send({type:'skin',id:p.id,...p.dogSkin});
        if(p.skin)t.ws.send({type:'skin',id:p.id,...p.skin});
        for(const c of p.clones)if(c.skin)t.ws.send({type:'skin',id:p.id,slot:c.slot,...c.skin});
      }
      if(full)t.ws.send({type:'aligned'});
    }
  }
  function apply(action){
    const prev=st.phase,r=Core.apply(st,action,rules);
    // Hold the last transition until the painters have flushed their final
    // brush batch and both atlases. A stalled tab cannot hold the room open.
    if(prev==='prep'&&r.state.phase==='seek'&&action.type!=='skip'){
      if(!sealing){
        const pending=new Set(humans().map(p=>p.id));
        if(pending.size){
          sealing={pending,until:Date.now()+1400};
          if(action.type==='vote')st.votes[action.id]=true;
          for(const id of pending)members.get(id).ws.send({type:'seal'});
          return;
        }
      }else return;
    }
    st=r.state;
    // Core handles cooldown and ammo depletion. A popped clone is neither
    // a capture nor a miss, so suppress the miss before tracking streaks.
    if(action.type==='shoot'&&action.decoy&&r.events.some(e=>e.type==='miss')){
      const dog=st.players[action.dog];
      dog.misses--;dog.missStreak=0;
      r.events=r.events.filter(e=>e.type!=='miss');
    }
    if(action.type==='shoot'&&rules.dog.unlimited){
      const dog=st.players[action.dog];
      for(const event of r.events){
        if(event.type==='hit')dog.missStreak=0;
        if(event.type==='miss'&&!event.free&&++dog.missStreak>=3){
          dog.missStreak=0;
          dog.overheatUntil=action.now+2.5;
          event.overheated=true;
        }
      }
    }
    D.trackRound(st,r.events,rules);
    if(st.phase==='lobby'&&st.battle?.half===1)return start(st.battle);
    const changed=prev!==st.phase;
    if(changed){
      last=Date.now();sealing=null;
      if(st.phase==='lobby')lobby();
      if(st.phase==='seek'){
        for(const q of Object.values(st.players))q.missStreak=q.overheatUntil=0;
        scoreAt=0;callAt=settings.meowEvery;
        if(st.mode==='double')all().forEach(respawnHunter);
      }
    }
    for(const e of r.events){
      if(e.type==='out')members.get(e.cat).clones=[];
      if(e.type==='infected'){
        const p=members.get(e.cat);
        respawnHunter(p,all().indexOf(p));
      }
    }
    if(action.type==='overlook'){
      if(r.events.length)send({type:'score',events:r.events});
    }else if(action.type!=='tick'||r.events.length)sync(r.events,changed);
  }
  function start(first){
    if(st.phase!=='lobby')return;
    if(!first&&['garden','gallery'].includes(settings.map)&&pass===0)
      return send({type:'notice',reason:'passNeeded'});
    if(settings.bots&&!first)while(members.size<settings.maxPlayers)player(null,true);
    if(members.size<2)return send({type:'notice',reason:'needTwo'});
    if(!first&&pass>0&&['garden','gallery'].includes(settings.map))pass--;
    const pool=all();
    for(let i=pool.length-1;i>0;i--){
      const j=crypto.randomInt(i+1);
      [pool[i],pool[j]]=[pool[j],pool[i]];
    }
    const priority=p=>p.wish==='dog'?2:p.wish==='cat'?-1:Number(p.mat);
    pool.sort((a,b)=>priority(b)-priority(a));
    const dogs=first?pool.filter(p=>first.sides[p.id]==='A'):
      pool.slice(0,settings.mode==='team'?Math.floor(pool.length/2):Math.min(settings.dogs,pool.length-1));
    let catIndex=0;
    const {spots,hide}=D.layouts[settings.map];
    layoutForRound(crypto.randomInt(1,2147483647));
    all().forEach((p,i)=>{
      if(!first&&settings.mode!=='double'&&p.wish===(dogs.includes(p)?'dog':'cat'))p.wish=null;
      const previewSkin=p.dogSkin;
      reset(p);
      if(settings.mode!=='double' && dogs.includes(p)){
        p.team='dog';p.dogSkin=previewSkin;p.v=spawnDog(dogs.indexOf(p));
        p.v.height=1.4;p.spawn={...spawnDog(0),height:1.4};
      }else{
        const bank=p.bot?hide:spots;
        const [x,z,y=0]=bank[catIndex%bank.length];
        p.v=body(x+(catIndex>=bank.length?.68:0),z);p.v.y=y;p.spawn={...p.v};catIndex++;
        if(p.bot){p.breed=breeds[i%breeds.length];p.v.pose=poses[2+i%18];}
      }
    });
    st=Core.createState(all(),rules,Math.random,['reverse','team'].includes(settings.mode)?'basic':settings.mode);
    if(settings.mode==='team')st.battle=D.battle(all(),first);
    for(const p of all())if(!p.ws&&!p.bot&&!p.until)Object.assign(st.players[p.id],{connected:false,out:true});
    apply({type:'start'});
  }
  function targets(p){
    return all().filter(q=>q!==p&&q.team==='cat'&&(st.mode==='double'?!st.players[p.id].found.includes(q.id):!st.players[q.id].out));
  }
  function shoot(p,dir,limit){
    const s=st.players[p.id],now=st.seekElapsed;
    const warm=st.phase==='prep';
    if((!warm&&st.phase!=='seek')||!s.hunter||!Array.isArray(dir)||dir.length!==3||!dir.every(Number.isFinite)||Math.abs(Math.hypot(...dir)-1)>.001)return;
    if(warm?Date.now()<p.practice:now<s.overheatUntil||now-s.lastShot<rules.dog.shotIntervalSec||(!settings.unlimited&&s.ammo<=0))return p.ws?.send({type:'dry'});
    const v=p.hunter||p.v,o=eye(v),cp=Math.cos(v.pitch);
    const facing=dir[0]*Math.sin(v.yaw)*cp+dir[1]*Math.sin(v.pitch)+dir[2]*Math.cos(v.yaw)*cp;
    if(facing<.9)return;
    let hit=null,slot=null,fleeing=false,range=clamp(limit,0,rules.dog.range,rules.dog.range);
    let friend=null;
    for(const q of all()){
      if(q===p||!st.players[q.id].hunter)continue;
      const b=q.hunter||q.v;
      const t=(b.x-o[0])*dir[0]+(b.z-o[2])*dir[2],k=t/Math.max(.001,1-dir[1]**2);
      if(k<=0||k>range||!clear(o,center(b),layout))continue;
      const h=o[1]+k*dir[1]-b.y;
      if(h<-.04||h>b.height+.06||Math.hypot(o[0]+k*dir[0]-b.x,o[2]+k*dir[2]-b.z)>.38+.035*k)continue;
      friend=q.id;range=k;fleeing=true;
    }
    if(!warm)for(const q of targets(p))for(const c of [q,...q.clones]){
      const r=projection(o,dir,c.v,layout),radius=.29*c.size;
      if(!r.visible||r.cos<=0||r.distance>range+radius)continue;
      if(r.cos>.96&&c.v.speed>rules.dog.fleeingSpeed)fleeing=true;
      // Capsule along the vertical extent, shortened for laid-flat poses.
      const f=(c.v.x-o[0])*dir[0]+(c.v.z-o[2])*dir[2],k=f/Math.max(.001,1-dir[1]**2);
      const vertical=o[1]+k*dir[1]-c.v.y;
      const side=Math.hypot(o[0]+k*dir[0]-c.v.x,o[2]+k*dir[2]-c.v.z);
      if(r.off<radius+r.distance*.025 || (k>0&&vertical>=0&&vertical<c.v.height&&side<radius)){
        hit=q.id;slot=c.slot??null;range=r.distance;
      }
    }
    const shotSeed=crypto.randomInt(1,2147483647);
    if(friend)members.get(friend).dogSeed=shotSeed;
    send({type:'blast',id:p.id,o,dir,hit,slot,friend,seed:shotSeed});
    if(warm){p.practice=Date.now()+380;return;}
    if(slot!==null){
      const owner=members.get(hit);
      owner.clones=owner.clones.filter(c=>c.slot!==slot);
      hit=null;fleeing=false;
    }
    apply({type:'shoot',dog:p.id,now,hit,fleeing,decoy:slot!==null});
  }
  function migrate(){
    const next=humans()[0]; // Map iteration preserves original join order.
    host=next?.id;
    if(next)send({type:'notice',reason:'newHost',name:next.name,host});
  }
  function leave(p,immediate=false){
    if(!p||!members.has(p.id))return;
    if(p.ws){p.ws.room=null;p.ws.p=null;p.ws=null;}
    if(!immediate&&st.phase!=='lobby'){p.until=Date.now()+10000;return;}
    p.until=0;p.token=null;
    if(host===p.id)migrate();
    if(!humans().length&&!all().some(q=>q.until))return remove();
    if(st.phase==='lobby'){
      members.delete(p.id);st=Core.createState(all(),rules,Math.random,'basic');sync();
    }else{
      apply({type:'disconnect',id:p.id});
      if(st.phase==='prep' && (!Core.catsAlive(st) || (st.mode!=='double'&&!Core.hunters(st).length))){
        apply({type:'skip'});apply({type:'disconnect',id:p.id});
      }else if(['prep','reveal'].includes(st.phase)&&humans().every(q=>st.votes[q.id]))apply({type:'skip'});
    }
  }
  function join(ws,m){
    let p=m.token&&all().find(q=>q.token===m.token&&!q.ws&&q.until>Date.now());
    if(!p){
      if(st.phase!=='lobby')return reject(ws,'started');
      if(members.size>=settings.maxPlayers)return reject(ws,'full');
      const owner=reserved&&!host&&m.token===reserve;
      if(!host&&reserved&&!owner)return reject(ws,'pending');
      if(digest&&!owner&&m.type!=='create'){
        if(!m.password||typeof m.password!=='string')return reject(ws,'required');
        if(!crypto.timingSafeEqual(digest,hashPassword(m.password)))return reject(ws,'wrong');
      }
      p=player(ws);host=host||p.id;
      p.name=clean(m.nickname,20)||p.name;
      st=Core.createState(all(),rules,Math.random,'basic');
    }else{p.ws=ws;ws.room=api;ws.p=p;p.until=0;host=host||p.id;}
    ws.send({type:'joined',...metadata,id:p.id,token:p.token,code});
    sync([],true,p);sync();
    if(sponsor&&pass&&st.phase==='lobby')ws.send({type:'notice',reason:'treated',name:sponsor});
  }
  function message(p,m){
    const s=st.players[p.id],phase=st.phase,cat=p.team==='cat'&&!s.out&&!p.hunter;
    const now=Date.now();
    if(m.type==='leave')return leave(p,true);
    if(m.type==='sealed'&&sealing){sealing.pending.delete(p.id);return;}
    if(m.type==='kick'&&host===p.id&&m.id!==p.id){
      const q=members.get(m.id);
      if(q?.ws){q.ws.send({type:'kicked'});leave(q,true);}
    }
    if(m.type==='settings'&&host===p.id&&phase==='lobby'&&m.settings){
      // Room identity, visibility and capacity stay fixed after creation.
      const {name,public:isPublic,bots,maxPlayers,map}=settings;
      Object.assign(settings,options({...settings,...m.settings,name,public:isPublic,bots,maxPlayers}));
      if(map!==settings.map)sponsor='';
      if(m.settings.partyPass!==undefined)pass=passCount(m.settings.partyPass);
      summary=configure();layoutForRound(0);
      for(const [i,q] of humans().entries()){
        q.ready=false;
        if(map!==settings.map){
          // Carry the lottery choice and paint to the new map, never its coordinates.
          q.v=spawnDog(q.mat?4:i%8+(i%8>=4?1:0));q.moved=now;
          q.spawn=spawnDog(0);q.clones=[];resetStamina(q);
        }
      }
      return sync();
    }
    if(m.type==='wish'&&phase==='lobby'&&['cat','dog'].includes(m.side))p.wish=m.side;
    if(m.type==='treat'&&phase==='lobby'&&host===p.id&&m.map===settings.map){
      pass=Math.round(clamp(m.pass,-1,999,0));
      if(pass){
        sponsor=p.name;
        send({type:'notice',reason:'treated',name:sponsor});
      }
    }
    if(m.type==='quick'&&Number.isInteger(m.index)&&m.index>=0&&m.index<6&&now-(p.quick||0)>=2000){
      p.quick=now;send({type:'quick',index:m.index,id:p.id,name:p.name});
    }
    if(m.type==='ready'&&phase==='lobby'){
      p.ready=!p.ready;sync();if(humans().every(q=>q.ready))start();
    }
    if(m.type==='lobby'&&host===p.id&&phase!=='lobby'){
      sealing=null;last=Date.now();lobby();return sync([],true);
    }
    if(m.type==='start'&&host===p.id)return start();
    if(m.type==='vote'&&phase===m.phase&&['prep','reveal'].includes(phase))return apply({type:'vote',id:p.id});
    if(m.type==='chat'&&clean(m.text,40)&&now-(p.chat||0)>300){
      p.chat=now;send({type:'chat',id:p.id,name:p.name,text:clean(m.text,40)});
    }
    if(m.type==='rtc'&&typeof m.signal==='string'&&m.signal.length<24000){
      const to=members.get(m.id);
      if(to?.ws&&to!==p)to.ws.send({type:'rtc',id:p.id,signal:m.signal});
    }
    if(m.type==='like'&&phase==='reveal'&&!p.liked){
      const q=members.get(m.id);
      if(q&&p!==q){p.liked=true;send({type:'like',id:q.id,from:p.id,n:++q.likes});}
    }
    if(m.type==='unstuck' && (!m.phase||m.phase===phase) && phase!=='reveal' &&
        (cat||s.hunter) && now-p.unstuckAt>=1500){
      const field=p.hunter?'hunter':'v',plan=D.layouts[settings.map];
      const [x,z,y=0]=plan.start;
      const home=phase==='lobby'?spawnDog(0):p.hunter?p.hunterSpawn:
        p.spawn??{...body(x,z,plan.facing),y};
      p[field]={...home,cling:null,air:false,speed:0,pitch:0,pose:'stand'};
      p.moved=p.unstuckAt=now;resetStamina(p);
      if(phase==='lobby')p.mat=false;
      p.ws.send({type:'correct',v:p[field],phase,unstuck:true});
      return sync();
    }
    if(m.type==='move'&&m.phase===phase&&phase!=='reveal'&&(cat||s.hunter)){
      const field=p.hunter?'hunter':'v';
      const old=p[field],dt=Math.max(0,(now-p.moved)/1000);
      const hider=cat&&!s.hunter;
      let next=movement(old,m.v,dt,layout,hider,phase==='prep'),limited=false;
      if(hider&&p.exhausted&&next!==old){
        const dx=next.x-old.x,dz=next.z-old.z,distance=Math.hypot(dx,dz);
        const cap=rules.cat.walkSpeed*1.25,limit=cap*Math.min(dt,2);
        if(distance>limit){
          // Recheck collisions at the shortened endpoint as well as the requested one.
          next=movement(old,{...next,x:old.x+dx*limit/distance,z:old.z+dz*limit/distance},dt,layout,hider,phase==='prep');
          limited=true;
        }
        if(next!==old)next.speed=Math.min(next.speed,cap);
      }
      if(next===old||(phase==='prep'&&D.inEntry(next.x,next.z,settings.map)===cat)){
        p.ws.send({type:'correct',v:old,phase});
      }else{
        if(hider&&p.moved&&dt>0)updateStamina(p,dt,Math.hypot(next.x-old.x,next.z-old.z)/dt,rules.cat.walkSpeed);
        p[field]=next;p.moved=now;
        if(limited)p.ws.send({type:'correct',v:next,phase});
      }
      if(phase==='lobby'||phase==='prep'){
        if(breeds.includes(m.breed))p.breed=m.breed;
        if(['shiba','corgi','husky'].includes(m.dog))p.dog=m.dog;
        if([1,1.4,1.7].includes(m.size))p.size=m.size;
        p.mat=phase==='lobby'&&!p.v.cling&&Math.hypot(p.v.x-D.layouts[settings.map].pad[0],p.v.z-D.layouts[settings.map].pad[1])<.62;
      }
    }
    if(m.type==='shoot')shoot(p,m.dir,m.limit);
    if(m.type==='preview'&&phase==='lobby'){
      p.preview=!!m.on;
      sync();
      const saved=p.preview?p.dogSkin:p.skin;
      if(saved)send({type:'skin',id:p.id,...saved},p,p);
      return;
    }
    const dogPainter=(phase==='prep'&&s.hunter)||(phase==='lobby'&&(p.preview||s.hunter));
    if(m.type==='skin'&&(dogPainter||(s.hunter&&p.dogSeed&&m.dogSeed===p.dogSeed))){
      if(!validSkin(m.alb)||!validSkin(m.orm))return;
      p.dogSkin={dogSkin:true,hideFace:!!m.hideFace,dogSeed:p.dogSeed,alb:m.alb,orm:m.orm};p.dogSeed=null;
      send({type:'skin',id:p.id,...p.dogSkin},p,p);
      return;
    }
    if(dogPainter&&m.type==='paint'&&validOps(m.ops)){
      send({type:'paint',dogSkin:true,id:p.id,ops:m.ops},p,p);
      return;
    }
    if(!cat||phase==='reveal'||p.preview||m.dogSkin)return;
    if(m.type==='meow'&&now-(p.meow||0)>=1000){
      p.meow=now;send({type:'meow',id:p.id},p,p);
      const dogs=all().filter(d=>st.players[d.id].hunter&&st.players[d.id].connected)
        .map(d=>({...(d.hunter||d.v),id:d.id}));
      const courage=D.taunt(st,p.id,p.v,dogs,rules.cat.meowRange);
      if(courage)apply(courage);
    }
    if(m.type==='skin'&&validSkin(m.alb)&&validSkin(m.orm)){
      p.skin={alb:m.alb,orm:m.orm};send({type:'skin',id:p.id,...p.skin},p,p);
    }
    if(m.type==='paint'&&validOps(m.ops)){
      send({type:'paint',id:p.id,ops:m.ops},p,p);
    }
    if(m.type==='clone'&&[0,1].includes(m.slot)&&now>=p.cool[m.slot]&&!p.clones.some(c=>c.slot===m.slot)){
      const c={slot:m.slot,v:p.v,breed:p.breed,size:p.size,skin:p.skin};
      p.clones.push(c);p.cool[m.slot]=now+rules.cat.decoyCooldownSec*1000;sync();
      if(c.skin)send({type:'skin',id:p.id,slot:c.slot,...c.skin},p,p);
    }
    if(m.type==='recall'){p.clones=[];sync();}
  }
  function hunt(dt){
    const score=st.seekElapsed>=scoreAt;
    if(score)scoreAt=st.seekElapsed+rules.overlooked.tickEverySec;
    if(settings.forcedMeow&&st.seekElapsed>=callAt){
      callAt+=settings.meowEvery;
      for(const p of all())if(!st.players[p.id].out&&!st.players[p.id].hunter)send({type:'meow',id:p.id,forced:true});
    }
    for(const p of all()){
      if(!st.players[p.id].hunter||st.phase!=='seek'||(!p.ws&&!p.bot))continue;
      const v=p.hunter||p.v,o=eye(v),cats=targets(p);
      if(p.bot){
        const route=layout.patrol;
        p.wp=p.wp||0;
        const [x,z]=route[p.wp],d=Math.hypot(x-v.x,z-v.z),step=Math.min(d,dt*rules.bot.patrolSpeed);
        v.yaw=Math.atan2(x-v.x,z-v.z);v.speed=rules.bot.patrolSpeed;
        v.x+=Math.sin(v.yaw)*step;v.z+=Math.cos(v.yaw)*step;
        const prev=route[(p.wp+route.length-1)%route.length],dest=route[p.wp];
        const length=Math.hypot(x-prev[0],z-prev[1]),u=Math.max(0,1-(d-step)/Math.max(.01,length));
        v.y=prev[2]+(dest[2]-prev[2])*u+(length>2?5*u*(1-u):0);
        if(d<.1)p.wp=(p.wp+1)%route.length;
        const target=cats.find(q=>clear(o,center(q.v),layout)&&aim(o,center(q.v)).distance<6);
        if(target&&st.seekElapsed>(p.nextShot||3)){
          const dir=aim(o,center(target.v)).dir;
          v.yaw=Math.atan2(dir[0],dir[2]);v.pitch=Math.asin(dir[1]);
          p.nextShot=st.seekElapsed+4;shoot(p,dir);
        }
      }
      if(!score||st.phase!=='seek')continue;
      const cp=Math.cos(v.pitch),dir=[cp*Math.sin(v.yaw),Math.sin(v.pitch),cp*Math.cos(v.yaw)];
      for(const q of cats){
        if(st.mode==='double'&&st.players[p.id].found.includes(q.id))continue;
        const r=projection(o,dir,q.v,layout);
        if(r.visible&&r.cos>.65&&q.v.speed<rules.cat.stillSpeed)
          D.scoreSight(st,{type:'overlook',cat:q.id,by:p.id,area:.12/(1+r.distance**2),centre:Math.acos(r.cos>1?1:r.cos),dist:r.distance},apply);
      }
    }
  }
  function tick(now){
    const dt=(now-last)/1000;last=now;
    for(const p of all())if(p.until&&now>=p.until)leave(p,true);
    if(!humans().length){if(!members.size&&now>deadline)remove();return;}
    if(st.phase!=='lobby'){
      if(sealing){
        if(now>=sealing.until||!sealing.pending.size)apply({type:'skip'});
      }else apply({type:'tick',dt});
      if(st.phase==='seek')hunt(dt);
    }
    sync();
  }
  let sealing=null;
  const api={join,leave,message,tick,info,reserve,settings};
  lobby();return api;
}

function createRoomServer({web=WEB}={}){
  const rooms=new Map(),clients=new Set();
  function createRoom(opts={},reserved=true){
    let code;
    do{code=Array.from({length:5},()=>alphabet[crypto.randomInt(alphabet.length)]).join('');}while(rooms.has(code));
    const r=room(code,{...opts,reserved},()=>rooms.delete(code));rooms.set(code,r);
    return {code,token:r.reserve};
  }
  const list=()=>[...rooms.values()].filter(r=>r.settings.public).map(r=>r.info());
  function receive(ws,m){
    if(ws.room)return ws.room.message(ws.p,m);
    if(m.proto!==PROTO_VERSION)return reject(ws,'version');
    if(m.type==='list'){
      const rows=list().filter(r=>!m.region||(m.region==='all'?r.region!=='lan':r.region===m.region));
      return ws.send({type:'rooms',proto:PROTO_VERSION,rooms:rows});
    }
    if(m.type==='create'){
      const settings=m.settings||{};
      m.code=createRoom({...settings,region:m.region??settings.region,password:m.password??settings.password},false).code;
    }
    if(['create','join'].includes(m.type)){
      const r=rooms.get(m.code);
      if(r)r.join(ws,m);else reject(ws,'missing');
    }
  }
  const root=fs.realpathSync(web);
  const mime={'.webp':'image/webp','.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.otf':'font/otf','.json':'application/json','.txt':'text/plain'};
  const server=http.createServer((req,res)=>{
    let cache='no-cache, no-store, must-revalidate';
    function reply(status,body='',type='text/plain'){res.writeHead(status,{'Content-Type':type,'Cache-Control':cache,'X-Content-Type-Options':'nosniff'});res.end(body);}
    if(!['GET','HEAD'].includes(req.method))return reply(405);
    try{
      const target=decodeURIComponent(req.url.split('?')[0]);
      if(!target.startsWith('/')||target.includes('\\')||target.split('/').includes('..'))return reply(404);
    }catch{return reply(400);}
    let file;
    try{file=decodeURIComponent(new URL(req.url,'http://localhost').pathname);}catch{return reply(400);}
    // Only a local browser on a LAN-enabled listener can ask for the share address.
    if(file==='/api/lan'){
      const local=server.address();
      if(local.address!=='0.0.0.0'||req.socket.remoteAddress!=='127.0.0.1'||
        !/^(127\.0\.0\.1|localhost)(:\d+)?$/.test(req.headers.host||''))return reply(204);
      return import('./lan.js').then(({lanIP})=>reply(200,lanIP()),()=>reply(204));
    }
    if(file==='/healthz')res.setHeader('Access-Control-Allow-Origin','*');
    if(file==='/healthz')return reply(200,JSON.stringify({ok:true,proto:PROTO_VERSION,rooms:rooms.size,players:[...clients].filter(c=>c.room).length}),'application/json');
    if(file==='/api/rooms')return reply(200,JSON.stringify(list()),'application/json');
    if(file==='/favicon.ico')return reply(204);
    if(file==='/')file='/index.html';
    if(file==='/api/maps')file='/maps/manifest.json';
    const mapFile=/^\/maps\/(manifest\.json|[a-z0-9_-]{1,32}\.pack\.json|thumbs\/[a-z0-9_-]{1,32}\.webp)$/.test(file);
    if(mapFile){
      res.setHeader('Access-Control-Allow-Origin','*');
      cache=file.endsWith('manifest.json')?'no-cache':'public, max-age=3600';
    }
    const type=mime[path.extname(file)];
    if(!type||!mapFile&&!/^\/(index\.html$|(src|vendor|fonts|css|data)\/)/.test(file)||file.includes('\0'))return reply(404);
    fs.realpath(path.join(root,file),(err,real)=>{
      if(err||!real.startsWith(root+path.sep)||mapFile&&real!==path.join(root,file))return reply(404);
      fs.readFile(real,(e,data)=>e?reply(404):reply(200,data,type));
    });
  });
  server.on('upgrade',(req,socket,head)=>{
    const h=req.headers,key=h['sec-websocket-key'];
    if(req.method!=='GET'||req.url.split('?')[0]!=='/ws'||h.upgrade?.toLowerCase()!=='websocket'||
       !/\bupgrade\b/i.test(h.connection)||!h.host||!/^[\w+/]{22}==$/.test(key)||h['sec-websocket-version']!=='13')
      return socket.end('HTTP/1.1 400 Bad Request\r\nSec-WebSocket-Version: 13\r\nConnection: close\r\n\r\n');
    const accept=crypto.createHash('sha1').update(key+'258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64');
    socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: '+accept+'\r\n\r\n');
    clients.add(peer(socket,head,receive,c=>{clients.delete(c);c.room?.leave(c.p);}));
  });
  let timer,heartbeat;
  function listen(port=18769,host='0.0.0.0'){
    return new Promise((resolve,reject)=>{
      // A failed port must not leave a listening callback on the next attempt.
      function failed(error){
        server.off('listening',ready);
        reject(error);
      }
      function ready(){
        server.off('error',failed);
        timer=setInterval(()=>{for(const r of rooms.values())r.tick(Date.now());},60);
        heartbeat=setInterval(()=>clients.forEach(c=>c.ping()),15000);
        resolve(server.address());
      }
      server.once('error',failed);
      server.once('listening',ready);
      server.listen(port,host);
    });
  }
  function close(){
    clearInterval(timer);clearInterval(heartbeat);
    clients.forEach(c=>c.stop(1001));rooms.clear();
    return new Promise(resolve=>{server.close(resolve);server.closeAllConnections();});
  }
  return {server,listen,close,createRoom,list,summary:code=>rooms.get(code)?.info()};
}
export {createRoomServer, D, clear, PROTO_VERSION};
