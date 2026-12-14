#!/usr/bin/env node
// Usage: node tools/stage2.js [output directory]. Uses the installed desktop Chrome.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {pathToFileURL} = require('node:url');
const assert = require('node:assert/strict');
const {chromium} = require('playwright');
const dest=path.resolve(process.argv[2] || 'evidence/stage2');
const exe=[process.env.CHROME_PATH,'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome','/usr/bin/chromium'].find(p=>p && fs.existsSync(p));
const log=(label,value)=>console.log(label,JSON.stringify(value));
const close=(a,b,t=1e-5)=>assert(Math.abs(a-b)<t, a+' != '+b);

async function run() {
  fs.mkdirSync(dest,{recursive:true});
  assert(exe,'Set CHROME_PATH');
  const browser=await chromium.launch({executablePath:exe,headless:true,args:[
    '--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--allow-file-access-from-files'
  ]});
  try {
    const page=await browser.newPage({viewport:{width:1280,height:720}});
    const errors=[], files=[], ev=(f,d)=>page.evaluate(f,d), key=page.keyboard, mouse=page.mouse;
    page.setDefaultTimeout(120000);
    page.on('pageerror',e=>{console.error(e);errors.push(e.message);});
    page.on('console',m=>{if(m.type()==='error'){console.error(m.text()); errors.push(m.text());}});
    page.on('requestfailed',r=>errors.push(r.url()));
    const url=pathToFileURL(path.resolve(__dirname,'../index.html')).href+'?seed=7&nolock=1';
    await page.goto(url);
    await page.waitForFunction(()=>window.__error || (window.__ready && SG.game.frames>=1));
    assert.equal(await ev(()=>window.__error||null),null);
    const platform=await ev(()=>{
      const g=window.g=SG.game; g.paused=true; g.noRender=true;
      window.step=s=>{g.step(s); SG.camera.updateMatrixWorld(true);};
      window.draw=()=>{g.noRender=false;g.step(0);g.noRender=true;};
      window.frame=()=>{
        const c=g.me.c, p=new THREE.Vector3(), ys=[];
        for(let i=0;i<c.PV.length;i+=3) {
          p.fromArray(c.PV,i).add(c.pivot.position).applyMatrix4(c.root.matrixWorld).project(SG.camera);
          ys.push((1-p.y)*360);
        }
        let top=Math.min(...ys),bottom=Math.max(...ys);
        return {top,bottom,height:(bottom-top)/720,center:(bottom+top)/2,dist:g.cam.dist,pitch:g.cam.pitch,yaw:g.cam.yaw};
      };
      window.skipHints=()=>{g.guide=9; SG.bus.emit('guide',{step:9});};
      const gl=SG.post.renderer.getContext(), ext=gl.getExtension('WEBGL_debug_renderer_info');
      return {three:THREE.REVISION,renderer:gl.getParameter(ext?ext.UNMASKED_RENDERER_WEBGL:gl.RENDERER)};
    });
    log('runtime',{node:process.version,chrome:browser.version(),exe,url,...platform});
    const step=t=>ev(t=>window.step(t),t);
    async function shot(name) {
      const info=await ev(()=>{draw();return {camera:SG.camera.position.toArray().map(v=>+v.toFixed(5)),draws:SG.post.sceneCalls,err:window.__error||null};});
      assert.equal(info.err,null);assert.deepEqual(errors,[]);
      const file=path.join(dest,name+'.png');
      const b=await page.screenshot({path:file});
      const width=b.readUInt32BE(16),height=b.readUInt32BE(20);
      assert(width>=1280 && height>=720 && b.length>20000);
      files.push(file);log(name,{width,height,bytes:b.length,...info});
    }
    const initial=await ev(()=>{
      g.start('cat','mochi'); g.place('you',0,0,0,0);
      Object.assign(g.cam,{yaw:0,pitch:0.38,dist:2.65});skipHints();step(0.8);draw();
      return frame();
    });
    await key.press('f'); await step(0.05);const mid=await ev(()=>frame());
    await step(0.7);
    const paint=await ev(()=>({...frame(),rough:g.paint.rough,luminous:g.paint.luminous,visible:g.paint.on}));
    log('paint camera',{initial,mid,paint});
    assert(paint.visible && !paint.luminous && paint.rough===0.29);
    assert(paint.height>=0.45 && paint.height<=0.60 && Math.abs(paint.center-360)<30);
    assert(mid.height>initial.height && mid.height<paint.height);
    const glow=page.locator('[data-tool=glow]');
    assert(await glow.isVisible());await shot('01-paint-closeup');
    await mouse.move(640,360);await mouse.wheel(0,-120);
    await page.waitForFunction(()=>g.cam.dist<1.60);
    await mouse.down({button:'middle'});await mouse.move(680,385,{steps:3});await mouse.up({button:'middle'});
    const orbit=await ev(()=>frame());
    assert(orbit.dist<paint.dist && orbit.yaw!==paint.yaw && orbit.pitch!==paint.pitch);
    await key.down('Alt');await mouse.down();await mouse.move(640,360,{steps:3});await mouse.up();await key.up('Alt');
    await step(0.5); const zoom=await ev(()=>frame());
    assert(zoom.yaw!==orbit.yaw && zoom.height>paint.height);
    log('orbit and zoom',{orbit,zoom});
    await glow.click();
    const sample=()=>ev(()=>{
      const c=g.me.c,fx=c._fx;
      let count=0,wet=0,glow=0,rough=0,metal=0,lowest=Infinity;
      for(const p of c.parts){
        const tp=c._tp(p);
        for(let k=0;k<p.tw*p.th;k++){
          const o=4*((p.ry+Math.floor(k/p.tw))*c.A+p.rx+k%p.tw);
          if(fx.wet[o+2]!==255)continue;
          count++; if(fx.wet[o] && fx.wet[o+1] && (g.fx.tick()-fx.wet[o]+254)%254<32)wet++;
          if(c.orm[o]<30)glow++;rough=Math.max(rough,c.orm[o+1]);metal=Math.max(metal,c.orm[o+2]);
          lowest=Math.min(lowest,tp[k*3+1]);
        }
      }
      return {count,wet,glow,lowest,rough,metal,drips:fx.drips.length,undo:g.paint.undo.length};
    });
    await ev(()=>{const c=g.me.c;window.before=[c.alb.slice(),c.orm.slice(),c._fx.wet.slice()];});
    async function undoBlank(){
      await key.press('Control+z');await step(0.6);
      const restored=await ev(()=>{const c=g.me.c;return [c.alb,c.orm,c._fx.wet].map((a,j)=>a.every((v,i)=>v===before[j][i]));});
      log('Ctrl+Z albedo/orm/wet',restored);assert(restored.every(Boolean));
    }
    await mouse.move(640,260);await mouse.down();await step(0.05);
    const dab=await sample();await step(0.46);const hold=await sample();await mouse.up();
    await step(0.53);const flowing=await sample();
    log('heavy brush',{dab,hold,flowing});
    assert(dab.count>0 && dab.drips>=2 && hold.drips>dab.drips && flowing.glow>dab.glow);
    assert(flowing.lowest<dab.lowest-0.02 && flowing.wet>dab.wet && flowing.rough===74);
    await undoBlank();await glow.click();
    // Compare the very same albedo after drying in night lighting, using the final framebuffer.
    await ev(()=>{SG.room.setNight(true);SG.ui.P.setRGB([16,190,144]);});
    const night=async()=>{
      await mouse.click(640,260);await mouse.move(60,500);await step(4);
      return ev(()=>{
        draw();const src=SG.post.renderer.domElement;
        const ctx=document.createElement('canvas').getContext('2d');
        ctx.drawImage(src,src.width*0.5-4,src.height*260/720-4,8,8,0,0,8,8);
        const data=ctx.getImageData(0,0,8,8).data, sum=[0,0,0];
        for(let i=0;i<data.length;i+=4) for(let c=0;c<3;c++)sum[c]+=data[i+c];
        return sum.map(v=>+(v/64).toFixed(2));
      });
    };
    const normal=await night();await undoBlank();await glow.click();
    const luminous=await night();log('night RGB mean 8x8',{normal,luminous});assert(luminous[1]>normal[1]+20);
    await undoBlank();await glow.click();await ev(()=>SG.room.setNight(false));
    await ev(()=>{g.paint.size=0.014;});
    await mouse.click(640,260);await step(0.8);const fine=await sample();log('detail brush',fine);
    assert(fine.count>0 && fine.drips===0 && fine.glow===0);await undoBlank();
    for(const [x,y,rgb] of [[590,252,[248,48,112]],[642,228,[255,167,10]],[689,265,[15,178,231]],[615,398,[119,54,245]],[678,405,[0,210,143]]]){
      await ev(rgb=>{SG.ui.P.setRGB(rgb);g.paint.size=0.07;},rgb);
      await mouse.move(x-9,y+3);await mouse.down();await mouse.move(x+10,y-4,{steps:4});await mouse.up();await step(0.045);
    }
    await mouse.move(1060,150);await ev(()=>draw());await step(1.16);await page.waitForTimeout(2350);
    const trails=await sample();log('multicolor',trails);
    assert(trails.count>flowing.count && trails.undo===5);await shot('02-paint-drips');
    await step(4.5);const dry=await sample();await step(1);
    log('dry',dry);assert(dry.wet===0 && dry.drips===0 && dry.count===(await sample()).count);
    for(let i=0;i<5;i++)await key.press('Control+z');
    assert.equal((await sample()).count,0);
    await key.press('f');await step(0.5);
    const restored=await ev(()=>frame());log('camera restored',restored);
    close(restored.dist,initial.dist);close(restored.pitch,initial.pitch);
    await ev(()=>{
      g.place('you',-2.02,0,-0.68,0);g.setPose('loaf');g.setEars(true);step(0.9);
      Object.assign(g.cam,{yaw:0,dist:2.5,pitch:0.18}); step(0.6);
    });
    await key.press('f');await step(0.6);
    const cursor=await ev(()=>{
      draw();
      const point=new THREE.Vector3(-2.55,0.33,-1.08).project(SG.camera);
      return [Math.round(640*(1+point.x)), Math.round(360*(1-point.y))];
    });
    await key.down('Space'); await mouse.click(...cursor); await key.up('Space');
    const picked=await ev(()=>({rgb:g.paint.rgb,rough:g.paint.rough,metal:g.paint.metal,glow:g.paint.luminous}));
    log('Space cabinet',{cursor,...picked});
    assert.deepEqual(picked,{rgb:[75,137,137],rough:0.73,metal:0,glow:false});
    await page.locator('[data-tool=fill]').click();await step(0.6);
    const fill=await ev(()=>{
      const c=g.me.c;
      let n=0,mismatch=0;
      for(const p of c.parts) for(let k=0;k<p.tw*p.th;k++){
        if(p.bp.tix[k]<0) continue;
        const o=4*((p.ry+Math.floor(k/p.tw))*c.A+p.rx+k%p.tw);
        n++;
        if(c.alb[o]!==75||c.alb[o+1]!==137||c.alb[o+2]!==137||c.orm[o+1]!==186||c.orm[o+2]!==0)mismatch++;
      }
      return {n,mismatch};
    });
    log('camouflage atlas',fill); assert(fill.n>100000 && !fill.mismatch);
    await key.press('f');await mouse.move(12,700);await step(2.7);await page.waitForTimeout(2400);
    await shot('03-paint-camo');
    const coats={};
    for(const breed of ['corgi','husky','shiba']){
      coats[breed]=await ev(breed=>{
        g.start('dog',breed);g.skip();g.place('you',-1.76,0,-3.35,2.51);g.me.pitch=0.04;step(0.3);
        const paws=[];g.vm.traverse(m=>{if(m.name==='coat')paws.push(m.material.color.getHexString());});
        if(!g.vm.visible||!g.me.fp||paws.length!==2||paws[0]!==paws[1])throw Error('paws '+breed);
        return paws[0];
      },breed);
    }
    log('paw colors',coats);assert.deepEqual(coats,{corgi:'e89648',husky:'787e88',shiba:'dea86c'});
    await page.waitForTimeout(2650);await shot('04-dog-shotgun-fp');
    const fireState=()=>ev(()=>{
      const b=g.shots[0];
      return {t:b?.t,paths:b?.ends.length,layers:b?.m.children.length,opacity:b?.m.children[0].material.opacity,
        shots:g.shots.length,blobs:g.vmBlobs,flash:g.vmFlash.visible,kick:g.recoil,pump:g.vmPump.position.z,marks:g.info().splats};
    });
    const base=await fireState();
    await mouse.click(640,360);await step(0.033);const flash=await fireState();
    await step(0.067);const lit=await fireState();
    log('fire',{base,flash,lit});
    assert(flash.flash && flash.kick>0.8 && flash.blobs===base.blobs+2 && lit.paths===7 && lit.layers===3 && lit.marks>7);
    await ev(()=>draw());
    await step(0.15);const fade=await fireState();await step(0.083);const gone=await fireState();
    await step(0.10);const pump=await fireState();await step(1.2);const reset=await fireState();
    log('fade and pump',{fade,gone,pump,reset});
    assert(fade.opacity<lit.opacity && fade.opacity>0 && gone.shots===0 && pump.pump>0.07 && !reset.pump && reset.marks===lit.marks);
    await mouse.click(640,360,{button:'right'});await step(0.1);
    await mouse.click(640,360);await step(0.1);
    const third=await ev(()=>{draw();return {third:g.third,visible:g.vm.visible,paths:g.shots[0]?.ends.length,marks:g.info().splats};});
    log('third person',third);assert(third.third && !third.visible && third.paths===7 && third.marks>lit.marks);
    // Observe the same world effect from the side, clear of the first-person overlay.
    await step(1.6);
    await ev(()=>{
      g.place('you',-2.9,0,0.55,Math.atan2(5,-2.0));g.me.pitch=0.019;step(0.3);
    });
    await mouse.click(640,360);
    const side=await ev(()=>{
      g.cam.free={p:new THREE.Vector3(-0.45,1.12,1.32),t:new THREE.Vector3(-0.3,0.81,-0.51),fov:79};
      step(0.1);
      const b=g.shots[0];
      return {hits:b.ends.map(v=>v.toArray().map(x=>+x.toFixed(3))),marks:g.info().splats,
        colors:new Set(b.m.children[0].geometry.attributes.color.array).size};
    });
    log('side camera',side);assert(side.colors>32 && side.hits.length===7);
    await page.waitForTimeout(2500);await shot('05-rainbow-shot');
    await ev(()=>{g.cam.free=null;step(0.5);});
    const sheet=await ev(poseSheet);
    log('pose ground',sheet.data);
    const png=Buffer.from(sheet.url.split(',')[1],'base64');
    const file=path.join(dest,'06-poses-sheet.png');fs.writeFileSync(file,png);files.push(file);
    log('06-poses-sheet',{width:png.readUInt32BE(16),height:png.readUInt32BE(20),bytes:png.length});
    assert(sheet.data.cases===192 && sheet.data.maxAbsMinY<0.0001 && png.length>200000);
    await ev(()=>{g.start('cat','mochi');skipHints();});
    for(const pose of ['stand','pawsup','tall','stretch','loaf','ball','lsit']) {
      const start=await ev(p=>{
        g.place('you',-3,0,0,Math.PI/2);g.setPose(p);g.me.velx=g.me.velz=0;
        Object.assign(g.cam,{yaw:-Math.PI/2,dist:2,pitch:0.15});step(1);
        const c=g.me.c;
        window.arm=c.joints.shR.quaternion.clone();window.foot=c.joints.hpR.quaternion.clone();
        return {x:g.me.x,walk:c.walk};
      },pose);
      const moved=()=>ev(()=>{
        step(0.4);
        const c=g.me.c;
        return {pose:c.pose,x:g.me.x,speed:g.me.speed,walk:c.walk,arm:c.joints.shR.quaternion.angleTo(arm),foot:c.joints.hpR.quaternion.angleTo(foot)};
      });
      await key.down('w');const walk=await moved();await key.down('Shift');const run=await moved();
      await key.up('Shift');await key.up('w');
      log('motion '+pose,{start,walk,run});
      const slow=['loaf','ball','lsit'].includes(pose);
      for(const v of [walk,run]) {
        assert(v.pose===pose && v.x>start.x);
        if(slow)assert(v.walk===start.walk);
        else if(pose!=='stand')assert(v.walk>start.walk && v.arm<0.0001 && v.foot>0.001);
      }
      close(walk.speed,slow?0.8:2.4,0.02);close(run.speed,slow?0.8:5,0.02);
      assert(run.x>walk.x);
    }
    await ev(()=>{
      g.place('you',-1.1,0,0,Math.PI/2);g.me.velx=g.me.velz=0;g.setPose('pawsup');
      Object.assign(g.cam,{yaw:Math.PI/2,dist:2.18,pitch:0.18});step(0.85);
    });
    await key.down('s');await step(0.29);
    const waving=await ev(()=>JSON.parse(render_game_to_text()).me);
    log('gesture screenshot',waving);assert(waving.pose==='pawsup' && waving.x>-0.70 && Math.abs(waving.z)<0.01);
    const waveFrame=await ev(()=>frame());log('walking bounds',waveFrame);assert(waveFrame.top>120 && waveFrame.bottom<625);
    await shot('07-gesture-walk');await key.up('s');
    const hider=await ev(()=>{
      g.start('cat','mochi');g.skip();g.place('you',0,0,0,0);
      Object.assign(g.cam,{yaw:0,dist:2.35,pitch:0.25});step(0.5);
      const dog=g.ents.find(e=>e.team==='dog');
      g.place(dog.id,-2,0,-0.6,Math.PI/2);
      const fired=g.fire(dog,new THREE.Vector3(-2,dog.eyeH,-0.6),new THREE.Vector3(1,0,0));
      step(0.08);draw();
      const beam=g.shots.at(-1), gl=SG.post.renderer.getContext(), bytes=new Uint8Array(gl.drawingBufferWidth*gl.drawingBufferHeight*4);
      const pixels=()=>{gl.readPixels(0,0,gl.drawingBufferWidth,gl.drawingBufferHeight,gl.RGBA,gl.UNSIGNED_BYTE,bytes);return bytes;};
      const withBeam=pixels().slice();beam.m.visible=false;draw();pixels();
      let changed=0;
      for(let i=0;i<bytes.length;i+=4)if(Math.abs(bytes[i]-withBeam[i])+Math.abs(bytes[i+1]-withBeam[i+1])+Math.abs(bytes[i+2]-withBeam[i+2])>40)changed++;
      beam.m.visible=true;
      return {fired,role:g.me.team,paths:beam.ends.length,changed};
    });
    log('hider pixel comparison',hider);assert(hider.fired && hider.role==='cat' && hider.paths===7 && hider.changed>500);
    const doors=await ev(()=>{
      const V=THREE.Vector3;let rays=0, min=100, max=0;
      for(const d of SG.room.doors){
        for(const offset of [-0.70,-0.4,0,0.4,0.70]) for(const depth of [-0.065,0,0.065]){
          const p=new V(d.x+(d.across?depth:offset),1.7,d.z+(d.across?offset:depth));
          const hits=new THREE.Raycaster(p,new V(0,1,0),0,0.48).intersectObject(SG.room.overhead,true);
          if(hits.length<2 || Math.abs(hits[0].point.y-2.05)>0.00001)throw Error('missing trim '+JSON.stringify(d));
          const dy=hits.find(h=>h.point.y>hits[0].point.y+1e-6)?.point.y-hits[0].point.y;
          min=Math.min(min,dy);max=Math.max(max,dy);rays++;
        }
      }
      return {count:SG.room.doors.length,rays,min,max};
    });
    log('soffit separation (m)',doors);assert(doors.rays===150);close(doors.min,0.004);close(doors.max,0.004);
    await ev(()=>{
      g.start('cat','mochi');step(0.1);g.setPose('stand');g.me.c.settle();
      g.place('you',-9.84,0,0,-Math.PI/2);g.cam.yaw=Math.PI/2;g.cam.pitch=0.24;step(0.4);
    });
    await key.down('w');await key.down('Space');await step(118/60);await key.up('Space');await key.up('w');
    const ceiling=await ev(()=>{
      Object.assign(g.cam,{yaw:Math.PI/2+0.41,pitch:-0.49,dist:2.12});step(0.42);
      return {normal:g.me.cling?.n,camera:SG.camera.position.toArray()};
    });
    log('Stage 1 camera',ceiling);assert.deepEqual(ceiling.normal,[0,-1,0]);
    ceiling.camera.forEach((v,i)=>close(v,[-6.092,1.152,-0.745][i],0.002));
    await page.waitForTimeout(2600);await shot('08-doorframe-fixed');
    const status=await ev(()=>({frameErrors:g.errors||0,windowError:window.__error||null,ready:window.__ready}));
    log('errors',{...status,browser:errors});assert(status.ready && !status.frameErrors && !status.windowError);
    assert.deepEqual(errors,[]);assert.equal(new Set(files).size,8);
    console.log('PASS Stage 2 / '+files.length+' PNGs / '+dest);
  } finally {await browser.close();}
}
run().catch(e=>{console.error(e);process.exitCode=1;});

