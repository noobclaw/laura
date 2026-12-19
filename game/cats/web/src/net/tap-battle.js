/* TapTap OnlineBattleManager. The room owner runs the same rules as room-server.
   Platform IDs identify senders. Only room-assigned pN IDs enter the simulation. */
(function(SG){
'use strict';
const D=SG, Core=window.SGCore, {PROTO_VERSION}=SG.platform;
// State is acyclic. Keep independent mutable copies for the game and wire baseline.
function copy(x){
  if(!x||typeof x!=='object')return x;
  if(Array.isArray(x))return x.map(copy);
  const out={};
  for(const k of Object.keys(x))if(x[k]!==undefined&&k!=='__proto__')out[k]=copy(x[k]);
  return out;
}
const parse=x=>{try{return typeof x==='string'?JSON.parse(x):x;}catch{return null;}};
const encoder=new TextEncoder(), bytes=s=>encoder.encode(s).length;
const randomInt=(a,b)=>b===undefined?Math.floor(Math.random()*a):a+Math.floor(Math.random()*(b-a));
const alphabet='ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const clamp=(x,a,b,d=a)=>Number.isFinite(x)?Math.min(b,Math.max(a,x)):d;
const clean=(s,n)=>typeof s==='string'?s.replace(/[<>&\x00-\x1f]/g,'').trim().slice(0,n):'';
const problem=(reason,err)=>Object.assign(Error(SG.i18n.t(reason)),{reason,
  code:err?.errno??err?.code,msg:err?.errMsg??err?.msg});
async function digest(value){
  const input=encoder.encode(value);
  if(!(globalThis.crypto && crypto.subtle && crypto.subtle.digest))return SG.portableSha256(input);
  const data=await crypto.subtle.digest('SHA-256',input);
  return Array.from(new Uint8Array(data),n=>n.toString(16).padStart(2,'0')).join('');
}
async function prepare(map){
  if(!SG.mapLoader.isLoaded(map))await SG.ui2.prepareMap(map);
  if(!SG.layouts[map])throw problem('mapError');
}

// Measure escaped chunk JSON too. Never cut between the halves of a surrogate pair.
function frames(raw,to,id){
  if(bytes(raw)<=1800)return [raw];
  const parts=[];
  for(let start=0;start<raw.length;){
    let end=Math.min(start+1700,raw.length);
    for(;;){
      if(/[\uD800-\uDBFF]/.test(raw[end-1]))end--;
      if(end<=start)throw problem('badData');
      const d=raw.slice(start,end);
      const size=bytes(JSON.stringify({_c:id,i:99999,n:99999,to,d}));
      if(size<=1800){parts.push(d);start=end;break;}
      end=start+Math.floor((end-start)*1700/size);
    }
  }
  return parts.map((d,i)=>JSON.stringify({_c:id,i,n:parts.length,to,d}));
}
function receiver(self,deliver){
  const partial=new Map();
  let held=0;
  function drop(key){held-=partial.get(key).size;partial.delete(key);}
  function sweep(from){
    for(const [key,p] of partial)if(p.from===from||p.expires<Date.now())drop(key);
  }
  function read(from,p,depth=0){
    if(!p||depth>2||from===self||(p.to!=null&&p.to!=='all'&&p.to!==self))return;
    if(Array.isArray(p._b)){for(const item of p._b)read(from,item,depth+1);return;}
    if(p._c!=null){
      const {i,n,d}=p;
      if(depth||!Number.isInteger(n)||n<1||n>8192||!Number.isInteger(i)||i<0||i>=n||typeof d!=='string')return;
      sweep();
      const key=JSON.stringify([from,p._c]);
      if(!partial.has(key)){
        if(partial.size>=48)drop(partial.keys().next().value);
        partial.set(key,{from,parts:new Array(n),count:0,size:0});
      }
      const entry=partial.get(key);
      if(entry.parts.length!==n||entry.parts[i]!==undefined)return;
      if(held+d.length>12*1024*1024)return drop(key);
      entry.expires=Date.now()+30000;entry.parts[i]=d;held+=d.length;entry.size+=d.length;
      if(++entry.count===n){drop(key);read(from,parse(entry.parts.join('')),depth+1);}
    }else if(typeof p.m?.type==='string')deliver(from,p.m);
  }
  return {read,sweep};
}

// Generate patches only at dequeue time. Discarding an unsent tick must never
// invalidate the next one. Each prep recipient has an independent baseline.
function diff(a,b){
  if(a===b)return undefined;
  if(!a||!b||typeof a!=='object'||typeof b!=='object'||Array.isArray(a)!==Array.isArray(b)||
    Object.keys(a).some(k=>!Object.hasOwn(b,k)))return [b];
  let changes;
  for(const k of Object.keys(b)){
    const d=diff(a[k],b[k]);
    if(d!==undefined)(changes??={})[k]=d;
  }
  return changes;
}
function patch(a,d){
  if(Array.isArray(d))return d[0];
  const out=Array.isArray(a)?a.slice():{...a};
  for(const [k,v] of Object.entries(d))if(k!=='__proto__')out[k]=patch(a?.[k],v);
  return out;
}
const urgent=new Set(['shoot','blast','start','ready','vote','hello','joined','quick','clone','recall',
  'kick','kicked','seal','sealed','settings','wish','error','recover','recoverActor']);
const errno=e=>Number(e?.errno??e?.code);
const transient=e=>[3,15].includes(errno(e))||e?.reason==='timeout'||
  /timeout|timed out|network|断网|网络|超时/i.test(e?.errMsg||e?.msg||e?.message||'');
function scheduler(call,fail,now=()=>performance.now()){
  const queue=[],bases=new Map(),starts=[];
  let budget=11,slot=-1,seats=0;
  // Split the rolling room budget between real peers. Bots never reserve
  // bandwidth. Large rooms rotate the guest slots instead of starving a seat.
  function share(roster,host,id){
    const guests=roster.filter(r=>r.tapId&&r.id!==host);
    seats=guests.length;
    const each=seats?Math.max(1,Math.floor(8/(seats+1))):0;
    slot=seats>8?guests.findIndex(r=>r.id===id):-1;
    budget=id===host?11-Math.min(8,seats*each):each||1;
  }
  let next=0,timer,serial=0,properties,inFlight=false,generation=0,retry,active;
  let pacing=false;
  function wake(){
    if(!inFlight&&timer==null&&(retry||queue.length||properties||active))
      timer=setTimeout(pump,Math.max(0,Math.ceil(next-now())));
  }
  function enqueue(m,to=null,after){
    const receivers=Array.isArray(to)?to:to==null?null:[to];
    const key=JSON.stringify(receivers);
    const replace=m.type==='move'||m.type==='correct'&&!m.unstuck||
      m.type==='state'&&!m.full&&!m.events?.length||m.type==='skin';
    if(replace){
      const prev=queue.find(e=>e.priority>0&&!e.parts&&e.replace&&e.key===key&&e.m.type===m.type&&e.m.id===m.id&&
        e.m.slot===m.slot&&!!e.m.dogSkin===!!m.dogSkin);
      if(prev){prev.m=m;return;}
    }
    if(m.type==='state'&&!replace){
      for(let i=queue.length-1;i>=0;i--){
        const e=queue[i];
        if(e.replace&&e.m.type==='state'&&(m.full||e.key===key))queue.splice(i,1);
      }
    }
    const high=urgent.has(m.type)||m.type==='state'&&!replace;
    // A final atlas supersedes unsent brush strokes. Keep acknowledgements,
    // preview changes and clone creation behind the atlas they refer to.
    if(m.type==='skin'){
      for(let i=queue.length-1;i>=0;i--){
        const e=queue[i];
        if(e.key===key&&e.m.type==='paint'&&e.m.id===m.id)queue.splice(i,1);
      }
    }
    const barrier=['sealed','clone','preview','aligned'].includes(m.type);
    if(barrier)for(const e of queue)if(e.m.type==='skin'||e.m.type==='move')e.priority=0;
    if(pacing&&(high||barrier)){
      clearTimeout(timer);timer=null;pacing=false;
    }
    queue.push({m,key,receivers,to:Array.isArray(to)?null:to,replace,after,
      priority:m.type==='shoot'?-1:high||barrier?0:1});
    wake();
  }
  function take(){
    const batch=[],callbacks=[],states=[];
    const first=queue[0];
    if(first.parts)return queue.shift();
    while(queue.length&&batch.length<40){
      const e=queue[0],{m,to,key,after}=e;
      if(e.parts||key!==first.key)break;
      let wire=m;
      if(m.type==='state'){
        if(states.length)break;
        if(!m.full&&bases.has(key)){
          const d=diff(bases.get(key),m);
          if(!d){queue.shift();continue;}
          wire={type:'delta',d};
        }else if(m.st?.phase==='prep')wire=packPrep(m);
      }
      const item={to,m:wire};
      if(batch.length&&bytes(JSON.stringify({_b:[...batch,item]}))>1750)break;
      if(m.type==='state')states.push(m);
      queue.shift();batch.push(item);
      if(after)callbacks.push(after);
    }
    if(!batch.length)return;
    first.parts=frames(JSON.stringify(batch.length===1?batch[0]:{_b:batch}),first.to,++serial);
    first.done=()=>{
      if(states.length)bases.set(first.key,states[0]);
      for(const f of callbacks)f();
    };
    return first;
  }
  async function pump(){
    timer=null;pacing=false;
    if(inFlight||now()<next)return wake();
    const time=now();
    while(starts.length&&time-starts[0]>=1000)starts.shift();
    if(starts.length>=budget){
      next=starts[starts.length-budget]+1001;return wake();
    }
    // Spread continuous movement evenly. Critical actions may use the
    // next available slot without waiting for this soft pacing interval.
    if(starts.length&&!retry&&!active&&!properties&&queue.every(e=>e.priority>0)){
      const delay=starts[starts.length-1]+1000/budget-time;
      if(delay>0){
        pacing=true;timer=setTimeout(pump,Math.ceil(delay));return;
      }
    }
    if(slot>=0){
      const clock=Date.now(),period=130*seats,offset=(clock%period-slot*130+period)%period;
      if(offset>=35){next=time+period-offset;return wake();}
    }
    const token=generation;
    let request=retry;retry=null;
    if(!request){
      if(!active){
        queue.sort((a,b)=>a.priority-b.priority);
        if(properties&&(!queue.length||queue[0].priority>0)){
          request={name:'updateRoomProperties',data:properties};properties=null;
        }else active=take();
      }
      if(active){
        const {parts,receivers}=active,msg=parts[0];
        request={name:'sendCustomMessage',data:receivers?{msg,type:1,receivers}:{msg,type:0}};
      }
    }
    if(!request)return wake();
    inFlight=true;starts.push(now());next=now()+95;
    try{
      await call(request.name,{data:request.data});
      if(token!==generation||!active)return;
      active.parts.shift();
      if(!active.parts.length){
        const done=active.done;active=null;done();
      }else if(active.m.type==='skin'||active.m.type==='paint'){
        // Allow a shot to interrupt a multi-part texture between fragments.
        queue.unshift(active);active=null;
      }
    }catch(e){
      if(token!==generation)return;
      const n=request.attempt||0;
      if(transient(e)&&n<3){
        next=now()+160*2**n;retry={...request,attempt:n+1};
      }else{
        if(active)bases.delete(active.key);
        active=null;
        if(!transient(e)&&errno(e)!==20)fail(e);
      }
    }finally{
      inFlight=false;wake();
    }
  }
  return {enqueue,share,update(data){
    if(bytes(data.customProperties)>1800)throw problem('badData');
    properties=data;wake();
  },reset(){
    ++generation;budget=11;slot=-1;pacing=false;clearTimeout(timer);timer=null;queue.length=0;active=retry=properties=null;bases.clear();
  }};
}

function options(o) {
  const s={name:clean(o.name,22)||'Paw Club',public:o.public!==false,bots:!!o.bots,
    map:o.map==='random'?D.maps[randomInt(D.maps.length)]:D.maps.includes(o.map)?o.map:D.maps[0],
    mode:['infection','basic','double','reverse','team'].includes(o.mode)?o.mode:'infection'};
  for(const [k,min,max,d] of [['maxPlayers',2,16,6],['dogs',1,3,1],['ammo',1,99,5],
    ['prep',5,999999,60],['seek',10,999999,300],['reveal',5,999999,30],
    ['meowEvery',SG.RULES.cat.forcedMeowMinSec,600,SG.RULES.cat.forcedMeowSec],['boardEvery',1,600,30],['fHorror',0,3,0],['fMosaic',0,3,0]])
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
// A prep keyframe carries only differences from deterministic spawn defaults.
// Build the template from the visible IDs only, never from a hidden transform.
function prepActor(row,bot,v){
  return {id:row.id,name:row.name,bot,breed:breeds[0],dog:'shiba',size:1,team:row.team,v,hunter:null,
    endurance:{stamina:1,exhausted:false,staminaDelay:0},spawn:{...v},hunterSpawn:null,cool:[0,0],
    liked:false,wp:0,nextShot:0,dogSeed:null,preview:false,ready:false,mat:false,likes:0,clones:[]};
}
function prepRow([id,name,tapId,team,wish,quick]){
  return {id,name,tapId,team,wish,quick};
}
function prepBase(rows,ids,mode){
  const roster=rows.map(prepRow);
  const players=rows.map(([id,,,team,,,bot])=>({id,team,bot}));
  // Ammo can differ between the previous lobby and the new round.
  const st=Core.createState(players,{...SG.RULES,dog:{...SG.RULES.dog,startAmmo:5}},Math.random,mode);
  st.phase='prep';
  const actors=ids.map(id=>{
    const i=roster.findIndex(r=>r.id===id);
    return prepActor(roster[i],players[i].bot,body(0,0));
  });
  return {actors,st};
}
function packPrep({roster,actors,st,...rest}){
  const rows=roster.map(r=>[r.id,r.name,r.tapId,r.team,r.wish,r.quick,st.players[r.id].bot]);
  const ids=actors.map(a=>a.id);
  return {...rest,type:'prepState',rows,ids,mode:st.mode,d:diff(prepBase(rows,ids,st.mode),{actors,st})};
}
function unpackPrep({rows,ids,mode,d,...rest}){
  const base=prepBase(rows,ids,mode);
  const roster=rows.map(prepRow);
  return {...rest,type:'state',roster,...(d?patch(base,d):base)};
}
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
  const step=SG.RULES.move.stepUp,restore=hider&&D.restoreSweep(old,v,step);
  if(dist>Math.min(2.5,Math.max(dt,.25))*10.5+1.1 && !restore || v.x<x0||v.x>x1||v.z<z0||v.z>z1||v.y<-.1||v.y>plan.ceiling)return old;
  const vec=a=>Array.isArray(a)&&a.length===3&&a.every(x=>Number.isFinite(x)&&Math.abs(x)<=1.001);
  const cling=vec(v.cling?.n)&&vec(v.cling?.f)?{n:v.cling.n,f:v.cling.f}:null;
  const radius=(hider?SG.RULES.cat:SG.RULES.dog).bodyRad-.002;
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
function validSkin(s){
  const limit=2.5*1024*1024;
  if(typeof s!=='string'||s.length>Math.ceil(limit/3)*4+23)return false;
  const prefix=/^data:image\/(png|webp);base64,/.exec(s);
  if(!prefix)return false;
  const body=s.slice(prefix[0].length);
  if(body.length%4||!/^[A-Za-z0-9+/]+={0,2}$/.test(body))return false;
  const b=Uint8Array.from(atob(body),c=>c.charCodeAt(0)),n=b.length;
  const view=new DataView(b.buffer);
  const u24=i=>b[i]+256*b[i+1]+65536*b[i+2];
  const square=(w,h)=>w===h&&(w===256||w===512||w===1024);
  const tag=i=>String.fromCharCode(...b.subarray(i,i+4));
  if(n>limit||n<25)return false;
  if(prefix[1]==='png'){
    return n>=45&&view.getUint32(0)===0x89504e47&&view.getUint32(4)===0x0d0a1a0a&&view.getUint32(8)===13&&
      tag(12)==='IHDR'&&square(view.getUint32(16),view.getUint32(20))&&tag(n-8)==='IEND';
  }
  if(tag(0)!=='RIFF'||view.getUint32(4,true)!==n-8||tag(8)!=='WEBP')return false;
  let frame=false,canvas=0;
  for(let i=12;i<n;){
    if(i+8>n)return false;
    const kind=tag(i),len=view.getUint32(i+4,true),p=i+8;
    i=p+len+(len&1);
    if(i>n)return false;
    let w,h;
    if(kind==='VP8X'){
      if(p!==20||len!==10||(b[p]&0xc3))return false;
      w=u24(p+4)+1;h=u24(p+7)+1;canvas=w;
    }else if(kind==='VP8 '){
      if(frame||len<10||b[p]&1||u24(p+3)!==0x2a019d)return false;
      w=view.getUint16(p+6,true)&16383;h=view.getUint16(p+8,true)&16383;frame=true;
    }else if(kind==='VP8L'){
      if(frame||len<5||b[p]!==47||b[p+4]&224)return false;
      const bits=view.getUint32(p+1,true);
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
function createBrowserHostRoom(code,opts,io){
  const metadata={proto:PROTO_VERSION,region:'tapOnline',locked:io.locked,public:opts.public!==false};
  const settings=options(opts),rules=copy(SG.RULES);
  const passCount=value=>Math.round(clamp(value,-1,999,0));
  let pass=passCount(opts.partyPass??SG.party?.pass?.(settings.map)),sponsor='';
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
  const members=new Map();
  let host=null,seed=0,seq=0,st,last=Date.now(),scoreAt=0,callAt=0;
  const all=()=>[...members.values()], humans=()=>all().filter(p=>!p.bot&&p.ws);
  const info=()=>({...metadata,code,name:settings.name,host:members.get(host)?.name||'Host',players:humans().length,
    maxPlayers:settings.maxPlayers,...summary,phase:st.phase,age:Math.floor((Date.now()-created)/1000)});
  function player(ws,bot=false){
    const id='p'+(++seq),p={id,ws,bot,name:(bot?'Bot ':'Player ')+seq,breed:breeds[0],dog:'shiba',size:1};
    members.set(id,p);
    if(ws)ws.p=p;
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
    Object.assign(p,{recover:false,v:spawnDog(i),spawn:spawnDog(0),hunterSpawn:null,unstuckAt:0,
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

    st=Core.createState(all(),rules,Math.random,'basic');layoutForRound(0);
  }
  // No hider-derived transforms, clones or paint are present on a hunter's wire in prep.
  function visible(to,p){
    return to===p||st.phase!=='prep'||p.team==='dog'||(to.team==='cat'&&st.mode!=='double');
  }
  function send(msg,source,except){
    const recipients=humans().filter(t=>t!==except&&(!source||visible(t,source)));
    if(recipients.length===humans().length)io.broadcast(msg);
    else if(recipients.length)io.group(recipients.map(t=>t.ws.id),msg);
  }
  let published,publishedAt=-Infinity,publishedPhase;
  function sync(events=[],full=false){
    const people=humans(),stamp=Date.now();
    const key=[people.length,st.phase,settings.name,settings.map,settings.mode].join('|');
    if(key!==published&&(publishedPhase!==st.phase||stamp-publishedAt>=1200)){
      io.publish(info());published=key;publishedAt=stamp;publishedPhase=st.phase;
    }
    const roster=all().map(p=>({id:p.id,tapId:p.ws?.id,name:p.name,wish:p.wish,team:p.team,quick:p.quick}));
    function snapshot(t){
      const actors=all().filter(p=>(!t||visible(t,p))&&
        !(st.phase==='seek'&&p.recover&&st.seekElapsed<1.4)).map(p=>({
        id:p.id,name:p.name,bot:p.bot,breed:p.breed,dog:p.dog,size:p.size,team:p.team,v:p.v,hunter:p.hunter,
        endurance:{stamina:p.stamina,exhausted:p.exhausted,staminaDelay:p.staminaDelay},
        spawn:p.spawn,hunterSpawn:p.hunterSpawn,cool:p.cool,liked:p.liked,wp:p.wp,nextShot:p.nextShot,dogSeed:p.dogSeed,
        preview:p.preview,ready:p.ready,mat:p.mat,likes:p.likes,clones:p.clones.map(({slot,v,breed,size})=>({slot,v,breed,size}))}));
      return {type:'state',code,host,roomSeed:seed,settings,summary,st,events,actors,full,roster,pass,sponsor};
    }
    if(st.phase==='prep'){
      if(st.mode==='double'){
        // Every hider is private. Each client maintains its own pose locally.
        io.broadcast(snapshot({team:'private'}));
      }else for(const team of ['cat','dog']){
        const group=people.filter(t=>t.team===team);
        if(group.length)io.group(group.map(t=>t.ws.id),snapshot(group[0]));
      }
    }else io.broadcast(snapshot(null));
    if(full){
      for(const p of all()){
        if(p.dogSkin)send({type:'skin',id:p.id,...p.dogSkin},p,p);
        if(p.skin)send({type:'skin',id:p.id,...p.skin},p,p);
        for(const c of p.clones)if(c.skin)send({type:'skin',id:p.id,slot:c.slot,...c.skin},p,p);
      }
      if(st.phase!=='prep')send({type:'aligned'});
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
          send({type:'seal'});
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
        if(members.get(host)?.team==='dog'){
          for(const p of humans())if(p.team==='cat')p.recover=true;
        }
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
      const j=randomInt(i+1);
      [pool[i],pool[j]]=[pool[j],pool[i]];
    }
    const priority=p=>p.wish==='dog'?2:p.wish==='cat'?-1:Number(p.mat);
    pool.sort((a,b)=>priority(b)-priority(a));
    const dogs=first?pool.filter(p=>first.sides[p.id]==='A'):
      pool.slice(0,settings.mode==='team'?Math.floor(pool.length/2):Math.min(settings.dogs,pool.length-1));
    let catIndex=0;
    const {spots,hide}=D.layouts[settings.map];
    layoutForRound(randomInt(1,2147483647));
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
    for(const p of all())if(!p.ws&&!p.bot)Object.assign(st.players[p.id],{connected:false,out:true});
    apply({type:'start'});
  }
  function targets(p){
    return all().filter(q=>q!==p&&q.team==='cat'&&(!q.recover||st.seekElapsed>=1.4)&&(st.mode==='double'?!st.players[p.id].found.includes(q.id):!st.players[q.id].out));
  }
  function shoot(p,dir,limit,shot){
    const s=st.players[p.id],now=st.seekElapsed;
    const warm=st.phase==='prep';
    if((!warm&&st.phase!=='seek')||!s.hunter||!Array.isArray(dir)||dir.length!==3||!dir.every(Number.isFinite)||Math.abs(Math.hypot(...dir)-1)>.001)return;
    if(warm?Date.now()<p.practice:now<s.overheatUntil||now-s.lastShot<rules.dog.shotIntervalSec||(!settings.unlimited&&s.ammo<=0))return p.ws?.send({type:'dry'});
    const field=p.hunter?'hunter':'v';
    let v=p[field];
    if(shot&&Number.isFinite(shot.yaw)&&Number.isFinite(shot.pitch)){
      const a=shot.o;
      v={...v,yaw:shot.yaw%(2*Math.PI),pitch:clamp(shot.pitch,-1.56,1.56)};
      if(Array.isArray(a)&&a.length===3&&a.every(Number.isFinite)&&
        Math.hypot(a[0]-v.x,a[1]-v.y-v.eye,a[2]-v.z)<=1.2&&clear(eye(v),a,layout)){
        const target={...v,x:a[0],y:a[1]-v.eye,z:a[2]};
        if(!warm||D.inEntry(target.x,target.z,settings.map))v=movement(v,target,0,layout,false,warm);
      }
      p[field]=v;
    }
    const o=eye(v),cp=Math.cos(v.pitch);
    const facing=dir[0]*Math.sin(v.yaw)*cp+dir[1]*Math.sin(v.pitch)+dir[2]*Math.cos(v.yaw)*cp;
    if(facing<.35)return;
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
      const r=projection(o,dir,c.v,layout),radius=.36*c.size;
      if(!r.visible)r.visible=[.85,.25].some(h=>clear(o,[c.v.x,c.v.y+c.v.height*h,c.v.z],layout));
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
    const shotSeed=randomInt(1,2147483647);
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
  function leave(p){
    if(!p?.ws)return;
    p.ws.p=null;p.ws=null;sealing?.pending.delete(p.id);
    if(st.phase==='lobby'){
      members.delete(p.id);st=Core.createState(all(),rules,Math.random,'basic');
    }else if(st.players[p.id].connected){
      apply({type:'disconnect',id:p.id});
      if(st.phase==='prep'&&(!Core.catsAlive(st)||(st.mode!=='double'&&!Core.hunters(st).length))){
        apply({type:'skip'});apply({type:'disconnect',id:p.id});
      }else if(['prep','reveal'].includes(st.phase)&&humans().every(q=>st.votes[q.id]))apply({type:'skip'});
    }
    sync([],true);
  }
  function join(ws,name){
    if(ws.p)return;
    if(st.phase!=='lobby')return ws.send({type:'error',reason:'started'});
    if(members.size>=settings.maxPlayers)return ws.send({type:'error',reason:'full'});
    const p=player(ws);host ||= p.id;
    p.name=clean(name,20)||p.name;
    st=Core.createState(all(),rules,Math.random,'basic');
    ws.send({type:'joined',...metadata,id:p.id,code});
    sync([],true);
    if(sponsor&&pass)ws.send({type:'notice',reason:'treated',name:sponsor});
  }
  function restore(frame,skins){
    st=copy(frame.st);pass=frame.pass;sponsor=frame.sponsor;
    layoutForRound(frame.roomSeed);
    scoreAt=st.seekElapsed;callAt=st.seekElapsed+settings.meowEvery;
    let cat=0;
    const missing=[];
    for(const row of frame.roster){
      const {id,tapId}=row,q=st.players[id];
      seq=Math.max(seq,Number(id.slice(1)));
      const ws=tapId&&io.peer(tapId);
      const p={id,ws,bot:q.bot,breed:breeds[0],dog:'shiba',size:1};
      members.set(id,p);reset(p);
      const a=frame.actors.find(x=>x.id===id);
      Object.assign(p,row,a,a?.endurance);
      if(p.team==='cat'){
        // During prep the successor may have been a hunter. Recreate hidden
        // spawn points until the remaining hiders send their next moves.
        const bank=D.layouts[settings.map][p.bot?'hide':'spots'];
        const [x,z,y=0]=bank[cat%bank.length];
        if(!a){
          p.v={...body(x+(cat>=bank.length?.68:0),z),y};p.spawn={...p.v};
          if(p.bot){p.breed=breeds[(members.size-1)%breeds.length];p.v.pose=poses[2+(members.size-1)%18];}
          else if(ws){p.recover=true;missing.push(ws);}
        }
        cat++;
      }
      if(ws)ws.p=p;
      if(tapId===io.self)host=id;
      p.skin=skins.get(id);p.dogSkin=skins.get(id+'#h');
      for(const c of p.clones)c.skin=skins.get(id+'#'+c.slot);
    }
    if(!host)throw problem('disconnected');
    let departed;
    for(const p of all())if(!p.ws&&!p.bot&&st.players[p.id].connected){
      if(st.phase==='lobby')members.delete(p.id);
      else{
        departed=p.id;
        const result=Core.apply(st,{type:'disconnect',id:p.id},rules);
        st=result.state;D.trackRound(st,result.events,rules);
      }
    }
    if(st.phase==='lobby')st=Core.createState(all(),rules,Math.random,'basic');
    if(members.get(host).team!=='dog')for(const ws of missing)ws.send({type:'recover',seed});
    send({type:'notice',reason:'newHost',name:members.get(host).name});
    if(departed&&st.phase==='prep'&&(!Core.catsAlive(st)||(st.mode!=='double'&&!Core.hunters(st).length))){
      apply({type:'skip'});apply({type:'disconnect',id:departed});
    }else sync([],true);
  }
  function message(p,m){
    const s=st.players[p.id],phase=st.phase,cat=p.team==='cat'&&!s.out&&!p.hunter;
    const now=Date.now();
    if(m.type==='recoverActor'&&p.recover&&(phase==='prep'||phase==='seek'&&st.seekElapsed<1.4)&&m.seed===seed){
      // Accept only this sender's hidden pose and two legal clone slots.
      // Never import player identity, rule state or role from another client.
      const validate=v=>v&&[v.x,v.y,v.z,v.yaw].every(Number.isFinite)&&!D.inEntry(v.x,v.z,settings.map)
        ?movement({x:v.x,y:v.y,z:v.z},v,0,layout,true):null;
      const v=validate(m.v);
      if(!v?.pose)return;
      p.recover=false;p.v=v;p.moved=now;p.clones=[];
      if(breeds.includes(m.breed))p.breed=m.breed;
      if([1,1.4,1.7].includes(m.size))p.size=m.size;
      for(const c of Array.isArray(m.clones)?m.clones.slice(0,2):[]){
        const pose=validate(c?.v);
        if(!pose?.pose||![0,1].includes(c.slot)||p.clones.some(d=>d.slot===c.slot))continue;
        p.clones.push({slot:c.slot,v:pose,breed:p.breed,size:p.size,skin:p.skin});
        p.cool[c.slot]=now+rules.cat.decoyCooldownSec*1000;
      }
      return sync();
    }
    if(m.type==='sealed'&&sealing){sealing.pending.delete(p.id);return;}
    if(m.type==='kick'&&host===p.id&&phase==='lobby'&&m.id!==p.id){
      const q=members.get(m.id);
      if(q?.ws)io.kick(q.ws.id);
      return;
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
      return sync([],true);
    }
    if(m.type==='wish'&&phase==='lobby'&&['cat','dog'].includes(m.side))p.wish=m.side;
    if(m.type==='treat'&&phase==='lobby'&&host===p.id&&m.map===settings.map){
      pass=Math.round(clamp(m.pass,-1,999,0));
      if(pass){
        sponsor=p.name;
        send({type:'notice',reason:'treated',name:sponsor});
      }
    }
    if(m.type==='quick'&&Number.isInteger(m.index)&&m.index>=0&&m.index<6&&(!p.quick||now-p.quick>=2000)){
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
    if(m.type==='shoot')shoot(p,m.dir,m.limit,m);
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
      p.skin={alb:m.alb,orm:m.orm};
      for(const clone of p.clones)if(!clone.skin)clone.skin=p.skin;
      send({type:'skin',id:p.id,...p.skin},p,p);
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
    if(!humans().length)return;
    if(st.phase!=='lobby'){
      if(sealing){
        if(now>=sealing.until||!sealing.pending.size)apply({type:'skip'});
      }else apply({type:'tick',dt});
      if(st.phase==='seek')hunt(dt);
    }
    sync();
  }
  let sealing=null;
  const api={join,leave,message,tick,info,settings,restore};
  lobby();return api;
}

function createClient({joined,receive,closed,report}){
  const battle=window.tap.getOnlineBattleManager();
  let self,lastId,connecting,session,epoch=0,leaving=Promise.resolve();
  const known=new Set();
  function call(name,args={}){
    return new Promise((resolve,reject)=>{
      const timeout=setTimeout(()=>reject(problem('timeout')),10000);
      const success=res=>{clearTimeout(timeout);resolve(res);};
      const fail=e=>{
        clearTimeout(timeout);
        const code=errno(e);
        if(name==='leaveRoom'&&code===20)return resolve();
        if(name==='connect'&&code===14)return resolve({playerId:e.playerId||e.data?.playerId||battle.playerId||lastId});
        reject(problem(code===23?'full':code===24?'missing':'noNet',e));
      };
      try{battle[name]({...args,success,fail})?.then?.(success,fail);}catch(e){fail(e);}
    });
  }
  const wire=scheduler(call,e=>{if(session)report(e);});
  function connect(){
    if(self)return Promise.resolve();
    return connecting??=call('connect').catch(async e=>{
      if(![13,101].includes(errno(e)))throw e;
      await SG.platform.login();
      return call('connect');
    }).then(async res=>{
      if(!res?.playerId){
        // Already connected, but this SDK did not include the local ID.
        await call('disconnect');
        res=await call('connect');
      }
      lastId=self=res.playerId;
      if(!self)throw problem('badData');
    }).finally(()=>{connecting=null;});
  }
  async function rooms(limit=50){
    await connect();
    const result=await call('getRoomList',{data:{roomType:'party',offset:0,limit}});
    return result.rooms||result.roomList||[];
  }
  function row(r){
    const meta=parse(r.customProperties)||{};
    return {...meta,roomId:r.id,name:r.name||meta.name,region:'tapOnline',maxPlayers:r.maxPlayerCount,
      players:r.players?.length??meta.players,proto:meta.proto??PROTO_VERSION};
  }
  async function list(){
    const rows=(await rooms()).map(row).filter(r=>r.public!==false&&r.code);
    known.clear();for(const r of rows)known.add(r.roomId);
    return rows;
  }
  function leave(error=problem('cancel'),remote=true){
    epoch++;
    const s=session;session=null;wire.reset();
    if(!s)return;
    clearInterval(s.timer);clearTimeout(s.timeout);s.reject(error);
    if(remote)leaving=call('leaveRoom').catch(report);
  }
  function end(e,remote){
    const active=session?.admitted;
    leave(e,remote);
    if(active)closed(e);
  }
  // When the owner is a hunter it must not even receive a hider's input
  // during prep. Share private input only with the other cats, then hand
  // the final pose to the authority once it has announced seek.
  function handoff(s,actor,seed){
    const {v,breed,size,clones}=actor;
    wire.enqueue({type:'recoverActor',seed,v,breed,size,clones},s.owner);
    const skin=s.skins.get(s.id);
    if(skin)wire.enqueue({type:'skin',...skin},s.owner);
  }
  function privateInput(s,a,m){
    if(m.type==='move'&&m.phase==='prep'){
      const map=s.lastState.settings.map;
      const v=movement(a.v,m.v,2.5,D.layouts[map],true,true);
      if(v===a.v||D.inEntry(v.x,v.z,map))return;
      a.v=v;
      if(breeds.includes(m.breed))a.breed=m.breed;
      if([1,1.4,1.7].includes(m.size))a.size=m.size;
    }
    if(m.type==='clone'&&[0,1].includes(m.slot)&&!a.clones.some(c=>c.slot===m.slot))
      a.clones.push({slot:m.slot,v:a.v,breed:a.breed,size:a.size});
    if(m.type==='recall')a.clones=[];
    if(a.id!==s.id){
      if(m.type==='paint'&&validOps(m.ops))local(s,{type:'paint',id:a.id,ops:m.ops});
      if(m.type==='skin')local(s,{type:'skin',id:a.id,alb:m.alb,orm:m.orm});
    }
  }
  function local(s,m){
    if(session!==s)return;
    if(m.type==='error')return end(problem(m.reason));
    if(m.type==='joined'){
      if(s.admitted)return;
      s.admitted=true;s.id=m.id;clearTimeout(s.timeout);
      joined({...m,roomId:s.roomId,tapPlayerId:self});
      s.resolve(m.code);return;
    }
    if(!s.admitted||m.except===s.id||m.type==='chat'||m.type==='rtc')return;
    if(m.type==='recover'&&s.lastState?.roomSeed===m.seed){
      const actor=s.lastState.actors.find(a=>a.id===s.id);
      if(actor&&s.lastState.roster.find(r=>r.tapId===s.owner)?.team!=='dog')handoff(s,actor,m.seed);
      return;
    }
    if(m.type==='prepState')m=unpackPrep(m);
    if(m.type==='delta'){
      if(!s.lastState)return;
      m=patch(s.lastState,m.d);
    }
    if(m.type==='state'){
      if(m.full||m.roster!==s.lastState?.roster)wire.share(m.roster,m.host,s.id);
      if(m.roomSeed!==s.lastState?.roomSeed)s.skins.clear();
      if(m.st.phase==='prep'&&m.st.players[m.host].team==='dog'&&m.st.players[s.id].team==='cat'){
        if(!s.privateCats){
          s.privateCats=new Map();
          for(const a of m.actors)if(!a.bot&&a.team==='cat'){
            const old=s.lastState?.roomSeed===m.roomSeed&&s.lastState.actors.find(p=>p.id===a.id);
            s.privateCats.set(a.id,copy(old||a));
          }
        }
        m={...m,actors:m.actors.map(a=>s.privateCats.get(a.id)||a)};
      }else if(s.privateCats){
        if(m.st.phase==='seek'&&m.host===s.lastState.host&&s.privateCats.has(s.id)){
          s.pendingActor=s.privateCats.get(s.id);
          handoff(s,s.pendingActor,m.roomSeed);
        }
        s.privateCats=null;
      }
      if(m.st.mode==='double'&&m.st.phase==='prep'){
        if(s.lastState?.roomSeed!==m.roomSeed||!s.hidden){
          const i=m.roster.findIndex(row=>row.id===s.id),bank=D.layouts[m.settings.map].spots;
          const [x,z,y=0]=bank[i%bank.length];
          s.hidden=prepActor(m.roster[i],false,{...body(x+(i>=bank.length?.68:0),z),y});
        }
        m={...m,actors:[s.hidden]};
      }else s.hidden=null;
      s.lastState=m;
      // Keep the local body and clones until the authority acknowledges them.
      // Never add these to the delta baseline while the owner lacks the pose.
      if(s.pendingActor){
        if(m.st.phase==='seek'&&!m.actors.some(a=>a.id===s.id))m={...m,actors:[...m.actors,s.pendingActor]};
        else s.pendingActor=null;
      }
      if(m.st.phase==='lobby'){
        const ids=new Set(m.roster.map(p=>p.id));
        for(const key of s.skins.keys())if(!ids.has(key.split('#')[0]))s.skins.delete(key);
      }
    }
    if(m.type==='skin'){
      if(!validSkin(m.alb)||!validSkin(m.orm))return;
      remember(s,m.id,m);
    }
    receive(copy(m));
  }
  function remember(s,id,m){
    const key=id+(m.dogSkin||m.dogSeed?'#h':m.slot!=null?'#'+m.slot:'');
    const {alb,orm,dogSkin,dogSeed,hideFace}=m;
    s.skins.set(key,{alb,orm,dogSkin,dogSeed,hideFace});
  }
  function hostIO(s){
    let published;
    return {self,locked:s.locked,peer:id=>s.peers.get(id),
      publish(info){
        const meta={...info,age:undefined,phase:info.phase==='lobby'?'lobby':'playing'};
        const customProperties=JSON.stringify(meta);
        if(customProperties===published)return;
        published=customProperties;wire.update({name:info.name,customProperties});
      },
      group(ids,m){
        const value=copy(m);
        if(ids.includes(self))local(s,value);
        const receivers=ids.filter(id=>id!==self);
        if(receivers.length)wire.enqueue(value,receivers);
      },
      broadcast(m){
        const value=copy(m);
        local(s,value);
        if([...s.peers.values()].some(p=>p.p&&p.id!==self))wire.enqueue(value);
      },
      kick(playerId){
        wire.enqueue({type:'kicked'},playerId,()=>{
          if(session!==s||!s.host||s.host.info().phase!=='lobby')return;
          call('kickRoomPlayer',{playerId}).then(()=>depart(s,playerId)).catch(report);
        });
      }
    };
  }
  function add(s,player){
    const id=player?.id;
    if(!id)return;
    if(!s.peers.has(id))s.peers.set(id,{id,send:m=>{
      if(session!==s)return;
      if(id===self)local(s,copy(m));else wire.enqueue(copy(m),id);
    }});
    const name=parse(player.customProperties)?.nickname;
    if(name)s.peers.get(id).name=clean(name,20);
  }
  async function incoming(s,from,m){
    const peer=s.peers.get(from);
    if(!peer||m.type==='chat'||m.type==='rtc')return;
    if(!s.host){
      if(from===s.owner)local(s,m);
      else if(s.privateCats){
        const row=s.lastState.roster.find(r=>r.tapId===from);
        const actor=s.privateCats.get(row?.id);
        if(actor)privateInput(s,actor,m);
      }
      return;
    }
    if(m.type==='hello'){
      if(peer.p)return;
      if(s.locked){
        const expected=await digest(s.secret+':'+from);
        if(session!==s||!s.host||!s.peers.has(from))return;
        if(m.proof!==expected)return peer.send({type:'error',reason:m.proof?'wrong':'required'});
      }
      return s.host.join(peer,peer.name||m.nickname);
    }
    if(peer.p&&m.type!=='settings')s.host.message(peer.p,m);
  }
  async function owner(s,id){
    if(!id||id===s.owner||!s.peers.has(id))return;
    s.owner=id;s.host=null;wire.reset();
    if(!s.admitted||!s.lastState)return end(problem('disconnected'));
    if(id===self){
      const state=copy(s.lastState);
      await prepare(state.settings.map);
      if(session!==s||s.owner!==self)return;
      s.host=createBrowserHostRoom(s.code,state.settings,hostIO(s));
      s.host.restore(state,s.skins);
    }
  }
  function depart(s,id,next){
    if(session!==s||!s.peers.has(id))return;
    if(id===self)return end(problem('disconnected'),false);
    const peer=s.peers.get(id);s.peers.delete(id);s.rx.sweep(id);
    if(s.host&&peer.p)s.host.leave(peer.p);
    if(id!==s.owner)return;
    const fallback=s.lastState?.roster.find(p=>s.peers.has(p.tapId))?.tapId;
    const promote=id=>owner(s,id||fallback).catch(e=>{if(session===s)end(e);});
    if(next&&s.peers.has(next))return promote(next);
    // PlayerLeft does not guarantee ownerId. Consult RoomInfo before electing.
    rooms(100).then(rows=>{
      if(session!==s||s.owner!==id)return;
      const candidate=rows.find(r=>r.id===s.roomId)?.ownerId;
      promote(s.peers.has(candidate)?candidate:fallback);
    },()=>{if(session===s&&s.owner===id)promote(fallback);});
  }
  const listener={
    onDisconnected(err){self=null;end(problem('disconnected',err),false);},
    onBattleServiceError(err){
      const code=errno(err);
      if(!transient(err)&&code!==20)report(problem(code===23?'full':code===24?'missing':'noNet',err));
    },
    onPlayerKicked(info){
      if(!session)return;
      if(info.playerId===self)end(problem('kicked'),false);
      else depart(session,info.playerId);
    },
    onPlayerOffline(info){if(session)depart(session,info.playerId,info.ownerId);}
  };
  // Some SDKs forward both names. Pair aliases without swallowing identical
  // consecutive calls on a single callback (e.g. two ready toggles).
  function bind(a,b,handle){
    const seen=new Map();
    for(const name of [a,b])listener[name]=info=>{
      const s=session;
      if(!s||!info||(info.roomId&&info.roomId!==s.roomId))return;
      const message=info.message??info.msg;
      const key=a==='onCustomMessageReceived'?
        (info.playerId??info.fromPlayerId)+'/'+(typeof message==='string'?message:JSON.stringify(message)):JSON.stringify(info);
      const prev=seen.get(key),now=performance.now();
      if(prev&&prev.name!==name&&now-prev.time<200){seen.delete(key);return;}
      if(seen.size>=32)seen.delete(seen.keys().next().value);
      seen.set(key,{name,time:now});
      handle(s,info);
    };
  }
  bind('onPlayerEntered','playerEnterRoom',(s,e)=>add(s,e.playerInfo));
  bind('onPlayerLeft','playerLeaveRoom',(s,e)=>depart(s,e.playerId,e.ownerId??e.roomInfo?.ownerId));
  bind('onPlayerCustomPropertiesChanged','onPlayerCustomPropertiesChange',(s,e)=>{
    if(s.peers.has(e.playerId))add(s,{id:e.playerId,customProperties:e.properties??e.customProperties});
  });
  bind('onRoomPropertiesChanged','onRoomPropertiesChange',(s,e)=>{
    if(e.id&&e.id!==s.roomId)return;
    const meta=parse(e.customProperties);
    if(meta?.code)s.code=meta.code;
    const next=e.ownerId??e.roomInfo?.ownerId;
    if(next)owner(s,next).catch(err=>{if(session===s)end(err);});
  });
  bind('onCustomMessageReceived','onCustomMessage',(s,e)=>{
    s.rx.read(e.playerId??e.fromPlayerId,parse(e.message??e.msg));
  });
  battle.registerListener(listener);

  async function enter(method,opts={},key,direct){
    const token=++epoch;
    const check=()=>{if(epoch!==token)throw problem('cancel');};
    await leaving;await connect();check();
    const nickname=SG.platform.displayName();
    const playerCfg={customStatus:0,customProperties:JSON.stringify({nickname})};
    let data,settings;
    if(method==='joinRoom'){
      let roomId=key;
      if(!direct&&!known.has(key)&&/^[A-HJ-NP-Z2-9]{5}$/i.test(key)){
        const match=(await rooms(100)).find(r=>r.id===key||parse(r.customProperties)?.code===key.toUpperCase());
        if(!match)throw problem('missing');
        roomId=match.id;
      }
      data={roomId,playerCfg};
    }else{
      settings=options(opts);
      await prepare(settings.map);
      const code=Array.from({length:5},()=>alphabet[randomInt(alphabet.length)]).join('');
      const meta={code,locked:!!opts.password,public:settings.public,phase:'lobby',mode:settings.mode,map:settings.map,proto:PROTO_VERSION};
      const roomCfg={maxPlayerCount:settings.maxPlayers,type:'party',customProperties:JSON.stringify(meta),
        matchParams:{level:'1',score:'0'}};
      if(method==='createRoom')roomCfg.name=settings.name;
      data={roomCfg,playerCfg};
    }
    check();
    const {roomInfo:r}=await call(method,{data});
    if(epoch!==token){await call('leaveRoom');check();}
    // Some match responses have the generated name but omit the creator's
    // properties until the first update. Retain our code on that path.
    const meta={...(r.ownerId===self?parse(data.roomCfg?.customProperties):{}),...parse(r.customProperties)};
    const s=session={roomId:r.id,owner:r.ownerId,code:meta.code,locked:!!meta.locked,
      peers:new Map(),skins:new Map(),reject:()=>{}};
    s.rx=receiver(self,(from,m)=>incoming(s,from,m).catch(report));
    try{
      for(const player of r.players||[])add(s,player);
      add(s,{id:self});add(s,{id:r.ownerId});
      if(!s.code||!s.owner)throw problem('badData');
      if(s.locked){
        if(!opts.password)throw problem('required');
        s.secret=await digest(s.code+':'+opts.password);
        s.proof=await digest(s.secret+':'+self);
      }
      check();
      return await new Promise((resolve,reject)=>{
        Object.assign(s,{resolve,reject});
        s.timeout=setTimeout(()=>reject(problem('timeout')),15000);
        const hello=()=>wire.enqueue({type:'hello',nickname,proof:s.proof},s.owner);
        let ticks=0;
        s.timer=setInterval(()=>{
          s.rx.sweep();s.host?.tick(Date.now());
          // A platform player-enter notification may trail the first hello.
          if(!s.admitted&&s.owner!==self&&++ticks%20===0)hello();
        },100);
        if(s.owner===self){
          if(!settings)throw problem('missing');
          s.host=createBrowserHostRoom(s.code,{...settings,partyPass:opts.partyPass},hostIO(s));
          s.host.join(s.peers.get(self),nickname);
        }else hello();
      });
    }catch(e){if(session===s)leave(e);throw e;}
  }
  function send(m){
    const s=session;
    if(!s?.admitted||['chat','rtc'].includes(m.type))return;
    if(m.type==='quick'){
      if(!Number.isInteger(m.index)||m.index<0||m.index>5)return;
      m={type:'quick',index:m.index};
    }
    if(m.type==='skin'&&validSkin(m.alb)&&validSkin(m.orm))remember(s,s.id,m);
    if(s.privateCats&&['move','clone','recall','skin','paint'].includes(m.type)){
      privateInput(s,s.privateCats.get(s.id),m);
      const ids=s.lastState.roster.filter(r=>r.team==='cat'&&r.tapId&&r.tapId!==self).map(r=>r.tapId);
      if(ids.length)wire.enqueue(m,ids);
      return;
    }
    if(s.hidden){
      const a=s.hidden;
      if(m.type==='move'&&m.phase==='prep')Object.assign(a,{v:m.v,breed:m.breed,size:m.size});
      if(m.type==='clone')a.clones.push({slot:m.slot,v:a.v,breed:a.breed,size:a.size});
      if(m.type==='recall')a.clones=[];
    }
    if(!s.host){wire.enqueue(m,s.owner);return;}
    const p=s.peers.get(self).p;
    if(m.type==='settings'){
      const map=options({...s.host.settings,...m.settings}).map;
      return prepare(map).then(()=>{
        if(session===s&&s.host)s.host.message(p,{type:'settings',settings:{...m.settings,map}});
      });
    }
    s.host.message(p,m);
  }
  function disconnect(){
    leave();
    if(self){self=null;call('disconnect').catch(report);}
  }
  return {list,send,leave,disconnect,cancel(){if(!session?.admitted)leave();},
    create:o=>enter('createRoom',o),match:o=>enter('matchRoom',o),
    join:(key,password,direct)=>enter('joinRoom',{password},key,direct)};
}
SG.tapBattle={createClient,validSkin,scheduler,receiver};
})(window.SG);
