#!/usr/bin/env node
// node tools/overhaul_b.js [screenshot directory]. Use installed Chrome and Playwright.
'use strict';
const assert=require('node:assert/strict'), fs=require('node:fs'), path=require('node:path');
const {pathToFileURL}=require('node:url'), {chromium}=require('playwright');
const root=path.resolve(__dirname,'..'), app=path.resolve(root,'../desktop/app');
const dest=path.resolve(process.argv[2]||'evidence/overhaul_b');
const chrome=[process.env.CHROME_PATH,'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  '/usr/bin/google-chrome','/usr/bin/chromium'].find(f=>f&&fs.existsSync(f));
const names=['title-quickplay','paint-stamps-face','cat-hiding-overlook','dog-hunting-funny-cats',
  'hit-launch-explosion','crossleg-tail-fixed','reveal-showcase','desktop-app-live'];
function log(k,v){console.log(k,JSON.stringify(v));}
function check(k,v,ok){log(k,v);assert.ok(ok,k);}
function files(dir){
  return fs.readdirSync(dir,{recursive:true}).filter(f=>fs.statSync(path.join(dir,f)).isFile()).sort();
}
function verifyCopy(){
  const expected=files(root).filter(f=>/^(index\.html$|(css|src|data|fonts|vendor)\/)/.test(f)&&/\.(html|js|css|otf|txt)$/i.test(f));
  assert.deepEqual(files(app),expected);
  for(const f of expected) assert.ok(fs.readFileSync(path.join(root,f)).equals(fs.readFileSync(path.join(app,f))),f);
  log('desktop.identical',{files:expected.length,extra:[]});
}
function layout(paint){
  const selectors=paint?['.top,.vote,.guide,.pp,.cbar,.keycol','.top > *','.pp > *','.tools button',
    '.stamps > *','.wheelrow > *','.pp .sl','.cbar .cb','.swatches i','.sug > *']:
    ['.logo,.sub,.mm,.langs','.mm button','.langs button'];
  const errors=[];let count=0;
  for(const query of selectors){
    const rects=[];
    for(const el of document.querySelectorAll(query)){
      const r=el.getBoundingClientRect();
      if(!r.width||!r.height||getComputedStyle(el).visibility==='hidden') continue;
      const id=el.dataset.act||el.dataset.stamp||el.className||el.tagName;
      if(r.left<-.5||r.top<-.5||r.right>innerWidth+.5||r.bottom>innerHeight+.5)
        errors.push(['outside',id,r.toJSON()]);
      for(const [name,q] of rects) if(Math.min(r.right,q.right)-Math.max(r.left,q.left)>.5 &&
        Math.min(r.bottom,q.bottom)-Math.max(r.top,q.top)>.5) errors.push(['overlap',id,name,r.toJSON(),q.toJSON()]);
      rects.push([id,r]);count++;
    }
  }
  const panel=document.querySelector(paint?'.pp':'.mm');
  if(panel.scrollWidth>panel.clientWidth+1||panel.scrollHeight>panel.clientHeight+1) errors.push('overflow');
  return {width:innerWidth,height:innerHeight,lang:g.opts.lang,count,controls:panel.querySelectorAll(paint?'[data-stamp]':'button').length,errors};
}
async function main(){
  fs.mkdirSync(dest,{recursive:true});verifyCopy();
  const browser=await chromium.launch({executablePath:chrome,args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--allow-file-access-from-files']});
  const errors=[],shots=new Set();
  try{
    const p=await browser.newPage({viewport:{width:1280,height:720}});
    p.setDefaultTimeout(90000);
    p.on('pageerror',e=>errors.push(String(e)));
    p.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
    p.on('requestfailed',r=>errors.push([r.url(),r.failure()]));
    p.on('response',r=>{if(r.status()>=400)errors.push([r.url(),r.status()]);});
    const ev=(fn,arg)=>p.evaluate(fn,arg), key=k=>p.keyboard.press(k), click=s=>p.click(s);
    async function boot(dir){
      const url=pathToFileURL(path.join(dir,'index.html')).href+(dir===app?'':'?seed=7&nolock=1');
      await p.goto(url);
      await p.waitForFunction(()=>window.__error||window.__ready&&SG.game.frames>1);
      assert.equal(await ev(()=>window.__error||null),null);
      await ev(async()=>{
        window.g=SG.game;g.paused=g.noRender=true;await document.fonts.ready;
        window.events=[];window.inputs={};
        for(const t of ['mousedown','keydown','wheel']) document.addEventListener(t,e=>{
          if(e.isTrusted)inputs[t]=(inputs[t]||0)+1;
        },true);
        for(const name of ['say','meow','heard','panic','trick','escaped','popPaint','picked','ovltick','hit','miss'])
          SG.bus.on(name,d=>events.push([name,d]));
        window.view=(x,y,z,a,b,c,fov)=>{g.cam.free={p:new THREE.Vector3(x,y,z),t:new THREE.Vector3(a,b,c),fov};};
        window.aim=(e,dist=2.2,dx=.06)=>{let v=e.c.center(new THREE.Vector3()),z=e.z+(e.spot==='drum'||e.spot==='crib'?-dist:dist),x=e.x+dx;g.place('you',x,0,z,Math.atan2(v.x-x,v.z-z));g.me.pitch=Math.atan2(v.y-g.me.eyeH,Math.hypot(v.x-x,v.z-z)-g.me.eyeF);g.step(.1)};
      });
      log('boot',[url,process.version,browser.version(),await ev(()=>THREE.REVISION)]);
    }
    async function clean(label){
      const data=await ev(()=>({inputs,error:window.__error||document.querySelector('#errnote')?.textContent||null}));
      check(label,{...data,errors},!data.error&&!errors.length&&data.inputs.mousedown>0);
    }
    const draw=()=>ev(()=>{g.noRender=false;g.step(0);g.noRender=true;});
    async function shot(n){
      await draw();
      const name='0'+n+'-'+names[n-1]+'.png';
      const buf=await p.screenshot({path:path.join(dest,name),timeout:90000});
      const w=buf.readUInt32BE(16),h=buf.readUInt32BE(20);
      check(name,[w,h,buf.length],w>=1280&&h>=720&&buf.length>100000);shots.add(n);
    }
    async function geometry(paint){
      for(const width of [1600,1280]){
        await p.setViewportSize({width,height:width*9/16});
        await p.waitForFunction(()=>g.vw===innerWidth&&g.vh===innerHeight);
        for(const lang of (paint?['zh']:['ja','en','zh'])){
          if(!paint)await click('[data-lang='+lang+']');
          await p.waitForTimeout(250);
          const r=await ev(layout,paint);
          check(paint?'layout.paint':'layout.title',r,r.count>=(paint?25:12)&&r.controls===(paint?6:5)&&!r.errors.length);
        }
      }
    }
    async function play(team){
      await ev(()=>{events.length=0;document.addEventListener('click',()=>window.t0=performance.now(),{once:true,capture:true});});
      await click('[data-act=mm-play-'+team+']');
      const q=await ev(()=>[g.me.team,g.state.phase,g.state.left,!!g.lobby,Math.round(performance.now()-t0)]);
      check('quickplay.team.phase.seconds.lobby.ms',q,q[0]===team&&q[1]==='prep'&&q[2]===(team==='dog'?3:60)&&!q[3]);
    }
    const drag=async(x,y,dx,dy,button='left')=>{
      await p.mouse.move(x,y);await p.mouse.down({button});await p.mouse.move(x+dx,y+dy,{steps:12});await p.mouse.up({button});
    };
    await boot(root);
    await geometry(false);await shot(1);
    await play('dog');
    const bots=await ev(()=>g.ents.filter(e=>e.team==='cat').map(e=>[e.spot,e.c.pose,e.stamp,g.embedRatio(e),e.c.paintedRatio()]));
    check('bots.site.pose.stamp.embed.paint',bots,bots.length===10&&new Set(bots.map(b=>b[0])).size===10&&
      [2,3].includes(bots.filter(b=>b[2]).length)&&bots.every(b=>b[3]<.01&&b[4]>.75));
    await key('Enter');
    const call=await ev(()=>{
      const t=g.tauntT;g.step(t+.06,30);
      return {t,next:g.tauntT,phase:g.state.phase,events:events.filter(([k])=>['meow','heard','say'].includes(k)),
        arrow:!!document.querySelector('.heard:not(.hide)')};
    });
    check('taunt',call,call.phase==='seek'&&[call.t,call.next].every(t=>t>9.89&&t<=16)&&call.arrow&&
      ['meow','heard','say'].every(k=>call.events.some(e=>e[0]===k)));
    await ev(()=>{
      g.opts.fov=75;window.cat=g.ents.find(e=>e.spot==='statue');
      aim(cat,2.52,.24);g.me.pitch+=.067;g.step(.3);window.hide=[cat.x,cat.y,cat.z,cat.c.pose];
      window.origin=cat.c.root.position.clone();window.rotation=cat.c.root.quaternion.clone();
    });
    await p.waitForTimeout(2300);await shot(4);
    await p.mouse.click(640,360);
    const stop=await ev(()=>{
      const t=g.hitstop;g.step(.08,100);return [t,cat.flight?.t,cat.c.root.position.distanceTo(origin),g.confetti.length,g.shots.length];
    });
    check('hitstop.seconds.elapsed.distance.chips.trails',stop,stop[0]===.09&&stop[1]===0&&stop[2]===0&&stop[3]>=100&&stop[4]===1);
    const flight=await ev(()=>{
      g.step(.12,100);return [cat.flight.t,cat.c.root.position.distanceTo(origin),cat.c.root.quaternion.angleTo(rotation),cat.flight.bounces,cat.c.root.visible];
    });
    check('flight.seconds.distance.radians.bounces.visible',flight,flight[1]>.1&&flight[2]>.1&&flight[4]);
    await shot(5);
    const end=await ev(()=>{
      g.step(.43,100);const f=cat.flight;g.step(.02,100);
      return [f?.bounces,cat.gone,cat.c.root.visible,events.some(e=>e[0]==='popPaint')];
    });
    check('bounce.gone.visible.pop',end,end[0]>0&&end[1]&&!end[2]&&end[3]);
    const restored=await ev(()=>{
      g.dispatch({type:'tick',dt:g.state.left+.01});g.step(.15);
      view(1.76,1.63,1.32,3.88,.37,-1.93,78);g.step(1.9);
      return [g.state.phase,hide,[cat.x,cat.y,cat.z,cat.c.pose],cat.c.root.visible,cat.c.root.position.distanceTo(origin),
        g.ents.filter(e=>e.shellOn).length];
    });
    check('reveal',restored,restored[0]==='reveal'&&restored[3]&&restored[4]<.01&&restored[5]===10);
    assert.deepEqual(restored[1],restored[2]);await shot(7);
    await ev(()=>{g.toTitle();g.step(.1);});
    await play('cat');
    const pos=()=>ev(()=>[g.me.x,g.me.y,g.me.z]);
    const start=await pos();
    assert.equal(await p.textContent('.vote'),'躲好了！開找 (Enter)');
    await key('b');await click('[data-body="tofu:1.4"]');
    const body=await ev(()=>[g.pick.cat.breed,g.me.size,document.querySelectorAll('[data-body]').length]);
    check('body',body,body[0]==='tofu'&&body[1]===1.4&&body[2]===12);assert.deepEqual(await pos(),start);
    await click('[data-body="mochi:1"]');await key('b');assert.deepEqual(await pos(),start);
    await key('f');await ev(()=>g.step(.7));await geometry(true);
    const camera=()=>ev(()=>[g.cam.yaw,g.cam.pitch,g.cam.dist,g.paint.size]);
    const before=await camera();
    await ev(()=>{
      window.maps=()=>[g.me.c.alb,g.me.c.orm,g.me.c._fx.wet];
      window.saved=maps().map(a=>a.slice());
      window.diff=()=>maps().map((a,k)=>{
        let n=0;for(let i=0;i<a.length;i++)if(a[i]!==saved[k][i])n++;return n;
      });
    });
    await drag(154,204,524,60);
    const after=await camera(),delta=await ev(()=>diff());
    check('background.orbit',{before,after,delta},Math.abs(after[0]-before[0])>3&&
      Math.abs(after[1]-before[1])>.25&&delta.every(n=>!n));
    await drag(150,300,-60,-60,'middle');const mid=await camera();
    await p.keyboard.down('Alt');await drag(150,300,60,0);await p.keyboard.up('Alt');
    const alt=await camera();
    await drag(150,300,30,0,'right');await p.mouse.wheel(0,-55);
    await p.waitForFunction(d=>g.cam.dist<d,alt[2]);const zoom=await camera();
    check('middle.alt.right.wheel',{mid,alt,zoom},Math.abs(mid[0]-after[0])>.3&&Math.abs(alt[0]-mid[0])>.3&&zoom[3]>alt[3]);
    await ev(()=>g.step(1));
    const face=await ev(()=>{
      const v=g.me.c.anchor('muzzle').project(SG.camera);
      return [Math.round((v.x+1)*innerWidth/2),Math.round((1-v.y)*innerHeight/2)];
    });
    log('muzzle',face);
    await draw();
    for(const id of ['eyes','shock','catmouth','shades','blush','question']){
      await click('[data-stamp='+id+']');await p.mouse.click(...face);
      const painted=await ev(()=>diff());await key('Control+z');
      const undo=await ev(()=>diff());
      check('stamp.'+id,{painted,undo},painted.every(n=>n>0)&&undo.every(n=>!n));
    }
    await click('[data-stamp=question]');
    await drag(...face,22,8);
    const stroke=await ev(()=>[g.paint.stamp,diff(),g.paint.undo.length]);
    check('toggle.brush',stroke,!stroke[0]&&stroke[1][0]>0&&stroke[2]===1);
    await p.keyboard.down('Space');await p.mouse.click(...face);await p.keyboard.up('Space');
    assert.ok(await ev(()=>events.some(e=>e[0]==='picked')));
    await key('Control+z');await click('.swatches [data-rgb="217,169,58"]');
    await click('[data-tool=fill]');await ev(()=>g.step(1));
    await click('[data-stamp=shock]');await p.mouse.click(...face);
    await p.mouse.move(1120,515);await ev(()=>g.step(2));await p.waitForTimeout(2300);
    await shot(2);
    await key('b');await click('[data-body="azuki:1"]');await key('b');
    const changed=await ev(()=>[g.paint.on,g.me.c.paintedRatio(),g.paint.undo.length]);
    check('body.inPaint',changed,changed[0]&&changed[1]>.9&&changed[2]===0);
    await key('b');await click('[data-body="mochi:1"]');await key('b');await key('f');
    const tails=await ev(()=>{
      const out={};
      for(const [breed,spec] of Object.entries(SG.CATS)){
        const c=new SG.Critter(spec,{atlas:512});c.setPose('crossLeg');
        const b=c.parts.find(p=>p.name==='tail').bp;
        out[breed]=['tuck','curl','straight'].map(mode=>{
          c.tailMode=mode;c.settle();let z=-Infinity;
          for(let i=b.v0;i<b.v1;i++)z=Math.max(z,c.PV[3*i+2]);return z;
        });c.dispose();
      }
      return out;
    });
    check('crossLeg.maxZ',tails,Object.values(tails).flat().every(z=>Number.isFinite(z)&&z<0));
    await ev(()=>{
      g.place('you',0,.21,-6.99,0);g.setPose('crossLeg');g.setTail('curl');
      view(1.43,1.08,-5.39,0,.61,-6.99,45);g.step(1);
    });
    await shot(6);
    await ev(()=>{
      g.cam.free=null;g.setPose('pawsup');g.me.c.fill([255,180,29],.205,0);g.step(.7);
    });
    await key('Enter');
    const stare=await ev(()=>{
      g.place('dog0',-.47,0,-4.95,Math.PI-.21);
      view(2.78,1.29,-5.35,0,.92,-5.91,48);
      const d=g.ent('dog0');g.step(.25);const score=g.state.players.you.score;g.step(.4);
      return {mode:d.ai.mode,duration:d.ai.duration,sus:d.ai.sus.you,tilt:d.c.tilt,speed:d.speed,
        bubble:document.querySelector('.bub')?.textContent,score,now:g.state.players.you.score,
        ticks:events.filter(e=>e[0]==='ovltick').length,vig:document.querySelector('.vig').style.opacity};
    });
    check('stare',stare,stare.mode==='stare'&&stare.duration>=1.6&&stare.duration<=2.4&&stare.speed===0&&
      Math.abs(stare.tilt)>.05&&stare.bubble&&stare.now>stare.score&&stare.ticks>=2&&+stare.vig>0);
    await p.waitForTimeout(2300);await shot(3);
    const escaped=await ev(()=>{
      const d=g.ent('dog0');g.step(d.ai.stareT+.05);
      return [d.ai.mode,events.some(e=>e[0]==='escaped'),g.me.out];
    });
    check('dismiss',escaped,escaped[0]==='dismiss'&&escaped[1]&&!escaped[2]);
    await ev(()=>{g.toTitle();g.step(.1);});await play('dog');await key('Enter');
    const flee=await ev(()=>{
      const c=window.runner=g.ents.find(e=>e.spot==='statue');
      for(let n=1;n<=12;n++){
        aim(c);g.step(1.6);const before=[c.watched,!!c.walk];
        g.step(.34);
        if(c.walk?.panic){
          const sample=[c.c.pose,c.walk.travel,c.speed];
          g.step(.5);
          return {n,before,sample,panic:events.find(e=>e[0]==='panic'),clone:g.decoys.find(e=>e.decoyOf===c.id)?.id};
        }
        g.me.yaw=0;g.step(5.2,30);
      }
      return {watched:c.watched};
    });
    check('panic',flee,flee.panic&&flee.before[0]<1.8&&!flee.before[1]&&['facepalm','bothUp'].includes(flee.sample[0])&&
      flee.sample[1]>0&&flee.sample[2]>0&&flee.clone);
    // Last live hider. Exercise the real clone shot and the deferred reveal together.
    const target=await ev(()=>{
      const d=window.lure=g.decoys.find(e=>e.decoyOf===runner.id);
      window.rest=[runner.hide.x,runner.hide.y,runner.hide.z,runner.hide.pose];
      for(const c of g.ents)if(c.team==='cat'&&c!==runner)g.dispatch({type:'disconnect',id:c.id});
      aim(d,1.55,.83);
      return [d.id,d.x,d.z,runner.x,runner.z,g.state.phase];
    });
    log('last.decoy',target);await p.mouse.click(640,360);
    const cloneHit=await ev(()=>[!!lure.flight,!!g.pendingReveal,runner.out,events.find(e=>e[0]==='hit')?.[1].decoy]);
    check('decoy.flight.deferred.out.hit',cloneHit,cloneHit.every(Boolean));
    const last=await ev(()=>{
      g.step(.61,100);const mid=!!lure.flight&&!!g.pendingReveal;
      g.step(.1,100);
      return {mid,phase:g.state.phase,pending:!!g.pendingReveal,rest,back:[runner.x,runner.y,runner.z,runner.c.pose],
        visible:[lure.c.root.visible,runner.c.root.visible],panel:!!document.querySelector('.revealing .result:not(.hide)')};
    });
    check('last.reveal',last,last.mid&&last.phase==='reveal'&&!last.pending&&last.visible.every(Boolean)&&last.panel);
    assert.deepEqual(last.rest,last.back);
    await ev(()=>{g.toTitle();g.step(.1);});await play('dog');await key('Enter');
    let near;
    for(let n=0;n<12&&!near;n++){
      await ev(()=>{
        const e=g.ents.find(c=>c.spot==='statue');
        aim(e,2.2);g.me.yaw-=.41;g.step(.1);
      });
      await p.mouse.click(640,360);
      near=await ev(()=>{
        const panic=events.find(e=>e[0]==='panic')?.[1];
        if(panic)return [panic,events.filter(e=>e[0]==='miss').length];
        g.me.yaw=0;g.step(5.2,30);
      });
    }
    check('near.miss',near,near&&near[0].reason==='miss'&&near[1]>0);
    await clean('web');
    await boot(app);await play('dog');
    const auto=await ev(()=>{g.step(2.94);const before=g.state.phase;g.step(.12);return [before,g.state.phase,g.me.team];});
    check('desktop.countdown',auto,auto.join()==='prep,seek,dog');
    await ev(()=>{g.place('you',-.4,0,-3.35,Math.PI);g.opts.fov=83;g.step(.3);});
    await p.waitForTimeout(2300);await shot(8);await clean('desktop');
    assert.equal(shots.size,8);log('PASS',shots.size);
  }finally{await browser.close();}
}
main().catch(e=>{console.error(e);process.exitCode=1;});
