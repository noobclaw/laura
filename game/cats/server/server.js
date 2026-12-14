#!/usr/bin/env node
// This checkout inherits "type": "module". Bind CommonJS resolution to the
// server directory so the same rule imports work in the standalone app too.
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
export const require = createRequire(import.meta.url);

function arg(name,fallback){
  const i=process.argv.indexOf('--'+name);
  return i<0?fallback:process.argv[i+1];
}
async function main(){
  const {createRoomServer}=await import('./room-server.js');
  const service=createRoomServer({web:arg('web')});
  const {address,port}=await service.listen(Number(arg('port',process.env.PORT||18769)),arg('host','0.0.0.0'));
  const url='http://'+(address.includes(':')?'['+address+']':address)+':'+port;
  console.log('貓躲狗找',url+'/',url+'/healthz');
  for(const signal of ['SIGINT','SIGTERM'])process.once(signal,()=>service.close());
}
if(process.argv[1]===fileURLToPath(import.meta.url))main().catch(e=>{console.error(e.message);process.exitCode=1;});