// Sixteen live WebGL lineup frames. Keep a fixed crop and scale for all poses.
function poseSheet(){
  const canvas=document.createElement('canvas'),ctx=canvas.getContext('2d');
  const src=SG.post.renderer.domElement;
  canvas.width=2560;canvas.height=8*430;
  g.SHOTS.cats();g.cam.free.fov=52;step(0.1);
  const data={breeds:g.ents.map(e=>e.id),cases:0,maxAbsMinY:0,heights:{}};
  SG.POSE_PAGES.flat().forEach((pose,i)=>{
    data.heights[pose]=[];
    for(const e of g.ents){
      const c=e.c;c.frozen=true;
      for(const amount of [0,1,SG.POSE_INFO[pose].amount]){
        c.setPose(pose,amount);c.settle();c.root.updateMatrixWorld(true);
        let min=Infinity,max=-Infinity;
        for(let j=1;j<c.PV.length;j+=3){
          const y=(c.PV[j]+c.pivot.position.y)*c.scale;
          min=Math.min(min,y);max=Math.max(max,y);
        }
        if(!Number.isFinite(max-min) || max-min<0.1)throw Error(e.id+' '+pose);
        data.maxAbsMinY=Math.max(data.maxAbsMinY,Math.abs(min));data.cases++;
      }
      data.heights[pose].push(+c.measure().size[1].toFixed(4));
    }
    draw();
    const x=(i%2)*1280,y=Math.floor(i/2)*430;
    ctx.fillStyle='#142538';ctx.fillRect(x,y,1280,430);
    ctx.fillStyle='#fff';ctx.font='bold 23px sans-serif';
    ctx.fillText((i+1)+'   '+SG.POSE_INFO[pose].label+'  /  '+pose,x+25,y+32);
    ctx.font='20px sans-serif';ctx.fillStyle='#a7e8ef';ctx.fillText(data.breeds.join('     ·     '),x+760,y+32);
    ctx.drawImage(src,0,src.height*160/720,src.width,src.height*376/720,x+3,y+50,1274,376);
  });
  return {data,url:canvas.toDataURL()};
}
