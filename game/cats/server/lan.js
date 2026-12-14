'use strict';
import dgram from 'dgram';
import os from 'os';
import {D,PROTO_VERSION} from './room-server.js';
const PORT=18770;
function networks(){
  return Object.entries(os.networkInterfaces()).flatMap(([name,addrs])=>
    addrs.filter(a=>!a.internal&&a.family==='IPv4'&&!a.address.startsWith('169.254.'))
      .map(({address,netmask})=>({address,name,broadcast:address.split('.').map((n,i)=>n|(255-netmask.split('.')[i])).join('.')})))
    .sort((a,b)=>Number(/^(en|eth|wl)/.test(b.name))-Number(/^(en|eth|wl)/.test(a.name)));
}
function lanIP(){return networks()[0]?.address||'127.0.0.1';}
function broadcast(getRoom,{port=PORT,interval=700,address}={}){
  const socket=dgram.createSocket('udp4');
  const targets=new Set(address?[address]:[...networks().map(x=>x.broadcast),'255.255.255.255']);
  let timer,closed=false;
  function refresh(){
    const data=getRoom();
    if(!data||closed||data.map!=null&&!D.maps.includes(data.map))return;
    const {code,name,host,port:httpPort,map,mode,players,maxPlayers,phase,locked}=data;
    const buf=Buffer.from(JSON.stringify({cats:1,proto:PROTO_VERSION,region:'lan',locked:!!locked,
      code,name,host,port:httpPort,map,mode,players,maxPlayers,phase,
      prepSec:data.prepSec,seekSec:data.seekSec,meowEvery:data.meowEvery,ammoText:data.ammoText,filters:data.filters}));
    for(const target of targets)socket.send(buf,port,target,()=>{});
  }
  socket.on('error',()=>{}); // HTTP invitations still work if UDP is disabled.
  socket.bind(0,()=>{if(!closed){socket.setBroadcast(true);refresh();timer=setInterval(refresh,interval);}});
  return {refresh,close(){if(!closed){closed=true;clearInterval(timer);socket.close();}}};
}
function scan(onChange,{port=PORT,ttl=3200}={}){
  const socket=dgram.createSocket({type:'udp4',reuseAddr:true}),seen=new Map();
  let closed=false;
  function refresh(){
    for(const [key,row] of seen)if(row.expires<Date.now())seen.delete(key);
    const rows=[...seen.values()].map(row=>row.data);
    onChange(rows);return rows;
  }
  socket.on('error',()=>onChange([]));
  socket.on('message',(buf,remote)=>{
    if(buf.length>1500)return;
    let m;try{m=JSON.parse(buf.toString());}catch{return;}
    if(m?.cats!==1||!/^[A-HJ-NP-Z2-9]{5}$/.test(m.code)||!Number.isInteger(m.port)||m.port<1||m.port>65535)return;
    const url='http://'+remote.address+':'+m.port+'/';
    const {code,name,host,port,mode,players,maxPlayers,phase}=m;
    if(![code,name,host,mode,phase].every(s=>typeof s==='string'&&s.length<64)||![players,maxPlayers].every(Number.isInteger))return;
    if(m.map!=null&&!D.maps.includes(m.map))return;
    const data={code,name,host,port,url,mode,players,maxPlayers,phase,map:m.map,
      proto:Number.isInteger(m.proto)?m.proto:0,locked:m.locked===true,region:'lan'};
    const {prepSec,seekSec,ammoText,filters,meowEvery}=m;
    if([prepSec,seekSec].every(n=>Number.isInteger(n)&&n>0&&n<=999999)&&
      typeof ammoText==='string'&&/^(無限彈|限彈 [1-9][0-9]? 發)$/.test(ammoText)&&
      Array.isArray(filters)&&filters.length<=3&&filters.every(f=>['單色','恐怖','馬賽克'].includes(f))){
      Object.assign(data,{prepSec,seekSec,ammoText,filters});
      if(Number.isInteger(meowEvery))data.meowEvery=meowEvery;
    }
    seen.set(url+code,{expires:Date.now()+ttl,data});
    refresh();
  });
  socket.bind(port,'0.0.0.0');
  const timer=setInterval(()=>{if([...seen.values()].some(r=>r.expires<Date.now()))refresh();},250);
  return {refresh,close(){if(!closed){closed=true;clearInterval(timer);seen.clear();socket.close();}}};
}
export {lanIP,broadcast,scan};
