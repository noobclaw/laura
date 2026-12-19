/* 貓躲狗找 — game glue: boot, entities, input, cameras, bots, round flow (rules live in core/rules.js). */
(function () {
  'use strict';
  var SG = (window.SG = window.SG || {});
  var RULES = (SG.RULES = JSON.parse(JSON.stringify(window.SG_RULES)));
  var Core = window.SGCore;
  var Q = new URLSearchParams(location.search);
  var bus = (SG.bus = { h: {}, on: function (t, f) { (this.h[t] = this.h[t] || []).push(f); }, emit: function (t, d) { (this.h[t] || []).forEach(function (f) { f(d); }); (this.h['*'] || []).forEach(function (f) { f(t, d); }); } });

  var canvas, post, scene, camera, room, ray = new THREE.Raycaster(), rnd = SG.rng(Q.get('seed') ? +Q.get('seed') : 7);
  var ELECTRON = /Electron/i.test(navigator.userAgent);
  var G = (SG.game = { electron: ELECTRON,
    mode: 'boot', side: null, state: null, ents: [], me: null, time: 0, roundT: 0, simT: 0,
    cam: { yaw: 0.6, pitch: 0.30, dist: 2.85, free: null }, keys: {}, touchSprint: false, mouse: { x: 0, y: 0, down: [false, false, false] },
    paint: { on: false, mirror:false, opacity: RULES.paint.opacity, rgb: [47, 75, 124], rough: 0.73, luminous: false, metal: 0, size: RULES.paint.brushDefaultCm / 100, hard: true, tool: 'brush', undo: [], last: null },
    shots: [], marks: [], confetti: [], decoys: [], cloneId:0, decoyCd: 0, decoySlots: [{ cd: 0, e: null }, { cd: 0, e: null }], guide: 0, hitstop: 0, labels: []
  });
  G.opts = { optsVer: 2, sens: 1, invertY: false, fov: 105, res: 1, shadows: true, post: true, lang: SG.i18n.lang, sfx: 1, amb: 0.3, music: 0.125, searchMusic: false, fpsCap: 0, showFps: false, quality: Q.get('q') === 'low' ? 'low' : 'high' };
  const platform=SG.platform,store=platform.storage;
  Object.assign(G.opts,{vibration:true,master:.7,touch:matchMedia('(pointer: coarse)').matches||'ontouchstart' in window});
  try{
    const saved=JSON.parse(store.getItem('cats.opts'));
    for(const k of Object.keys(G.opts)){
      if(saved?.optsVer!==2 && ['optsVer','quality','res','shadows','post'].includes(k))continue;
      if(k!=='lang'&&typeof saved?.[k]===typeof G.opts[k]&&
        (typeof saved[k]!=='number'||Number.isFinite(saved[k])))G.opts[k]=saved[k];
    }
  }catch{}
  const persist=()=>store.setItem('cats.opts',JSON.stringify(G.opts));
  persist();
  if(Q.has('q'))G.opts.quality=Q.get('q')==='low'?'low':'high';
  if(Q.has('touch'))G.opts.touch=Q.get('touch')==='1';
  G.opts=new Proxy(G.opts,{set(obj,k,v){
    if(obj[k]!==v){obj[k]=v;persist();}
    return true;
  }});
  var V = function (x, y, z) { return new THREE.Vector3(x, y, z); };
  var tmp = V(), tmp2 = V();

  /* ------------------------------------------------------------------ boot */
  SG.boot = function (onProgress) {
    canvas = document.getElementById('gl');
    var low=G.opts.quality==='low';
    if(platform.isTapBuild && !window.tap){platform.showGate();return;}
    post=SG.post=new SG.Post(canvas,{low});
    scene = SG.scene = new THREE.Scene();
    camera = SG.camera = new THREE.PerspectiveCamera(52, 16 / 9, 0.06, 160);
    camera.layers.enable(1);
    // procedural environment for glossy / metallic paint
    var es = new THREE.Scene();
    es.add(new THREE.Mesh(new THREE.SphereGeometry(10, 24, 12), new THREE.ShaderMaterial({
      side: THREE.BackSide,
      vertexShader: 'varying vec3 vP; void main(){ vP=position; gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.); }',
      fragmentShader: 'varying vec3 vP; void main(){ vec3 d=normalize(vP); vec3 c=mix(vec3(0.28,0.22,0.21),vec3(0.55,0.66,0.76),smoothstep(-0.3,0.6,d.y)); c+=vec3(12.0,11.5,10.5)*smoothstep(0.96,0.98,dot(d,normalize(vec3(-0.6,0.6,0.9)))); c+=vec3(6.,7.,8.)*smoothstep(0.976,0.99,dot(d,normalize(vec3(0.8,0.4,0.2)))); c+=vec3(1.6,1.2,0.7)*smoothstep(0.9,0.99,d.y); gl_FragColor=vec4(c,1.); }'
    })));
    var pm = new THREE.PMREMGenerator(post.renderer);
    scene.environment = pm.fromScene(es, 0.03).texture; scene.environmentIntensity = 0.55;
    pm.dispose();
    var T = SG.bootT = { t0: performance.now() };
    function stage(frac, text, fn) { return function (next) { if (window.__error) return;
      if (frac < 1 && onProgress) onProgress(frac, text);
      setTimeout(function () {
        if (window.__error) return;
        try { fn(); if (frac === 1 && onProgress) onProgress(frac, text); next(); }
        catch (err) { window.bootFailure(err); }
      }, 0); }; }
    var steps = [
      stage(0.15, SG.i18n.t('building'), function () { room = SG.room = SG.buildRoom(scene, { low: low }); T.build = Math.round(performance.now() - T.t0); }),
      stage(0.7, SG.i18n.t('decorating'), function () {
    resize(); window.addEventListener('resize', resize);
        G.fx = new SG.PaintFX(post.renderer, scene);
        bindInput();G.applyOpts();SG.party.init(G,bus);
        if (SG.ui) SG.ui.init(); if (SG.ui2) SG.ui2.init();
        // The hunter's briefing lives on the gate. Keep cat and seek prompts intact.
        const gateBrief=()=>{
          if(G.state?.phase==='prep'&&G.me?.team==='dog'){
            const d=G.me,c=room.prepPlay.center;
            d.yaw=Math.atan2(c.x-d.x,c.z-d.z);
            d.pitch=Math.atan2(c.y-d.y-d.eyeH,Math.max(.5,Math.hypot(c.x-d.x,c.z-d.z)));
            SG.ui.stageLength=0;
            document.querySelector('.stage-banner')?.classList.add('hide');
          }
        };
        bus.on('mode',gateBrief);bus.on('phase',gateBrief);
        if (SG.audio) SG.audio.init();
        if (SG.net) SG.net.init(G, bus);
        platform.initAudio();
        SG.audio.setVolume(G.opts.master);
        for(const k of ['sfx','amb','mus'])SG.audio.setLevel(k,G.opts[k==='mus'?'music':k]);
        SG.touch.init(G,bus);SG.ui.partyTouch();
        var shot = Q.get('shot');
        if (shot && SHOTS[shot]) SHOTS[shot](); else {toTitle();platform.launch(Q);}
        var last = performance.now();
        function frame(now) {
          if (G.opts.fpsCap && now - last < 1000 / G.opts.fpsCap - 1) { requestAnimationFrame(frame); return; }
          var raw = Math.max(0, Math.min(0.1, (now - last) / 1000)), dt = raw; last = now; G.ft = G.ft == null ? raw : G.ft + (raw - G.ft) * 0.08; G.ftMax = Math.max((G.ftMax || 0) * 0.995, raw);
          const playing=G.mode==='play' && !G.paused && !G.menuOpen && !G.lobby &&
            !platform.hidden && !G.fly && ['prep','seek'].includes(G.state?.phase);
          if(!playing || G.ft<=.030) slowSince=null;
          else if(slowSince===null) slowSince=now;
          else if(now-slowSince>3000 && dynScale>.75){
            dynScale=dynScale===1 ? .85 : .75;
            slowSince=now;
            resize();
          }
          // Only movement is subdivided. AI, skinning and UI run once per frame.
          const begin=performance.now();
          try {
            if(!G.paused){G.subSteps=1;update(Math.min(dt,.05));}
            if(!G.noRender)render(dt);
          } catch(err){frameError(err);}
          G.frameWork=performance.now()-begin;
          G.avgWork=G.avgWork==null?G.frameWork:.92*G.avgWork+.08*G.frameWork;
          G.frames = (G.frames || 0) + 1;
          requestAnimationFrame(frame);
        }
        requestAnimationFrame(frame);
        T.first = Math.round(performance.now() - T.t0);
      }),
      stage(1, '', function () { render(0); window.__ready = true; })
    ];
    (function run(i) { if (i < steps.length) steps[i](function () { run(i + 1); }); })(0);
  };
  let dynScale=1,slowSince=null;
  document.addEventListener('visibilitychange',()=>{slowSince=null;});
  function resize() {
    var w = window.innerWidth, h = window.innerHeight, maxDpr = G.opts.quality==='low' ? 1.5 : platform.android ? 2 : 2.25;
    const native=Math.min(devicePixelRatio||1,maxDpr)*G.opts.res;
    const dpr=Math.min(native,Math.max(1.4,native*dynScale));
    post.setSize(w, h, dpr,G.opts.quality); camera.aspect = w / h; camera.updateProjectionMatrix(); G.vw = w; G.vh = h;
  }

  /* ------------------------------------------------------------------ entities */
  var postDef = null;
  G.applyOpts = function () { var O = G.opts; if (!postDef) postDef = [post.final.uBloom.value, post.final.uAO.value]; resize(); room.shadowQuality(O.quality==='low'); if(O.shadows&&!room.sunLight.castShadow)room.sunLight.shadow.needsUpdate=true; room.sunLight.castShadow = !!O.shadows; post.final.uBloom.value = O.post ? postDef[0] : 0; post.final.uAO.value = O.post ? postDef[1] : 0; };
  /* top-down picture of the map for the lobby card and the room settings (ceilings cut away) */
  const previews={};
  function switchMap(id){
    if(room.map===id)return;
    room.dispose();
    room=SG.room=SG.buildRoom(scene,{low:G.opts.quality==='low',map:id});
    room.sunLight.castShadow=!!G.opts.shadows;
    NAV=underSpots=null;
  }
  function chooseMap(){
    return G.settings.map==='random'?SG.maps[Math.floor(rnd()*SG.maps.length)]:G.settings.map;
  }
  G.mapPhoto=id=>SG.mapLoader.getEntry(id).thumb;
  G.mapImage = function (id) {
    if(id&&previews[id])return previews[id];
    if(!id&&room.previewVersion===room.layoutVersion)return room.preview;
    const world=id&&id!==room.map?new THREE.Scene():scene;
    if(world!==scene)world.add(post.flatLight.clone());
    const preview=world===scene?room:SG.buildRoom(world,{map:id});
    var b = preview.bounds, W = id?480:960, hw = (b.x1 - b.x0) / 2, hd = (b.z1 - b.z0) / 2, H = Math.round(W * hd / hw), cx = (b.x0 + b.x1) / 2, cz = (b.z0 + b.z1) / 2;
    var cam = new THREE.OrthographicCamera(-hw, hw, hd, -hd, 0.01, 160); cam.position.set(cx, 80, cz); cam.up.set(0, 0, -1); cam.lookAt(cx, 0, cz); cam.updateMatrixWorld(true);
    const hidden=world.children.filter(o=>o.visible&&o!==preview.group&&!o.isLight);
    let px;
    try {
      hidden.forEach(o=>o.visible=false);
      preview.overhead.visible=false;
      px = post.renderAlbedo(world, cam, W, H);
    } finally {
      preview.overhead.visible=true;
      if(preview!==room)preview.dispose();
      hidden.forEach(o=>o.visible=true);
    }
    var cv = document.createElement('canvas'); cv.width = W; cv.height = H; var x = cv.getContext('2d'), pixels = x.createImageData(W, H);
    for (var j = 0; j < H; j++) for (var i = 0; i < W; i++) { var sI = ((H - 1 - j) * W + i) * 4, dI = (j * W + i) * 4; pixels.data[dI] = px[sI]; pixels.data[dI + 1] = px[sI + 1]; pixels.data[dI + 2] = px[sI + 2]; pixels.data[dI + 3] = 255; }
    x.putImageData(pixels, 0, 0); const url=cv.toDataURL('image/png');
    if(id)previews[id]=url;else {room.previewVersion=room.layoutVersion;room.preview=url;}
    return url;
  };
  function pad([x,z,y]){return {x,z,y};}
  // Shared contact shadow, outside the pick/paint layer. Dynamic bodies must
  // never be baked into a cached sun shadow (especially after hiding).
  const footPlane=new THREE.PlaneGeometry(1,1);
  const footMat=new THREE.ShaderMaterial({
    transparent:true,depthWrite:false,
    vertexShader:`varying vec2 v;void main(){v=uv-.5;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
    fragmentShader:`varying vec2 v;void main(){gl_FragColor=vec4(.06,.035,.02,.32*(1.-smoothstep(.0,.25,dot(v,v))));}`
  });
  function resetStamina(e) {
    e.stamina = 1; e.exhausted = false; e.staminaDelay = 0;
  }
  function spawn(id, spec, team, o) {
    o = o || {};
    var size = o.size || 1, c = new SG.Critter(spec, { seed: G.ents.length + 1, atlas: o.bot && team==='cat' ? 512 : RULES.paint.textureSize, scale: size });
    if(id==='you'||id==='you#h'){
      const worn=SG.party.outfit();
      if(id==='you#h')for(const key of ['dog','gun'])if(worn[key])SG.party.wear(worn[key]);
      SG.dress(c,worn);
    }
    scene.add(c.root);
    if (team === 'cat') { c.faceSkin.visible = false; c.blank = true; c.rim.value = 0; c.mat.envMapIntensity = 1; } /* same shading as the scenery: no fur sheen, no extra reflection, so equal base colour + roughness looks equal */
    var e = { size: size, id: id, c: c, spec: spec, team: team, bot: !!o.bot, x: o.x || 0, y: o.y || 0, z: o.z || 0, yaw: o.yaw || 0, vy: 0, vx: 0, vz: 0, speed: 0, air: false, out: false, name: o.name || SG.i18n.label(spec.name),
      rad: team === 'dog' ? RULES.dog.bodyRad : Math.max(0.12, spec.bellyR * 0.95 * (spec.scale || 1)) * size, step: 0.16 * SG.WS, sus: 0, decoyOf: o.decoyOf || null, pid: o.pid || id, breed: o.breed, eyeH0: (team === 'dog' && G.settings.breedEyes && RULES.dog.eyeHeight[o.breed]) || RULES.dog.eyeHeightDefault, eyeH: (team === 'dog' && G.settings.breedEyes && RULES.dog.eyeHeight[o.breed]) || RULES.dog.eyeHeightDefault };
    if (team === 'cat') resetStamina(e);
    if (o.pose) c.setPose(o.pose);
    place(e);
    if (c.measure) fitBody(e);
    const shadow=e.contact=new THREE.Mesh(footPlane,footMat);
    shadow.layers.set(1);shadow.rotation.x=-Math.PI/2;shadow.visible=false;
    shadow.scale.set(3*e.rad/c.scale,4*e.rad/c.scale,1);shadow.position.y=.012/c.scale;
    c.root.add(shadow);
    G.ents.push(e); return e;
  }
  // Size the walking capsule from the standing mesh, including breed and body scale.
  function fitBody(e) {
    var c = e.c, pose = c.pose, amt = c.poseAmount; c.setPose('stand'); c.rearUp = 0; if (c.settle) c.settle(); c.root.updateMatrixWorld(true);
    var ms = c.measure().size;
    // Ignore the flexible tail when sizing the wall probe and the walking capsule.
    e.depth = Math.max(c.bp.D.hD,e.spec.Rb*e.spec.depth)*c.scale;
    e.rad = e.team === 'dog' ? RULES.dog.bodyRad : Math.max(RULES.cat.bodyRad,ms[0]*0.5);
    e.halfLen = Math.max(e.rad,e.depth);
    if (e.team==='dog') e.depth=Math.max(e.depth,ms[2]); // include the snout at first contact
    e.standH = e.h = ms[1]; e.standR=e.rad; e.step = RULES.move.stepUp;
    if (e.team === 'dog' && c.anchor) { var a = c.anchor('eye', V()); e.eyeLo = Math.max(0.12, a.y - e.y); e.eyeF = Math.hypot(a.x - e.x, a.z - e.z); c.rearUp = 1; c.settle(); c.root.updateMatrixWorld(true); a = c.anchor('eye', a); e.eyeHi = Math.max(e.eyeLo, a.y - e.y); e.eyeFHi = Math.hypot(a.x - e.x, a.z - e.z); c.rearUp = 0; e.rear = 0; e.eyeLo = G.settings.breedEyes && RULES.dog.eyeHeight[e.breed] || RULES.dog.eyeHeightDefault;
      e.eyeHi = RULES.dog.eyeHeightRear; e.eyeH0 = e.eyeH = e.eyeLo; }
    c.setPose(pose, amt); if (c.settle) c.settle();
  }
  var _bx = V(), _by = V(), _bz = V(), _bm = new THREE.Matrix4();
  function place(e) { // on the ground: yaw only. Stuck to a surface: body up = surface normal, head along cling.f
    var r = e.c.root; r.position.set(e.x, e.y + (e.cling ? 0 : e.ryOff || 0), e.z);
    var climbing = climbStance(e);
    if (e.c.climb !== climbing) e.c.climb = climbing;
    if (climbing && e.cling.n[1]===-1) {
      var normal=e.cling.n, fwd=e.cling.f;
      _by.fromArray(fwd).normalize(); _bz.set(0,1,0); _bx.crossVectors(_by,_bz).normalize();
      r.quaternion.setFromRotationMatrix(_bm.makeBasis(_bx,_by,_bz));
      r.position.addScaledVector(_by,-e.h*.48); r.position.y-=e.depth;
      return;
    }
    if (climbing) { // owner 2026-11-26: on a wall the body climbs (belly to the wall, head up), it does not stand out of the wall like on a floor
      var n = e.cling.n, off = (e.depth || 0.12) + 0.01; r.position.set(e.x + n[0] * off, e.y, e.z + n[2] * off); _by.set(0, 1, 0);
      if (e.c.pose==='wallSplat') {
        _by.fromArray(e.cling.f);
        r.position.addScaledVector(_by,-e.h*.48); r.position.y+=e.h*.48;
      }
      _bz.set(-n[0], 0, -n[2]); _bx.crossVectors(_by, _bz).normalize(); _bm.makeBasis(_bx, _by, _bz); r.quaternion.setFromRotationMatrix(_bm); return; }
    if (e.cling) { _by.fromArray(e.cling.n); _bz.fromArray(e.cling.f); _bx.crossVectors(_by, _bz); if (_bx.lengthSq() < 1e-6) _bx.set(1, 0, 0); _bx.normalize(); _bz.crossVectors(_bx, _by); _bm.makeBasis(_bx, _by, _bz); r.quaternion.setFromRotationMatrix(_bm); }
    else r.rotation.set(0, e.yaw, 0, 'YXZ');
  }
  function climbStance(e) { // the climbing stance is for real walls: on the side of a thin beam or a low ledge the body stays as it was (standing out from it)
    if(!e.cling || !['stand','crouch','wallSplat'].includes(e.c.pose)) return false;
    if(e.cling.n[1]===-1) return true;
    const n=e.cling.n, x=e.x-n[0]*.03, z=e.z-n[2]*.03;
    const p=solidAt(x,e.y+.02,z), height=(e.h||.3)*.9;
    if (!p || p===FLOOR) return false;
    if (p.y1-p.y0>=height) return true;
    // A continuous wall can be split into two solids at the paint rail.
    // Do not turn the cat outwards as it crosses that material seam.
    const above=p.wall && solidAt(x,p.y1+.001,z);
    return !!(above?.wall && above.y1-p.y0>=height);
  }
  function clearEnts() {
    room.seal(false);G.nextMeow=0; G.tags=false;
    G.botRoute=null; G.posterTime=0; G.wanted=[]; G.reverse=false;
    G.pendingReveal=null;G.paintArm=null;
    G.ents.concat(G.decoys).forEach(function (e) { scene.remove(e.c.root); e.c.dispose(); }); G.ents = []; G.decoys = [];
    G.shots.forEach(removeRainbow); G.shots = []; room.resetProps(0); if (splats) { splats.count = 0; splatI = 0; } G.marks.forEach(function (m) { scene.remove(m); }); G.marks = [];
    G.confetti.forEach(function (p) { scene.remove(p.m); }); G.confetti = [];
    G.me = null; if (G.vm) { camera.remove(G.vm); scene.remove(camera);
      G.vm.traverse(function (m) {
        if (m.isMesh && m.geometry !== gunGeo) { m.geometry.dispose(); m.material.dispose(); }
      });
      G.vm = G.vmPump = G.vmFlash = null; }
  }
  function ent(id) { for (var i = 0; i < G.ents.length; i++) if (G.ents[i].id === id) return G.ents[i]; return null; }
  function cats() { return G.ents.filter(function (e) { return e.team === 'cat'; }); }

  function pushOut(x,z,r,y0,y1,out,qx,qz){
    return SG.pushOut(room.platforms,x,z,r,y0,y1,out,qx,qz,RULES.move.stepUp);
  }
  var _po = [0, 0];
  function moveEnt(e, dx, dz, dt) {
    if(e.spring||e.slide)return;
    var r = e.rad, h = e.h || (e.team === 'dog' ? 0.62 : 0.3 * (e.size || 1)), y0 = e.y + e.step, y1 = e.y + h, hl = Math.max(0, (e.halfLen || r) - r), fx = Math.sin(e.yaw), fz = Math.cos(e.yaw);
    var dist = Math.hypot(dx, dz), n = Math.max(1, Math.ceil(dist / (r * 0.6))), sx = e.x, sz = e.z, hit = null, offs = hl > 0.01 ? [0, hl, -hl] : [0];
    // Only pay for depth comparisons if a pose change or landing already
    // put the body in a gap where the opposing push normals can cancel.
    function penetration(x,z){
      let total=0;
      for(const p of room.platforms){
        if(!SG.bodyOverlap(p,e.y,h,e.step))continue;
        const u=Math.max(p.x0-x,x-p.x1),v=Math.max(p.z0-z,z-p.z1);
        if(u>=r||v>=r)continue;
        const depth=r-(u>0&&v>0?Math.hypot(u,v):Math.max(u,v));
        if(depth>0)total+=depth*depth;
      }
      return total;
    }
    function clearStep(x,z){
      const b=room.bounds;
      return x>=b.x0+.05&&x<=b.x1-.05&&z>=b.z0+.05&&z<=b.z1-.05 &&
        room.segWalls(e.x,e.y+.05,e.z,x,e.y+.05,z)===1;
    }
    function advance(mx,mz){
      let x=e.x+mx,z=e.z+mz;
      for(let it=0;it<5;it++){
        let any=false;
        for(const off of offs){
          const px=x+fx*off,pz=z+fz*off;
          const p=pushOut(px,pz,r,y0,y1,_po,e.x+fx*off,e.z+fz*off);
          if(p){x+=_po[0]-px;z+=_po[1]-pz;hit=p;any=true;}
        }
        if(!any)break;
      }
      if(Math.hypot(x-e.x,z-e.z)>r+.08 || !clearStep(x,z) ||
         pushOut(x,z,r-.0002,y0,y1,_po))return false;
      if((mx||mz)&&Math.hypot(x-e.x,z-e.z)<1e-7)return false;
      e.x=x;e.z=z;return true;
    }
    const stepX=dx/n,stepZ=dz/n;
    for(let s=0;s<n;s++){
      const overlap=pushOut(e.x,e.z,r-.0002,y0,y1,_po);
      const wedged=overlap&&!advance(0,0);
      if(advance(stepX,stepZ))continue;
      hit=hit||true;
      if(stepX&&stepZ&&(advance(stepX,0)||advance(0,stepZ)))continue;
      if(wedged){
        let best=penetration(e.x,e.z),bx=e.x,bz=e.z;
        for(const [x,z] of [[e.x+stepX,e.z+stepZ],[e.x+stepX,e.z],[e.x,e.z+stepZ]]){
          const depth=penetration(x,z);
          if(depth<best && clearStep(x,z)){best=depth;bx=x;bz=z;}
        }
        e.x=bx;e.z=bz;
      }
    }
    if (hit) { var gx = e.x - sx, gz = e.z - sz; if (Math.abs(dx) > 1e-6 && Math.abs(gx - dx) > Math.abs(dx) * 0.5) e.hitWallX = dx; if (Math.abs(dz) > 1e-6 && Math.abs(gz - dz) > Math.abs(dz) * 0.5) e.hitWallZ = dz; if (e.hitWallX || e.hitWallZ) e.hitPlat = hit; }
  }
  function forbiddenTop(e,x,y,z,below=y){
    return room.platforms.find(p=>p.noTop&&!p.wall && p.y1<=y+.025&&p.y1>=below-.001 &&
      Math.hypot(Math.max(0,p.x0-x,x-p.x1),Math.max(0,p.z0-z,z-p.z1))<e.rad-.001);
  }
  function nearestStreet(e){
    const N=room.plan.nav;
    let best=null,dist=Infinity;
    for(let i=0;i<N.layer;i++)if(N.reachable[i]){
      const q=N.point(i),d=(e.x-q[0])**2+(e.z-q[1])**2;
      if(d>=dist||q[2]>e.y||!roomFor(e,q[0],q[2],q[1]))continue;
      // Leave from an open edge, never take a shortcut through the backing wall.
      if(room.segSolid(e.x,e.y+.03,e.z,q[0],e.y+.03,q[1])<1)continue;
      dist=d;best=q;
    }
    return best;
  }
  function physEnt(e, dt) {
    if (e.cling) return;
    const n=Math.max(1,Math.ceil((Math.abs(e.vy)+4.9*dt)*dt/.10));
    for(let i=0;i<n;i++)verticalStep(e,dt/n);
  }
  function verticalStep(e,dt){
    const nextY=e.y+(e.vy-4.9*dt)*dt;
    if(e.vy<=0){
      // Catch the crossing before gravity drops the body inside the box.
      const roof=forbiddenTop(e,e.x,e.y,e.z,nextY);
      if(roof){
        e.y=roof.y1;e.air=true;e.vy=0;
        e.slide??=nearestStreet(e);
        if(e.slide){
          const [x,z]=e.slide,d=Math.hypot(x-e.x,z-e.z);
          if(d>.001){
            e.x+=(x-e.x)*Math.min(1,dt*4/d);e.z+=(z-e.z)*Math.min(1,dt*4/d);
            return;
          }
        }
        e.slide=null;
      }else e.slide=null;
    }
    var g = room.groundAt(e.x,e.z,e.y+e.step,e.rad-0.001);
    var ceiling=room.ceilingAt(e.x,e.z);
    for(var i=0;i<room.platforms.length;i++) {
      var p=room.platforms[i];
      if(p.y0<e.y+0.001 || p.y0>=ceiling) continue;
      var dx=Math.max(0,p.x0-e.x,e.x-p.x1), dz=Math.max(0,p.z0-e.z,e.z-p.z1);
      if(dx*dx+dz*dz < e.rad*e.rad-1e-5) ceiling=p.y0;
    }
    if (e.y > g + 0.001 || e.vy > 0) {
      e.y += (e.vy - 4.9 * dt) * dt; e.vy -= 9.8 * dt; e.air = true;
      if (e.y <= g && e.vy <= 0) { if (e.vy < -2) e.c.squash = 1; e.y = g; e.vy = 0; e.air = false; if (e === G.me) bus.emit('land'); }
    } else { if (g > e.y + 0.012) e.ryOff = (e.ryOff || 0) + e.y - g; /* stepping up: the collision height changes at once, the body you see rises over about a fifth of a second */ e.y = g; e.vy = 0; e.air = false; }
    if (e.y+e.h>ceiling && ceiling-e.h>=g-1e-5) {
      e.y=Math.max(g,ceiling-e.h); e.vy=Math.min(e.vy,0);
    }
    if (e.ryOff) { e.ryV = e.ryV || { v: 0 }; e.ryOff = smoothDamp(e.ryOff, 0, e.ryV, 0.11, 10, dt); if (Math.abs(e.ryOff) < 0.0005) { e.ryOff = 0; e.ryV.v = 0; } }
    e.onVac = Math.abs(g - room.vac.top) < 1e-3 && Math.hypot(e.x - room.vac.x, e.z - room.vac.z) < 0.2 * SG.WS && !e.air;
  }

  /* ------------------------------------------------------------------ title */
  function toTitle() {
    G.previousRole=null;
    G.unlockPointer();
    G.paint.on=false;G.stopInput();
    if(G.net) SG.net.leave();
    document.querySelector('dialog[open]')?.close();
    G.paint.stamp=null; G.hitstop=0; G.stroking=G.orbiting=G.sizing=G.zooming=false;
    G.lobby = null; if (lobbyMat) scene.remove(lobbyMat,ruleStand);
    clearEnts(); switchMap('house'); G.mode = 'title'; G.side = null; G.state = null; G.fly = null;
    var C = SG.CATS, Dg = SG.DOGS;
    room.setNight(false);
    spawn('t1', C.mochi, 'cat', { x: -0.68, z: 5.22, yaw: 0.28, pose: 'pawsup' });
    var b = spawn('t2', C.daifuku, 'cat', { x: 0.18, z: 5.32, yaw: 0.3, pose: 'lsit' });
    spawn('t3', C.octopus, 'cat', { x: 0.88, z: 5.19, yaw: -0.32, pose: 'tall' });
    spawn('t4', C.tofu, 'cat', { x: 1.77, z: 5.08, yaw: -0.46 });
    spawn('t5', Dg.shiba, 'dog', { x: -0.28, z: 4.39, yaw: 0.4 });
    spawn('t6', Dg.husky, 'dog', { x: 1.56, z: 4.19, yaw: -0.46 });
    calico(b.c);
    cats().forEach(function(e,i) {
      if (i!==1) e.c.fill([[255,198,92],null,[245,158,181],[125,221,209]][i],.23,0);
      faceStamp(e,['eyes','shades','shock','eyes'][i]);
      if (i!==2) faceStamp(e,'catmouth',-.103,.68);
    });
    G.cam.free = { p: V(0,1.29,7.76), t: V(-0.06,.87,5.12) };
    bus.emit('mode', { mode: 'title' });
  }
  /* a calico coat, as if a player had painted it (title screen) */
  function faceStamp(e,id,offset,factor) {
    var c=e.c, M=new THREE.Matrix4().fromArray(c.REL,16*c.ji.head).premultiply(c.root.matrixWorld);
    var up=V(0,1,0).transformDirection(M), right=V(1,0,0).transformDirection(M);
    var z=V(0,0,1).transformDirection(M), r=c.scale*e.spec.Rh;
    var pos=c.anchor('muzzle').addScaledVector(up,(offset==null?(id==='shock'?0:.032):offset)*c.scale);
    var hit=c.raycast(new THREE.Raycaster(pos.addScaledVector(z,r*.45),z.negate(),0,r));
    if (!hit) return 0;
    return G.fx.stamp(c,hit.point,right,up,r*.91*(factor||1),id,{rough:.29,metal:0});
  }
  function calico(c) {
    c.root.updateMatrixWorld(true); var inv = new THREE.Matrix4().copy(c.root.matrixWorld).invert().elements;
    c.eachTexel(function (x, y, z) {
      var lx = inv[0] * x + inv[4] * y + inv[8] * z + inv[12], ly = inv[1] * x + inv[5] * y + inv[9] * z + inv[13], lz = inv[2] * x + inv[6] * y + inv[10] * z + inv[14];
      var n = SG.vnoise(lx * 9 + 2.3, ly * 9, lz * 9), m = SG.vnoise(lx * 7 + 9.1, ly * 7 + 4, lz * 7);
      if (ly < 0.2) return null; return n > 0.6 ? [226, 138, 62] : m > 0.62 ? [58, 44, 38] : null;
    });
  }
  /* a few brush strokes so a cat on the title / paint shots shows what painting looks like */
  function demoPaint(c, n) {
    c.root.updateMatrixWorld(true);
    var cols = [[47, 75, 124], [200, 69, 46], [217, 169, 58], [122, 154, 84], [239, 230, 211]], r = SG.rng(5);
    c.parts.forEach(function (p, i) {
      if (r() < 0.45) return;
      var k = Math.floor(r() * p.samples.length / 3) * 3;
      tmp.set(p.samples[k], p.samples[k + 1], p.samples[k + 2]).applyMatrix4(p.mesh.matrixWorld);
      c.paint(tmp, 0.05 + r() * 0.07, cols[i % cols.length], 0.8, 0, 0.8);
    });
  }

  /* ------------------------------------------------------------------ round */
  var CAT_KEYS = Object.keys(SG.CATS), DOG_KEYS = Object.keys(SG.DOGS);
  function shuffled(a) { a = a.slice(); for (var i = a.length - 1; i > 0; i--) { var j = Math.floor(rnd() * (i + 1)), t = a[i]; a[i] = a[j]; a[j] = t; } return a; }
  G.settings = { mode: RULES.solo.mode, prep: RULES.solo.prepSec, seek: RULES.solo.seekSec, reveal: RULES.round.revealSec, dogs: 1, ammo: RULES.dog.startAmmo, breedEyes: false, paintAids: false, knockNoise: false, show: true, unlimited: true, forcedMeow: true, meowEvery: RULES.cat.forcedMeowSec, board: true, boardEvery: 30, night: false, map: 'house', fMono: false, fHorror: 0, fMosaic: 0 };
  G.pick = { cat: { breed: 'mochi', ear: '' }, dog: { breed: 'shiba', ear: '', tail: '', collar: '' } };
  function specOf(team, o) { o = o || G.pick[team]; return SG.makeSpec((team === 'cat' ? SG.CATS : SG.DOGS)[o.breed], o); }
  G.specOf = specOf;
  G.syncOutfit=function(slot){
    const o=SG.party.outfit();
    for(const team of ['cat','dog']){
      const item=SG.party.product(o[team]);
      if(item)G.pick[team].breed=item.base;
      else if(slot===team||G.pick[team].wardrobe)G.pick[team].breed=team==='cat'?'mochi':'shiba';
      G.pick[team].wardrobe=!!item;
    }
    if(!G.net&&(slot==='map'||!slot&&G.mode!=='play'&&o.map))G.settings.map=o.map||'house';
  };
  G.syncOutfit();
  G.refreshOutfit=function(slot){
    G.syncOutfit(slot);
    if(G.lobby&&G.me?.team==='cat'&&slot!=='map'&&!G.paint.on){
      G.setBody(G.pick.cat.breed,G.pick.cat.size||1,true);
      if(G.net)SG.net.snapshot();
    }
    if(G.lobby)G.lobby.revision=(G.lobby.revision||0)+1;
  };
  G.launchParty=function(){
    if(!G.lobby)return;
    G.lobby.ready=false;G.lobby.autoAt=null;
    if(!G.net)return G.skip();
    if(G.net.host){SG.net.move();SG.net.send({type:'start'});}
  };
  G.checkReady=function(all){
    const room=G.lobby;
    if(!all)room.autoAt=null;
    else if(room.autoAt==null)room.autoAt=G.simT+3;
  };
  G.toggleReady=function(){
    if(!G.lobby)return;
    // The authority immediately starts on its final ready packet. Hold the
    // host's vote locally until the cancellable countdown actually completes.
    if(G.net&&!G.net.host)SG.net.vote();
    else G.lobby.ready=!G.lobby.ready;
  };
  G.nextLobby=function(){
    if(G.state?.phase!=='reveal')return;
    if(G.net?.host)SG.net.send({type:'lobby'});
    else G.skip();
  };
  G.toggleMat=function(){
    const L=G.lobby;
    if(!L)return;
    const target=L.on?lobbySpawn():{x:L.x,y:L.y,z:L.z,yaw:0};
    G.applySpawn(target);
    if(G.net)SG.net.move();
  };

  function dogsOf() { return G.ents.filter(function (e) { return e.team === 'dog'; }); }
  /* the lobby: everyone walks about as a cat; whoever stands on the mat when the countdown ends enters the hunter lottery */
  var lobbyMat = null,ruleStand;
  SG.i18n.onChange(()=>{
    if(!G.net&&G.mode==='play'&&!G.state?.battle){
      for(const actor of G.ents){
        if(actor.pid==='you')actor.name=SG.i18n.t('you');
        else if(actor.bot)actor.name=SG.i18n.label(actor.spec.name)+(actor.name.match(/ [0-9]+$/)?.[0]||'');
      }
    }
    if(!lobbyMat)return;
    for(const item of [lobbyMat,ruleStand]){
      scene.remove(item);
      item.traverse(m=>{m.material?.map?.dispose();m.material?.dispose();if(!m.isSprite)m.geometry?.dispose();});
    }
    lobbyMat=ruleStand=null;
    if(G.lobby)placeMat();
  });
  function drawLottery(on){
    const t=SG.i18n.t,accent=on?'#ff7931':'#0ad8c4',ink=on?'#a53614':'#044874';
    lobbyMat.userData.on=on;
    for(const obj of lobbyMat.children){
      const tx=obj.material.map,cv=tx.image,g=cv.getContext('2d');
      g.clearRect(0,0,cv.width,cv.height);
      g.textAlign='center';g.textBaseline='middle';
      const font=getComputedStyle(document.body).fontFamily;
      if(obj.isSprite){
        g.fillStyle=ink;g.strokeStyle=accent;g.lineWidth=10;
        g.beginPath();g.roundRect(8,8,752,112,54);g.fill();g.stroke();
        g.fillStyle='white';g.font='bold 54px '+font;
        g.fillText(t(on?'matSigned':'matInvite'),384,64,705);
      }else{
        for(const [r,color] of [[256,accent],[242,'#fff7b8'],[232,ink],[214,accent],[206,ink]]){
          g.beginPath();g.arc(256,256,r,0,Math.PI*2);g.fillStyle=color;g.fill();
        }
        g.fillStyle='#fff9ca';g.font='bold 82px '+font;g.fillText('🐾',256,125);
        g.fillText(t(on?'matDone':'matDog'),256,230,385);
        g.fillStyle='white';g.fillText(t(on?'lotTitle':'matStep'),256,327,358);
      }
      tx.needsUpdate=true;
    }
  }
  function placeMat(){
    if(!lobbyMat){
      lobbyMat=new THREE.Group();
      for(const sign of [false,true]){
        const cv=document.createElement('canvas');cv.width=sign?768:512;cv.height=sign?128:512;
        const map=new THREE.CanvasTexture(cv);map.colorSpace=THREE.SRGBColorSpace;
        const m=sign?new THREE.Sprite(new THREE.SpriteMaterial({map})):
          new THREE.Mesh(new THREE.CircleGeometry(G.lobby.r,48),new THREE.MeshBasicMaterial({map,transparent:true,polygonOffset:true,polygonOffsetFactor:-4}));
        if(sign){m.position.y=1.45;m.scale.set(2.38,.397,1);}
        else {m.rotation.x=-Math.PI/2;m.rotation.z=Math.PI;}
        m.layers.set(1);lobbyMat.add(m);
      }
    }
    drawLottery(G.lobby.on);
    lobbyMat.position.set(G.lobby.x,G.lobby.y+.012,G.lobby.z);scene.add(lobbyMat);placeRules();
  }
  function placeRules(){
    if(!ruleStand){
      ruleStand=new THREE.Group();
      const cv=document.createElement('canvas');cv.width=512;cv.height=160;
      const ctx=cv.getContext('2d');ctx.fillStyle='#18354f';ctx.roundRect(4,4,504,152,38);
      ctx.fill();ctx.strokeStyle='#61ffda';ctx.lineWidth=8;ctx.stroke();
      ctx.fillStyle='#fff5c2';ctx.font='bold 74px '+getComputedStyle(document.body).fontFamily;ctx.textAlign='center';ctx.fillText((G.opts.touch?'⚙ ':'E  ')+SG.i18n.t('rules'),256,105,466);
      const map=new THREE.CanvasTexture(cv);map.colorSpace=THREE.SRGBColorSpace;
      const sign=new THREE.Sprite(new THREE.SpriteMaterial({map}));
      sign.scale.set(1.4,.44,1);sign.position.y=1.28;ruleStand.add(sign);
      for(const [a,b,y,h] of [[.27,.34,.08,.16],[.15,.22,.47,.78],[.29,.22,.88,.14],[.21,.22,.99,.1]]){
        const m=new THREE.Mesh(new THREE.CylinderGeometry(a,b,h,20),new THREE.MeshStandardMaterial({color:0x19507a,emissive:y>.9?0x44ffd4:0x031120}));
        m.position.y=y;ruleStand.add(m);
      }
      ruleStand.traverse(m=>m.layers.set(1));
    }
    const [x,z,y]=room.plan.pad;
    ruleStand.position.set(x+1.54,y,z+.93);
    ruleStand.visible=!G.opts.touch;
    scene.add(ruleStand);
  }
  function lobbySpawn(){
    const [x,z,y]=room.plan.pad;
    return {x,y,z:z-1.1,yaw:0};
  }
  G.enterLobby = function (online,id=chooseMap()) {
    SG.party.endRound();G.syncOutfit();
    if(!online&&!G.pick.cat.wardrobe&&!SG.party.allowed(G.pick.cat.breed))G.pick.cat.breed='mochi';
    if(!SG.mapLoader.isLoaded(id)){
      return SG.ui2.prepareMap(id).then(()=>G.enterLobby(online,id));
    }
    switchMap(id);
    changePhase('lobby');G.mapImage(room.map);
    clearEnts(); G.mode = 'play'; G.roundT = 0; G.cam.free = null; G.fly = null; G.third = false; G.paint.on = false; G.paint.undo = []; G.decoyCd = 0; G.decoySlots = [{ cd: 0, e: null }, { cd: 0, e: null }]; G.viewLock = false; G.side = 'cat'; G.guide = 9;G.tags=true;
    var WS = SG.WS, n = RULES.solo.botCatsWhenCat + RULES.solo.botDogsWhenCat, players = [{ id: 'you', team: 'cat' }], i;
    if(!online){
      G.me = spawn('you', specOf('cat'), 'cat', { ...lobbySpawn(), name: SG.i18n.t('you'), size: G.pick.cat.size || 1 });
      // Keep the path to the lottery and the sightline to the rule stand clear.
      const seats=[[-1.55,-1.4],[-1.55,-.6],[-1.55,.2],[-1.55,1],[-1.35,1.7],[-.55,1.7],[.25,1.7],[1.45,-1.5],[1.55,-.75],[1.55,0]];
      const [cx,cz,y]=room.plan.pad;
      for(i=0;i<n;i++){
        const k=CAT_KEYS[i%CAT_KEYS.length],[x,z]=seats[i%seats.length];
        spawn('lb'+i,SG.CATS[k],'cat',{bot:true,x:cx+x,y,z:cz+z,yaw:Math.atan2(-x,-z),name:botName(k,i),pose:['sit','loaf','stand','stretch'][i%4]});
        players.push({id:'lb'+i,team:'cat',bot:true});
      }
      G.state = Core.createState(players, RULES, rnd, 'basic'); // stays in phase 'lobby' until the lottery is over
    }
    G.lobby = { t: null, ...pad(room.plan.pad), r: 0.62 * WS, n: n + 1, on: false };
    placeMat();
    room.setNight(false); G.cam.kk = G.cam.focusY = G.cam.boom = null;
    G.cam.yaw=-2.54;G.cam.pitch=.42;G.cam.dist=4.15;
    if(!online)bus.emit('mode', { mode: 'play', side: 'cat', lobby: true, breed: G.pick.cat.breed, gameMode: G.settings.mode });
  };
  G.setBody = function (breed, size, wardrobe) {
    var m=G.me;
    if (!m || m.team!=='cat' || !(G.lobby || G.state.phase==='prep')) return;
    if(!wardrobe&&!SG.party.wear(breed))return SG.ui2.shop();
    if(!wardrobe&&G.pick.cat.wardrobe)SG.party.clearBody();
    var old=m.c, P=G.paint;
    if (old._fx && old._fx.fillJob) G.fx.finishFill(old);
    if (G.stroking) { G.stroking=false; pushUndo(old.endStroke()); }
    var same=old.spec.name===SG.CATS[breed].name;
    G.pick.cat.breed=breed; G.pick.cat.size=size;
    var next=spawn('you',specOf('cat'),'cat',{x:m.x,y:m.y,z:m.z,yaw:m.yaw,name:m.name,size:size});
    var c=next.c;
    next.cling=m.cling; next.vy=m.vy; next.air=m.air;
    c.earFlat=old.earFlat; c.setPose(old.pose,old.poseAmount);
    c.settle(); next.h=c.measure().size[1]; place(next);
    if (old._fx&&!wardrobe) {
      var fx=G.fx.attach(c);
      // Atlas packing changes with breed. Remap each corresponding UV chart.
      const charts=new Map(old.parts.map(part=>[part.name,part]));
      c.parts.forEach(function (q) {
        // Each side fans out into four tentacles in place of a leg and foot.
        const key=q.name.replace(/^tentacle[01]/,'leg').replace(/^tentacle[23]/,'foot');
        const src=charts.get(q.name)||charts.get(key)||
          charts.get(key.replace(/^leg/,'tentacle0').replace(/^foot/,'tentacle2'));
        if(!src)return;
        for(var y=0;y<q.th;y++) for(var x=0;x<q.tw;x++) {
          var a=4*((src.ry+Math.floor((y+.5)*src.th/q.th))*old.A+src.rx+Math.floor((x+.5)*src.tw/q.tw));
          var b=4*((q.ry+y)*c.A+q.rx+x);
          for(var k=0;k<4;k++) {
            c.alb[b+k]=old.alb[a+k]; c.orm[b+k]=old.orm[a+k]; fx.wet[b+k]=old._fx.wet[a+k];
          }
        }
      });
      fx.live=true;
    }
    if (!same||wardrobe) P.undo=[];
    G.ents.pop(); G.ents[G.ents.indexOf(m)]=G.me=next;
    scene.remove(old.root); old.dispose();
    if (P.on) P.hold = null;
    bus.emit('body',{breed:breed,size:size});
  };
  function botName(k,i){ return SG.i18n.label(SG.CATS[k].name)+' '+(i+1); }
  G.start = function (side, breed, quick, online, first, id) {
    if(online||(!first&&!G.lobby)){
      id??=chooseMap();
      if(!SG.mapLoader.isLoaded(id))return SG.ui2.prepareMap(id).then(
        ()=>G.start(side,breed,quick,online,first,id),
        err=>{if(err.name!=='AbortError')throw err;G.toTitle();}
      );
    }
    if(!G.pick.cat.wardrobe&&!SG.party.allowed(G.pick.cat.breed)&&!first)G.pick.cat.breed='mochi';
    if(G.lobby&&G.paint.on&&!online)G.setPaintMode(false);
    const preview=G.lobby?.dogArt;
    if(online||(!first&&!G.lobby))switchMap(id); G.mile = 0; G.runK = 0;
    // A fresh cast on each quick start, with reproducible rounds for ?seed=.
    if (quick && !Q.has('seed')) rnd=SG.rng(Math.floor(Math.random()*2147483646)+1);
    G.paint.stamp=null; G.hitstop=0; G.stroking=G.orbiting=G.sizing=G.zooming=false;
    G.lobby = null; if (lobbyMat) scene.remove(lobbyMat,ruleStand);
    clearEnts(); G.mode = 'play'; G.roundT = 0; G.cam.free = null; G.fly = null; G.liked = false; G.likes = {}; G.seeThrough = true; G.cam.kk = G.cam.focusY = G.cam.boom = null; G.cam.t3 = null; G.third = false; G.paint.on = false; G.moved = 0; G.guide = 0; G.paint.undo = []; G.decoyCd = 0; G.decoySlots = [{ cd: 0, e: null }, { cd: 0, e: null }]; G.embedT = 0;
    var WS = SG.WS, S = G.settings, mode = quick==='reverse' ? 'reverse' : quick ? RULES.solo.mode : S.mode, players = [], nd = Math.max(1, Math.min(3, S.dogs || (side === 'cat' && mode !== 'double' ? RULES.solo.botDogsWhenCat : RULES.solo.botDogsWhenDog + 1)));
    G.splashAt=-1;G.gameMode=mode;if(mode==='team')nd=3;else if(quick===true&&side==='dog')nd=Math.max(2,nd); G.reverse=mode==='reverse';
    if(G.reverse && !online) side='dog';
    RULES.round.prepSec = quick ? 60 : S.prep; RULES.round.seekSec = G.reverse ? 90 : S.seek; RULES.round.revealSec = 8; RULES.dog.startAmmo = S.ammo; RULES.dog.unlimited = !!S.unlimited;
    if (mode === 'double') side = 'cat';
    if(online){
      G.side=side; G.dogSpawn=room.plan.pad; G.cam.yaw=-Math.PI/2; G.cam.pitch=.22; G.cam.dist=2.85;
      room.setNight(!!S.night); G.meowT=S.meowEvery; G.reverse=G.reverse&&side==='dog';
      return;
    }
    if (breed && (side==='cat'?SG.CATS:SG.DOGS)[breed]) G.pick[side].breed=breed;
    function botCats(n, skip) { var pool = shuffled(CAT_KEYS.filter(function (k) { return k !== skip; })); while (pool.length < n) pool = pool.concat(shuffled(CAT_KEYS)); pool.slice(0, n).forEach(function (k, i) { var id = (mode === 'double' ? 'p' : 'cat') + i; var O = SG.CRITTER_OPTIONS.cat, sp = quick ? SG.CATS[k] : SG.makeSpec(SG.CATS[k], { ear: O.ear[Math.floor(rnd() * O.ear.length)][0] }); spawn(id, sp, 'cat', { bot: true, name: botName(k,i), breed:k }); players.push({ id: id, team: mode === 'double' ? undefined : 'cat', bot: true }); }); }
    function botDogs(n, from) { shuffled(DOG_KEYS).slice(0, n).forEach(function (k, i) { var id = 'dog' + (from + i), w0 = (from + i) ? ((from + i) * 19 + 3) % room.route.length : 0, w = SG.dogPad(from+i); var d = spawn(id, SG.DOGS[k], 'dog', { bot: true, ...pad(w), yaw: -Math.PI/2, breed: k }); d.wp0 = w0; players.push({ id: id, team: 'dog', bot: true }); }); }
    if (side === 'cat') {
      G.me = spawn('you', specOf('cat'), 'cat', { ...pad(room.plan.start), yaw: room.plan.facing, name: SG.i18n.t('you'), size: G.pick.cat.size || 1 }); players.push({ id: 'you', team: mode === 'double' ? undefined : 'cat' });
      botCats(mode==='team'?2:mode === 'double' ? 3 : RULES.solo.botCatsWhenCat, G.pick.cat.breed); if (mode !== 'double') botDogs(nd, 0);
      G.cam.yaw = room.plan.facing+Math.PI; G.cam.pitch = 0.30; G.cam.dist = 2.85;
    } else {
      G.me = spawn('you', specOf('dog'), 'dog', { ...pad(SG.dogPad(0)), yaw: room.plan.dogYaw, name: SG.i18n.t('you'), breed: G.pick.dog.breed }); G.me.pitch = 0; players.push({ id: 'you', team: 'dog' });
      botCats(mode==='team'?3:RULES.solo.botCatsWhenDog); botDogs(nd - 1, 1); buildLauncher();
    }
    G.dogSpawn = room.plan.pad; G.side = side;
    if(mode==='team'){
      const counts={cat:0,dog:0};
      for(const p of players)if(p.bot){
        const e=ent(p.id),squad=(p.team==='cat')!==!!first?'A':'B';
        p.id=e.id=e.pid=squad+(++counts[p.team]);e.name=squad+' · '+counts[p.team];
      }
    }
    room.resetProps(G.roomSeed=1+Math.floor((Q.has("seed")?rnd():Math.random())*2147483646));
    if(preview&&G.me.team==="dog"){G.me.c.restore(preview);G.me.c.blank=preview.blank;}
    hideBots();
    G.mapImage(room.map);
    if (G.me.team === 'cat') G.ents.forEach(function (e) { if (e !== G.me) e.c.root.visible = false; }); // while hiding you cannot see the others (original rule)
    G.state = Core.createState(players, RULES, rnd, G.reverse||mode==='team'?'basic':mode);
    if(mode==='team')G.state.battle=SG.battle(players,first);
    room.setNight(!!S.night); G.meowT = S.meowEvery;
    dispatch({ type: 'start' });
    bus.emit('mode', { mode: 'play', side: side, breed: G.pick[side].breed, gameMode: mode });
  };
  // Photograph only the current skinned model. The parent and render state are
  // restored synchronously, before the next world or visibility pass.
  function portrait(e) {
    var studio=new THREE.Scene(), root=e.c.root, parent=root.parent;
    var light=new THREE.DirectionalLight(0xfff1dc,2.05);
    studio.environment=scene.environment; studio.environmentIntensity=.56;
    studio.add(light,new THREE.HemisphereLight(0xfff9ed,0xf5d4dd,1.55));
    var bounds=e.c.measure(), target=V().fromArray(bounds.min).lerp(V().fromArray(bounds.max),.5)
      .applyQuaternion(root.quaternion).add(root.position);
    var r=Math.max(bounds.size[0],bounds.size[1],bounds.size[2])*.62;
    var cam=new THREE.OrthographicCamera(-r,r,r,-r,.02,10);
    cam.position.copy(target).add(V(.42,.33,3).applyQuaternion(root.quaternion));
    cam.lookAt(target); light.position.copy(cam.position).sub(target).add(V(-2,4,1));
    var n=384, cv=document.createElement('canvas'); cv.width=cv.height=n;
    // Copy directly to another canvas before presentation. No CPU pixel array.
    const renderer=post.renderer,old=renderer.getRenderTarget();
    const viewport=renderer.getViewport(new THREE.Vector4());
    const clear=renderer.getClearColor(new THREE.Color()),alpha=renderer.getClearAlpha();
    const size=Math.min(n,post.width,post.height);
    try{
      studio.add(root);
      renderer.setRenderTarget(null);renderer.setViewport(0,0,size,size);
      renderer.setClearColor(0xffedcc,1);renderer.render(studio,cam);
      cv.getContext('2d').drawImage(renderer.domElement,0,post.height-size,size,size,0,0,n,n);
      return cv;
    }finally{
      parent.add(root);renderer.setViewport(viewport);
      renderer.setClearColor(clear,alpha);renderer.setRenderTarget(old);
    }
  }
  function openPoster(){
    var pool=cats().filter(function(c){return (G.net||c.bot) && !c.out;});
    var featured=['loft','statue','drum'].map(function(s){return pool.find(function(e){return e.spot===s;});}).filter(Boolean);
    G.wanted=featured.concat(pool.filter(function(e){return !featured.includes(e);})).slice(0,3)
      .map(function(e){return {id:e.id,name:e.name,photo:portrait(e)};});
    updateCamera(0); G.posterTime=3.5; G.cluesOpen=true;
    bus.emit('wanted',G.wanted);
  }
  function closePoster(){
    G.posterTime=0; updateCamera(0); bus.emit('clues',{open:G.cluesOpen});
  }
  function dispatch(a) {
    if(G.net)return;
    if(a.type==='shoot'&&a.decoy)a={...a,hit:null,fleeing:false};
    var r = Core.apply(G.state, a, RULES); G.state = r.state;
    // A clone uses the ordinary ammo/cooldown path, including the last round.
    // Remove the miss before streaks, statistics or audio see it.
    if(a.type==='shoot' && a.decoy && r.events.some(ev=>ev.type==='miss')){
      const dog=G.state.players[a.dog];
      dog.misses--;dog.missStreak=0;
      r.events=r.events.filter(ev=>ev.type!=='miss');
    }
    if(a.type==='shoot'&&RULES.dog.unlimited&&G.state.players[a.dog]){
      const dog=G.state.players[a.dog];
      for(const event of r.events){
        if(event.type==='hit')dog.missStreak=0;
        if(event.type==='miss'&&!event.free&&++dog.missStreak>=3){
          dog.missStreak=0;
          dog.overheatUntil=a.now+2.5;
          event.overheated=true;
        }
      }
    }
    SG.trackRound(G.state,r.events,RULES);
    if(r.state.phase==='lobby'&&r.state.battle?.half===1){
      G.start(G.side==='cat'?'dog':'cat',null,false,false,r.state.battle);
      return r;
    }
    for (var i = 0; i < r.events.length; i++) onEvent(r.events[i]);
    return r;
  }
  G.dispatch = dispatch;
  function startAI(d) {
    // Keep scans staggered even when infection adds a hunter mid-round.
    const dogs=dogsOf(),scan=dogs.indexOf(d)*RULES.overlooked.tickEverySec/dogs.length;
    d.ai={scan,wp:d.wp0||0,wait:0,mode:'patrol',look:0,sus:{}};
  }
  /* a player who becomes a hunter mid-round (infection) or at the start of the hunt (double) gets a dog body */
  function takeHunter(d,pitch){
    const cat=G.me;
    G.stopInput();
    if(cat?.team==='cat'){
      cat.fade=0;
      for(const key of ['ghost','edge'])if(cat[key]){
        cat[key].removeFromParent();cat[key].material.dispose();cat[key]=null;
      }
    }
    Object.assign(G.paint,{on:false,flat:false,hold:null,zoomed:false,undo:[],sampling:false});
    loupeSample=null;
    G.viewLock=G.seeThrough=G.third=G.orbitDrag=false;
    G.fly=G.follow=G.cam.free=null;
    G.me=d;d.pitch=pitch||0;
    camera.layers.mask=3;room.setNight(!!G.settings.night);
    bus.emit('danger',{v:0,aim:false});bus.emit('cling',{on:false});
    bus.emit('paintmode',{on:false});bus.emit('shading',{on:true});
    buildLauncher();
  }
  function safeHunter(x,y,z,yaw){
    return SG.hunterSpawn(room.plan,room.platforms,x,z,y,yaw,RULES.dog.bodyRad);
  }
  function makeHunter(pid, x, y, z, yaw) {
    ({x,y,z}=safeHunter(x,y,z,yaw));
    var human = pid === 'you', k = human ? G.pick.dog.breed : DOG_KEYS[Math.floor(rnd() * DOG_KEYS.length)], body = ent(pid);
    var d = spawn(pid + '#h', human ? specOf('dog') : SG.DOGS[k], 'dog', { bot: !human, x: x, y: y, z: z, yaw: yaw, breed: k, pid: pid, name: body ? body.name : pid });
    if (human) { takeHunter(d,0); bus.emit('role', { team: 'dog' }); }
    else { var best = 0, bd = 1e9; room.route.forEach(function (w, i) { var dd = Math.hypot(w[0] - x, w[1] - z); if (dd < bd) { bd = dd; best = i; } }); d.wp0 = best; startAI(d); }
    return d;
  }
  var FLIGHT=.55;
  function launch(e,dir,keep) {
    var root=e.c.root, center=e.c.center(V()), size=e.c.measure();
    var spin=V(dir.z,0,-dir.x);
    if(spin.lengthSq()<.001) spin.set(1,0,0);
    spin.normalize().addScaledVector(dir,.52).normalize();
    if(e.contact)e.contact.visible=false;
    e.flight={t:0,keep:keep,center:center,rot:root.quaternion.clone(),spin:spin,
      vel:dir.clone().multiplyScalar(5.8),offset:center.clone().sub(root.position),
      half:V().fromArray(size.size).multiplyScalar(.5),bounces:0};
    e.flight.vel.y=Math.max(3.2,5.6+dir.y*2);
    burst(e,100);
  }
  function stepFlight(dt) {
    G.ents.concat(G.decoys).forEach(function(e) {
      var f=e.flight; if(!f) return;
      f.t+=dt;
      var r=e.c.root, q=new THREE.Quaternion().setFromAxisAngle(f.spin,8.6*f.t/FLIGHT);
      r.quaternion.copy(f.rot).premultiply(q);
      var v=f.vel, pos=f.center, old=pos.clone();
      v.y-=18*dt; pos.addScaledVector(v,dt);
      // Project the rotating half extents onto each room axis. Keep the whole
      // silhouette on its original side of a partition even on a low-FPS frame.
      var m=new THREE.Matrix4().makeRotationFromQuaternion(r.quaternion).elements, h=f.half;
      for(var i=0;i<3;i++) {
        var axis='xyz'[i], pad=Math.abs(m[i])*h.x+Math.abs(m[4+i])*h.y+Math.abs(m[8+i])*h.z;
        var lo=axis==='y'?0:room.bounds[axis+'0'], hi=axis==='y'?room.ceilingAt(pos.x,pos.z):room.bounds[axis+'1'];
        for(var wall of room.platforms) {
          if(!wall.wall) continue;
          var j='xyz'[(i+1)%3], k='xyz'[(i+2)%3];
          if(pos[j]<wall[j+'0'] || pos[j]>wall[j+'1'] || pos[k]<wall[k+'0'] || pos[k]>wall[k+'1']) continue;
          if(old[axis]<=wall[axis+'0']) hi=Math.min(hi,wall[axis+'0']);
          if(old[axis]>=wall[axis+'1']) lo=Math.max(lo,wall[axis+'1']);
        }
        if((pos[axis]<lo+pad && v[axis]<0) || (pos[axis]>hi-pad && v[axis]>0)) {
          v[axis]*=-.69; f.bounces++;
        }
        pos[axis]=Math.max(lo+pad,Math.min(hi-pad,pos[axis]));
      }
      r.position.copy(pos).sub(f.offset.clone().applyQuaternion(q));
      if(f.t>=FLIGHT) {
        burst(e,72); bus.emit('popPaint',{id:e.id});
        e.flight=null; e.gone=!f.keep; r.visible=f.keep;
        if(f.keep) place(e);
        if(e.infectAfter) { var ev=e.infectAfter; e.infectAfter=null; onEvent(ev); }
      }
    });
  }
  function changePhase(phase){
    if(G.paint.on)G.setPaintMode(false);
    if(phase==='prep')G.warmScore=G.warmHits=G.warmStreak=0;
    if(phase==='seek'&&room.sealed&&G.me?.team==='dog'){
      SG.audio.play('rainbow');
      burst(null,42,room.prepPlay.center);
    }
    room.seal(phase==='prep',phase==='seek');
    bus.emit('clearPanels');
  }
  function onEvent(ev) {
    var st = G.state, c;
    if(ev.type==='hit')G.catcher={id:ev.cat,by:ev.dog};
    if (ev.type === 'phase') {
      G.tags=ev.phase==='reveal'||ev.phase==='lobby';
      changePhase(ev.phase);
      if(ev.phase==='seek'&&splats)splats.count=splatI=0;
      if (ev.phase === 'seek') {
        for(const e of cats().concat(G.decoys))e.c.paintStats();
        for(const q of Object.values(st.players))q.missStreak=q.overheatUntil=0;
        G.quietTime=0; G.tauntT=10+rnd()*6; G.cam.free = null; G.ents.forEach(function (e) { e.c.root.visible = true; });
        if (st.mode === 'double') st.order.forEach(function (id, i) { var b = ent(id); b.c.frozen = true; b.speed = 0; var w = SG.dogPad(i); makeHunter(id, w[0], w[2], w[1], i ? 0 : Math.PI / 2); });
        dogsOf().forEach(function (d) { if (d.bot && !d.ai) startAI(d); });
        if(G.reverse) openPoster();
      }
      if (ev.phase === 'reveal') {
        if(G.ents.concat(G.decoys).some(function(e){return e.flight;})) { G.pendingReveal=ev; return; }
        enterReveal();
      }
      if (ev.phase === 'lobby') { G.previousRole=G.side;G.enterLobby(false,room.map);return; }
    }
    if(G.net&&ev.type==='out'&&st.mode==='double'&&ev.by!=='you'){
      bus.emit('out',ev);return;
    }
    if (ev.type === 'out') { // the original (patch notes 1.8.0 / 2.3.0): a hider who is shot disappears from the map at once, with all their clones
      c = ent(ev.cat);
      if (c) {
        c.found=true; c.outAt=st.seekElapsed; c.walk=null;
        for(const clone of G.decoys)if(clone.decoyOf===c.id)removeClone(clone);
        if(G.lastHit===c)launch(c,G.hitDir,st.mode==='double');
        else {c.gone=true;c.c.root.visible=false;}
        if (st.mode !== 'double') {
          if (c === G.me && st.mode === 'basic' && !G.fly) { var cd = V(); camera.getWorldDirection(cd); G.fly = { p: camera.position.clone(), yaw: Math.atan2(cd.x, cd.z), pitch: Math.asin(cd.y) }; G.paint.on = false; bus.emit('paintmode', { on: false }); bus.emit('spectate'); }
          c.out = true; c.speed = 0; // it keeps its pose and paint: the answer check shows it again exactly where it hid
        }
        bus.emit('found', { cat: c.id, by: ev.by || (G.catcher?.id===c.id?G.catcher.by:null), name: c.name });
        G.catcher=null;
      }
    }
    if (ev.type === 'infected') { c = ent(ev.cat);
      if(c && c===G.me && c.flight) { c.infectAfter=ev; return; } if (c) { var hs = G.dogSpawn || [c.x, c.z]; makeHunter(c.id, hs[0], hs[2]||0, hs[1], room.plan.dogYaw); } } // comes back as a hunter at the hunters' entry point
    bus.emit(ev.type, ev);
  }
  /* bots choose a spot, strike a pose and camouflage themselves */
  /* places under furniture where a flat body fits: a solid whose underside is 48-89 cm above the floor */
  var underSpots = null;
  function findUnder() {
    var P = room.platforms, out = [];
    for (var i = 0; i < P.length; i++) { var p = P[i], w = p.x1 - p.x0, d = p.z1 - p.z0; if (p.wall || w < 0.5 || d < 0.5 || w > 4 || d > 4) continue; var cx = (p.x0 + p.x1) / 2, cz = (p.z0 + p.z1) / 2, g = room.groundAt(cx, cz, p.y0 - 0.01, 0), gap = p.y0 - g;
      if (gap < 0.48 || gap > 0.89 || g > 0.5) continue;
      // Centre the pose under the tabletop so that the support legs stay clear.
      if (room.blocked(cx,cz,g,.335,.001,gap-.005)) continue;
      out.push([cx,cz,w>d ? Math.PI/2 : 0, gap>=.62?'tuck':'prone',g,gap]);
    }
    return out;
  }
  G.underSpots = function () { return underSpots || (underSpots = findUnder()); };
  // The same display positions guide patrols and hiders. Coordinates are in room metres.
  const displays=[];
  // Probe the actual backing mesh at the cat's feet and head, then refine
  // the colour boundary in world metres, independently of pose and scale.
  function matchBands(e) {
    var dir=V(-Math.sin(e.yaw),0,-Math.cos(e.yaw)), r=new THREE.Raycaster();
    r.far=.68;
    function sample(y){
      r.set(V(e.x,y,e.z),dir);
      var hit=r.intersectObject(room.batched,true)[0];
      if(!hit)return null;
      if(hit.object.material.map)return hit.object.material.map.userData.wallTone||null;
      var col=hit.object.material.color.clone(), attr=hit.object.geometry.attributes.color;
      if(attr) col.multiply(new THREE.Color().fromBufferAttribute(attr,hit.face.a));
      return col.convertLinearToSRGB().toArray().map(function(v){return Math.round(v*255);});
    }
    var lo=e.y+.04,hi=e.y+e.h*.85, lower=sample(lo),upper=sample(hi);
    if(!lower || !upper || String(lower)===String(upper)) return false;
    for(var i=0;i<18;i++){
      var mid=(lo+hi)/2;
      if(String(sample(mid))===String(lower)) lo=mid; else hi=mid;
    }
    e.split={height:(lo+hi)/2,lower:lower,upper:upper};
    e.c.fill(upper,.73,0);
    e.c.eachTexel(function(x,y){return y<e.split.height?lower:upper;});
    return true;
  }
  function dressBot(e) {
    if(!e.cling && e.spot!=='loft' && matchBands(e)) return;
    var c=e.c, cream=[255,239,207], color={
      loft:[243,79,97], statue:[255,180,29], plush:[242,151,88], drum:[235,68,112],
      shelf:[188,115,64], crib:[244,136,155], ceiling:[255,242,226]
    }[e.spot];
    if (!color) {
      var v=c.center(V()), normal=e.cling?V().fromArray(e.cling.n):V(Math.sin(e.yaw),0,Math.cos(e.yaw));
      autoCamo(e,1,v.addScaledVector(normal,2.25));
    } else {
      c.fill(color,e.spot==='statue'?.205:.46,0);
      if(e.spot==='loft') c.eachTexel(function(x,y){return Math.floor((y-e.y)*7)%2?cream:null;});
      if (e.spot==='drum' || e.spot==='shelf' || e.spot==='plush') {
        c.eachTexel(function(x,y,z,part) {
          if(e.spot==='drum') return Math.abs(y-.025-Math.round((y-.025)/.317)*.317)<.024?cream:null;
          if(e.spot==='shelf') return Math.abs(z-e.z)<.053?cream:null;
          return part.startsWith('paw') || part.startsWith('foot') || (Math.abs(x-e.x)<.12 && y>.52 && y<.78) ? cream:null;
        });
      }
    }
  }
  function hideBots() {
    var bots=cats().filter(function(e){return e.bot;}), available=bots.slice(), fallback=shuffled(room.spots.filter(q=>!SG.inEntry(q[0],q[1])));
    var poses=shuffled(SG.POSE_PAGES.flat()), sites=(room.displays||displays).filter(s=>!SG.inEntry(s[1],s[3]));
    // Leave the main plinth for a human cat, and reserve the narrow shelf for a small body.
    if(G.me.team==='cat') sites.shift();
    function trySite(e,s,pose) {
      e.spot=s[0]; e.x=s[1]; e.y=s[2]; e.z=s[3]; e.yaw=s[4];
      e.cling=e.spot==='ceiling'?{n:[0,-1,0],f:[0,0,1]}:e.spot==='wall'?{n:[1,0,0],f:[0,1,0]}:null;
      e.c.frozen=true; e.c.setPose(pose); place(e); e.c.settle();
      var size=e.c.measure().size;
      e.h=size[1]; e.rad=e.standR; e.halfLen=e.rad;
      place(e); fitSkin(e); e.c.root.updateMatrixWorld(true);
      return validAnchor(e,e.x,e.y,e.z) && embedRatio(e)<.01;
    }
    // Test real posed geometry in a free spot just outside a group.
    const mixed=new Set(),quota=2+Math.floor(rnd()*2);
    for(const prop of shuffled(room.props)){
      if(!available.length||mixed.size>=quota)break;
      if(mixed.has(prop.cluster))continue;
      const e=available[0];
      for(const yaw of shuffled([0,Math.PI/2,Math.PI,-Math.PI/2])){
        const x=prop.x+.75*Math.sin(yaw),z=prop.z+.75*Math.cos(yaw);
        if(room.blocked(x,z,0,.33,0,1.1))continue;
        if(!trySite(e,['cluster',x,0,z,yaw],shuffled(['tuck','kneel','prone'])[0]))continue;
        e.disguise=prop;mixed.add(prop.cluster);available.shift();break;
      }
    }
    sites.forEach(function(s) {
      var choices=shuffled(s[5]).sort(function(a,b){return Number(!poses.includes(a))-Number(!poses.includes(b));});
      available.sort(function(a,b){
        var h=s[0]==='shelf'||s[0]==='table'?.72:1.0;
        return Math.abs(a.standH-h)-Math.abs(b.standH-h);
      });
      for(var e of available) for(var pose of choices) {
        if(!trySite(e,s,pose)) continue;
        available.splice(available.indexOf(e),1);
        if(poses.includes(pose)) poses.splice(poses.indexOf(pose),1);
        return;
      }
    });
    available.forEach(function(e){
      for(var q of fallback) {
        if(!trySite(e,['floor',q[0],q[4],q[1],q[2]],poses[0]||'tuck') &&
           !trySite(e,['floor',q[0],q[4],q[1],q[2]],'tuck')) continue;
        fallback.splice(fallback.indexOf(q),1); poses.shift(); break;
      }
    });
    bots.forEach(function(e){ e.skill=.94+rnd()*.06; e.c.root.visible=false; });
    bots.forEach(function(e){ if(e.disguise)e.c.fill(e.disguise.rgb,e.disguise.rough,0);else dressBot(e); e.c.root.visible=false; });
    var funny=shuffled(bots.filter(function(e){return ['loft','statue','plush','drum','gallery','standee','crib','dado'].includes(e.spot);}));
    var priorities=['loft','statue','drum'];
    function priority(e){var rank=priorities.indexOf(e.spot);return rank<0?4:rank;}
    funny.sort(function(a,b){return priority(a)-priority(b);});
    var faces=shuffled(['eyes','shock','shades','catmouth']), count=G.reverse?4:2+Math.floor(rnd()*3);
    for(var e of funny) {
      if(count && faceStamp(e,faces[count-1])) {
        e.stamp=faces[--count];
        if(e.stamp==='catmouth') faceStamp(e,'eyes',.059,.72);
        else if(e.stamp!=='shock') faceStamp(e,'catmouth',-.103,.66);
      }
    }
    bots.forEach(function(e){ e.c.root.visible=true; });
  }
  /* camouflage that holds from several viewpoints: capture the surroundings on all six sides from the cat's position,
     then give every texel the colour that lies behind the cat for someone looking at that texel head-on */
  var orthoCam = new THREE.OrthographicCamera(-0.42, 0.42, 0.42, -0.42, 0, 40), camoViews = [], camoBlur = new Uint8Array(40 * 40 * 4);
  function camoAllSides(e, quality) {
    var c = e.c, ctr = c.center(V()), N = 40, k, r = SG.rng(e.id.length * 31 + 7), NV = 9;
    var pitch = Math.atan2(RULES.dog.eyeHeightDefault - ctr.y, 2.2), cp = Math.cos(pitch), sp = Math.sin(pitch); // seekers look from dog eye height, about two metres away
    c.root.visible = false;
    for (k = 0; k < NV; k++) { // eight seekers around the cat and one looking straight down; each sees (orthographically) what lies behind the cat
      var a = k * Math.PI / 4, d = k < 8 ? [Math.cos(a) * cp, -sp, Math.sin(a) * cp] : [0, -1, 0];
      orthoCam.position.copy(ctr); orthoCam.up.set(0, k < 8 ? 1 : 0, k < 8 ? 0 : 1); orthoCam.lookAt(ctr.x + d[0], ctr.y + d[1], ctr.z + d[2]); orthoCam.updateMatrixWorld(true);
      camoViews[k] = { d: d, px: post.renderAlbedo(scene, orthoCam, N, N, (camoViews[k] && camoViews[k].px) || new Uint8Array(N * N * 4)), m: new THREE.Matrix4().multiplyMatrices(orthoCam.projectionMatrix, orthoCam.matrixWorldInverse).elements };
    }
    c.root.visible = true;
    for (k = 0; k < NV; k++) { // soften: a thin dark post painted sharply onto the body is wrong for every seeker who is not exactly on that line
      var src = camoViews[k].px, dst = camoBlur, B = 2, i, j, a2, b2, n, sr, sg, sb, o2;
      for (j = 0; j < N; j++) for (i = 0; i < N; i++) { n = sr = sg = sb = 0; for (b2 = Math.max(0, j - B); b2 <= Math.min(N - 1, j + B); b2++) for (a2 = Math.max(0, i - B); a2 <= Math.min(N - 1, i + B); a2++) { o2 = (b2 * N + a2) * 4; sr += src[o2]; sg += src[o2 + 1]; sb += src[o2 + 2]; n++; } o2 = (j * N + i) * 4; dst[o2] = sr / n; dst[o2 + 1] = sg / n; dst[o2 + 2] = sb / n; }
      src.set(dst);
    }
    // which way a texel faces: the body is a flat slab, so the direction from the centre is scaled by the slab's own half sizes (an ellipsoid's normal)
    c.root.updateMatrixWorld(true); var ms = c.measure ? c.measure() : null, bq = c.root.quaternion, ax = V(1, 0, 0).applyQuaternion(bq), ay = V(0, 1, 0).applyQuaternion(bq), az = V(0, 0, 1).applyQuaternion(bq), hx2 = 1, hy2 = 1, hz2 = 1, bc = ctr.clone();
    if (ms) { hx2 = Math.pow(Math.max(0.03, ms.size[0] / 2), 2); hy2 = Math.pow(Math.max(0.03, ms.size[1] / 2), 2); hz2 = Math.pow(Math.max(0.03, ms.size[2] / 2), 2); bc.copy(c.root.position).addScaledVector(ax, (ms.min[0] + ms.max[0]) / 2).addScaledVector(ay, (ms.min[1] + ms.max[1]) / 2).addScaledVector(az, (ms.min[2] + ms.max[2]) / 2); }
    c.eachTexel(function (x, y, z) {
      var qx = x - bc.x, qy = y - bc.y, qz = z - bc.z, lx = (qx * ax.x + qy * ax.y + qz * ax.z) / hx2, ly = (qx * ay.x + qy * ay.y + qz * ay.z) / hy2, lz = (qx * az.x + qy * az.y + qz * az.z) / hz2;
      var nx = ax.x * lx + ay.x * ly + az.x * lz, ny = ax.y * lx + ay.y * ly + az.y * lz, nz = ax.z * lx + ay.z * ly + az.z * lz, l = Math.sqrt(nx * nx + ny * ny + nz * nz) || 1, R0 = 0, G0 = 0, B0 = 0, W = 0, best = -2, bk = 0; nx /= l; ny /= l; nz /= l;
      for (var k = 0; k < NV; k++) { // each texel takes its colour from the seekers who would see it most head-on
        var F = camoViews[k], dt = -(nx * F.d[0] + ny * F.d[1] + nz * F.d[2]); if (dt > best) { best = dt; bk = k; } if (dt <= 0.2) continue;
        var w = dt * dt * dt * dt * dt * dt, m = F.m, sx = m[0] * x + m[4] * y + m[8] * z + m[12], sy = m[1] * x + m[5] * y + m[9] * z + m[13];
        var ix = Math.max(0, Math.min(N - 1, Math.floor((sx * 0.5 + 0.5) * N))), iy = Math.max(0, Math.min(N - 1, Math.floor((sy * 0.5 + 0.5) * N))), o = (iy * N + ix) * 4;
        R0 += F.px[o] * w; G0 += F.px[o + 1] * w; B0 += F.px[o + 2] * w; W += w;
      }
      if (!W) { var F2 = camoViews[bk], m2 = F2.m, o3 = (Math.max(0, Math.min(N - 1, Math.floor(((m2[1] * x + m2[5] * y + m2[9] * z + m2[13]) * 0.5 + 0.5) * N))) * N + Math.max(0, Math.min(N - 1, Math.floor(((m2[0] * x + m2[4] * y + m2[8] * z + m2[12]) * 0.5 + 0.5) * N)))) * 4; return [F2.px[o3], F2.px[o3 + 1], F2.px[o3 + 2]]; }
      return [R0 / W, G0 / W, B0 / W];
    });
    if (quality < 1 && ms) { // a sloppy painter leaves white patches, mostly on the big top surface
      var nb = Math.round((1 - quality) * 9) + (quality < 0.7 ? 2 : 0);
      for (var bi = 0; bi < nb; bi++) { var ux = (r() * 2 - 1) * ms.size[0] * 0.42, uz = (r() * 2 - 1) * ms.size[2] * 0.42, top = r() < 0.75; tmp.copy(bc).addScaledVector(ax, ux).addScaledVector(az, uz).addScaledVector(ay, top ? ms.size[1] * 0.45 : (r() - 0.5) * ms.size[1] * 0.6); c.paint(tmp, (0.035 + r() * 0.04) * (quality < 0.7 ? 1.7 : 1), [250, 250, 248], 0.82, 0, 0.6); } }
  }
  G.camoAllSides = camoAllSides;
  /* projection camouflage: render the albedo of the scene behind the cat from a seeker's eye and write it into the cat's texture */
  var camoCam = new THREE.PerspectiveCamera(30, 1, 0.05, 60);
  function autoCamo(e, quality, eye) {
    var c = e.c, ctr = c.center(V());
    eye = eye || V(ctr.x * 0.35, 0.6 + ctr.y * 0.3, ctr.z * 0.35 + 0.4);
    if (eye.distanceTo(ctr) < 1.6) eye.add(V().subVectors(eye, ctr).setY(0).normalize().multiplyScalar(1.6));
    var d = eye.distanceTo(ctr), N = 384;
    camoCam.fov = 2 * Math.atan(0.75 / d) * 180 / Math.PI; camoCam.position.copy(eye); camoCam.lookAt(ctr); camoCam.updateProjectionMatrix(); camoCam.updateMatrixWorld(true);
    c.root.visible = false; var px = post.renderAlbedo(scene, camoCam, N, N); c.root.visible = true;
    var m = new THREE.Matrix4().multiplyMatrices(camoCam.projectionMatrix, camoCam.matrixWorldInverse).elements, r = SG.rng(e.id.length * 31 + 3);
    c.eachTexel(function (x, y, z) {
      var w = m[3] * x + m[7] * y + m[11] * z + m[15], sx = (m[0] * x + m[4] * y + m[8] * z + m[12]) / w, sy = (m[1] * x + m[5] * y + m[9] * z + m[13]) / w;
      var ix = Math.max(0, Math.min(N - 1, Math.round((sx * 0.5 + 0.5) * N))), iy = Math.max(0, Math.min(N - 1, Math.round((sy * 0.5 + 0.5) * N))), o = (iy * N + ix) * 4;
      return [px[o], px[o + 1], px[o + 2]];
    });
    // bots are not perfect painters: leave some white patches depending on skill
    if (quality < 1) { c.root.updateMatrixWorld(true); c.parts.forEach(function (p) { if (r() > quality) { var k = Math.floor(r() * p.samples.length / 3) * 3; tmp.set(p.samples[k], p.samples[k + 1], p.samples[k + 2]).applyMatrix4(p.mesh.matrixWorld); c.paint(tmp, 0.04 + r() * 0.04, [250, 250, 248], 0.82, 0, 0.6); } }); }
  }
  G.autoCamo = autoCamo;

  const areaCam=new THREE.PerspectiveCamera(50,16/9,.05,60), focus=V(), direction=V(), screenPoint=V();
  function mismatch(e,eye){
    e.c.center(focus);
    const bg=room.background(focus,direction.subVectors(focus,eye).normalize());
    const {rgb,ratio}=e.c.paintStats();
    const delta=(Math.abs(bg[0]-rgb[0])+Math.abs(bg[1]-rgb[1])+Math.abs(bg[2]-rgb[2]))/765;
    const m=delta*ratio+.65*(1-ratio);
    return {m,visible:Math.min(1,m*3)};
  }
  G.mismatch=mismatch;
  function visibleAreas(cam){
    const out={},eye=cam.position;
    cam.updateMatrixWorld();
    for(const list of [G.ents,G.decoys])for(const e of list){
      if(e.team!=='cat'||e.out||!e.c.root.visible)continue;
      out[e.id]=0;
      e.c.center(focus);
      screenPoint.copy(focus).project(cam);
      if(Math.abs(screenPoint.x)>1||Math.abs(screenPoint.y)>1||Math.abs(screenPoint.z)>1)continue;
      if(room.segWalls(eye.x,eye.y,eye.z,focus.x,focus.y,focus.z,true)<.999)continue;
      const d2=eye.distanceToSquared(focus);
      const projection=cam.projectionMatrix.elements;
      // Match the server footprint at its nominal FOV. Account for zoom and size.
      out[e.id]=Math.min(1,.12*(e.size||1)**2*projection[0]*projection[5]/(1+d2));
      e.screenCentre=Math.min(1,Math.hypot(screenPoint.x,screenPoint.y));
      e.screenDistance=Math.sqrt(d2);
    }
    return out;
  }
  G.visibleAreas=visibleAreas;
  function overlookTick(d, cam) {
    var st = G.state, pid = d.pid, dbl = st.mode === 'double', areas = visibleAreas(cam);
    cats().concat(G.decoys).forEach(function (c) { // a clone that goes unnoticed scores for its owner too
      if (!c.c.root.visible || c.id === pid || c.decoyOf === pid || (dbl ? st.players[pid].found.includes(c.decoyOf||c.id) : c.out)) return; var a = areas[c.id] || 0; if (a <= 0) return; c.seenT = G.simT;

      SG.scoreSight(G.state,{ type: 'overlook', cat: c.decoyOf || c.id, by: pid, area: a, centre: c.screenCentre, dist: c.screenDistance, speed: c.speed || 0 },dispatch);
    });
    return areas;
  }
  G.overlookTick = overlookTick;
  function panic(e,reason) {
    if(e.out || e.walk || e.panicCd>0 || G.state.mode==='double') return;
    e.panicCd=5;
    if(rnd()>=.45) return;
    var away=Math.atan2(e.x-G.me.x,e.z-G.me.z), path, best=-Infinity;
    for(var k=0;k<8;k++) {
      var a=away+k*Math.PI/4;
      var route=navPath(e.x,e.z,e.x+Math.sin(a)*4,e.z+Math.cos(a)*4,e.y,e.y);
      if(!route || route.length<8 || route.length>38) continue;
      var dest=route[route.length-1], score=Math.hypot(dest[0]-G.me.x,dest[1]-G.me.z)-route.length*.06;
      if(score>best) { path=route; best=score; }
    }
    if(!path) return;
    e.hide={x:e.x,y:e.y,z:e.z,yaw:e.yaw,cling:e.cling,pose:e.c.pose,amount:e.c.poseAmount};
    if(e.cling) release(e);
    e.walk={path:path,i:0,panic:true,travel:0}; e.c.frozen=false;
    e.panicPose=rnd()<.5?'bothUp':'facepalm';
    if(roomFor(e,e.x,e.y,e.z) && !room.blocked(e.x,e.z,e.y,e.rad,.01,e.standH)) e.c.setPose(e.panicPose);
    bus.emit('panic',{id:e.id,reason:reason});
    bus.emit('say',{id:e.id,text:rnd()<.5?SG.i18n.t('caughtMe'):SG.i18n.t('runAway')});
  }
  function watchCat(c,dt) {
    c.panicCd=Math.max(0,(c.panicCd||0)-dt);
    if (G.me.team!=='dog' || G.fly || c.walk) return;
    var ctr=c.c.center(tmp2), eye=camera.position;
    var to=tmp.subVectors(ctr,eye), dist=to.length();
    var close=Math.hypot(ctr.x-G.me.x,ctr.y-G.me.y-G.me.eyeH,ctr.z-G.me.z)<3.5;
    if (!close || to.dot(camera.getWorldDirection(V()))<dist*.985 ||
        room.segWalls(eye.x,eye.y,eye.z,ctr.x,ctr.y,ctr.z,true)<.99) {
      c.watched=0; return;
    }
    var before=c.watched||0; c.watched=before+dt;
    if(before<1.8 && c.watched>=1.8) panic(c,'stare');
  }
  /* a bot cat that nobody is looking at sometimes gets up, walks a few metres along the walking grid, and hides again */
  function botRelocate(dt) {
    var st = G.state; if (!st || st.phase !== 'seek' || st.mode === 'double') return;
    cats().forEach(function (c) {
      if (!c.bot || c.out || c.decoyOf) return;
      // Leave a matching exhibit when the hunter is looking elsewhere.
      if(c.spot==='loft' && !c.leftClone && !c.walk && st.seekElapsed>4 && !c.watched &&
         dogsOf().every(function(d){return Math.hypot(d.x-c.x,d.z-c.z)>4;})){
        var clone=cloneOf(c);
        if(clone){
          clone.x=.72;clone.y=room.deck[0].y1;
          clone.z=(room.deck[0].z0+room.deck[0].z1)/2;place(clone);
          if(validAnchor(clone,clone.x,clone.y,clone.z) && embedRatio(clone)<.001){
            G.decoys.push(clone); c.leftClone=true; bus.emit('trick',{id:c.id});
          } else {scene.remove(clone.c.root); clone.c.dispose();}
        }
      } var RL = RULES.bot.relocateEverySec;
      if (c.reloT == null) c.reloT = RL[0] + rnd() * (RL[1] - RL[0]);
      watchCat(c,dt);
      const pace = RULES.cat.walkSpeed;
      if (c.walk) {
        var w=c.walk, pt=w.path[w.i], dx=pt[0]-c.x, dz=pt[1]-c.z, l=Math.hypot(dx,dz);
        if(l<.18) { w.i++; if(w.i<w.path.length) return; }
        if(w.i===w.path.length || w.stuck>1) {
          c.walk=null; c.speed=0; c.watched=0; c.panicCd=4;
          c.c.setPose(rnd()<.5?'tuck':'kneel'); c.c.frozen=true; place(c); c.c.settle();
          c.c.root.updateMatrixWorld(true); c.c.fill(room.background(c.c.center(focus),direction.set(0,-1,0)),.73,0);
          c.hide=null; bus.emit('relocated',{id:c.id}); return;
        }
        var px=c.x,pz=c.z, travel=Math.min(l,pace*dt);
        moveEnt(c,dx/l*travel,dz/l*travel,dt);
        c.yaw=turn(c.yaw,Math.atan2(dx,dz),dt*14);
        var moved=Math.hypot(c.x-px,c.z-pz);
        c.speed=moved/Math.max(.0001,dt); w.stuck=c.speed<.2?(w.stuck||0)+dt:0;
        if(w.panic) {
          w.travel+=moved;
          if(c.c.pose!==c.panicPose && !room.blocked(c.x,c.z,c.y,c.standR,.01,c.standH)) c.c.setPose(c.panicPose);
          if(w.travel>(w.nextTry||.85) && !c.air && c.c.pose===c.panicPose && !c.leftClone) {
            w.nextTry=w.travel+.55;
            var clone=cloneOf(c);
            if(clone) { G.decoys.push(clone); c.leftClone=true; bus.emit('trick',{id:c.id}); }
          }
        }
        return;
      }
      c.reloT -= dt; if (c.reloT > 0) return; c.reloT = RL[0] + rnd() * (RL[1] - RL[0]);
      if (G.simT - (c.seenT || -99) < 6) return; // somebody had it on screen a moment ago: stay put
      if (dogsOf().some(function (d) { return Math.hypot(d.x - c.x, d.z - c.z) < 7; })) return;
      if (c.cling) release(c); var a = rnd() * 6.283, r = 2.5 + rnd() * 3.5, path = navPath(c.x, c.z, c.x + Math.cos(a) * r, c.z + Math.sin(a) * r,c.y,c.y); if (!path || path.length < 4 || path.length > 40) return;
      c.walk = { path: path, i: 0 }; c.c.frozen = false; c.c.setPose('stand'); bus.emit('relocating', { id: c.id });
    });
  }
  function dogCam(d) { var yaw=d.yaw+(d.c.scanYaw||0); areaCam.position.set(d.x, d.y + d.eyeH, d.z); areaCam.lookAt(d.x + Math.sin(yaw), d.y + d.eyeH + (d.pitch || 0), d.z + Math.cos(yaw)); areaCam.updateMatrixWorld(true); return areaCam; }

  /* ------------------------------------------------------------------ shooting */
  /* paint pellets leave splats that stay (one instanced mesh), and mark the cats they hit */
  var SPLAT_N = 1800, splats = null, splatI = 0, _m4 = new THREE.Matrix4(), _qq = new THREE.Quaternion(), _sc = V();
  function splatMesh() {
    if (splats) return splats;
    var g = new THREE.CircleGeometry(1, 32), p = g.attributes.position;
    for (var i = 1; i < p.count; i++) {
      var a = (i-1) * Math.PI / 16, k = 1 + 0.13*Math.sin(a*5) + 0.09*Math.sin(a*9);
      p.setXY(i,p.getX(i)*k,p.getY(i)*k);
    }
    splats = new THREE.InstancedMesh(g, new THREE.MeshPhysicalMaterial({roughness:.12,clearcoat:.82,clearcoatRoughness:.09,polygonOffset:true,polygonOffsetFactor:-2,polygonOffsetUnits:-2}), SPLAT_N);
    splats.count = 0; splats.frustumCulled = false; splats.receiveShadow = true; scene.add(splats); return splats;
  }
  function addSplat(pos, n, size, color) {
    var m = splatMesh(), down = V(0,-1,0).projectOnPlane(n), wall = down.lengthSq() > 0.1;
    if (wall) down.normalize(); else down.set(0,0,1).projectOnPlane(n).normalize();
    var side = V().crossVectors(n,down).normalize(), r = SG.rng(43+splatI);
    _qq.setFromRotationMatrix(_m4.makeBasis(side,down.clone().negate(),n));
    function spot(x,y,w,h) {
      if (splatI === SPLAT_N) {
        // Keep all earlier marks even in unlimited rounds.
        SPLAT_N *= 2;
        var next = new THREE.InstancedMesh(m.geometry,m.material,SPLAT_N);
        next.instanceMatrix.array.set(m.instanceMatrix.array);
        next.setColorAt(0,color); next.instanceColor.array.set(m.instanceColor.array);
        next.frustumCulled = false; next.receiveShadow = true;
        scene.remove(m); m.dispose(); scene.add(next); splats = m = next;
      }
      var pt = tmp.copy(pos).addScaledVector(n,0.002).addScaledVector(side,x*size).addScaledVector(down,y*size);
      _m4.compose(pt,_qq,_sc.set(size*w,size*h,1)); m.setMatrixAt(splatI,_m4); m.setColorAt(splatI++,color);
    }
    spot(0,0,1,0.9);
    for (var j=0;j<5;j++) {
      var a = j*1.257+r(), d = 1.22+r()*0.63, s = 0.07+r()*0.15;
      spot(Math.cos(a)*d,Math.sin(a)*d,s,s);
    }
    if (wall) {
      var length=0.38+r()*0.6, x=r()-0.5;
      spot(x,0.68+length/2,0.086,length*0.66);
      spot(x,0.68+length,0.124,0.15);
    }
    m.count = splatI; m.instanceMatrix.needsUpdate = m.instanceColor.needsUpdate = true;
  }
  var spectrum = [0xff1646,0xff7310,0xffdf00,0x23eb62,0x00dffa,0x3055ff,0xbe26ff].map(function (v) { return new THREE.Color(v); });
  var PAINTS = [[74, 163, 224], [242, 154, 74], [231, 110, 150], [150, 200, 90]];
  /* one shot = a small spread of paint pellets. Returns false if the rules refused it (cooldown, no ammo). */
  function fire(dogEnt, origin, dir, replay) {
    if(G.state.phase==='prep'&&!replay&&dogEnt===G.me){
      if(G.simT<(dogEnt.nextPractice||0))return false;
      dogEnt.nextPractice=G.simT+.38;
      const hit=room.prepPlay.hit(origin,dir,G.simT);
      if(hit){
        G.warmHits++;G.warmStreak++;G.warmScore+=hit.points;
        burst(null,52,hit.center);
        SG.audio.play('rainbow');
        bus.emit('warmHit',{points:hit.points,streak:G.warmStreak});
      }else G.warmStreak=0;
    }
    if(G.net&&!replay){
      if(G.state.phase==='seek'&&G.state.seekElapsed<G.state.players.you.overheatUntil)return false;
      ray.set(origin,dir);ray.far=RULES.dog.range;ray.layers.set(0);
      const surface=ray.intersectObjects([room.batched,room.dyn],true)[0];
      SG.net.move();
      SG.net.send({type:'shoot',dir:dir.toArray(),o:origin.toArray(),yaw:dogEnt.yaw,pitch:dogEnt.pitch||0,
        limit:surface?surface.distance+origin.distanceTo(V(dogEnt.x,dogEnt.y+dogEnt.eyeH,dogEnt.z)):RULES.dog.range});
      return false;
    }
    const spread=replay?SG.rng(replay.seed):rnd;
    var now = G.simT, pid = dogEnt.pid || dogEnt.id, p = G.state.players[pid], dbl = G.state.mode === 'double';
    const warm=G.state.phase==='prep';
    if(warm&&!replay&&dogEnt!==G.me){
      if(now<(dogEnt.nextPractice||0))return false;
      dogEnt.nextPractice=now+.38;
    }
    if (!warm && !replay && (!p || G.state.phase !== 'seek' || (p.ammo <= 0 && !RULES.dog.unlimited) || now < p.overheatUntil || now - p.lastShot < RULES.dog.shotIntervalSec)) { if (dogEnt === G.me && p && G.state.phase === 'seek') bus.emit('dryfire'); return false; }
    var rgb = PAINTS[(G.state.order.indexOf(pid) + 4) % 4], N = RULES.dog.pellets, sp = RULES.dog.spreadRad;
    var ends = [];
    const friends=dogsOf().filter(e=>e!==dogEnt&&!e.gone);
    let sprayed=false;
    var targets = warm?[]:cats().concat(G.decoys).filter(function (c) { return !c.flight && (!c.out || dbl) && c.c.root.visible && c.id !== pid && c.decoyOf !== pid; });
    var right = V().crossVectors(dir, V(0, 1, 0)).normalize(), upv = V().crossVectors(right, dir), best = null, bestN = 0, hits = {}, d = V();
    for (var i = 0; i < N; i++) {
      var a = i ? i / (N - 1) * 6.283 : 0, rr = i ? sp * (0.45 + 0.55 * spread()) : 0;
      d.copy(dir).addScaledVector(right, Math.cos(a) * rr).addScaledVector(upv, Math.sin(a) * rr).normalize();
      // Trace each decorative strand to the actual surface, including door edges.
      ray.set(origin,d); ray.far = RULES.dog.range; ray.layers.set(0);
      var wh = ray.intersectObjects([room.batched,room.dyn],true)[0], pd = wh ? wh.distance : RULES.dog.range;
      var hc = null, hd = pd, hp = null;
      targets.concat(friends).forEach(function (c) { ray.far = hd; var h = c.c.raycast(ray); if (h && h.distance < hd) { hd = h.distance; hc = c; hp = h.point; } });
      ends.push(hp || origin.clone().addScaledVector(d,pd));
      const gun=dogEnt.c.outfit?.gun;
      const shot=gun&&gun!=='rainbowGun'&&i%3!==2?new THREE.Color(SG.gunColors(gun)[i%2]):spectrum[i%spectrum.length];
      var tint=shot.clone().convertLinearToSRGB().toArray().map(function(v){return Math.round(v*255);});
      if(hc?.team==='dog'){
        sprayed=true;
        hc.c.paint(hp,i?.065:.135,tint,.055,.06,.91);
        puff(hp,d.clone().negate(),tint);
      }else if (hc) { puff(hp,d.clone().negate(),tint); hits[hc.id] = (hits[hc.id] || 0) + 1; if (hits[hc.id] > bestN) { bestN = hits[hc.id]; best = hc; } if(!replay)hc.c.paint(hp, 0.06 + rnd() * 0.05, tint, 0.095, 0, 0.9); } // paint mark on whoever was hit
      else if (wh && wh.face) {
        var wn = wh.face.normal.clone().transformDirection(wh.object.matrixWorld);
        addSplat(wh.point,wn,Math.min(0.135,0.035+0.013*pd),shot);
        if (i < 5) puff(wh.point,wn,tint);
        if (!i) room.kick(wh.point.x,wh.point.y,wh.point.z,dir.x,dir.z,2.2);
      }
      if (!hc && G.me && G.me.team === 'cat' && !G.me.out && dogEnt !== G.me) { var mc = G.me.c.center(tmp), t0 = Math.max(0, Math.min(pd, mc.clone().sub(origin).dot(d))); if (mc.distanceTo(tmp2.copy(origin).addScaledVector(d, t0)) < RULES.feel.nearMissPelletM) G.nearPellet = true; }
    }
    if(sprayed){
      bus.emit('splash');
      if(replay?.friend==='you')SG.net.dogSkin(replay.seed);
    }
    if(!warm&&!replay && !best && dogEnt===G.me) {
      var line=new THREE.Line3(origin,ends[0]);
      targets.forEach(function(e) {
        if(!e.bot || e.walk) return;
        var ctr=e.c.center(V()), near=line.closestPointToPoint(ctr,true,V());
        if(near.distanceTo(ctr)<1.4 && room.segWalls(near.x,near.y,near.z,ctr.x,ctr.y,ctr.z,true)===1) panic(e,'miss');
      });
    }
    var target = best?.decoyOf ? null : best, fleeing = sprayed&&!best;
    if (!best) cats().forEach(function (c) { if (!c.out && c.c.root.visible && c.speed > RULES.dog.fleeingSpeed) { var to = tmp.subVectors(c.c.center(tmp2), origin); if (to.normalize().dot(dir) > 0.96) fleeing = true; } });
    var start = dogEnt === G.me && !G.third && G.vm ? G.vmFlash.getWorldPosition(V()) : origin.clone().addScaledVector(dir,0.38);
    G.shots.push({m:rainbow(start,ends,right,upv),t:0,ends:ends});
    if(dogEnt===G.me) for(var j=0;j<6;j++) gunSplat(G.vmBlobs+17);
    var beads=dogEnt.c.paintBeads || [];
    dogEnt.coatCount=Math.min(beads.length,(dogEnt.coatCount||0)+3);
    for(var j=0;j<dogEnt.coatCount;j++) beads[j].scale.set(.93,1.32,.97);
    bus.emit('blast', { me: dogEnt === G.me, x: dogEnt.x, z: dogEnt.z });
    if(sprayed&&dogEnt===G.me&&!best)G.splashAt=G.simT;
    if(warm||replay){if(dogEnt===G.me)G.recoil=G.punch=1;return true;}
    G.hitDir=dir.clone(); G.lastHit=target;
    dispatch({type:'shoot',dog:pid,now,hit:target?.id??null,fleeing,decoy:!!best?.decoyOf});
    G.lastHit=null;
    if(best?.decoyOf)popClone(best,pid,best.decoyOf);
    if (best && best.flight) G.hitstop=.09;
    if (G.nearPellet) { G.nearPellet = false; if (!target || target !== G.me) bus.emit('nearmiss', { kind: 'pellet' }); }
    return true;
  }
  G.fire = fire;
  // Keep the compiled effects alive between shots. Each trail still needs
  // its own opacity, so only the material templates are shared.
  const ribbonMat=new THREE.MeshBasicMaterial({vertexColors:true,transparent:true,depthWrite:false});
  const coreMat=new THREE.MeshBasicMaterial({transparent:true,depthWrite:false,blending:THREE.AdditiveBlending});
  let effectsReady=false;
  function prepareEffects(){
    // Metal may defer pipeline creation until the first draw. Submit the
    // variants once beyond the far plane, with the real HDR/MSAA target.
    const spots=splatMesh();
    if(!spots.instanceColor)spots.setColorAt(0,spectrum[0]);
    const marks=new THREE.InstancedMesh(spots.geometry,spots.material,1);
    marks.setColorAt(0,spectrum[0]);marks.receiveShadow=true;
    const effects=new THREE.Group();
    effects.position.copy(camera.position);effects.position.y+=camera.far+10;
    effects.add(marks,new THREE.Mesh(chip,chipColors[0]),new THREE.Mesh(footPlane,footMat),
      new THREE.Mesh(chip,ribbonMat),new THREE.Mesh(chip,coreMat));
    for(const m of effects.children)m.frustumCulled=false;
    scene.add(effects);
    return effects;
  }
  // World-space ribbons stay in the room when the viewer changes cameras.
  function rainbow(start,ends,right,up) {
    var group = new THREE.Group(), colors = [], curves = [];
    ends.forEach(function (end,i) {
      var mid = start.clone().lerp(end,0.5), band = (3-i)/3, bow = Math.min(0.42,start.distanceTo(end)*0.095);
      mid.addScaledVector(right,band*bow*0.46).addScaledVector(up,(band+0.31)*bow);
      curves.push(new THREE.QuadraticBezierCurve3(start,mid,end));
      for (var j=0;j<=24;j++) {
        var col = spectrum[i].clone().lerp(spectrum[(i+1)%7],Math.sin(Math.PI*j/24)*0.32);
        for (var k=0;k<=6;k++) colors.push(col.r,col.g,col.b);
      }
    });
    const radius=.013;
    const tube=SG.geo.merge(curves.map(curve=>[new THREE.TubeGeometry(curve,24,radius,6,false)]));
    function layer(r,opacity,add,white) {
      // All three layers follow the same curve. Offset the existing
      // vertices along the tube normals instead of solving the frames again.
      const geo=r===radius?tube:tube.clone();
      if(geo!==tube){
        const p=geo.attributes.position.array,n=geo.attributes.normal.array;
        for(let i=0;i<p.length;i++)p[i]+=n[i]*(r-radius);
      }
      if(white)geo.deleteAttribute('color');
      else if(!geo.attributes.color)geo.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));
      var mat=(white?coreMat:ribbonMat).clone();
      mat.opacity=opacity;
      mat.blending=add?THREE.AdditiveBlending:THREE.NormalBlending;
      var m = new THREE.Mesh(geo,mat); m.userData.alpha = opacity; m.layers.set(1); m.renderOrder=5+group.children.length; group.add(m);
    }
    layer(radius,0.98,false,false); layer(0.026,0.23,true,false); layer(0.0035,0.40,true,true);
    scene.add(group); return group;
  }
  function removeRainbow(b) {
    scene.remove(b.m);
    b.m.children.forEach(function (m) {m.geometry.dispose(); m.material.dispose();});
  }
  function stepBalls(dt) {
    for (var i=G.shots.length-1;i>=0;i--) {
      var b=G.shots[i]; b.t+=dt;
      if (b.t>=0.32) { removeRainbow(b); G.shots.splice(i,1); continue; }
      var fade=Math.min(1,(0.32-b.t)/0.2);
      b.m.children.forEach(function (m) {m.material.opacity=m.userData.alpha*fade;});
      if (!b.heard && b.t>=0.06) { b.heard=true; bus.emit('bounce',{}); }
    }
  }
  /* paint chips fly off a cat that has been found */
  var chip=new THREE.PlaneGeometry(.058,.089), bead=new THREE.SphereGeometry(.048,7,5);
  var chipColors=spectrum.map(function(col){return new THREE.MeshBasicMaterial({color:col,side:THREE.DoubleSide});});
  function burst(e,count,point) {
    var ctr=point||e.c.center(V()), rand=SG.rng(Math.floor(G.simT*100)+1);
    for(var i=0;i<count;i++) {
      var a=i*2.4, speed=2.1+rand()*4.3, blob=i%4===0;
      var m=new THREE.Mesh(blob?bead:chip,chipColors[i%7]);
      m.position.copy(ctr); m.layers.set(1); m.scale.setScalar(.72+rand());
      if(blob) m.scale.y*=2;
      m.rotation.z=a; scene.add(m);
      G.confetti.push({m:m,v:V(Math.sin(a)*speed,rand()*7-2,Math.cos(a)*speed),life:.72+rand(),sp:(rand()-.5)*32});
    }
  }
  function stepConfetti(dt) {
    for (var i = G.confetti.length - 1; i >= 0; i--) {
      var p = G.confetti[i]; p.v.y -= 6 * dt; p.v.multiplyScalar(Math.exp(-dt * 1.5)); p.m.position.addScaledVector(p.v, dt); p.m.rotation.x += p.sp * dt; p.m.rotation.y += p.sp * 0.7 * dt;
      if (p.m.position.y < 0.01) { p.m.position.y = 0.01; p.v.set(0, 0, 0); p.sp = 0; p.m.rotation.x = Math.PI / 2; }
      p.life -= dt; if (p.life <= 0) { scene.remove(p.m); G.confetti.splice(i, 1); }
    }
  }

  /* ------------------------------------------------------------------ dog first person */
  /* a chunky pump-action toy paint blaster held in the dog's paws (our own design) */
  /* paint builds up on the blaster: every shot leaves a couple more blobs on barrel and receiver */
  var GUNC = [[74, 163, 224], [242, 154, 74], [231, 110, 150], [150, 200, 90], [246, 207, 58], [150, 110, 200], [245, 241, 232], [200, 69, 46]], gunMats = [], gunGeo = null;
  function gunSplat(seed) {
    if (!G.vm) return;
    var r = SG.rng(seed * 97 + 13), ci = Math.floor(r() * GUNC.length), c = GUNC[ci];
    if (!gunGeo) gunGeo = new THREE.SphereGeometry(1, 10, 7);
    if (!gunMats[ci]) gunMats[ci] = new THREE.MeshStandardMaterial({color:new THREE.Color().setRGB(c[0]/255,c[1]/255,c[2]/255,THREE.SRGBColorSpace),roughness:0.18});
    var i=G.vmBlobs++ % 72, m=G.vmPaint[i];
    if (!m) {
      m=G.vmPaint[i]=new THREE.Mesh(gunGeo,gunMats[ci]); m.layers.set(1); G.vm.add(m);
    }
    m.material=gunMats[ci];
    var s=0.005+r()*0.014;
    if (i%4===0) {
      var a=1.15+r()*1.9;
      m.position.set(Math.cos(a)*0.041,0.022+Math.sin(a)*0.041,-0.28-r()*0.27);
      m.scale.set(s,s*0.65,s*1.45);
    } else if (i%4===1) {
      m.position.set(-0.049,r()*0.068-0.033,-0.216+r()*0.256);
      m.scale.set(s*0.45,s*(1+r()),s);
    } else if (i%4===2) {
      m.position.set((r()-0.5)*0.064,0.059,-0.22+r()*0.25);
      m.scale.set(s,s*0.47,s*(1+r()));
    } else {
      m.position.set(-0.041,0.021-r()*0.048,0.075+r()*0.104);
      m.scale.set(s*0.46,s*1.36,s);
    }
  }
  var puffGeo = null, puffMats = {};
  function puff(pos, n, rgb) { // flecks of paint flying off where a pellet lands
    if (!puffGeo) puffGeo = new THREE.PlaneGeometry(0.03, 0.03); var key = rgb.join(); if (!puffMats[key]) puffMats[key] = new THREE.MeshBasicMaterial({ color: new THREE.Color(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255).convertSRGBToLinear(), side: THREE.DoubleSide });
    for (var i = 0; i < 3; i++) { var m = new THREE.Mesh(puffGeo, puffMats[key]); m.position.copy(pos); m.layers.set(1); m.userData.shared = true; scene.add(m); G.confetti.push({ m: m, v: V(n.x * 1.6 + (rnd() - 0.5) * 2.2, n.y * 1.6 + 0.6 + rnd() * 1.6, n.z * 1.6 + (rnd() - 0.5) * 2.2), life: 0.35 + rnd() * 0.35, sp: (rnd() - 0.5) * 24 }); }
  }
  function buildLauncher() {
    var g = new THREE.Group(), M = function (geo, mat, x, y, z, rx, ry, rz, par) { var m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.rotation.set(rx || 0, ry || 0, rz || 0); (par || g).add(m); m.layers.set(1); return m; };
    var std = function (c, r) { return new THREE.MeshStandardMaterial({ color: c, roughness: r || 0.38 }); };
    const [main,trim]=SG.gunColors(SG.party.outfit().gun);
    var org=std(trim,0.26), teal=std(main,0.23), yel=std(0xffce30,0.27);
    var wht=std(0xfff6e4,0.22), ink=std(0x20324e,0.33), pink=std(0xff427f,0.2);
    var coat=std({shiba:0xdea86c,corgi:0xe89648,husky:0x787e88}[G.me.breed],0.23);
    var toes=std({shiba:0xf8ecd6,corgi:0xfcf6ec,husky:0xfafaf6}[G.me.breed],0.26);
    function box(w,h,d,r,mat,x,y,z,parent) { return M(SG.geo.rbox(w,h,d,r),mat,x,y,z,0,0,0,parent); }
    function band(radius,thick,mat,z) { M(new THREE.TorusGeometry(radius,thick,8,32),mat,0,0.022,z); }
    function orb(mat,x,y,z,w,h,d,parent) {
      var mesh=M(new THREE.SphereGeometry(1,20,14),mat,x,y,z,0,0,0,parent);
      mesh.scale.set(w,h,d); return mesh;
    }
    box(0.10,0.122,0.30,0.024,org,0,0,-0.08);
    box(0.105,0.036,0.27,0.012,ink,0,-0.043,-0.08);
    box(0.013,0.038,0.105,0.006,ink,-0.05,0.014,-0.132);
    box(0.016,0.021,0.067,0.005,wht,-0.052,0.015,-0.122);
    M(new THREE.CylinderGeometry(0.041,0.041,0.40,32),teal,0,0.022,-0.411,Math.PI/2);
    M(new THREE.CylinderGeometry(0.026,0.026,0.36,24),ink,0,-0.049,-0.39,Math.PI/2);
    for (var j=0;j<6;j++) orb(ink,-0.028,0.051,-0.305-0.039*j,0.007,0.006,0.012);
    band(0.043,0.009,wht,-0.263); band(0.043,0.009,ink,-0.542);
    M(new THREE.CylinderGeometry(0.056,0.058,0.073,32),yel,0,0.022,-0.585,Math.PI/2);
    band(0.055,0.008,org,-0.615);
    box(0.059,0.13,0.072,0.02,ink,0,-0.096,0.026);
    box(0.086,0.093,0.16,0.023,teal,0,-0.004,0.134);
    box(0.098,0.108,0.037,0.015,ink,0,-0.009,0.214);
    box(0.092,0.021,0.035,0.008,yel,0,0.037,0.192);
    // Clear candy globe with a spiral of individual paint pearls.
    M(new THREE.CylinderGeometry(0.057,0.044,0.035,24),ink,0,0.071,-0.095);
    M(new THREE.CylinderGeometry(0.058,0.058,0.012,24),yel,0,0.089,-0.095);
    var glass=new THREE.MeshStandardMaterial({color:0xb6faff,roughness:0.115,transparent:true,opacity:0.24,depthWrite:false});
    orb(glass,0,0.143,-0.095,0.083,0.083,0.083);
    for (j=0;j<10;j++) {
      var a=j*Math.PI*0.4+(j>4?0.55:0);
      orb(std(spectrum[j%7],0.17),0.043*Math.cos(a),0.118+0.042*(j>4),-0.095+0.043*Math.sin(a),0.025,0.025,0.025);
    }
    M(new THREE.CylinderGeometry(0.041,0.047,0.016,28),pink,0,0.216,-0.095);
    orb(wht,-0.046,0.18,-0.037,0.009,0.015,0.006);
    var pump=G.vmPump=new THREE.Group(); g.add(pump);
    box(0.10,0.074,0.186,0.025,yel,0,-0.048,-0.38,pump);
    for (j=0;j<5;j++) box(0.104,0.064,0.014,0.006,org,0,-0.05,-0.45+j*0.034,pump);
    function paw(x,y,z,parent) {
      orb(coat,x,y,z,0.066,0.061,0.089,parent).name='coat';
      for (var i=-1;i<=1;i++) orb(toes,x-0.032,y+0.033-(i*i)*0.005,z+i*0.035,0.037,0.032,0.026,parent);
    }
    paw(-0.055,-0.094,-0.379,pump);
    paw(-0.012,-0.122,0.02,g);
    var fl = new THREE.Mesh(new THREE.SphereGeometry(0.09, 10, 8), new THREE.MeshBasicMaterial({ color: 0xfff2b0, transparent: true, opacity: 0.9, blending: THREE.AdditiveBlending, depthWrite: false })); fl.position.set(0, 0.022, -0.66); fl.layers.set(1); fl.visible = false; g.add(fl); G.vmFlash = fl;
    // Batch rigid opaque details by animation parent, preserving vertex tints.
    for (const group of [g,pump]) {
      const items=group.children.filter(o=>o.isMesh&&!o.material.transparent);
      const merged=SG.geo.merge(items.map(o=>{o.updateMatrix();return [o.geometry,o.matrix,o.material.color];}));
      for(const o of items){group.remove(o);o.geometry.dispose();o.material.dispose();}
      const batch=new THREE.Mesh(merged,new THREE.MeshStandardMaterial({vertexColors:true,roughness:.25}));
      batch.layers.set(1);group.add(batch);
    }
    g.position.set(0.2, -0.21, -0.4); g.scale.setScalar(0.87);
    camera.add(g); scene.add(camera); G.vm = g; G.recoil = 0; G.punch = 0; G.vmBlobs = 0; G.vmPaint = [];
    for (var sb = 0; sb < 7; sb++) gunSplat(sb);
  }

  /* ------------------------------------------------------------------ walking grid for bots (ground level: house, engawa, garden, alleys) */
  var NAV = null;
  var NAVR=RULES.dog.bodyRad+.035, NAVH=1.48;
  function buildNav(){
    NAV=SG.roundNav(room.plan,room.props,NAVR);
    NAV.version=room.layoutVersion;
  }
  function navCell(x,z,near,y) {
    var N=NAV, best=-1, dist=Infinity;
    var i=Math.floor((x-N.x0)/N.cs),j=Math.floor((z-N.z0)/N.cs);
    for(var a=Math.max(0,i-4);a<=Math.min(N.nx-1,i+4);a++)
      for(var b=Math.max(0,j-4);b<=Math.min(N.nz-1,j+4);b++)
        for(var c=a+b*N.nx;c<N.ok.length;c+=N.layer){
          if(!N.ok[c]) continue;
          var d=Math.hypot(N.x0+(a+.5)*N.cs-x,N.z0+(b+.5)*N.cs-z,N.g[c]-(y||0));
          if(d<dist){best=c;dist=d;}
        }
    return best;
  }
  function navPath(x0,z0,x1,z1,y0,y1) {
    if(!NAV || NAV.version!==room.layoutVersion) buildNav();
    var N=NAV,s=navCell(x0,z0,true,y0),e=navCell(x1,z1,true,y1);
    return SG.path(N,s,e);
  }
  G.navPath = navPath;
  /* last resort: a body that is being pushed but has not moved for a while is put on the nearest free spot (never through a wall: the spot must be connected on the walking grid) */
  function unstick(e) {
    const radius=(e.halfLen||e.rad)+.002,nav=room.plan.nav;
    function escape(x,z){
      const y=room.groundAt(x,z,e.y+e.step,0);
      if(Math.abs(y-e.y)>e.step+.001 || !validAnchor(e,x,y,z) ||
         room.blocked(x,z,y,radius,e.step,e.h)===true ||
         pushOut(x,z,radius,y+e.step,y+e.h,_po))return false;
      // Reject both partitions and low furniture along the escape segment.
      const h=Math.max(y,e.y)+e.step+.001;
      if(room.segWalls(e.x,e.y+.08,e.z,x,y+.08,z)<1 ||
         room.segSolid(e.x,h,e.z,x,h,z)<1)return false;
      e.x=x;e.z=z;e.y=y;e.good=[x,y,z];e.goodCling=null;
      e.velx=e.velz=e.vy=e.stuckT=0;
      bus.emit('unstuck',{id:e.id});return true;
    }
    for(let i=1;i<=20;i++){
      const r=i*.08;
      for(let j=0;j<16;j++){
        const a=j*Math.PI/8,x=e.x+r*Math.cos(a),z=e.z+r*Math.sin(a);
        if(escape(x,z))return true;
        const cell=Math.floor((x-nav.x0)/nav.cs)+nav.nx*Math.floor((z-nav.z0)/nav.cs);
        if(nav.reachable[cell]){
          const [nx,nz]=nav.point(cell);
          if(Math.hypot(nx-e.x,nz-e.z)<=1.6 && escape(nx,nz))return true;
        }
      }
    }
    return false;
  }
  G.unstick = unstick;
  G.applySpawn=function({x,y,z,yaw}){
    const e=G.me,clinging=!!e.cling;
    if (e.team === 'cat') resetStamina(e);
    Object.assign(e,{x,y,z,yaw,pyaw:yaw,pitch:0,cling:null,goodCling:null,good:[x,y,z],
      air:false,vy:0,velx:0,velz:0,speed:0,slide:null,spring:null,kickUntil:0,stuckT:0,
      ryOff:0,hitWallX:0,hitWallZ:0,hitPlat:null,crouch:false,rear:0,rearT:0});
    e.c.speed=e.c.air=e.c.rearUp=0;
    e.c.crouch=false;e.noClingUntil=0;e.onVac=false;
    if(e.contact)e.contact.visible=false;
    if(e.c.pose!=='stand'){e.c.setPose('stand');bus.emit('pose',{pose:'stand'});}
    e.h=e.standH;e.rad=e.halfLen=e.standR;
    place(e);e.c.settle();e.c.root.updateMatrixWorld(true);
    Object.assign(G.cam,{yaw:yaw+Math.PI,pitch:.3,kk:null,focusY:null,boom:null,t3:null,free:null});
    G.viewLock=false;G.embedT=0;
    if(clinging)bus.emit('cling',{on:false});
    bus.emit('respawn');
  };
  G.unstuckToSpawn=function(){
    const e=G.me,now=performance.now();
    if(G.mode!=='play'||G.paint.on||!G.state||G.state.phase==='reveal'||!e||e.out||G.fly||now<e.nextRespawn)return false;
    e.nextRespawn=now+1500;
    if(G.net){
      G.net.unstuckUntil=now+1500;
      SG.net.send({type:'unstuck',phase:G.state.phase});
    }else{
      const dog=e.team==='dog';
      G.applySpawn(G.lobby?lobbySpawn():{...pad(dog?SG.dogPad(0,room.map):room.plan.start),yaw:dog?room.plan.dogYaw:room.plan.facing});
    }
    return true;
  };
  /* walk a dog-sized body along goals the way a player would (turn to the next point, push forward) and report every stall longer than a second.
     goals: 'route' = the patrol tour through every room and doorway; 'edges' = points along every wall and furniture edge of the walking grid */
  G.walkTest = function (which, o) {
    o = o || {}; if (!NAV || NAV.version!==room.layoutVersion) buildNav(); var N = NAV, goals = [], i, j, e = o.ent || G.me, sp = o.speed || RULES.dog.speed, dt = 1 / 60, out = { goals: 0, reached: 0, skipped: [], stalls: [], nudges: 0, dist: 0, time: 0 };
    if (which === 'route') goals = room.route.map(function (w) { return w.slice(); });
    else { for (j = 1; j < N.nz - 1; j += 2) for (i = 1; i < N.nx - 1; i += 2) { var c = j * N.nx + i; if (!N.ok[c]) continue; if (N.ok[c - 1] && N.ok[c + 1] && N.ok[c - N.nx] && N.ok[c + N.nx]) continue; goals.push([N.x0 + (i + 0.5) * N.cs, N.z0 + (j + 0.5) * N.cs]); }
      var tour = [], cur = [e.x, e.z]; while (goals.length) { var bi = 0, bd = 1e9; for (i = 0; i < goals.length; i++) { var dd = Math.hypot(goals[i][0] - cur[0], goals[i][1] - cur[1]); if (dd < bd) { bd = dd; bi = i; } } cur = goals.splice(bi, 1)[0]; tour.push(cur); } goals = tour; if (o.max) goals = goals.slice(0, o.max); }
    if(o.reverse)goals.reverse();
    const oldAI=e.ai;
    out.goals = goals.length; var un = G.unstuckOff; G.unstuckOff = !!o.noNudge;
    for (var g = 0; g < goals.length; g++) {
      var path = navPath(e.x, e.z, goals[g][0], goals[g][1], e.y, goals[g][2]); if (!path) { out.skipped.push(goals[g].map(function (v) { return +(v / SG.WS).toFixed(2); })); continue; }
      var pi = 0, still = 0, lastD = 1e9, guard = 0, bad = false;
      while (pi < path.length && guard++ < 60 * 40) {
        var tx = path[pi][0], tz = path[pi][1], d = Math.hypot(tx - e.x, tz - e.z); if (d < 0.08 && !e.spring) { pi++; lastD = 1e9; still = 0; continue; }
        e.yaw = turn(e.yaw, Math.atan2(tx - e.x, tz - e.z), dt * 10); var px = e.x, pz = e.z; e.hitWallX = e.hitWallZ = 0; e.hitPlat = null; e.ai={path,pi};e.speed=sp;
        patrolStep(e,tx,tz,sp,dt);physEnt(e,dt);
        if(e.spring){still=0;continue;}
        out.dist += Math.hypot(e.x - px, e.z - pz); out.time += dt;
        if (d < lastD - 0.004) { lastD = d; still = 0; } else { still += dt; if (still > 1) { if (!bad) out.stalls.push({ at: [+(e.x / SG.WS).toFixed(2), +(e.z / SG.WS).toFixed(2)], y: +e.y.toFixed(2), to: [+(tx / SG.WS).toFixed(2), +(tz / SG.WS).toFixed(2)], goal: g }); bad = true; if (!o.noNudge && unstick(e)) out.nudges++; still = 0; lastD = 1e9; if (o.noNudge || guard > 60 * 30) break; } }
      }
      if (pi >= path.length && Math.abs(e.y-(goals[g][2]||0))<.25 && Math.hypot(e.x-goals[g][0],e.z-goals[g][1])<.48) out.reached++; else if (!bad) out.stalls.push({ at: [+(e.x / SG.WS).toFixed(2), +(e.z / SG.WS).toFixed(2)], timeout: true, goal: g });
    }
    e.ai=oldAI; G.unstuckOff = un; out.dist = +out.dist.toFixed(1); out.time = +out.time.toFixed(1); return out;
  };
  /* how much of the walking grid a dog can reach from the entry point with a given step-up height */
  G.navStats = function (step) { var s0 = RULES.move.stepUp; RULES.move.stepUp = step; NAV = null; buildNav(); var N = NAV, tot = 0, i; for (i = 0; i < N.ok.length; i++) tot += N.ok[i]; var un = []; room.route.forEach(function (w, k) { if (!navPath(G.dogSpawn[0], G.dogSpawn[1], w[0], w[1],0,w[2])) un.push(k); }); RULES.move.stepUp = s0; NAV = null; return { radius:NAVR, height:NAVH, step: step, walkable: tot, routeGoals: room.route.length, unreachable: un }; };

  /* ------------------------------------------------------------------ bot dog */
  function patrolRoute() {
    return G.botRoute || (G.botRoute=room.route.filter(function(q){
      return !!navPath(G.dogSpawn[0],G.dogSpawn[1],q[0],q[1],0,q[2]);
    }));
  }
  function schedulePatrol(dt) {
    var me=G.me;
    if(G.state.phase!=='seek' || !me || me.team!=='cat' || me.out) return;
    var dogs=dogsOf();
    if(dogs.some(function(d){ return Math.hypot(me.x-d.x,me.z-d.z,me.y-d.y)<=8.5; })) {
      G.quietTime=0; return;
    }
    G.quietTime+=dt;
    if(G.quietTime<18-1e-8) return;
    var d=dogs.find(function(d){return d.bot && d.ai && d.ai.mode==='patrol' && !d.ai.heard;});
    if(!d) return;
    // Pass a public waypoint index only. No target, hearing or suspicion update.
    const x=me.x,z=me.z;
    var index=patrolRoute().findIndex(function(w){return w[0]===x && w[1]===z;});
    if(index<0){
      const pts=patrolRoute(),dist=q=>Math.hypot(q[0]-x,q[1]-z);
      index=pts.reduce((i,q,j)=>dist(q)<dist(pts[i])?j:i,0);
    }
    if(index<0) return;
    Object.assign(d.ai,{wp:index,path:null,wait:0,sweep:0,stuck:0,repath:0});
    G.quietTime=0;
    bus.emit('patrolVisit',{dog:d.id,waypoint:index});
  }
  // Gaze is a slope in dogCam, an angle on the head bone. A sweep is
  // scheduled solely from public patrol geometry, before selecting a target.
  function lookUp(d,dt) {
    const ai=d.ai;
    ai.highCd=(ai.highCd||0)-dt;
    const hall=room.stairs.some(p=>Math.abs(d.x-p.x0)+Math.abs(d.z-p.z0)<2);
    const mid=Math.min(...room.route.map(([x,z])=>Math.hypot(x-d.x,z-d.z)));
    if (!(ai.highT>0) && ai.highCd<=0 && (ai.wait>0 || hall || mid<1.4)) {
      ai.highT=2.15; ai.highCd=6.5; ai.sweep=0;
    }
    if (!(ai.highT>0)) return false;
    ai.highT-=dt; d.speed=0;
    const u=Math.min(1,1-ai.highT/2.15);
    d.c.scanPitch=.08+1.23*Math.sin(Math.PI*u);
    d.pitch=Math.tan(d.c.scanPitch);
    d.c.scanYaw=.52*Math.sin(2*Math.PI*u);
    d.rearT=d.pitch>.7?1:0;
    return true;
  }
  function patrolStep(e,x,z,speed,dt){
    const dx=x-e.x,dz=z-e.z,k=Math.min(1,speed*dt/Math.max(.001,Math.hypot(dx,dz)));
    moveEnt(e,dx*k,dz*k,dt);
  }
  function botDog(d, dt) {
    if(d.spring)return;
    var ai = d.ai; if (!ai || G.state.phase !== 'seek') { d.speed = 0; return; }
    var st = G.state, pid = d.pid, p = st.players[pid], eye = V(d.x, d.y + d.eyeH, d.z), dbl = st.mode === 'double';
    var targets = cats().concat(G.decoys).filter(function (c) { return !c.flight && c.c.root.visible && c.id !== pid && c.decoyOf !== pid && (dbl ? p.found.indexOf(c.id) < 0 : !c.out); });
    ai.scan = (ai.scan || 0) - dt;
    ai.stareCd=Math.max(0,(ai.stareCd||0)-dt);
    if(ai.mode==='dismiss') {
      ai.wait-=dt; d.speed=0; d.c.scanYaw=.38*Math.sin(ai.wait*21);
      d.yaw=turn(d.yaw,ai.away,dt*6);
      if(ai.wait<=0) { ai.mode='patrol'; d.c.scanYaw=0; ai.path=null; ai.heard=null; }
      return;
    }
    if (ai.scan <= 0) {
      ai.scan = Math.max(-dt,ai.scan)+RULES.overlooked.tickEverySec;
      ai.scans=(ai.scans||0)+1;
      ai.seenMe=false;
      var areas = overlookTick(d, dogCam(d)); ai.areas=areas;
      targets.forEach(function (c) {
        var ctr = c.c.center(tmp2), dist = eye.distanceTo(ctr), key = c.id;
        var ang = Math.atan2(ctr.x - d.x, ctr.z - d.z) - d.yaw - (d.c.scanYaw||0); while (ang > Math.PI) ang -= 2 * Math.PI; while (ang < -Math.PI) ang += 2 * Math.PI;
        var inView = areas[key]>0 && dist < RULES.bot.dogViewDistance && Math.abs(ang) < RULES.bot.dogFovDeg * Math.PI / 360, sv = ai.sus[key] || 0;
        if (inView) {
          var mm = mismatch(c, eye); c.lastMis = mm.m;
          var gain = Math.max(0, mm.m - RULES.bot.dogMismatchFloor) * RULES.bot.dogSuspicionGain * (1.4 - dist / RULES.bot.dogViewDistance) * (ai.mode === 'stare' && ai.target === c ? .62 : 1);
          // A thin silhouette against pale plaster occupies little of the
          // comparison tile. Require visible contrast, motion or a recent call.
          const high=ctr.y>eye.y+1.05;
          if (high) {
            gain=Math.max(gain,Math.min(1.15,Math.max(0,mm.m-.019)*55));
            if(c.tauntUntil>G.simT) gain+=1.3;
          }
          if (c.speed > RULES.cat.stillSpeed && (high || mm.visible > 0.01)) gain += RULES.bot.catMoveSuspicion * Math.min(1, c.speed);
          if (c.exposed) gain += 3;
          sv = Math.min(1.2, sv + gain * ai.scan);
          if(dist<4.6 && !ai.stareCd && ai.mode==='patrol' && c.speed<RULES.cat.stillSpeed && !c.exposed)
            sv=Math.max(.25,Math.min(.95,sv));
        }
        if (!inView) sv = Math.max(0, sv - RULES.bot.dogSuspicionDecay * ai.scan);
        ai.sus[key] = sv; c.sus = Math.max(sv, 0);
        if ((c === G.me || c.decoyOf === 'you') && inView) ai.seenMe = true;
      });
    }
    if(ai.mode==='patrol' && (p.ammo>0 || RULES.dog.unlimited)) {
      var visible=targets.filter(function(c){return ai.areas && ai.areas[c.id]>0;});
      var sure=visible.find(function(c){return ai.sus[c.id]>=1;});
      var odd=visible.filter(function(c){return ai.sus[c.id]>=.25 && ai.sus[c.id]<1 && eye.distanceTo(c.c.center(tmp))<4.6;});
      if(sure) {
        ai.mode='aim'; ai.target=sure; ai.wait=.8; ai.highT=0; d.c.tilt=d.c.scanYaw=0;
        bus.emit('alert',{cat:sure.id}); bus.emit('say',{id:d.id,text:SG.i18n.t('gotYou')});
      } else if(odd.length && !ai.stareCd) {
        ai.mode='stare'; ai.highT=0; ai.target=odd.includes(G.me)?G.me:odd[0];
        ai.stareT=ai.duration=1.6+rnd()*.8;
        var lines=[SG.i18n.t('statue'),SG.i18n.t('barrel'),SG.i18n.t('smell')];
        bus.emit('say',{id:d.id,text:lines[Math.floor(rnd()*3)],ms:ai.duration*1000});
      }
    }
    if ((ai.mode==='aim' || ai.mode==='stare') && !(ai.areas[ai.target.id]>0)) {
      ai.mode='patrol'; ai.target=null; ai.wait=0; d.c.tilt=d.c.scanYaw=0;
    }
    if(ai.mode==='stare') {
      var sc=ai.target, sct=sc.c.center(tmp2), f=1-ai.stareT/ai.duration;
      d.speed=0; d.rearT=0;
      d.yaw=turn(d.yaw,Math.atan2(sct.x-d.x,sct.z-d.z),dt*8);
      d.pitch=Math.max(-3,Math.min(10,(sct.y-eye.y)/Math.max(.1,Math.hypot(sct.x-d.x,sct.z-d.z))));
      d.c.scanPitch=Math.atan(d.pitch); d.c.scanYaw=Math.sin(f*12.56)*.105;
      d.c.tilt=Math.sin(f*6.28)*.46; ai.stareT-=dt;
      if(ai.stareT<=0 || !targets.includes(sc)) {
        ai.mode='patrol'; d.c.tilt=d.c.scanYaw=d.c.scanPitch=0; ai.stareCd=5;
        if(targets.includes(sc) && ai.sus[sc.id]<1) {
          ai.sus[sc.id]=0; ai.mode='dismiss'; ai.away=d.yaw+Math.PI; ai.wait=.69;
          bus.emit('say',{id:d.id,text:rnd()<.5?SG.i18n.t('mistake'):SG.i18n.t('prop')});
          if(sc===G.me) bus.emit('escaped',{id:d.id});
        }
      }
      return;
    }
    var tx, tz;
    if (ai.mode === 'aim') {
      var t = ai.target; if (!t.c.root.visible || targets.indexOf(t) < 0) { ai.mode = 'patrol'; return; }
      var ctr = t.c.center(tmp2); d.yaw = turn(d.yaw, Math.atan2(ctr.x - d.x, ctr.z - d.z), dt * 6); d.speed = 0; ai.wait -= dt;
      d.pitch=(ctr.y-eye.y)/Math.max(.1,Math.hypot(ctr.x-d.x,ctr.z-d.z));
      d.c.scanPitch=Math.atan(d.pitch);
      if (ai.wait <= 0) {
        if (!(visibleAreas(dogCam(d))[t.id]>0)) {
          ai.mode='patrol'; ai.sus[t.id]=0; ai.areas[t.id]=0; return;
        }
        var er = 0.02 + (ctr.y>eye.y+1.05 ? .035 : .2) * Math.max(0, Math.min(1, 1 - (t.lastMis || 0) / 0.22)); // the better the camouflage from here, the worse the aim
        var dir = V().subVectors(ctr, eye).normalize(); dir.x += (rnd() - 0.5) * er; dir.y += (rnd() - 0.5) * er; dir.normalize();
        if (fire(d, eye, dir)) { if(!t.gone)ai.sus[t.id] = 0.3; ai.mode = 'patrol'; ai.wait = 1.0; } else ai.wait = 0.3;
      }
      return;
    }
    if (lookUp(d,dt)) return;
    if (ai.heard) { tx = ai.heard[0]; tz = ai.heard[1]; ai.heardT = (ai.heardT || 0) + dt; if (Math.hypot(tx - d.x, tz - d.z) < 1.4 || ai.heardT > 6) { ai.heard = null; ai.heardT = 0; ai.wait = 2.0; } }
    else { // patrol: the tour gives the goals, the walking grid finds the way round furniture to each of them
      var WPS = patrolRoute(), w = WPS[ai.wp % WPS.length];
      if (ai.pathWp !== ai.wp || !ai.path) { ai.path = navPath(d.x, d.z, w[0], w[1], d.y,w[2]); ai.pathWp = ai.wp; ai.pi = 0; if (!ai.path) { ai.wp += 1; ai.path = null; return; } } // nowhere to stand there (upstairs, inside something): next goal
      var pt = ai.path[Math.min(ai.pi, ai.path.length - 1)]; tx = pt[0]; tz = pt[1];
      if (Math.hypot(tx - d.x, tz - d.z) < 0.08) { ai.pi++; if (ai.pi >= ai.path.length) { ai.path = null; if (rnd() < 0.04 && ai.wp > 3) { ai.wp -= 2; bus.emit('say', { id: d.id, text: SG.i18n.t('againLook') }); } else ai.wp += 1; ai.wait = rnd() < 0.3 ? 0.6 + rnd() * 0.9 : 0; ai.look = (rnd() - 0.5) * 2.4; } } }
    if (ai.wait > 0) { ai.wait -= dt; d.speed = 0; d.rearT = ai.wait > 0.3 ? 1 : 0; d.pitch = 0.25; d.c.scanPitch=Math.atan(d.pitch); d.c.scanYaw=0; d.yaw += Math.sin(G.simT * 1.4) * dt * 0.9 + ai.look * dt * 0.4; return; }
    var want = Math.atan2(tx - d.x, tz - d.z); d.yaw = turn(d.yaw, want, dt * 9); var dA = want - d.yaw; while (dA > Math.PI) dA -= 2 * Math.PI; while (dA < -Math.PI) dA += 2 * Math.PI;
    var sp = RULES.bot.patrolSpeed * Math.max(0.15, Math.cos(dA)), px = d.x, pz = d.z;
    var gz = Math.max(0, Math.sin(G.simT * 0.55 + d.id.length)); d.pitch = 0.02 + 0.55 * gz * gz * gz; d.rearT = gz > 0.75 ? 1 : 0; /* its eye is low now: it rears up when it glances at the high places */
    ai.sweepCd=(ai.sweepCd||0)-dt;
    if(ai.sweepCd<=0) {
      ai.sweepCd=.6;
      var site=(room.displays||displays).slice(0,6).find(function(s){return Math.hypot(s[1]-d.x,s[3]-d.z)<3.6;});
      if(site && rnd()<.66) { ai.sweep=1.8; ai.sweepCd=5; ai.site=site; }
    }
    if(ai.sweep>0) {
      ai.sweep-=dt; sp*=.38;
      var bearing=Math.atan2(ai.site[1]-d.x,ai.site[3]-d.z)-d.yaw;
      d.c.scanYaw=Math.max(-1.1,Math.min(1.1,Math.atan2(Math.sin(bearing),Math.cos(bearing))+.47*Math.sin(ai.sweep*4)));
      d.pitch=.18+.45*Math.cos(ai.sweep*3.5); d.rearT=d.pitch>.35?1:0;
    } else d.c.scanYaw=(d.c.scanYaw||0)*.85;
    d.c.scanPitch=Math.atan(d.pitch);
    patrolStep(d,tx,tz,sp,dt);
    d.speed = Math.hypot(d.x - px, d.z - pz) / dt; if (d.speed < 0.12) { ai.stuck = (ai.stuck || 0) + dt; if (ai.stuck > 0.9) { if (ai.heard) ai.heard = null; else if (ai.path && !ai.repath) { ai.path = null; ai.repath = 1; } else { ai.wp++; ai.path = null; ai.repath = 0; } ai.stuck = 0; } } else { ai.stuck = 0; if (d.speed > 1) ai.repath = 0; }
  }
  function turn(a, b, k) { var d = b - a; while (d > Math.PI) d -= 2 * Math.PI; while (d < -Math.PI) d += 2 * Math.PI; return a + d * Math.min(1, k); }

  /* ------------------------------------------------------------------ player actions */
  G.setPoseAmount = function (a) { var c = G.me && G.me.team === 'cat' && !G.me.out ? G.me.c : null; if (!c) return 0; c.poseAmount = Math.max(0, Math.min(1, a)); bus.emit('poseAmount', { amount: c.poseAmount }); return c.poseAmount; };
  function mobileGesture(c) { return !!(SG.POSE_INFO[c.pose] && SG.POSE_INFO[c.pose].walkable); }
  function standSpace(me){
    const {x,z,y,standR:r,standH:h,step}=me;
    const clear=(u,v,w)=>(!room.sealed||!SG.inEntry(u,v,room.map))&&!room.blocked(u,v,w,r,step,h)&&!pushOut(u,v,r,w+step,w+h,_po);
    if(clear(x,z,y))return true;
    const options=[],nav=room.plan.nav;
    for(let i=1;i<=20;i++){
      const d=Math.min(.58,i*.03);
      for(let j=0;j<16;j++){
        const a=j*Math.PI/8;
        options.push([x+d*Math.cos(a),z+d*Math.sin(a),d]);
      }
    }
    const span=Math.ceil(.58/nav.cs),cx=Math.floor((x-nav.x0)/nav.cs),cz=Math.floor((z-nav.z0)/nav.cs);
    for(let j=cz-span;j<=cz+span;j++)for(let i=cx-span;i<=cx+span;i++){
      const cell=i+j*nav.nx;
      if(!nav.reachable[cell])continue;
      const [u,v]=nav.point(cell),d=Math.hypot(u-x,v-z);
      if(d>=.03&&d<=.58)options.push([u,v,d]);
    }
    for(const [u,v] of options.sort((a,b)=>a[2]-b[2])){
      const w=room.groundAt(u,v,y+step+.08,0);
      if(Math.abs(w-y)>step+.08 || room.segWalls(x,y+.12,z,u,w+.12,v)!==1 ||
         room.segSolid(x,y+.12,z,u,w+.12,v)!==1 || !clear(u,v,w))continue;
      Object.assign(me,{x:u,y:w,z:v,good:[u,w,v],velx:0,velz:0,goodCling:null});
      return true;
    }
    return false;
  }
  G.setPose = function(name){
    const me=G.me;
    if(!me||me.team!=='cat'||me.out)return;
    if(G.paint.on&&name!=='stand')G.setPaintMode(false);
    if(!me.cling&&me.h<me.standH-.01&&name!==me.c.pose&&!standSpace(me)){
      SG.ui.toast(SG.i18n.t('headLowTip'));
      return false;
    }
    G.viewLock=false;
    me.c.setPose(name);
    if(name==='stand')me.h=me.standH;
    bus.emit('pose',{pose:name});
    if(name!=='stand'&&G.guide===1)setGuide(2);
    return true;
  };
  G.rotateCatPose=function(dir){
    if(G.me?.team==='cat'&&!G.me.out&&!G.paint.on&&!G.fly)rotatePose(G.me,dir*.065);
  };
  function meowFrom(e, forced, taunt) {
    bus.emit('meow', { y:e.y,x: e.x, z: e.z, id: e.id, forced: !!forced, me: e === G.me });
    dogsOf().forEach(function (d) {
      var dist = Math.hypot(d.x-e.x,d.z-e.z,d.y-e.y); if (dist > RULES.cat.meowRange) return;
      if (d.ai) { if (!forced) e.tauntUntil=G.simT+2.5; d.ai.heard = [e.x, e.z]; d.ai.heardT = 0; }
      else if (d === G.me && d.team==='dog') {
        const dx=e.x-d.x,dz=e.z-d.z,jit=(Math.random()-.5)*.56;
        const cos=Math.cos(jit),sin=Math.sin(jit);
        bus.emit('heard',{x:d.x+dx*cos-dz*sin,z:d.z+dx*sin+dz*cos,y:e.y,dy:e.y-d.y,dist,forced:!!forced});
      }
    });
  }
  G.whistle=meowFrom;
  G.meow = function () { if (!G.me || G.me.team !== 'cat' || G.me.out) return; if(G.simT<G.nextMeow)return;G.nextMeow=G.simT+1;if(G.net)SG.net.send({type:'meow'});
    else {
      const courage=SG.taunt(G.state,G.me.id,G.me,dogsOf(),RULES.cat.meowRange);
      if(courage)dispatch(courage);
    }
    platform.vibrate();meowFrom(G.me); G.meowT = G.settings.meowEvery; };
  function removeClone(e){
    e.gone=true;
    for(const slot of G.decoySlots)if(slot.e===e)slot.e=null;
    for(const {ai} of dogsOf())if(ai){
      delete ai.sus[e.id];
      if(ai.areas)delete ai.areas[e.id];
      if(ai.target===e){ai.target=null;ai.mode='patrol';ai.wait=0;}
    }
    discard(e);
  }
  function popClone(e,dog,cat){
    if(e){burst(e,88);removeClone(e);bus.emit('popPaint',{id:e.id});}
    bus.emit('clonePopped',{dog,cat});
  }
  function cloneOf(owner) {
    var c = new SG.Critter(owner.spec, { seed: 9, atlas: owner.c.A, scale: owner.size }); c.copyPaintFrom(owner.c);if(owner.c.outfit)SG.dress(c,owner.c.outfit,false); c.earMode = owner.c.earMode; c.earFlat = owner.c.earFlat; c.setPose(owner.c.pose, owner.c.poseAmount); if (c.settle) c.settle(); c.frozen = true; c.blank = true; c.faceSkin.visible = false; scene.add(c.root);
    var e = { id: 'decoy' + (++G.cloneId), c: c, team: 'cat', decoyOf: owner.id, x: owner.x, y: owner.y, z: owner.z, yaw: owner.yaw, sus: 0, speed: 0, out: false };
    resetStamina(e);
    e.cling=owner.cling ? {n:owner.cling.n.slice(),f:owner.cling.f.slice()} : null;
    e.rad=owner.rad; e.depth=owner.depth; e.step=owner.step; e.h=owner.h;
    place(e); c.settle(); for (var k = 0; k < 20; k++) c.update(0.05, rnd); // a clone made on a wall stays on the wall
    if (!validAnchor(e,e.x,e.y,e.z) || embedRatio(e)>0.001) {
      scene.remove(c.root); c.dispose(); if(owner===G.me) bus.emit('cloneEmbed',{}); return false;
    }
    e.size=owner.size;
    return e;
  }
  G.decoy = function () {
    if (G.net&&G.lobby)return false;
    if (!G.me || G.me.team !== 'cat' || G.me.out) return false;
    if (G.state && G.state.mode === 'double' && G.state.phase === 'seek') return false;
    var SL = G.decoySlots, si = -1; for (var q = 0; q < SL.length; q++) if (!SL[q].e && SL[q].cd <= 0) { si = q; break; } // two clones, each with its own 30 s cooldown (left diamond = first, right = second)
    if (si < 0) { bus.emit('denied'); return false; }
    var e=cloneOf(G.me);
    if(!e) return false;
    if(G.net){SG.net.snapshot();SG.net.send({type:'clone',slot:si});}
    e.slot=si; e.size=G.me.size; SL[si].e=e; SL[si].cd=RULES.cat.decoyCooldownSec; G.decoys.push(e);
    bus.emit('decoy', { n: G.decoys.length }); return true;
  };
  G.recallDecoys = function () { if(G.fly)return; if(G.net)SG.net.send({type:"recall"}); if (G.state && G.state.mode === 'double' && G.state.phase === 'seek') return; /* Double: no clearing clones once you are a hunter */ for(const d of G.decoys)if(d.decoyOf==='you')removeClone(d); bus.emit('decoy', { n: 0 }); };
  function soloLobbySide(){
    if(G.settings.mode==='double')return 'cat';
    if(G.settings.mode==='reverse')return 'dog';
    return SG.party?.data.wish || (G.lobby.on?'dog':G.previousRole==='cat'?'dog':'cat');
  }
  G.skip = function () { // vote to skip prep / reveal (bots always agree, so alone it is instant)
    if(G.net){if(G.lobby)G.toggleReady();else SG.net.vote();return;}
    if (G.lobby) { G.start(soloLobbySide()); return; }
    if (!G.state || G.pendingReveal) return;
    if (G.state.phase === 'prep' || G.state.phase === 'reveal') dispatch({ type: 'vote', id: 'you' });
    else if (G.state.phase === 'seek' && G.fly && G.state.mode === 'basic') dispatch({ type: 'tick', dt: G.state.left }); // caught, nothing left to do alone: go to the result
  };
  G.likePlayer=id=>{if(!G.liked&&G.state?.phase==='reveal'){G.liked=true;giveLike(id,'you');}};
  G.toTitle = toTitle;
  function setGuide(n) { if (G.guide !== n) { G.guide = n; bus.emit('guide', { step: n }); } }

  /* painting */
  // Only turn the orbit dial. The usual camera pass still clips the boom against walls.
  G.inspectPaint = function(view){
    const P=G.paint;
    if(!P.on || G.fly || !G.me)return;
    const index=view==='side' ? (P.view===1?3:1) :
      view==='back'?2 : view==='front'?0 : ((P.view??-1)+1)%4;
    P.view=index;
    G.cam.yaw=G.me.yaw+index*Math.PI/2;
    P.hold=null;
    bus.emit('inspect',index);
  };
  G.setPaintMode = function (on) {
    if(!G.me||on&&(G.me.out||G.fly)||on===G.paint.on)return;
    var P=G.paint,cm=G.cam;
    // The lottery has no assigned hunters. Keep the original cat atlas
    // and undo stack separate from the volunteer's dog preview.
    if(on&&G.lobby?.on&&G.settings.mode!=='double'&&G.me.team==='cat'){
      const m=G.me,L=G.lobby;
      if(G.net){SG.net.snapshot();SG.net.send({type:'preview',on:true});}
      L.catArt=m.c.snapshot();L.catUndo=P.undo;P.undo=[];
      L.catPose=m.c.pose;L.view={yaw:cm.yaw,pitch:cm.pitch,dist:cm.dist};
      discard(m);
      G.me=spawn('you',specOf('dog'),'dog',{...pad(room.plan.pad),yaw:m.yaw,name:m.name,breed:G.pick.dog.breed});
      G.me.pitch=0;
      if(L.dogArt){G.me.c.restore(L.dogArt);G.me.c.blank=L.dogArt.blank;}
    }
    const dog=G.me.team==='dog';
    if(on&&dog&&!['lobby','prep'].includes(G.state.phase))return;
    G.paintArm=null;G.orbiting=false;
    if (on && !P.on) {
      // Freeze even an unfinished camera spring until the player changes the view.
      P.hold = cm.boom == null ? null : {layout:room.layoutVersion,x:G.me.x,y:G.me.y,z:G.me.z,yaw:cm.yaw,pitch:cm.pitch};
      P.view=null;
      P.dist0 = cm.dist;
      P.zoomed = false;
      if(dog){
        P.third=G.third;G.third=true;
        G.me.fp=false;G.me.c.root.visible=true;
        G.me.speed=G.me.velx=G.me.velz=0;
        if(G.vm)G.vm.visible=false;
        Object.assign(cm,{yaw:G.me.yaw,pitch:.08,dist:1.48,kk:null,boom:null,focusY:null});
        P.view=0;P.hold=null;P.zoomed=true;
      }
    } else if (!on && P.on) {
      P.hold = null;
      if(G.me.c._fx?.fillJob)G.fx.finishFill(G.me.c);
      if(dog){
        G.third=false;G.me.fp=true;G.me.c.root.visible=false;
        if(G.vm)G.vm.visible=true;
      }
      // A frozen painter must not replay accumulated fill pulses on exit.
      if (G.me.c.frozen) G.me.c.squash=G.me.c.jig=0;
      if (P.zoomed) cm.dist = P.dist0; // the existing boom eases back in world units
      P.zoomed = false;
      if (G.stroking) pushUndo(G.me.c.endStroke());
      G.orbiting = G.zooming = G.sizing = false;
    }
    P.on = on; P.sampling=false; loupeSample=null; G.stroking = false;
    if (on && !G.me.c._fx) G.fx.attach(G.me.c);
    if (on) G.poseDrag=false;
    bus.emit('paintmode', { on: on });
    if(!on&&dog&&G.lobby?.catArt){
      const m=G.me,L=G.lobby;
      L.dogArt={...m.c.snapshot(),blank:!!m.c.blank};discard(m);
      G.me=spawn('you',specOf('cat'),'cat',{x:m.x,y:m.y,z:m.z,yaw:m.yaw,name:m.name,size:G.pick.cat.size,pose:L.catPose});
      G.me.c.restore(L.catArt);L.catArt=null;P.undo=L.catUndo;
      Object.assign(cm,L.view,{boom:null,kk:null,focusY:null});
      if(G.net)SG.net.send({type:'preview',on:false});
      bus.emit('body',{breed:G.pick.cat.breed,size:G.pick.cat.size});
    }
    if (on && !dog && G.guide <= 2) setGuide(3);
  };
  const pointer = new THREE.Raycaster(), ndc = new THREE.Vector2();
  function pointerRay(x, y) {
    const rect=canvas.getBoundingClientRect();
    pointer.setFromCamera(ndc.set((x-rect.left)/rect.width*2-1,1-(y-rect.top)/rect.height*2),camera);
    // Clip along view Z, not distance from the eye (different off axis).
    const cosine = -pointer.ray.direction.dot(tmp2.setFromMatrixColumn(camera.matrixWorld,2));
    pointer.near = camera.near/cosine;
    pointer.far = camera.far/cosine;
    return pointer;
  }
  var patDir = V(), patPerp = V(), patOn = false;
  function paintPattern(x, y, first) {
    var P = G.paint, c = G.me.c, pr = pointerRay(x, y), hit = c.raycast(pr);
    if (!hit) { P.last = null; return false; }
    if (!G.seeThrough) { // normal brush: whatever stands between the camera and the body blocks the stroke
      var blk = segSolid(camera.position, hit.point, 0.03); // against the collision boxes: cheap enough to do on every mouse move
      if (blk) { P.last = null; if (first) bus.emit('blocked'); return false; } }
    var thru = null; // (the through-the-body brush was our guess at key 3; the original's key 3 is camera pass-through, so it is gone)
    var hard = P.hard ? RULES.paint.hardnessHard : RULES.paint.hardnessSoft, pat = null;
    if (P.pattern) { // the pattern follows the direction of the stroke, fixed once the stroke has moved a little
      if (first) { patOn=false;P.last=hit.point.clone();P.first=hit.point.clone();
        patDir.setFromMatrixColumn(camera.matrixWorld,0);patPerp.setFromMatrixColumn(camera.matrixWorld,1); }
      if (!first&&!patOn) { if (P.first.distanceTo(hit.point) < 0.008) return true; patDir.subVectors(hit.point, P.first).normalize(); patPerp.subVectors(hit.point, camera.position).normalize().cross(patDir).normalize(); patOn = true; if(P.last)P.last.copy(P.first); }
      var dk = P.pattern === 'wood';
      pat = { type: P.pattern, dir: patDir, perp: patPerp, scale: Math.max(0.012, P.size * 0.5), rgb2: dk ? [P.rgb[0] * 0.62, P.rgb[1] * 0.6, P.rgb[2] * 0.55] : (P.rgb2 || [245, 241, 232]) };
    }
    function patternAt(point) {
      paired(c,point,false,function(q,axis) {
        var basis=axis && pat ? Object.assign({},pat,{dir:pat.dir.clone().reflect(axis),perp:pat.perp.clone().reflect(axis)}):pat;
        if(G.net)SG.net.op('dab',{point:q.toArray(),pattern:basis?.type,dir:basis?.dir.toArray(),perp:basis?.perp.toArray(),rgb2:basis?.rgb2});
        return c.paint(q,P.size,P.rgb,P.rough,P.metal,hard,basis,P.opacity);
      });
    }
    if(P.last && !first) {
      var d=P.last.distanceTo(hit.point), n=Math.min(40,Math.ceil(d/(P.size*.25)));
      for(var i=1;i<n;i++) patternAt(tmp2.lerpVectors(P.last,hit.point,i/n));
    }
    patternAt(hit.point);
    if (thru) for (var ti = 1, tn = Math.ceil(0.7 * G.me.size / (P.size * 0.6)); ti <= tn; ti++) c.paint(tmp2.copy(hit.point).addScaledVector(thru, ti * P.size * 0.6), P.size, P.rgb, P.rough, P.metal, hard, pat, P.opacity);
    P.last = (P.last || V()).copy(hit.point); bus.emit('stroke', { size: P.size });
    if (G.guide === 4 && c.paintedRatio() > 0.12) setGuide(5);
    return true;
  }
  /* the brush. The mouse path is smoothed (corners rounded with a quadratic curve) and resampled: ray hits about one brush
     radius apart, dabs every quarter radius between them, so a fast stroke is one continuous band and the paint is under the
     cursor in the same frame. */
  var SP = { pts: [], last: null, acc: 0, n: 0, dist: 0, touched: false, tPrev: 0, drop: 0 };
  G.strokeStats = { lat: 0, latMax: 0, evMs: 0, evMax: 0, dabsEv: 0, dabsMaxEv: 0 };
  function brushHit(x, y) { // the body under a screen point; hit.blocked when something stands in the way and see-through is off
    var hit = G.me.c.raycast(pointerRay(x, y)); if (!hit) return null;
    if (!G.seeThrough && segSolid(camera.position, hit.point, 0.03)) hit.blocked = true;
    return hit;
  }
  G.canPaintAt=function(x,y){
    const hit=G.me && brushHit(x,y);
    return !!hit && !hit.blocked;
  };
  // Reflect in the character's local YZ plane, even while clinging or orbiting.
  function paired(c,pt,stamp,draw) {
    if(!G.paint.mirror) return draw(pt);
    c.root.updateWorldMatrix(true,false);
    var normal=V().setFromMatrixColumn(c.root.matrixWorld,0).normalize();
    var distance=pt.clone().sub(c.root.getWorldPosition(V())).dot(normal);
    if(Math.abs(distance)<(stamp?.02:.00001)) return draw(pt.clone().addScaledVector(normal,-distance));
    return draw(pt)+draw(pt.clone().addScaledVector(normal,-2*distance),normal);
  }
  G.toggleMirror=function(){
    G.paint.mirror=!G.paint.mirror;
    bus.emit('mirror',{on:G.paint.mirror});
  };
  function dabAt(pt) {
    var P=G.paint,c=G.me.c;

    paired(c,pt,false,function(q){
      if(G.net)SG.net.op('dab',{point:q.toArray()});
      return G.fx.dab(c,q,P.size,P.rgb,P.rough,P.metal,P.hard?RULES.paint.hardnessHard:RULES.paint.hardnessSoft,P.opacity);
    });
    SP.n++;
  }
  function strokeSeg(x0, y0, x1, y1) {
    var P = G.paint, len = Math.hypot(x1 - x0, y1 - y0), depth = SP.last ? SP.last.distanceTo(camera.position) : G.cam.dist, ppm = G.vh / (2 * Math.tan(camera.fov * Math.PI / 360) * Math.max(0.2, depth));
    var stepPx = Math.max(2, P.size * ppm * 0.8), n = Math.max(1, Math.ceil(len / stepPx)), sp = P.size * 0.25;
    for (var i = 1; i <= n; i++) {
      var hit = brushHit(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n);
      if (!hit || hit.blocked) { SP.last = null; continue; }
      var h = hit.point;
      if (SP.last) { var d = SP.last.distanceTo(h);
        if (d < P.size * 4 && d > 1e-6) { var m = Math.floor((SP.acc + d) / sp); for (var q = 1; q <= m && SP.n < 8000; q++) dabAt(tmp2.lerpVectors(SP.last, h, (q * sp - SP.acc) / d)); SP.acc = SP.acc + d - m * sp; SP.dist += d; }
        else if (d >= P.size * 4) { dabAt(h); SP.acc = 0; } // jumped across a gap in the silhouette: no paint through the air
        SP.last.copy(h); }
      else { SP.last = h.clone(); dabAt(h); SP.acc = 0; if (!SP.touched) { SP.touched = true; touchFx(h); bus.emit('touch', { size: P.size }); } }
      SP.hold = 0;
      if (SP.dist - SP.flowDist > P.size * 1.65) { G.fx.flow(G.me.c, hit, P, false); SP.flowDist = SP.dist; }
      SP.nrm = hit.face && hit.face.normal ? hit.face.normal : null;
    }
  }
  /* ---- paint feel (owner 2026-11-26: 「畫畫的快感不夠」). Three tiers, as the production skill asks:
     small  = the brush touching: the jelly wobbles, three or four flecks jump off, a wet squelch;
     medium = every quarter of the body covered: a word, a rising chime, a burst of flecks in the paint colour, a bounce;
     large  = the whole body done: the biggest word, a little fanfare, a big burst and a big bounce.
     Praise only counts how much is covered (never whether it matches the room), so it cannot be used to find the answer. */
  function touchFx(pt) { var c = G.me.c, c0 = c.center(tmp), P = G.paint; c.jig = Math.max(c.jig || 0, 0.7);
    for (var i = 0; i < 4; i++) { var nx = pt.x - c0.x, ny = pt.y - c0.y, nz = pt.z - c0.z, nl = Math.hypot(nx, ny, nz) || 1, k = 0.6 + rnd() * 0.6;
      G.fx.spray(pt, tmp2.set(nx / nl * k + (rnd() - 0.5) * 0.9, ny / nl * k + 0.9 + rnd() * 0.6, nz / nl * k + (rnd() - 0.5) * 0.9), P.rgb, P.size * (0.04 + rnd() * 0.05)); } }
  const MILES=[[25,'good'],[50,'nice'],[75,'great'],[90,'almost'],[98,'complete']];
  function milestone(pct) { var painted = 100 - pct, L = 0; for (var i = 0; i < MILES.length; i++) if (painted >= MILES[i][0]) L = i + 1;
    if (L <= (G.mile || 0)) return; G.mile = L; var me = G.me, c = me.c, c0 = c.center(tmp).clone(), P = G.paint, n = [8, 11, 15, 20, 36][L - 1], sp = L >= 5 ? 2.2 : 1.4;
    c.squash = L >= 5 ? 1 : 0.55 + L * 0.08; c.jig = 1;
    for (var j = 0; j < n; j++) { var a = rnd() * Math.PI * 2, u = 0.4 + rnd() * 0.8; G.fx.spray(c0, tmp2.set(Math.cos(a) * u * sp, (1.2 + rnd() * 1.4) * (L >= 5 ? 1.4 : 1), Math.sin(a) * u * sp), j % 3 === 2 && L >= 5 ? [255, 236, 150] : P.rgb, 0.012 + rnd() * 0.016 + L * 0.002); }
    bus.emit('praise', { level: L, word: SG.i18n.t(MILES[L - 1][1]), painted: Math.min(100, Math.round(painted)) }); }
  function paintAt(x, y, first) {
    var P = G.paint, t0 = performance.now(), n0 = SP.n;
    if (P.pattern) return paintPattern(x, y, first);
    if (G.me.c._fx && G.me.c._fx.fillJob) G.fx.finishFill(G.me.c);
    if (first) {
      SP.pts = [[x, y]]; SP.last = null; SP.acc = 0; SP.n = 0; SP.dist = 0; SP.touched = false; SP.tPrev = t0; SP.drop = 0; SP.flowDist = -1; SP.hold = 0;
      var h0 = brushHit(x, y);
      if (h0 && h0.blocked) bus.emit('blocked');
      else if (h0) { SP.last = h0.point.clone(); dabAt(h0.point); G.fx.flow(G.me.c, h0, P, false); SP.flowDist = 0; SP.touched = true; touchFx(h0.point); bus.emit('touch', { size: P.size }); bus.emit('stroke', { size: P.size, speed: 0 }); }
    } else {
      var pts = SP.pts, a = pts[pts.length - 1]; if (Math.abs(x - a[0]) + Math.abs(y - a[1]) < 0.5) return true;
      var d0 = SP.dist, done = false;
      if (pts.length >= 2) { // round the corner at the previous sample
        var b = pts[pts.length - 2], m0x = (b[0] + a[0]) / 2, m0y = (b[1] + a[1]) / 2, m1x = (a[0] + x) / 2, m1y = (a[1] + y) / 2;
        var ex = m1x - m0x, ey = m1y - m0y, el = Math.hypot(ex, ey) || 1, dev = Math.abs((a[0] - m0x) * ey - (a[1] - m0y) * ex) / el;
        if (dev > 1.5) { var K = Math.max(3, Math.min(10, Math.ceil(el / 14))), px = m0x, py = m0y; SP.last = null; SP.acc = 0;
          for (var i = 1; i <= K; i++) { var t = i / K, u = 1 - t, qx = u * u * m0x + 2 * u * t * a[0] + t * t * m1x, qy = u * u * m0y + 2 * u * t * a[1] + t * t * m1y; if (i === 1) { var hs = brushHit(px, py); if (hs && !hs.blocked) SP.last = hs.point.clone(); } strokeSeg(px, py, qx, qy); px = qx; py = qy; }
          strokeSeg(m1x, m1y, x, y); done = true; }
      }
      if (!done) strokeSeg(a[0], a[1], x, y);
      pts.push([x, y]); if (pts.length > 4) pts.shift();
      var dtS = Math.max(0.004, (t0 - SP.tPrev) / 1000), speed = (SP.dist - d0) / dtS; SP.tPrev = t0; SP.speed = speed;
      if (SP.last) { bus.emit('stroke', { size: P.size, speed: speed }); G.me.c.jig = Math.max(G.me.c.jig || 0, Math.min(0.55, speed * 0.25)); }
      // droplets fly off a fast stroke
      if (SP.last && speed > 1.1) { SP.drop += (SP.dist - d0); while (SP.drop > 0.07) { SP.drop -= 0.07; var c0 = G.me.c.center(tmp), nx = SP.last.x - c0.x, ny = SP.last.y - c0.y, nz = SP.last.z - c0.z, nl = Math.hypot(nx, ny, nz) || 1, k = 0.5 + rnd() * 0.7;
          G.fx.spray(SP.last, tmp2.set(nx / nl * k + (rnd() - 0.5) * 0.6, ny / nl * k + 0.7 + rnd() * 0.5, nz / nl * k + (rnd() - 0.5) * 0.6), P.rgb, P.size * (0.05 + rnd() * 0.06)); } }
    }
    if (G.guide === 4 && SP.n > 12 && G.me.c.paintedRatio() > 0.12) setGuide(5);
    var ST = G.strokeStats, ms = performance.now() - t0, nd = SP.n - n0; ST.evMs = ms; if (ms > ST.evMax) ST.evMax = ms; ST.dabsEv = nd; if (nd > ST.dabsMaxEv) ST.dabsMaxEv = nd; ST.pending = ST.pending || t0;
    return true;
  }
  G.undo = function () { var c = G.me.c; if (G.stroking) { G.stroking = false; pushUndo(c.endStroke()); } if (c._fx && c._fx.fillJob) G.fx.finishFill(c); var s = G.paint.undo.pop(); if (s) { c.undoStroke(s); if(G.me.team==='dog')c.blank=s.faceWasHidden; if(G.net)SG.net.op('undo',{}); bus.emit('undo', { left: G.paint.undo.length }); } return !!s; };
  /* fill: the colour wipes down over the body (or over one body part: double-click it) */
  G.fillAll = function (parts) { var c = G.me.c; if (G.stroking) { G.stroking = false; pushUndo(c.endStroke()); } if (c._fx && c._fx.fillJob) G.fx.finishFill(c); c.beginStroke(G.paint.luminous); if(G.net)SG.net.op('fill',{parts}); bus.emit('fill', { part: !!parts }); c.squash = Math.max(c.squash || 0, 0.7); c.jig = 1; var fc = c.center(tmp).clone(); for (var fi = 0; fi < (parts ? 6 : 12); fi++) { var fa = rnd() * Math.PI * 2; G.fx.spray(fc, tmp2.set(Math.cos(fa) * 1.1, 1.6 + rnd() * 1.2, Math.sin(fa) * 1.1), G.paint.rgb, 0.014 + rnd() * 0.014); }
    G.fx.fill(c, G.paint.rgb.slice(), G.paint.rough, G.paint.metal, parts || null, parts ? 0.28 : 0.45, function () { pushUndo(c.endStroke()); bus.emit('strokeEnd', { undo: G.paint.undo.length }); }, G.paint.opacity); if (G.guide === 4) setGuide(5); };
  G.fillPartAt = function (x, y) { var c = G.me.c, hit = brushHit(x, y); if (!hit || hit.blocked) return false; var pi = -1; c.parts.forEach(function (p, i) { if (p === hit.part || (p.mesh === hit.object && !hit.part)) pi = i; }); if (pi < 0) return false; var ps = {}; ps[pi] = true; G.fillAll(ps); return true; };
  function pushUndo(s) {
    if (!s) return;
    if(G.me.team==='dog'){
      s.faceWasHidden=!!G.me.c.blank;
      G.me.c.blank=true;
    }
    G.paint.undo.push(s); if (G.paint.undo.length > RULES.paint.undoSteps) G.paint.undo.shift(); }
  // The UI picks pigment. Explicit API callers may also read the graded framebuffer.
  const lpCam = new THREE.PerspectiveCamera(), lpPx = new Uint8Array(11*11*4);
  let loupeSample = null;
  function sampleSurface(x,y,unlit,magnify){
    const rect=canvas.getBoundingClientRect(),w=post.width,h=post.height;
    const ix=Math.min(w-1,Math.max(0,Math.floor((x-rect.left)*w/rect.width)));
    const iy=Math.min(h-1,Math.max(0,Math.floor((y-rect.top)*h/rect.height)));
    const pr=pointerRay(rect.left+(ix+.5)*rect.width/w,rect.top+(iy+.5)*rect.height/h);
    const targets=[room.batched,room.dyn];
    for (const e of G.ents.concat(G.decoys)) if (e.c.root.visible) targets.push(e.c.skin);
    const hit=pr.intersectObjects(targets,true).find(h=>{
      for(let o=h.object;o;o=o.parent) if(!o.visible) return false;
      return h.object.material.visible;
    });
    const mat=hit?.object.material, c=hit?.object.userData.critter;
    let rough=mat?.roughness ?? .73, metal=mat?.metalness ?? 0;
    if (c && hit.uv) {
      const texel=v=>Math.max(0,Math.min(c.A-1,Math.floor(v*c.A)));
      const o=4*(texel(hit.uv.y)*c.A+texel(hit.uv.x));
      rough=c.orm[o+1]/255; metal=c.orm[o+2]/255;
    }
    // Use the identical fragment quad layout for hover and direct picks.
    const n=unlit||magnify?11:1,radius=(n-1)/2,mid=(radius*n+radius)*4;
    const px=lpPx.subarray(0,n*n*4);
    if(unlit){
      lpCam.copy(camera);
      lpCam.setViewOffset(w,h,ix-radius,iy-radius,n,n);
      lpCam.aspect=camera.aspect;
      lpCam.updateProjectionMatrix();
      lpCam.matrixWorld.copy(camera.matrixWorld);
      lpCam.matrixWorldInverse.copy(camera.matrixWorldInverse);
      lpCam.layers.mask=camera.layers.mask;
      post.renderAlbedo(scene,lpCam,n,n,px);
    }else post.readDisplay(ix-radius,h-1-iy-radius,n,px);
    const rgb=Array.from(px.subarray(mid,mid+3));
    return {x,y,unlit,rgb,rough,metal};
  }
  G.pickAt = function (x,y,unlit=true) {
    const {rgb,rough,metal}=loupeSample && loupeSample.x===x && loupeSample.y===y &&
      loupeSample.unlit===unlit ? loupeSample : sampleSurface(x,y,unlit,false);
    loupeSample=null;
    Object.assign(G.paint,{rgb,rough,metal});
    bus.emit('picked',{rgb,rough,metal,unlit});
    if (G.guide===3) setGuide(4);
    return rgb;
  };
  G.loupeAt = function (x,y,unlit=true) {
    loupeSample=sampleSurface(x,y,unlit,true);
    return lpPx;
  };
  G.setEars = function (flat) { if (G.me && G.me.team === 'cat') { G.me.c.earFlat = !!flat; bus.emit('ears', { flat: !!flat }); } };
  G.setColor = function (rgb) { G.paint.rgb = rgb; if (G.guide === 3) setGuide(4); };
  // Vote for actual surface samples, never average two different pigments.
  G.suggest = function(){
    if(!G.me)return [];
    const ctr=G.me.c.center(V()),yaw=G.me.yaw,groups=[],samples=[];
    function vote(rgb,label,weight,threshold){
      const group=groups.find(g=>Math.hypot(...rgb.map((v,i)=>v-g.rgb[i]))<threshold);
      if(group)group.score+=weight;
      else groups.push({rgb,label,score:weight});
    }
    function sample(dir,label){
      const hit={},rgb=room.background(ctr,dir,hit);
      if(!rgb)return;
      const weight=1/(.6+hit.distance);
      samples.push([rgb,label,weight]);
      vote(rgb,label,weight,24);
    }
    sample(V(0,-1,0),0);
    for(const slope of [-.12,-.55,-1,.18,-2.2]){
      for(let i=0;i<16;i++){
        const a=yaw+i*Math.PI/8;
        sample(V(Math.sin(a),slope,Math.cos(a)).normalize(),[4,2,1,3][Math.round(i/4)%4]);
      }
      if(groups.length>=8 && slope!==-.12)break;
    }
    if(groups.length<4){
      // Sparse outdoor palettes: probe the next ring before relaxing colour distance.
      for(let i=0;i<32;i++){
        const a=yaw+(i+.5)*Math.PI/16;
        sample(V(Math.sin(a),i%2?.04:-.08,Math.cos(a)).normalize(),[4,2,1,3][Math.round(i/8)%4]);
      }
      if(groups.length<4){
        groups.length=0;
        for(const args of samples)vote(...args,10);
      }
    }
    const result=groups.sort((a,b)=>b.score-a.score).slice(0,6);
    for(const [rgb,label] of samples){
      if(result.length>=5)break;
      if(!result.some(g=>g.rgb.join()===rgb.join()))result.push({rgb,label});
    }
    G.suggestionLabels=result.map(g=>g.label);
    return result.map(g=>g.rgb);
  };

  /* ------------------------------------------------------------------ input */
  /* key layout follows the original: F paint, R pose wheel, right click view lock, 1 meow, 2 name tags, 3 see-through,
     Q decoy, X recall, G like, T chat, Space jump, Ctrl crouch (C also works), 4/5 spectate; seekers: left click fire, right click 1st/3rd person */
  function zoomBy(factor) {
    const cm=G.cam, P=G.paint;
    if (!P.on) { cm.dist=Math.max(.6,Math.min(8,cm.dist*factor)); return; }
    const metres=P.zoomed ? cm.dist : cm.boom;
    P.zoomed=true; P.hold=null;
    cm.dist=Math.max(.85,Math.min(5,(metres || cm.dist)*factor));
  }
  function rotatePose(me,delta) {
    me.yaw+=delta;
    if (me.cling) {
      const cl=me.cling;
      cl.f=V().fromArray(cl.f).applyAxisAngle(V().fromArray(cl.n),delta).normalize().toArray();
    }
    me.velx=me.velz=0;
  }
  function bindInput() {
    let wasLocked=false;
    G.unlockPointer=function(){
      if(document.pointerLockElement!==canvas)return;
      G.intentionalUnlock=true;
      try{document.exitPointerLock();}catch{G.intentionalUnlock=false;}
    };
    document.addEventListener('pointerlockchange',()=>{
      const locked=document.pointerLockElement===canvas;
      const escaped=wasLocked && !locked && !G.intentionalUnlock;
      wasLocked=G.pointerLocked=locked;
      G.intentionalUnlock=false;
      if(escaped && G.mode==='play' && !G.menuOpen)bus.emit('menu');
    });
    G.stopInput=()=>{
      G.touchSprint=false;
      G.keys={};G.mouse.down.fill(false);G.paintArm=null;G.paint.sampling=false;
      G.poseDrag=G.orbiting=G.sizing=G.zooming=false;
      if(G.stroking && G.me){G.stroking=false;pushUndo(G.me.c.endStroke());}
    };
    function lock() { if (!G.opts.touch && !Q.get('nolock') && document.pointerLockElement !== canvas && canvas.requestPointerLock) { try { canvas.requestPointerLock()?.catch(()=>{}); } catch (er) { } } }
    window.addEventListener('keydown', function (e) {
      if (e.target && /INPUT|TEXTAREA|SELECT/.test(e.target.tagName)) return;
      var k = e.key.length === 1 ? e.key.toLowerCase() : e.key; if (e.repeat || (G.keys[k] && (k==='w'||k==='ArrowUp'))) return; G.keys[k] = true;
      if (G.mode !== 'play' || !G.me) return;
      if(SG.platform.name==='taptap'){
        if(G.net&&(k==='v'||k==='b'))return;
        const quips=document.querySelector('.quips:not(.hide)');
        if(quips&&/^[1-6]$/.test(k)){
          e.preventDefault();quips.children[Number(k)-1].click();return;
        }
        if(quips&&k==='Escape'){quips.classList.add('hide');return;}
      }
      if(k==='h'&&!G.paint.on&&!e.repeat){G.unstuckToSpawn();return;}
      if (k === 'Tab' || k === ' ' || k === 'Alt') e.preventDefault();
      if(G.reverse && G.state.phase==='seek'){
        if(G.posterTime>0 && (/^[wasd ]$/.test(k) || k.startsWith('Arrow'))) {
          closePoster(); if(k===' ') G.keys[k]=false; return;
        }
        if(k==='Tab' && !G.posterTime){
          G.cluesOpen=!G.cluesOpen; bus.emit('clues',{open:G.cluesOpen}); return;
        }
      }
      if (k === 'Control' && !G.paint.on && !G.electron && !document.fullscreenElement && !G.ctrlWarned) { G.ctrlWarned = true; bus.emit('ctrlwarn'); }
      if (k === 'Enter') {if(!e.repeat)G.skip();return;}
      if (k === 'Escape') {if(!e.repeat)bus.emit('menu');return;}
      if (k === '2') { if(G.fly)G.fly.mvp=null; G.tags = !G.tags; bus.emit('tags', { on: G.tags }); }
      if (k === 't') { bus.emit('chat'); e.preventDefault(); }
      if (k === 'y') { G.skip(); if (!G.me || G.mode !== 'play') return; }
      if(G.net&&k==='g'&&G.state.phase==='reveal'){SG.net.like();return;}
      if(G.net&&((k==='v'&&!G.paint.on)||k==='b')){SG.net.voice(k);return;}
      if (k === 'g' && G.state.phase === 'reveal' && !G.liked) { G.liked = true; var lt = null, ld = 1e9; cats().forEach(function (c) { if (c === G.me || c.id === (G.me.pid || G.me.id) || !c.c.root.visible) return; var q = G.project(c), dd = q.vis ? Math.hypot(q.x - G.vw / 2, q.y - G.vh / 2) : 1e8; if (dd < ld) { ld = dd; lt = c; } }); if (lt) giveLike(lt.id, G.me.id); }
      if (k === 'Tab' && G.state.phase === 'reveal') bus.emit('sidepanel');
      if (G.fly && /^[wasd45]$/.test(k)) G.fly.mvp=null;
      if (G.fly) { if (k === '4') { if (G.fly.hide) { G.follow = null; G.fly.move = !G.fly.move; bus.emit('spectate', { hide: true, move: G.fly.move }); } else spectateNext(); } /* original: 5 detaches the camera from the body, 4 inside it turns free flight on; X is ignored in here */ if (k === '5') { if (G.fly.hide) { G.fly = null; bus.emit('mode2'); bus.emit('viewlock', { on: G.viewLock }); } else { G.follow = null; bus.emit('follow', { name: null }); } } return; }
      var me = G.me;
      if(!me.out && me.cling && !G.paint.on && k===' ' && !e.repeat){
        const n=me.cling.n;
        release(me);
        me.noClingUntil=G.simT+.22;
        me.vy=n[1]===-1?-1:3;
        me.velx=n[0]*2.4;me.velz=n[2]*2.4;
        me.kickUntil=me.noClingUntil;
        return;
      }
      if(!me.out&&k==='f'){G.setPaintMode(!G.paint.on);return;}
      if(G.paint.on&&k==='Tab'){bus.emit('foldPaint');return;}
      if ((me.team === 'cat'||G.paint.on) && !me.out) {
        if(k==='c' && G.paint.on && !e.ctrlKey && !e.metaKey){
          if(!e.repeat)G.inspectPaint();
          G.keys.c=false;
          return;
        }
        if (k === 'm' && G.paint.on) G.toggleMirror();
        if(k==='r'&&me.team==='cat'){if(G.paint.on)G.setPaintMode(false);bus.emit('wheel',{open:true});}
        if (k === '1') G.meow();
        if (k === '3') G.setSeeThrough(!G.seeThrough);
        if (k === 'q') G.decoy();
        if (k === 'x') G.recallDecoys();
        if (k === 'z' && (e.ctrlKey || e.metaKey || G.paint.on)) { G.undo(); e.preventDefault(); }
        if (k === '[') bus.emit('brush', { d: -0.01 }); if (k === ']') bus.emit('brush', { d: 0.01 });
        if (k === ' ' && G.paint.on) { loupeSample=null; G.paint.sampleClicked=false; G.paint.sampling=true; }
        if (k === ' ' && !e.repeat && !G.paint.on && !me.cling) {
          // Already within paw reach? Start at the foot of the wall instead of halfway up.
          var dx=Math.sin(me.yaw), dz=Math.cos(me.yaw), axis=Math.abs(dx)>Math.abs(dz)?0:2;
          var dirs=[[axis,Math.sign(axis?dz:dx)]], side=axis?dx:dz;
          if(Math.abs(side)>.37) dirs.push([2-axis,Math.sign(side)]);
          if(me.air || !tryAttach(me,dx,dz,dirs)) jump();
        }
        if (k === '5'&&me.team==='cat') { if(G.paint.on)G.setPaintMode(false); G.fly = { p: camera.position.clone(), yaw: G.cam.yaw + Math.PI, pitch: -G.cam.pitch, hide: true }; bus.emit('spectate', { hide: true }); return; } // free camera while hiding: the body stays where it is
        if (k === 'Shift' && me.cling && !G.paint.on) release(me);
        if (k === 'v' && G.paint.on) { G.paint.flat = !G.paint.flat; bus.emit('shading', { on: !G.paint.flat }); }
      } else if (me.team === 'dog') { if (k === ' ' && !e.repeat && !me.cling) jump(); if (k === 'Shift' && me.cling && !G.paint.on) release(me); }
    });
    window.addEventListener('keyup', function (e) { var k = e.key.length === 1 ? e.key.toLowerCase() : e.key; G.keys[k] = false;
      if(k===' ' && G.paint.sampling) {
        G.paint.sampling=false;
        if(!G.paint.sampleClicked && G.paint.on && !G.fly && G.mode==='play') G.pickAt(G.mouse.x,G.mouse.y);
      }
      if (k === 'r') bus.emit('wheel', { open: false }); });
    window.addEventListener('blur', G.stopInput);
    canvas.addEventListener('contextmenu', function (e) { e.preventDefault(); });
    canvas.addEventListener('mousedown', function (e) {
      if(G.menuOpen || document.querySelector('.ov2,.bp:not(.hide),.chat:not(.hide),.pw2:not(.hide)'))return;
      G.mouse.prevX=e.clientX; G.mouse.prevY=e.clientY; G.mouse.down[e.button] = true; G.mouse.x = e.clientX; G.mouse.y = e.clientY;
      if (SG.audio) SG.audio.unlock();
      if(G.posterTime && e.button===0){G.mouse.down[0]=false; closePoster(); return;}
      if (G.mode !== 'play' || !G.me) return;
      var me = G.me;
      if(e.button===0 && !G.paint.on && G.state.phase!=='reveal' &&
          !G.opts.touch && !Q.get('nolock') && document.pointerLockElement!==canvas){
        G.orbiting=true;lock();return;
      }
      if (G.fly) { if (e.button === 0 && G.follow) spectateNext(); G.orbiting = true; return; }
      if (me.team === 'cat'||G.paint.on) {
        if (G.paint.on && !me.out) {
          if (e.button === 0 && !e.altKey) {
            if (G.keys[' '] || G.paint.tool === 'pick') { G.paint.sampleClicked=true; G.pickAt(e.clientX,e.clientY); if (G.paint.tool === 'pick') { G.paint.tool = 'brush'; bus.emit('tool', { tool: 'brush' }); } return; }
            var hit=brushHit(e.clientX,e.clientY);
            if (!hit || hit.blocked) {
              if(!G.paint.stamp)G.paintArm={x:e.clientX,y:e.clientY};
              return;
            }
            if (G.paint.stamp) {
              var c=me.c, P=G.paint;
              if(c._fx.fillJob) G.fx.finishFill(c);
              c.beginStroke(P.luminous);
              var n=paired(c,hit.point,true,function(point,axis) {
                var u=V().setFromMatrixColumn(camera.matrixWorld,0), v=V().setFromMatrixColumn(camera.matrixWorld,1);
                if(axis) {u.reflect(axis); v.reflect(axis);}
                if(G.net)SG.net.op('stamp',{point:point.toArray(),u:u.toArray(),v:v.toArray(),id:P.stamp,flip:!!axis});
                return G.fx.stamp(c,point,u,v,P.size*2.45,P.stamp,P,!!axis);
              });
              pushUndo(c.endStroke());
              if(n) { touchFx(hit.point); bus.emit('touch',{size:P.size}); bus.emit('strokeEnd',{undo:P.undo.length}); }
              return;
            }
            if (e.detail === 2 && !G.paint.pattern && G.fillPartAt(e.clientX, e.clientY)) return; // double-click: fill that body part
            if (me.c._fx && me.c._fx.fillJob) G.fx.finishFill(me.c);
            me.c.beginStroke(G.paint.luminous); G.paint.last = null; G.stroking = paintAt(e.clientX, e.clientY, true); if (!G.stroking) me.c.endStroke();
          } else if (e.button === 2 && !e.altKey) G.sizing = true; // right-drag changes the brush size
          else if (e.button === 2) G.zooming = true;                // Alt + right-drag zooms
          else if(e.button===1||(e.button===0&&e.altKey))G.orbiting=true;
        } else {
          if(e.button===2&&!me.out)G.hudMouse(2,true);
          G.orbiting=true;G.orbitDrag=false;
        }
      } else if (me.team === 'dog' && ['prep','seek'].includes(G.state.phase)) {
        if (e.button === 0) shootPlayer();
        if (e.button === 2) G.hudMouse(2,true);
      } else G.orbiting = true;
    });
    window.addEventListener('mouseup', function (e) {
      G.mouse.down[e.button] = false;
      if (e.button===0) {G.poseDrag=false;G.paintArm=null;}
      if (G.stroking) { G.stroking = false; pushUndo(G.me.c.endStroke()); bus.emit('strokeEnd', { undo: G.paint.undo.length }); }
      G.orbiting = false; G.sizing = false; G.zooming = false;
    });
    window.addEventListener('mousemove', function (e) {
      if(G.menuOpen)return;
      var dx = e.movementX || (e.clientX - G.mouse.x), dy = e.movementY || (e.clientY - G.mouse.y), locked = document.pointerLockElement === canvas; G.mouse.x = e.clientX; G.mouse.y = e.clientY;
      if (!locked && G.paint.on) { dx=e.clientX-G.mouse.prevX; dy=e.clientY-G.mouse.prevY; if (G.keys[' '] && (dx || dy)) G.paint.sampling = true; }
      G.mouse.prevX=e.clientX; G.mouse.prevY=e.clientY;
      if (G.mode === 'play' && G.me && G.me.team === 'dog' && !G.paint.on && G.state.phase !== 'reveal' && !G.fly) { if (locked || G.mouse.down[0] || G.mouse.down[2]) { var sn = 0.0032 * G.opts.sens; G.me.yaw -= dx * sn; G.me.pitch = Math.max(-1.3, Math.min(1.3, (G.me.pitch || 0) - dy * sn * (G.opts.invertY ? -1 : 1))); } return; }
      if (G.keys.r) return;
      if (G.poseDrag && G.mouse.down[0] && !G.paint.on && !G.fly && G.me?.team==='cat' && !G.me.out) {
        rotatePose(G.me,-dx*.005*G.opts.sens); return;
      }
      if(G.paintArm&&G.paint.on&&G.mouse.down[0]){
        // Probe the swept segment so even a fast pass across a thin ear lands.
        const a=G.paintArm,n=Math.max(1,Math.ceil(Math.hypot(e.clientX-a.x,e.clientY-a.y)/4));
        G.paintArm={x:e.clientX,y:e.clientY};
        for(let i=1;i<=n;i++){
          const x=a.x+(e.clientX-a.x)*i/n,y=a.y+(e.clientY-a.y)*i/n,hit=brushHit(x,y);
          if(!hit||hit.blocked)continue;
          const c=G.me.c;
          if(c._fx?.fillJob)G.fx.finishFill(c);
          c.beginStroke(G.paint.luminous);G.paint.last=null;
          G.stroking=paintAt(x,y,true);G.paintArm=null;break;
        }
      }
      if (G.stroking) paintAt(e.clientX, e.clientY, false);
      else if (G.sizing) bus.emit('brush', { d: dx * 0.0006 });
      else if (G.zooming) zoomBy(Math.exp(dy*.006));
      else if (G.fly && (G.orbiting || G.mouse.down[0] || G.mouse.down[2] || locked)) { if(dx||dy) G.fly.mvp=null; G.fly.yaw -= dx * 0.004; G.fly.pitch = Math.max(-1.4, Math.min(1.4, G.fly.pitch - dy * 0.004)); }
      else if (G.orbiting || (locked && G.mode === 'play' && !G.paint.on)) {
        if(G.paint.on && G.paint.view!=null && (dx||dy)){
          G.paint.view=null;bus.emit('inspect',null);
        }
        G.cam.yaw -= dx * 0.006 * G.opts.sens; G.cam.pitch = Math.max(G.me && G.me.cling ? -1.25 : -0.25, Math.min(1.35, G.cam.pitch + dy * 0.005 * G.opts.sens * (G.opts.invertY?-1:1))); G.looked = true; }
    });
    canvas.addEventListener('wheel', function (e) {
      e.preventDefault();
      var pixels=e.deltaY*(e.deltaMode===1?16:e.deltaMode===2?G.vh:1);
      zoomBy(Math.exp(Math.max(-.28,Math.min(.28,pixels*.0014))));
    }, { passive: false });
  }
  function jump() {
    var m = G.me; if (m.cling || m.air || G.state.phase === 'reveal') return;
    var h = m.team === 'dog' ? RULES.dog.jumpHeight : m.spec.leg < 0.1 ? RULES.cat.jumpHeightShortLeg : RULES.cat.jumpHeight;
    m.vy = Math.sqrt(2 * 9.8 * h); m.air = true; if (m.team === 'cat' && m.c.pose === 'crouch') G.setPose('stand'); bus.emit('jump'); /* a pose survives jumping and climbing */
  }
  G.hudMouse=function(button,down) {
    if (G.mode!=='play' || !G.me || G.paint.on || G.state.phase==='reveal') return;
    if (G.fly) { if (down && button===0) spectateNext(); return; }
    if (G.me.team==='dog') {
      if (button===0 && down) shootPlayer();
      if (button===2 && down) { G.third=!G.third; bus.emit('third',{on:G.third}); }
    } else if (button===2) {
      if(down){G.viewLock=!G.viewLock;bus.emit('viewlock',{on:G.viewLock});}
    }
  };
  function shootPlayer() {
    var m = G.me; if (!m || m.team !== 'dog' || !['prep','seek'].includes(G.state.phase)) return;
    var o = V(), d = V(); camera.getWorldPosition(o); camera.getWorldDirection(d);
    if(G.third)o.set(m.x,m.y+m.eyeH,m.z);
    if(G.third||G.net){ d.set(Math.sin(m.yaw) * Math.cos(m.pitch), Math.sin(m.pitch), Math.cos(m.yaw) * Math.cos(m.pitch)); }
    if (fire(m, o, d)) { G.recoil = 1; G.punch = 1; }
  }
  /* 3: draw your own cat through objects (so you can see how you sit inside furniture) */
  G.setSeeThrough = function (on) {
    var me = G.me; if (!me || me.team !== 'cat') return; G.seeThrough = on;
    if (!on) me.fade=0;
    bus.emit('seethrough', { on: on });
  };
  // The house batches many unrelated objects per material. Composite the
  // player's skin over the blocker only inside its silhouette, keeping the
  // remainder opaque (including for albedo, picking and bot ID renders).
  function updateCover(me,dt) {
    const enabled=G.seeThrough && me.team==='cat' && !G.fly && !me.out &&
      !G.cam.free && G.state?.phase!=='reveal';
    let blocked=false;
    if (enabled) {
      const p=camera.position, c=me.c.center(tmp);
      // Sample along the contact plane and slightly away from the solid.
      if(me.cling){
        const {n,f}=me.cling;
        for(const t of [0,-.28*me.h,.28*me.h]){
          if(room.segSolid(p.x,p.y,p.z,c.x+n[0]*.05+f[0]*t,
            c.y+n[1]*.05+f[1]*t,c.z+n[2]*.05+f[2]*t,.01)<1){
            blocked=true;break;
          }
        }
      }else{
        blocked=room.segSolid(p.x,p.y,p.z,c.x,c.y,c.z,.035)<1;
        for(const dy of [.14,.86]){
          if(!blocked)blocked=room.segSolid(p.x,p.y,p.z,c.x,me.y+dy*me.h,c.z,.01)<1;
        }
      }
    }
    const target=blocked ? (G.paint.on ? .55 : .78) : 0;
    me.fade=enabled ? target+((me.fade||0)-target)*Math.exp(-dt*14) : 0;
    if (me.fade<.005) me.fade=0;
    if (!me.ghost && me.fade) {
      function overlay(mat,order) {
        const mesh=new THREE.SkinnedMesh(me.c.skin.geometry,mat);
        mesh.bind(me.c.skin.skeleton,new THREE.Matrix4());
        mesh.frustumCulled=false; mesh.renderOrder=order; mesh.layers.set(1);
        me.c.root.add(mesh); return mesh;
      }
      const edge=hullMat(0x7beaff); edge.transparent=true;
      me.edge=overlay(edge,49);
      me.ghost=overlay(new THREE.MeshBasicMaterial({map:me.c.mat.map,transparent:true,depthTest:false,depthWrite:false}),50);
    }
    if (me.ghost) {
      me.ghost.visible=me.fade>0; me.edge.visible=me.ghost.visible && !G.paint.on;
      me.ghost.material.opacity=me.fade; me.edge.material.opacity=me.fade*.46;
    }
  }
  /* 4: follow the next player while spectating, 5: back to the free camera */
  function spectateNext() { var list = G.ents.filter(function (e) { return e.c.root.visible && !e.out; }); if (!list.length) return; var i = list.indexOf(G.follow); G.follow = list[(i + 1) % list.length]; bus.emit('follow', { name: G.follow.name }); }

  /* ------------------------------------------------------------------ update */
  var errBox = null, errSeen = {};
  function frameError(err) { // GDD: errors never freeze the game; the corner note lets players screenshot and report it
    var msg = String(err && err.stack || err).split('\n').slice(0, 3).join(' | '); G.errors = (G.errors || 0) + 1; G.lastError = msg;
    if (errSeen[msg]) return; errSeen[msg] = 1; console.error(err);
    if (!errBox) { errBox = document.createElement('div'); errBox.id = 'errnote'; errBox.style.cssText = 'position:fixed;left:8px;bottom:8px;max-width:46vw;z-index:99;background:rgba(120,20,20,.85);color:#fff;font:12px/1.35 monospace;padding:6px 9px;border-radius:6px;pointer-events:none;white-space:pre-wrap'; document.body.appendChild(errBox); }
    errBox.textContent = SG.i18n.t('frameError')+'\n' + msg.slice(0, 400);
  }
  function update(dt) {
    if(G.menuOpen && !G.net)return;
    if(G.posterTime>0){
      G.posterTime-=dt;
      if(G.posterTime<1e-8) closePoster();
      return;
    }
    if(G.hitstop>0) {
      var pause=Math.min(dt,G.hitstop); G.hitstop-=pause; dt-=pause;
      if(dt<=0) return;
    }
    if(G.pendingReveal) {
      stepBalls(dt); stepConfetti(dt); stepFlight(dt); updateCamera(dt);
      if(!G.ents.concat(G.decoys).some(function(e){return e.flight;})) {
        var reveal=G.pendingReveal; G.pendingReveal=null; onEvent(reveal);
      }
      return;
    }
    G.time += dt; G.simT += dt;
    var vx0 = room.vac.x, vz0 = room.vac.z;
    room.update(G.simT,G.me,G.state?.left);
    var vdx = room.vac.x - vx0, vdz = room.vac.z - vz0;
    var st = G.state, me = G.me, k = G.keys;
    if (G.mode === 'play' && st) {
      if (G.lobby) { var Lb = G.lobby; if(Lb.autoAt!=null&&G.simT>=Lb.autoAt){
          G.launchParty();if(!G.lobby)return;
        }
        if(!G.net&&!G.paint.on&&Lb.t!=null)Lb.t-=dt;
         Lb.on = !!me && !me.cling && Math.hypot(me.x - Lb.x, me.z - Lb.z) < Lb.r;
        if(lobbyMat.userData.on!==Lb.on){drawLottery(Lb.on);bus.emit('lotteryPad');}
        if (!G.net && Lb.t!=null && Lb.t <= 0) { const side=soloLobbySide(); bus.emit('lottery', { side }); G.start(side); return; } }
      if(G.net?.host&&st.phase==='reveal'&&G.returnAt<=G.simT&&st.battle?.half!==1){
        G.returnAt=Infinity;G.nextLobby();
      }
      if (!G.net && st.phase !== 'lobby') { var mode0 = G.mode; dispatch({ type: 'tick', dt: dt }); if (me!==G.me || !G.state || G.mode !== mode0 || (G.state.phase === 'lobby' && st.phase !== 'lobby')) return; st = G.state; } // the round ended inside this tick (reveal -> lobby clears the state): stop here, the next frame starts clean. (Core.apply always returns a fresh copy, so compare the phase, not the object)
      var dcd = 0, dfree = false; G.decoySlots.forEach(function (sl) { sl.cd = Math.max(0, sl.cd - dt); if (!sl.e) { dcd = dfree ? Math.min(dcd, sl.cd) : sl.cd; dfree = true; } }); G.decoyCd = dcd; // shortest wait among the empty slots (0 when both clones are out)
      if (me && !me.out && st.phase !== 'reveal' && !G.fly) {
        var f = (k.w || k.ArrowUp ? 1 : 0) - (k.s || k.ArrowDown ? 1 : 0), s = (k.d ? 1 : 0) - (k.a ? 1 : 0);
        if (me.team === 'cat' && !st.players.you.hunter) {
          if (k.r && !G.paint.on) { rotatePose(me,-s*dt*1.45); f=s=0; }
          var cy = G.cam.yaw, mvx = -Math.sin(cy) * f + Math.cos(cy) * s, mvz = -Math.cos(cy) * f - Math.sin(cy) * s, l = Math.hypot(mvx, mvz), px = me.x, pz = me.z;
          if (!me.cling && !G.paint.on && l <= 0.01 && (me.c.pose === 'crouch') !== !!(k.c || k.Control) && (me.c.pose === 'crouch' || me.c.pose === 'stand')) me.c.setPose(me.c.pose === 'crouch' ? 'stand' : 'crouch');
          const gesture = mobileGesture(me.c);
          const posed = !gesture && me.c.pose !== 'stand' && me.c.pose !== 'crouch';
          const crouch = !posed && !gesture && (k.c || k.Control);
          const turning = G.mouse.down[0] && !G.paint.on && !G.orbitDrag && (k.a || k.d) && !f;
          const forced = G.simT < me.kickUntil || me.spring;
          const pace = RULES.cat.walkSpeed;
          G.looked = false;
          if (forced) { moveEnt(me,me.velx*dt,me.velz*dt,dt); }
          else if (me.cling) { if (!G.paint.on) clingMove(me, f, s, dt);
            if (me.cling && !me.speed && G.looked && !G.viewLock && !G.paint.on) { // idle on a surface: the head follows where the camera looks, right mouse locks it
              var cn = me.cling.n, cp = G.cam.pitch, fx = -Math.sin(cy) * Math.cos(cp), fy = -Math.sin(cp), fz = -Math.cos(cy) * Math.cos(cp), dn = fx * cn[0] + fy * cn[1] + fz * cn[2]; fx -= cn[0] * dn; fy -= cn[1] * dn; fz -= cn[2] * dn; var fl = Math.hypot(fx, fy, fz); if (fl > 0.3) me.cling.f = [fx / fl, fy / fl, fz / fl]; } }
          else if (turning) { me.yaw += ((k.a ? 1 : 0) - (k.d ? 1 : 0)) * dt * 3.2; me.velx = me.velz = 0; } // hold left mouse + A/D: turn the body on the spot
          else if (l > 0.01 || Math.hypot(me.velx || 0, me.velz || 0) > 0.05) {
            if (l > 0.01) { mvx /= l; mvz /= l; } else { mvx = mvz = 0; }
            var sp = posed ? (k.Alt ? RULES.cat.nudgeSpeed : RULES.cat.posedSpeed) : crouch ? RULES.cat.crouchSpeed : pace;
            // velocity eases toward the wanted velocity: quick start, a short skid when you let go
            var ka = 1 - Math.exp(-dt * (posed ? (l>.01 ? 13 : 24) : l > 0.01 ? RULES.cat.accel : RULES.cat.decel)); me.velx = (me.velx || 0) + (mvx * sp - (me.velx || 0)) * ka; me.velz = (me.velz || 0) + (mvz * sp - (me.velz || 0)) * ka;
            var vl = Math.hypot(me.velx, me.velz); if (l <= 0.01 && vl < (posed ? .05 : .25)) { me.velx = me.velz = 0; vl = 0; } sp = vl; if (vl > 1e-4) { mvx = me.velx / vl; mvz = me.velz / vl; }
            if (l > 0.01 && !posed && !gesture && me.c.pose !== (crouch ? 'crouch' : 'stand')) { me.c.setPose(crouch ? 'crouch' : 'stand'); bus.emit('pose', { pose: 'stand' }); }
            me.hitWallX = me.hitWallZ = 0; me.hitPlat = null; var wx0 = me.x, wz0 = me.z; moveEnt(me, mvx * sp * dt, mvz * sp * dt, dt); if (posed && (me.x !== wx0 || me.z !== wz0) && tooDeep(me, me.x - wx0, 0, me.z - wz0)) { me.x = wx0; me.z = wz0; me.velx = me.velz = 0; me.hitWallX = me.hitWallZ = 1; } if (me.hitWallX) me.velx = 0; if (me.hitWallZ) me.velz = 0; if (!posed && !G.viewLock && !G.mouse.down[2] && l > 0.01) me.yaw = turn(me.yaw, Math.atan2(mvx, mvz), dt * 14);
            if (me.air && me.hitPlat && me.hitPlat !== true && me.y - room.groundAt(me.x, me.z, me.y + 0.1, 0) > 0.2) tryAttach(me, me.hitWallX || 0, me.hitWallX ? 0 : me.hitWallZ, [[me.hitWallX ? 0 : 2, (me.hitWallX || me.hitWallZ) > 0 ? 1 : -1]]); // jumping at anything tall sticks to it
            if (G.guide === 0 && (G.moved = (G.moved || 0) + sp * dt) > 1.5) setGuide(1);
          }
          if (me.air && me.vy > 0 && !me.cling) tryAttach(me, 0, 0, [[1, 1]]); // also on a stationary jump
          me.speed = Math.hypot(me.x - px, me.z - pz) / Math.max(dt, 1e-4);
          stuckWatch(me, l > 0.01 && !me.cling, dt);
          if (me.onVac && me.speed < 0.05) { me.x += vdx; me.z += vdz; } // riding the robot vacuum counts as standing still
        } else if(G.paint.on){
          if(me.air)moveEnt(me,0,0,dt);
        } else {
          if(st.phase==='prep'&&!me.air&&!me.cling&&room.prepPlay.bounce(me,G.simT)){
            me.vy=Math.sqrt(2*9.8*2.45);me.air=true;bus.emit('jump');
          }
          var yw = me.yaw; if (k.ArrowLeft) me.yaw += dt * 1.9; if (k.ArrowRight) me.yaw -= dt * 1.9;
          var dcr = k.Control || k.c; me.crouch = !!dcr; me.c.setPose(dcr?'crouch':'stand'); me.rearT = !dcr && (k.e || me.pitch>.48) ? 1 : 0;
          if (G.simT<me.kickUntil || me.spring) { moveEnt(me,me.velx*dt,me.velz*dt,dt); }
          else if (me.cling) { var cy0 = G.cam.yaw; G.cam.yaw = me.yaw + Math.PI; clingMove(me, f, s, dt); G.cam.yaw = cy0; }
          else if (st.phase === 'prep'||st.phase === 'seek') {
            me.hitWallX = me.hitWallZ = 0; me.hitPlat = null;
            const mx = Math.sin(yw) * f - Math.cos(yw) * s, mz = Math.cos(yw) * f + Math.sin(yw) * s, pl = Math.hypot(mx, mz);
            const sp2 = RULES.dog.speed * (dcr ? RULES.dog.crouchSpeed : 1);
            var qx = me.x, qz = me.z, dka = 1 - Math.exp(-dt * (pl > 0.01 ? RULES.cat.accel : RULES.cat.decel)); me.velx = (me.velx || 0) + ((pl > 0.01 ? mx / pl * sp2 : 0) - (me.velx || 0)) * dka; me.velz = (me.velz || 0) + ((pl > 0.01 ? mz / pl * sp2 : 0) - (me.velz || 0)) * dka; if (pl <= 0.01 && Math.hypot(me.velx, me.velz) < 0.2) me.velx = me.velz = 0; /* the dog eases into and out of its speed like the cat does: no instant starts, stops or reversals */ if (me.velx || me.velz) moveEnt(me, me.velx * dt, me.velz * dt, dt); if (me.hitWallX) me.velx = 0; if (me.hitWallZ) me.velz = 0; me.speed = Math.hypot(me.x - qx, me.z - qz) / Math.max(dt, 1e-4); stuckWatch(me, pl > 0.01, dt);
            if (me.air && pl>.01 && me.y-room.groundAt(me.x,me.z,me.y+.1,0)>.2) {
              // Animated ears can stop at the outer fence before the capsule hits.
              const axis=Math.abs(mx)>Math.abs(mz)?0:2;
              tryAttach(me,mx,mz,[[axis,Math.sign(axis?mz:mx)]]);
            }
            if (me.air && me.vy > 0 && !me.cling) tryAttach(me, 0, 0, [[1, 1]]); }
          // the player dog also feeds the 見落とし score: pixels of each cat actually visible on this dog's screen
          G.ovT = (G.ovT || 0) - dt; if (!G.net && G.ovT <= 0 && st.phase === 'seek') { G.ovT = RULES.overlooked.tickEverySec; overlookTick(me, G.third ? dogCam(me) : camera); }
        }
      }
      if(me && !me.air && !me.cling && !me.out && !G.fly && me.speed>.22 && st.phase!=='reveal'){
        var dog=me.team==='dog';
        me.stride=(me.stride||0)+me.speed*dt;
        if(me.stride>(dog?.84:.54) && G.simT>=(me.nextStep||0)){
          me.stride=0; me.nextStep=G.simT+(dog?.205:.15);
          me.alternate=!me.alternate;
          bus.emit(dog?'dogStep':'catStep',{pitch:me.alternate?1.06:.96});
        }
      }
      if(!G.net){schedulePatrol(dt);
      G.ents.forEach(function (e) { if (e.bot && e.team === 'dog') botDog(e, dt); }); botRelocate(dt);}
      roundExtras(dt);
    }
    // physics + animation for everyone
    G.ents.forEach(function (e) { if (e.team !== 'dog' || e.eyeLo == null) return; e.rear += ((e.rearT || 0) - e.rear) * Math.min(1, dt * 9); if (Math.abs(e.rear - (e.rearT || 0)) < 0.004) e.rear = e.rearT || 0; e.c.rearUp = e.rear; var eh = e.eyeLo + (e.eyeHi - e.eyeLo) * e.rear; e.eyeH0 = eh; e.eyeH += ((e.crouch ? RULES.dog.crouchEye : eh) - e.eyeH) * Math.min(1, dt * 14); });
    var bumpers = [];
    for (var i = 0; i < G.ents.length; i++) {
      var e = G.ents[i];
      if(e.flight || e.gone) continue;
      if (G.net&&e!==me&&e.netTarget&&st.phase!=='reveal') interpolate(e,dt);
      if ((!G.net||e===me) && G.mode === 'play' && st.phase!=='reveal') { physEnt(e, dt); if (!e.out && !G.noContain) containment(e); }
      var staticPose = e.team === 'cat' && e.c.pose !== 'stand' && e.c.pose !== 'crouch' && !mobileGesture(e.c);
      e.c.speed = staticPose ? 0 : e.speed || 0; e.c.air = e.air ? 1 : 0;
      var dy = e.yaw - (e.pyaw == null ? e.yaw : e.pyaw); while (dy > Math.PI) dy -= 2 * Math.PI; while (dy < -Math.PI) dy += 2 * Math.PI; e.c.turn = dt > 0 ? dy / dt : 0; e.pyaw = e.yaw;
      // GDD hider-cat: a posed cat is perfectly still for everyone but its owner
      if (e.team === 'cat') {
        e.c.skin.receiveShadow = true;
        const normal = e.c.flatN.value;
        if (e.cling) normal.fromArray(e.cling.n);
        else {
          normal.set(0,1,0);
          // Use the nearest vertical backing plane when standing beside a wall.
          let gap = e.rad+.12;
          for (const p of room.platforms) {
            if (p.wall || p.noClimb || p.y1 <= e.y || p.y0 >= e.y+e.h) continue;
            const dx = e.x - Math.max(p.x0,Math.min(p.x1,e.x));
            const dz = e.z - Math.max(p.z0,Math.min(p.z1,e.z));
            const d = Math.abs(dx)+Math.abs(dz);
            if (d > 0 && d < gap) { normal.set(dx,0,dz).normalize(); gap=d; }
          }
        }
      }
      if(e===me&&e.team==='dog')e.c.frozen=G.paint.on;
      if (e === me && e.team === 'cat') e.c.frozen = (staticPose || (mobileGesture(e.c) && !e.speed) || (G.paint.on && !(e.speed > 0.05) && !e.air)) || !!e.out; /* and it holds still under the brush */ /* your own posed body is perfectly still too */
      if (e.team === 'cat' && e !== me) { e.c.frozen = (e.c.pose !== 'stand' && !e.walk) || !!e.out || (G.state && G.state.mode === 'double' && G.state.phase === 'seek'); e.c.faceSkin.visible = false; } // a posed cat shows no eyes, nose or whiskers to anyone else
      if(e.contact)e.contact.visible=G.mode==='play'&&st.phase!=='reveal'&&G.opts.shadows&&!e.out&&!e.air&&!e.cling&&!e.ryOff&&e.c.speed>.05;
      place(e);
      e.c.update(dt, rnd);
      // Low poses fit underneath an open table. Do not grow back into the top.
      if(e.standH && !e.cling) {
        var low=staticPose || e.c.pose==='crouch';
        e.h=low?e.c.measure().size[1]:e.standH;
        e.rad=e.standR; // Crouching changes headroom, never wall clearance.
        if(e===me && !e.out && !e.slide && st?.phase!=='reveal' && !G.noContain){
          if(!validAnchor(e,e.x,e.y,e.z))containment(e);
          if(!e.air&&!e.ryOff && (e.checkedPose!==e.c.pose || e.checkedAmount!==e.c.poseAmount ||
             Math.abs(e.yaw-(e.checkedYaw??Infinity))>.12)){
            e.checkedPose=e.c.pose;e.checkedAmount=e.c.poseAmount;e.checkedYaw=e.yaw;
            place(e);
            if(embedRatio(e)>.001)depenetrate(e);
          }
        }
        e.halfLen=e.rad;
      }
      if ((!G.net||e===me) && G.mode === 'play' && !e.out && !G.noContain) fitSkin(e);
      if (!e.out && (e.speed > 0.05 || e.air)) bumpers.push({ x: e.x, y: e.y, z: e.z, r: e.team === 'dog' ? 0.3 : RULES.cat.bumpRadius, speed: e.speed || 0 });
    }
    G.decoys.forEach(function (d) { if (!d.flight && d.c.root.visible) { d.c.update(dt, rnd); fitSkin(d); } });
    if (room.vac.active) bumpers.push({ x: room.vac.x, y: 0, z: room.vac.z, r: 0.2, speed: 0.4 });
    room.stepTriggers(dt, G.ents.filter(function (e) { return !e.fp || true; }));
    room.stepProps(dt, bumpers, function (kp, landed) { bus.emit('bump', { type: kp.type, landed: !!landed, x: kp.x, z: kp.z }); if (!landed && !kp.shot && G.settings.knockNoise) dogsOf().forEach(function (d) { if (d.ai && !d.ai.heard && Math.hypot(d.x - kp.x, d.z - kp.z) < 6) { d.ai.heard = [kp.x, kp.z]; d.ai.heardT = 0; } }); });
    if (!G.net && G.mode === 'play' && st && st.phase === 'reveal' && G.likeT != null) { G.likeT -= dt; if (G.likeT <= 0) { G.likeT = 1.2 + rnd() * 2.5; var bl = G.ents.filter(function (e) { return e.bot && !e.likedOnce && !e.decoyOf; }), cl = cats().filter(function (c) { return c.c.root.visible; }); if (bl.length && cl.length > 1) { var bb = bl[Math.floor(rnd() * bl.length)], best = cl.filter(function (c) { return c !== bb && c.id !== bb.pid; }).sort(function (a, b2) { return ((st.players[b2.id] || {}).score || 0) - ((st.players[a.id] || {}).score || 0); }); bb.likedOnce = true; if (best.length) giveLike(best[Math.floor(rnd() * Math.min(3, best.length))].id, bb.id); } else G.likeT = null; } }
    if (G.mode === 'play' && st && st.phase === 'reveal') { var fl = 0.5 + 0.5 * Math.sin(G.time * 7); G.ents.forEach(function (e) { if (e.team === 'cat' && e.found != null) e.c.glow.value.setRGB(e.found ? 0.02 : 0.85, e.found ? 0.22 : 0.05, e.found ? 0.95 : 0.03).multiplyScalar(0.25 + 0.75 * fl); }); G.ents.concat(G.decoys).forEach(function (e) { if (e.shell) e.shell.material.opacity = 0.25 + 0.5 * fl; }); }
    stepBalls(dt); stepConfetti(dt); stepFlight(dt);
    updateCamera(dt);
    if (G.me && G.mode==='play') updateCover(G.me,dt);
    paintFrame(dt);
    if (G.mode === 'play' && st) bus.emit('frame', { left: st.left, phase: st.phase, dt:dt });
  }
  function stuckWatch(e,pushing,dt){
    if(!pushing||e.speed>=.08||e.air||e.cling||G.unstuckOff){e.stuckT=0;return;}
    e.stuckT=(e.stuckT||0)+dt;
    if(e.stuckT<.45)return;
    e.stuckT=0;
    if(pushOut(e.x,e.z,(e.halfLen||e.rad)-.0002,e.y+e.step,e.y+e.h,_po))unstick(e);
  }
  /* per-frame paint feel: brush cursor on the body, droplets, fill wipe, "white left" */
  function paintFrame(dt) {
    var me = G.me, fx = G.fx; if (!fx) return;
    var on = G.mode === 'play' && me && G.paint.on && !me.out && !G.fly;
    fx.update(dt,me?.c||null);
    fx.hi += ((on && G.keys.h ? 1 : 0) - fx.hi) * Math.min(1, dt * 14);
    var cu = fx.cur; cu.on = false; if (!on) { if (G.cur3d) { G.cur3d = false; bus.emit('cursor3d', { on: false }); } return; }
    if (!me.c._fx) fx.attach(me.c);
    var P = G.paint;
    if (G.stroking && !P.pattern && SP.last && SP.hold < 0.42 && (SP.hold += dt) >= 0.42) {
      var held = brushHit(G.mouse.x, G.mouse.y);
      if (held && !held.blocked) G.fx.flow(me.c, held, P, true);
    }
    if (G.stroking && !P.pattern && SP.last) { cu.on = true; cu.pos.copy(SP.last); }
    else if (!G.orbiting && !G.zooming) { var hit = brushHit(G.mouse.x, G.mouse.y); if (hit && !hit.blocked) { cu.on = true; cu.pos.copy(hit.point); } }
    if(G.keys[' ']||P.tool==='pick')cu.on=false;
    cu.c = me.c; cu.cam = camera; cu.r = P.size*(P.stamp?2.45:1); cu.hard = P.hard ? RULES.paint.hardnessHard : RULES.paint.hardnessSoft; cu.rgb = P.rgb; cu.dot = !(G.keys[' '] || P.tool === 'pick');
    // Screen diameter at the hit plane; use the subject's depth in empty space.
    var depth=-tmp.copy(cu.on ? cu.pos : me.c.center(tmp2)).applyMatrix4(camera.matrixWorldInverse).z;
    P.diameter=G.vh*cu.r/(Math.tan(camera.fov*Math.PI/360)*Math.max(.03,depth));
    if (cu.on !== !!G.cur3d) { G.cur3d = cu.on; bus.emit('cursor3d', { on: cu.on }); }
    if(me.team==='dog')return;
    G.wlT = (G.wlT || 0) - dt; if (G.wlT <= 0) { G.wlT = 0.1; var pct = fx.whiteLeft(me.c); if (pct !== G.whiteLeft) { G.whiteLeft = pct; bus.emit('whiteLeft', { pct: pct }); milestone(pct); } }
  }
  /* forced meow, suspicion meter, buried-too-deep warning, torch */
  var torch = null;
  function roundExtras(dt) {
    var st = G.state, me = G.me, S = G.settings; if (!st) return;
    if(!G.net && st.phase==='seek' && me.team==='dog' && st.mode!=='double' && (G.tauntT-=dt)<=0) {
      var alive=cats().filter(function(e){return e.bot && !e.out && e.c.root.visible;});
      var cat=alive[Math.floor(rnd()*alive.length)];
      if(cat) {
        meowFrom(cat,false,true);
        bus.emit('say',{id:cat.id,text:rnd()<.5?SG.i18n.t('meow1'):SG.i18n.t('meow2')});
      }
      G.quietTime=0; G.tauntT=10+rnd()*6;
    }
    if (!G.net && st.phase === 'seek' && S.forcedMeow) { G.meowT -= dt; if (G.meowT <= 0) { G.meowT = S.meowEvery; cats().forEach(function (c) { if (!c.out && !c.decoyOf && c.c.root.visible) meowFrom(c, true); }); } }
    if (me && me.team === 'cat' && st.phase === 'seek') { var v = 0, seen = false; dogsOf().forEach(function (d) { if (!d.ai) return; v = Math.max(v, d.ai.sus.you || 0); G.decoys.forEach(function (q) { v = Math.max(v, d.ai.sus[q.id] || 0); }); seen = seen || d.ai.seenMe; }); G.susT = (G.susT || 0) - dt; if (G.susT <= 0) { G.susT = 0.25; bus.emit('suspicion', { v: v, seen: seen }); } }
    if (me && me.team === 'cat' && !me.out && st.phase === 'seek') { // how close to being found: drives heartbeat + vignette (feedback only)
      var dz = 0, aim = false;
      dogsOf().forEach(function (d) {
        var dist = Math.hypot(d.x - me.x, d.z - me.z), ang = Math.atan2(me.x - d.x, me.z - d.z) - d.yaw; while (ang > Math.PI) ang -= 2 * Math.PI; while (ang < -Math.PI) ang += 2 * Math.PI;
        var facing = Math.abs(ang) < 0.7 ? 1 : 0.45, v = Math.max(0, 1 - dist / 6.5) * facing; if (d.ai && (d.ai.mode === 'stare' || d.ai.mode === 'aim') && (d.ai.target === me || (d.ai.target && d.ai.target.decoyOf === 'you'))) { v = Math.max(v, 0.85); aim = true; }
        if (d.ai) v = Math.max(v, d.ai.sus.you || 0); dz = Math.max(dz, v);
        if (dist < RULES.feel.nearMissDogM && !aim) d.nearMe = true; else if (d.nearMe && dist > RULES.feel.nearMissDogM + 0.8) { d.nearMe = false; if (!me.out) bus.emit('nearmiss', { kind: 'dog' }); }
      });
      G.dangerT = (G.dangerT || 0) - dt; if (G.dangerT <= 0) { G.dangerT = 0.2; bus.emit('danger', { v: Math.min(1, dz), aim: aim }); }
    }
    if (st.phase === 'seek') cats().forEach(function (c) { // bots have small tells with long random gaps (bots only)
      if (!c.bot || c.out || c.decoyOf || !c.c.root.visible || st.mode === 'double') return;
      if (c.fidT == null) c.fidT = RULES.feel.fidgetMinSec + rnd() * (RULES.feel.fidgetMaxSec - RULES.feel.fidgetMinSec);
      c.fidT -= dt; if (c.fidT <= 0) { c.fidT = RULES.feel.fidgetMinSec + rnd() * (RULES.feel.fidgetMaxSec - RULES.feel.fidgetMinSec); c.c.fidget = 0.7; bus.emit('fidget', { id: c.id, x: c.x, z: c.z, d: me ? Math.hypot(c.x - me.x, c.z - me.z) : 99, sneeze: rnd() < 0.35 }); }
      if (me && me.team === 'dog' && me.speed > 1 && Math.hypot(c.x - me.x, c.z - me.z) < 1.4 && !(c.gigT > 0)) { c.gigT = 14; bus.emit('giggle', { id: c.id }); }
      if (c.gigT > 0) c.gigT -= dt;
    });
    // a cat pushed too far into an object gets a warning, then is exposed (GDD round-flow, edge cases)
    if (me && me.team === 'cat' && !me.out && st.phase !== 'reveal') {
      G.embedC = (G.embedC || 0) - dt;
      if (G.embedC <= 0) { G.embedC = 0.12; var was = me.embed; me.embedR = embedRatio(me); if (me.embedR > 0.001 && !me.out && !me.ryOff && depenetrate(me)) me.embedR = embedRatio(me); me.embed = me.embedR > (RULES.cat.embedMax || 1 / 3); if (me.embed && !was) { if (!me.exposed) me.c.glow.value.setRGB(0.9, 0.08, 0.04); bus.emit('embed', { state: 'warn' }); } if (!me.embed && was) { me.exposed = false; me.c.glow.value.setRGB(0, 0, 0); bus.emit('embed', { state: 'ok' }); } } // owner 2026-11-26: more than a third in -> red at once
      if (me.embed) { G.embedT += dt; if (G.embedT > RULES.cat.embedSec && !me.exposed) { me.exposed = true; me.c.glow.value.setRGB(0.9, 0.45, 0.05); bus.emit('embed', { state: 'exposed' }); } } else G.embedT = 0;
    }
    // torch for the leading dog at night
    if (!torch) { torch = new THREE.SpotLight(0xfff0d0, 0, 10, 0.42, 0.55, 1.5); torch.layers.set(1); torch.target.layers.set(1); scene.add(torch, torch.target); G.torch = torch; }
    var lead = me && me.team === 'dog' ? me : dogsOf()[0];
    torch.intensity = S.night && lead && st.phase !== 'prep' ? 46 : 0;
    if (lead) { var dy = Math.sin(lead.pitch || 0), dc = Math.cos(lead.pitch || 0); torch.position.set(lead.x, lead.y + lead.eyeH, lead.z); torch.target.position.set(lead.x + Math.sin(lead.yaw) * dc * 3, lead.y + lead.eyeH + dy * 3 - 0.2, lead.z + Math.cos(lead.yaw) * dc * 3); }
  }
  /* owner 2026-11-26: at most a third of the body may go into a wall or an object. For every solid that the posed body's own vertices
     touch, how far would the body have to move out of it along the cheapest axis, as a share of the body's size on that axis?
     A pillar or a shelf cutting right through the body counts as deep (about half), a body leaning into a wall as its depth. */
  var _ep = [];
  function embedRatio(e, dx, dy, dz) {
    var c = e.c, PV = c.PV, nv = c.bp && c.bp.nv; if (!PV || !nv) return 0;
    c.root.updateMatrixWorld(true); var m = c.root.matrixWorld.elements, po = c.pivot.position, sc = 1, st = Math.max(1, Math.floor(nv / 360)), k = 0, i;
    var mn0 = 1e9, mn1 = 1e9, mn2 = 1e9, mx0 = -1e9, mx1 = -1e9, mx2 = -1e9; dx = dx || 0; dy = dy || 0; dz = dz || 0;
    for (i = 0; i < nv; i += st) { var lx = (PV[i * 3] + po.x) * sc, ly = (PV[i * 3 + 1] + po.y) * sc, lz = (PV[i * 3 + 2] + po.z) * sc;
      var x = m[0] * lx + m[4] * ly + m[8] * lz + m[12] + dx, y = m[1] * lx + m[5] * ly + m[9] * lz + m[13] + dy, z = m[2] * lx + m[6] * ly + m[10] * lz + m[14] + dz;
      _ep[k++] = x; _ep[k++] = y; _ep[k++] = z; if (x < mn0) mn0 = x; if (x > mx0) mx0 = x; if (y < mn1) mn1 = y; if (y > mx1) mx1 = y; if (z < mn2) mn2 = z; if (z > mx2) mx2 = z; }
    var sx = Math.max(0.05, mx0 - mn0), sy = Math.max(0.05, mx1 - mn1), sz = Math.max(0.05, mx2 - mn2), P = room.platforms, best = 0, eps = 0.004;
    for (var j = 0; j < P.length; j++) { var p = P[j]; if (p.x1 <= mn0 || p.x0 >= mx0 || p.y1 <= mn1 || p.y0 >= mx1 || p.z1 <= mn2 || p.z0 >= mx2) continue;
      var hit = 0; for (i = 0; i < k && hit < 2; i += 3) if (_ep[i] > p.x0 + eps && _ep[i] < p.x1 - eps && _ep[i + 1] > p.y0 + eps && _ep[i + 1] < p.y1 - eps && _ep[i + 2] > p.z0 + eps && _ep[i + 2] < p.z1 - eps) hit++;
      if (hit < 2) continue;
      var r = Math.min(Math.min(mx0 - p.x0, p.x1 - mn0) / sx, Math.min(mx1 - p.y0, p.y1 - mn1) / sy, Math.min(mx2 - p.z0, p.z1 - mn2) / sz); if (r > best) best = r; }
    return best;
  }
  G.embedRatio = embedRatio;
  /* owner 2026-11-26: a pose (or anything else) that leaves the body sunk into a wall or object pushes the body out to the nearest
     place where it fits, instead of leaving it there. Only when nothing within half a metre fits does the red warning stay. */
  function depenetrate(e) { var lim = 0.001, n = e.cling && e.cling.n, D = [];
    for (var a = 0; a < 8; a++) { var ang = a * Math.PI / 4, x = Math.cos(ang), z = Math.sin(ang), y = 0;
      if (n) { var dn = x * n[0] + z * n[2]; x -= n[0] * dn; z -= n[2] * dn; if (n[1] !== 0) { y = 0; } else { y = Math.sin(ang); x = Math.cos(ang) * -n[2]; z = Math.cos(ang) * n[0]; } } // on a surface: slide along it only
      var l = Math.hypot(x, y, z); if (l > 1e-3) D.push([x / l, y / l, z / l]); }
    if (!n && !validAnchor(e,e.x,e.y,e.z) && fitFeet(e)) { place(e); if(embedRatio(e)<=lim)return true; }
    for (var d = 0.04; d <= 0.5; d += 0.04) for (var i = 0; i < D.length; i++) { var o = D[i]; var tx=e.x+o[0]*d, ty=e.y+o[1]*d, tz=e.z+o[2]*d;
      var start=e.c.center(V());
      if (validAnchor(e,tx,ty,tz) && room.segWalls(start.x,start.y,start.z,start.x+o[0]*d,start.y+o[1]*d,start.z+o[2]*d)===1 &&
          embedRatio(e,o[0]*d,o[1]*d,o[2]*d)<=lim) { e.x += o[0] * d; e.y += o[1] * d; e.z += o[2] * d; place(e); return true; } }
    return false; }
  /* would moving the body by (dx, dy, dz) push it deeper than allowed? (moving out, or moving while already that deep but not deeper, is fine) */
  function tooDeep(e, dx, dy, dz) { var lim = .035, /* stop a little short of the line so the limbs settling into a pose do not tip it over */ r1 = embedRatio(e, dx, dy, dz); if (r1 <= lim) return false; return r1 > embedRatio(e, 0, 0, 0) + 0.005; }
  function embedDepth(e) { // how deep the body centre sits inside any solid
    var c = e.c.center(tmp2), best = 0, P = room.platforms;
    for (var i = 0; i < P.length; i++) { var p = P[i]; if (c.x <= p.x0 || c.x >= p.x1 || c.z <= p.z0 || c.z >= p.z1 || c.y <= p.y0 || c.y >= p.y1) continue; var d = Math.min(c.x - p.x0, p.x1 - c.x, c.z - p.z0, p.z1 - c.z, p.y1 - c.y); if (d > best) best = d; }
    return best;
  }
  G.embedDepth = embedDepth;
  /* ---- climb and stick: every solid is an axis-aligned box, so every surface is one of six directions.
     While stuck, e.x/y/z is the contact point on the surface and e.cling = { n: surface normal, f: where the head points }.
     Nothing moves unless a key is held: no stamina, no sliding. */
  var FLOOR = { floor: true };
  function solidAt(x, y, z) { if (y < room.base(x, z)) return FLOOR; var P = room.platforms; for (var i = 0; i < P.length; i++) { var p = P[i]; if (x > p.x0 && x < p.x1 && z > p.z0 && z < p.z1 && y > p.y0 && y < p.y1) return p; } return null; }
  /* does the segment a -> b (stopping `back` short of b) pass through any solid box? */
  function segSolid(a, b, back) {
    var dx = b.x - a.x, dy = b.y - a.y, dz = b.z - a.z, L = Math.sqrt(dx * dx + dy * dy + dz * dz), tmax = Math.max(0, 1 - back / Math.max(L, 1e-6)), P = room.platforms;
    for (var i = 0; i < P.length; i++) { var p = P[i], t0 = 0, t1 = tmax, lo, hi, o, d, k, ok = true;
      for (k = 0; k < 3 && ok; k++) { o = k === 0 ? a.x : k === 1 ? a.y : a.z; d = k === 0 ? dx : k === 1 ? dy : dz; lo = pLo(p, k); hi = pHi(p, k);
        if (Math.abs(d) < 1e-9) { if (o < lo || o > hi) ok = false; } else { var u0 = (lo - o) / d, u1 = (hi - o) / d; if (u0 > u1) { var sw = u0; u0 = u1; u1 = sw; } if (u0 > t0) t0 = u0; if (u1 < t1) t1 = u1; if (t0 > t1) ok = false; } }
      if (ok) return p; }
    return null;
  }
  G.segSolid = segSolid;
  function pLo(p, a) { return a === 0 ? p.x0 : a === 1 ? p.y0 : p.z0; }
  function pHi(p, a) { return a === 0 ? p.x1 : a === 1 ? p.y1 : p.z1; }
  G.solidAt = solidAt;
  function tryAttach(e, dx, dz, only) {
    if (e.slide || G.simT<e.noClingUntil || e.spring || e.cling || e.bot && e.team === 'dog') return false; // hunters climb too (original); bot dogs stay on the floor
    var rad = e.rad, sx = e.x, sy = e.y, sz = e.z, c = [e.x, e.y + rad, e.z], reach = rad + 0.26, ax = Math.abs(dx) >= Math.abs(dz) ? 0 : 2;
    var dirs = only || [[ax, (ax ? dz : dx) >= 0 ? 1 : -1], [2 - ax, (ax ? dx : dz) >= 0 ? 1 : -1], [1, 1]];
    for (var i = 0; i < dirs.length; i++) {
      var a = dirs[i][0], sg = dirs[i][1], p = null; for (var dd = 0.25; dd <= 1.001 && (!p || p === FLOOR); dd += 0.075) { var q = c.slice(); q[a] += sg * reach * dd; if (a === 1) q[1] += rad * 0.8; p = solidAt(q[0], q[1], q[2]); } // a ceiling or shelf underside just above the head; several depths so a thin wall is not stepped over
      // The head can reach the underside before the radial climb probe does.
      if ((!p || p === FLOOR) && a === 1 && sg > 0 && e.team === 'cat' && e.air && e.vy > 0) {
        p = room.deck.find(function (deck) {
          return e.x > deck.x0 && e.x < deck.x1 && e.z > deck.z0 && e.z < deck.z1 &&
            e.y < deck.y0 && e.y + e.h + .18 >= deck.y0;
        });
      }
      if (!p || p === FLOOR || p.noClimb || a===1&&p.noTop || a!==1&&(c[1]>p.maxClimbY||p.noTop&&c[1]+.06>p.y1)) continue;
      // Let a jumping hunter clear a low tabletop instead of grabbing its edge.
      if (e.team==='dog' && a!==1 && p.y1<=room.groundAt(sx,sz,sy+.01,0)+RULES.dog.jumpHeight+.01) continue;
      if (a !== 1 && p.y1 - e.y < 0.3 && e.y - room.groundAt(e.x, e.z, e.y + 0.1, 0) < 0.05) continue; // standing next to something low: that is a step, not a wall
      var n = [0, 0, 0]; n[a] = -sg; c[a] = sg > 0 ? pLo(p, a) : pHi(p, a);
      const prior={vy:e.vy,air:e.air,speed:e.speed};
      e.x = c[0]; e.y = c[1]; e.z = c[2]; e.cling = { n: n, f: a === 1 ? [Math.sin(e.yaw), 0, Math.cos(e.yaw)] : [0, 1, 0] }; e.vy = 0; e.air = false; e.speed = 0;
      fitClimb(e); if (e === G.me && deepNow(e)) { e.cling = null; e.x = sx; e.y = sy; e.z = sz; Object.assign(e,prior); place(e); return false; } // no room on that wall for the body: do not stick
      if (e === G.me) { bus.emit('cling', { on: true }); } return true;
    }
    return false;
  }
  G.tryAttach = tryAttach;
  function release(e) {
    if (!e.cling) return; var n = e.cling.n;
    var x=e.x+n[0]*(e.rad+0.005), z=e.z+n[2]*(e.rad+0.005);
    var y=Math.max(0,Math.min(room.ceilingAt(e.x,e.z)-e.h-0.01,e.y-(n[1]<0?e.h+0.01:e.rad*0.6)));
    var floor=room.groundAt(x,z,e.y-0.01,e.rad-0.001);
    if(floor>y && floor+e.h<=room.ceilingAt(e.x,e.z)) y=floor;
    e.x=x; e.y=y; e.z=z; if (n[0] || n[2]) e.yaw = Math.atan2(-n[0], -n[2]);
    e.goodCling=null; e.good=[x,y,z]; e.noClingUntil=G.simT+.22; e.velx=e.velz=0;
    e.cling = null; e.vy = 0; e.air = true; if (e === G.me) bus.emit('cling', { on: false });
  }
  G.release = release;
  function clingMove(e, f, s, dt) {
    const {n}=e.cling,sp=RULES.cat.clingSpeed;
    const len=Math.hypot(f,s);
    e.speed=0;
    // Probe immediately behind both the feet and the lower back. A normal
    // must still meet the actual box face, even after a lateral move.
    function contact(x,y,z){
      const p=solidAt(x-n[0]*.018,y-n[1]*.018,z-n[2]*.018);
      if(!p||p===FLOOR||p.noClimb)return null;
      if(n[1])return !p.noTop&&Math.abs(p.y0-y)<.02?p:null;
      const axis=n[0]?'x':'z';
      if(Math.abs((axis==='x'?x:z)-p[axis+(n[0]+n[2]>0?'1':'0')])>.02)return null;
      if(y>p.maxClimbY+.001||y+.025>p.y1)return null;
      return p;
    }
    let p=contact(e.x,e.y,e.z);
    if(!p){release(e);return;}
    if(!len)return;
    const step=sp*dt/len,cy=G.cam.yaw;
    const dx=n[1]?-Math.sin(cy)*f+Math.cos(cy)*s:n[2]?s*Math.sign(Math.cos(cy)):0;
    const dz=n[1]?-Math.cos(cy)*f-Math.sin(cy)*s:n[0]?-s*Math.sign(Math.sin(cy)):0;
    function advance(x,y,z){
      const next=contact(x,y,z);
      if(!next||solidAt(x+n[0]*.09,y+n[1]*.09,z+n[2]*.09))return;
      if(e===G.me && e.c.pose!=='stand' && e.c.pose!=='crouch' && !mobileGesture(e.c) &&
         tooDeep(e,x-e.x,y-e.y,z-e.z))return;
      p=next;e.x=x;e.y=y;e.z=z;e.speed=sp;
    }
    if(dx||dz)advance(e.x+dx*step,e.y,e.z+dz*step);
    if(n[1]||!f)return;
    const y=e.y+f*step;
    if(f<0){
      const x=e.x+n[0]*(e.rad+.005),z=e.z+n[2]*(e.rad+.005);
      const ground=room.groundAt(x,z,e.y+.01,e.rad-.001);
      if(y<=ground+.06&&roomFor(e,x,ground,z)){
        release(e);e.y=ground;e.air=false;return;
      }
    }
    if(f>0&&y+.025>=p.y1&&!p.noTop){
      const x=e.x-n[0]*.06,z=e.z-n[2]*.06;
      if(!forbiddenTop(e,x,p.y1,z)&&roomFor(e,x,p.y1,z)){
        release(e);e.x=x;e.y=p.y1;e.z=z;e.air=false;return;
      }
    }
    advance(e.x,Math.max(p.y0+.002,Math.min(y,p.y1-.026,p.maxClimbY)),e.z);
  }
  function deepNow(e) { place(e); return embedRatio(e) > .08; }
  /* a body that has just come onto a wall in the climbing stance (from a ceiling, round a corner, by jumping) stands up the wall: keep its head under whatever is above */
  function fitClimb(e) {
    if (!climbStance(e) || e.cling.n[1]) return; var n = e.cling.n, d = (e.depth || 0.12) + 0.01, x = e.x + n[0] * d, z = e.z + n[2] * d, hc = (e.h || 0.3) * 1.12;
    for (var t = 0.05; t <= hc + 0.001; t += 0.05) { var p = solidAt(x, e.y + t, z); if (p && p !== FLOOR) { e.y = Math.max(room.base(x, z), p.y0 - hc - 0.01); return; } }
  }
  /* is there room for a body standing at (x, y, z)? nothing solid in its height, and a ceiling above it (no ceiling = the roof space or outside) */
  function roomFor(e, x, y, z) {
    return y>=0 && y+e.h<=room.ceilingAt(x,z)+1e-6 && !room.blocked(x,z,y,e.rad-0.001,0.001,e.h-0.001);
  }
  function validAnchor(e,x,y,z) {
    if(room.sealed&&SG.inEntry(x,z,room.map)===(e.team==='cat'))return false;
    var b=room.bounds, n=e.cling&&e.cling.n;
    if(!(x>=b.x0 && x<=b.x1 && z>=b.z0 && z<=b.z1 && y>=0 && y<=room.ceilingAt(x,z))) return false;
    if(n) {
      if(n[1]===0 && climbStance(e) && y+e.h>room.ceilingAt(x,z)+0.001) return false;
      return !solidAt(x+n[0]*0.045,y+(n[1]||1)*0.045,z+n[2]*0.045);
    }
    if(y+e.h>room.ceilingAt(x,z)+0.001) return false;
    return !pushOut(x,z,e.rad-0.001,y+e.step,y+e.h-0.001,_po);
  }
  // Animated ears and extended paws can exceed the standing capsule at a seam.
  // Keep the contact point on its surface when crawling around a corner.
  var skinBox=new THREE.Box3();
  function fitSkin(e) {
    var c=e.c, root=c.root, b=room.bounds, H=room.ceilingAt(e.x,e.z);
    if(!e.cling&&!e.air&&!e.ryOff&&e.y>=0&&H-e.y>e.h+.3 &&
       (c.pose==='stand'||c.pose==='crouch'||mobileGesture(c)) &&
       Math.min(e.x-b.x0,b.x1-e.x,e.z-b.z0,b.z1-e.z)>Math.max(1.2,e.depth*1.5))return;
    var ms=c.measure();
    if(c.climb && e.cling){
      // Keep the forward-most skin point against the surface, including during the transition.
      var n=e.cling.n, d=ms.max[2]+.002;
      if(n[1]) root.position.y=e.y-d;
      else {root.position.x=e.x+n[0]*d;root.position.z=e.z+n[2]*d;}
      root.updateMatrixWorld(true);
    }
    // measure() already includes scale, so only rotate and translate this box.
    _bm.makeRotationFromQuaternion(root.quaternion).setPosition(root.position);
    skinBox.min.fromArray(ms.min); skinBox.max.fromArray(ms.max);
    skinBox.applyMatrix4(_bm);
    var lo=skinBox.min, hi=skinBox.max;
    var dx=Math.max(0,b.x0-lo.x)+Math.min(0,b.x1-hi.x);
    var dy=Math.max(0,-lo.y)+Math.min(0,H-hi.y);
    var dz=Math.max(0,b.z0-lo.z)+Math.min(0,b.z1-hi.z);
    if(!dx && !dy && !dz) return;
    if(!e.cling && (dx || dz) && validAnchor(e,e.x+dx,e.y,e.z+dz)) {
      e.x+=dx; e.z+=dz;
    }
    root.position.x+=dx; root.position.y+=dy; root.position.z+=dz;
    root.updateMatrixWorld(true);
  }
  // A wall probe is narrower than the feet. At touchdown or a body change,
  // resolve nearby furniture on this side of the wall before falling back.
  function fitFeet(e) {
    if(e.cling || e.y<0 || e.y+e.h>room.ceilingAt(e.x,e.z)) return false;
    var x=e.x, z=e.z, mid=e.y+e.h/2;
    for(var i=0;i<4;i++) {
      if(!pushOut(x,z,e.rad+0.002,e.y+e.step,e.y+e.h,_po)) break;
      x=_po[0]; z=_po[1];
    }
    function accept(tx,tz) {
      if(!validAnchor(e,tx,e.y,tz) || room.segWalls(e.x,mid,e.z,tx,mid,tz)<1) return false;
      e.x=tx; e.z=tz;
      return true;
    }
    if(Math.hypot(x-e.x,z-e.z)<=e.rad+0.08 && accept(x,z)) return true;
    // Two opposing contacts can cancel the normal push. Slide sideways
    // looking for a free footprint without crossing any partition.
    for(var d=0.04;d<=e.rad+0.08;d+=0.04) {
      if(accept(e.x+d,e.z) || accept(e.x-d,e.z) || accept(e.x,e.z+d) || accept(e.x,e.z-d)) return true;
    }
    return false;
  }
  function containment(e) {
    if(validAnchor(e,e.x,e.y,e.z) || fitFeet(e)) {
      e.good=[e.x,e.y,e.z];
      e.goodCling=e.cling ? {n:e.cling.n.slice(),f:e.cling.f.slice()} : null;
      return;
    }
    G.containAt=[e.x,e.y,e.z];
    G.containWhy=e.id+(e.cling?'/cling':'/free');
    const [x,z,y]=e.team==='dog'?room.plan.pad:room.plan.start;
    var safe=e.good || [x,y,z];
    e.x=safe[0]; e.y=safe[1]; e.z=safe[2]; e.vy=e.velx=e.velz=e.ryOff=0;
    e.cling=e.goodCling ? {n:e.goodCling.n.slice(),f:e.goodCling.f.slice()} : null;
    e.air=!e.cling && e.y>room.groundAt(e.x,e.z,e.y,0)+0.01;
    G.contained=(G.contained||0)+1;
  }
  G.roomFor = roomFor;
  function fixF(f, n, alt) { return Math.abs(f[0] * n[0] + f[1] * n[1] + f[2] * n[2]) > 0.5 ? alt : f; } // the head direction must stay in the surface
  /* bots: put a cat on a wall, a pillar or a ceiling somewhere reachable from (x, z) */
  function stickSomewhere(e, r) {
    for (var t = 0; t < 30; t++) {
      var x = e.x + (r() - 0.5) * 5, z = e.z + (r() - 0.5) * 5, y0 = room.groundAt(x, z, e.y + 0.2, 0), up = r() < 0.3;
      if (room.blocked(x,z,y0,e.rad,0.01,e.h) || solidAt(x, y0 + 0.3, z) || Math.abs(y0 - e.y) > 0.5) continue;
      var sx = e.x, sy = e.y, sz = e.z; e.x = x; e.z = z; e.y = y0;
      if (up) { for (var h = y0 + 0.6; h < y0 + 6; h += 0.2) if (solidAt(x, h + e.rad * 1.8 + 0.16, z)) break; if (h < y0 + 6 && h > y0 + 1.6) { e.y = h; if (tryAttach(e, 0, 0, [[1, 1]])) return true; } }
      else { var a = r() < 0.5 ? 0 : 2, sg = r() < 0.5 ? 1 : -1; for (var d = 0; d < 6; d += 0.15) { var q = [x, y0 + 0.3, z]; q[a] += sg * d; var p = solidAt(q[0], q[1], q[2]); if (p) { if (p !== FLOOR && p.y1 - y0 > 2.0) { e.x = q[0] - (a === 0 ? sg * (e.rad + 0.1) : 0); e.z = q[2] - (a === 2 ? sg * (e.rad + 0.1) : 0); e.y = y0 + 1.2 + r() * Math.min(2.6, p.y1 - y0 - 1.7); if (!solidAt(e.x, e.y + e.rad, e.z) && tryAttach(e, 0, 0, [[a, sg]])) { e.cling.f = [[0, 1, 0], [0, -1, 0], a === 0 ? [0, 0, 1] : [1, 0, 0]][Math.floor(r() * 3)]; return true; } } break; } } }
      e.x = sx; e.y = sy; e.z = sz;
    }
    return false;
  }

  /* ------------------------------------------------------------------ cameras */
  /* critically damped approach with a top speed (the classic "smooth damp") */
  function smoothDamp(cur, target, vel, smoothTime, maxSpeed, dt) {
    if (!(dt > 0)) return cur; var om = 2 / smoothTime, x = om * dt, ex = 1 / (1 + x + 0.48 * x * x + 0.235 * x * x * x), ch = cur - target, mc = maxSpeed * smoothTime; if (ch > mc) ch = mc; else if (ch < -mc) ch = -mc;
    var t2 = cur - ch, tmpv = (vel.v + om * ch) * dt; vel.v = (vel.v - om * tmpv) * ex; var out = t2 + (ch + tmpv) * ex; if ((target - cur > 0) === (out > target)) { out = target; vel.v = 0; } return out;
  }
  // Sweep the near plane's bounding sphere against all solids. Contract now,
  // only damp the extension. Re-test the final interpolated camera segment.
  function camBoom(ax,ay,az,dx,dy,dz) {
    var t = room.segSolid(ax,ay,az,ax+dx,ay+dy,az+dz,0.10);
    return t === 1 ? 1 : Math.max(0,t-0.002/Math.max(0.001,Math.hypot(dx,dy,dz)));
  }
  function cameraAnchor(p) {
    var b=room.bounds, pad=0.104;
    for (var pass=0;pass<6;pass++) {
      p.x=Math.max(b.x0+pad,Math.min(b.x1-pad,p.x));
      p.y=Math.max(pad,Math.min(room.ceilingAt(p.x,p.z)-pad,p.y));
      p.z=Math.max(b.z0+pad,Math.min(b.z1-pad,p.z));
      var hit=false;
      for(var i=0;i<room.platforms.length;i++) {
        var q=room.platforms[i];
        var a=p.x-q.x0+pad, d=q.x1-p.x+pad, u=p.y-q.y0+pad, v=q.y1-p.y+pad, l=p.z-q.z0+pad, r=q.z1-p.z+pad;
        var m=Math.min(a,d,u,v,l,r);
        if(m<1e-6) continue;
        hit=true;
        if(m===a) p.x-=m; else if(m===d) p.x+=m;
        else if(m===u) p.y-=m; else if(m===v) p.y+=m;
        else if(m===l) p.z-=m; else p.z+=m;
      }
      if(!hit) return p;
    }
    // In a gap too narrow for the near plane, keep the previous clear view.
    return p.copy(lastCamera);
  }
  var lastCamera=V(0,1,-3), anchor=V();
  function limitBoom(start,end) {
    var dx=end.x-start.x, dy=end.y-start.y, dz=end.z-start.z;
    var t=camBoom(start.x,start.y,start.z,dx,dy,dz);
    if(t<1) end.set(start.x+t*dx,start.y+t*dy,start.z+t*dz);
  }
  function updateCamera(dt) {
    var me = G.me, cm = G.cam; camera.near=0.03;
    if (G.mode === 'title') {
      var a = G.time * 0.12;
      cm.free.p.set(Math.sin(a)*0.12,1.29+Math.sin(a*0.7)*0.04,7.76);
      camera.fov = 54; camera.position.copy(cm.free.p); camera.lookAt(cm.free.t);
    } else if (cm.free) { camera.position.copy(cameraAnchor(cm.free.p)); camera.lookAt(cm.free.t); if (cm.free.fov) camera.fov = cm.free.fov; }
    else if (G.fly && G.fly.mvp) {
      var fly=G.fly, m=fly.mvp;
      m.t+=dt;
      var u=Math.min(1,m.t/.65), k=u*u*(3-2*u);
      fly.p.copy(m.target).addScaledVector(m.dir,Math.min(m.clearance,m.span*(1.86-.24*k)));
      if(m.from)fly.p.lerp(m.from,1-k);
      const look=m.target.clone().sub(fly.p).normalize();
      fly.yaw=Math.atan2(look.x,look.z); fly.pitch=Math.asin(look.y);
      camera.fov=62-12*k;
      camera.position.copy(fly.p); camera.lookAt(m.target);
      if(m.t>=2.2-1e-8) fly.mvp=null;
    }
    else if (G.fly) { // free spectator camera: reveal, and after being caught
      var F = G.fly, k = G.keys, sp = 4 * dt, cdx = Math.sin(F.yaw) * Math.cos(F.pitch), cdy = Math.sin(F.pitch), cdz = Math.cos(F.yaw) * Math.cos(F.pitch);
      var fw = (k.w || k.ArrowUp ? 1 : 0) - (k.s || k.ArrowDown ? 1 : 0), st = (k.d || k.ArrowRight ? 1 : 0) - (k.a || k.ArrowLeft ? 1 : 0), ud = (k[' '] || k.e ? 1 : 0) - (k.c ? 1 : 0);
      if (F.hide && !F.move) fw = st = ud = 0; // stage one: the camera is only detached (look around); 4 turns flying on
      anchor.copy(cameraAnchor(F.p));
      F.p.x += (cdx * fw - Math.cos(F.yaw) * st) * sp; F.p.z += (cdz * fw + Math.sin(F.yaw) * st) * sp; F.p.y += (cdy * fw + ud) * sp;
      if (G.follow && G.follow.c.root.visible) {
        cameraAnchor(G.follow.c.center(anchor));
        F.p.set(anchor.x-cdx*2.2,anchor.y+0.5-cdy*2.2,anchor.z-cdz*2.2);
      }
      limitBoom(anchor,F.p);
      camera.fov += (62-camera.fov)*(1-Math.exp(-dt*9)); camera.position.copy(F.p); camera.lookAt(F.p.x + cdx, F.p.y + cdy, F.p.z + cdz);
    } else if (me && (me.team === 'cat'||G.paint.on)) {
      // Never follow animated bones on the ground. Only low, static poses
      // and crouching change the vertical focus relative to the chassis.
      var hold=G.paint.on && G.paint.hold;
      if (hold && room.layoutVersion===hold.layout && me.x===hold.x && me.y===hold.y && me.z===hold.z && cm.yaw===hold.yaw && cm.pitch===hold.pitch) {
        if(me.cling?.n[1]===-1)camera.position.y=Math.min(camera.position.y,me.y-.18);
        camera.updateProjectionMatrix(); return;
      }
      G.paint.hold=null;
      var low=me.c.pose!=='stand' && !mobileGesture(me.c);
      var focus=me.team==='dog'?me.standH*.68:low ? me.h*.52 : me.standH*.54;
      if(G.lobby&&!G.paint.on)focus=1.16;
      var ease=1-Math.exp(-dt*10);
      if(cm.focusY==null) cm.focusY=focus;
      cm.focusY+=(focus-cm.focusY)*ease;
      var ctr=me.cling ? me.c.center(tmp) : tmp.set(me.x,me.y+cm.focusY,me.z);
      var ty=ctr.y;
      // The orbit dial is nominal. Fit a 1 m subject at ~37% of the vertical
      // 68 degree frame. Paint zoom is in metres, independent of breed.
      var wanted=G.paint.on && G.paint.zoomed ? cm.dist : cm.dist*me.standH*.672;
      if(cm.boom==null) { cm.boom=wanted; cm.tilt=cm.pitch; }
      cm.boom+=(wanted-cm.boom)*ease;
      cm.tilt+=(cm.pitch-cm.tilt)*ease;
      var dist=cm.boom;
      var ox = Math.sin(cm.yaw) * Math.cos(cm.tilt) * dist, oy = Math.sin(cm.tilt) * dist, oz = Math.cos(cm.yaw) * Math.cos(cm.tilt) * dist;
      if (me.cling) { // stuck to a wall or ceiling: aim a little off the surface and keep the camera on the room side of it, so it never ends up inside the wall or above the ceiling
        var cn = me.cling.n, dn = ox * cn[0] + oy * cn[1] + oz * cn[2], need = dist * 0.3; ty = ctr.y + cn[1] * 0.14; ctr.x += cn[0] * 0.14; ctr.z += cn[2] * 0.14;
        if (dn < need) { ox += cn[0] * (need - dn); oy += cn[1] * (need - dn); oz += cn[2] * (need - dn); } }
      cameraAnchor(ctr.setY(ty)); ty=ctr.y;
      var kk=camBoom(ctr.x,ty,ctr.z,ox,oy,oz);
      // segSolid includes furniture. Only a wall-free segment can use the
      // cover overlay, including after damping or clamping the floor height.
      const allowCover=G.seeThrough && kk<1;
      if (allowCover) {
        const wallLimit=room.segStructure(ctr.x,ty,ctr.z,ctr.x+ox,ty+oy,ctr.z+oz,.102);
        for (let fraction=wallLimit;fraction>kk;fraction-=.08/dist) {
          const x=ctr.x+ox*fraction,z=ctr.z+oz*fraction,y=Math.max(.11,ty+oy*fraction);
          if (y<room.ceilingAt(x,z)-.1 && !room.blocked(x,z,y-.1,.1,0,.2)) { kk=fraction; break; }
        }
      }
      cm.kv=cm.kv||{v:0};
      if(cm.kk==null || kk<=cm.kk) { cm.kk=kk; cm.kv.v=0; }
      else cm.kk=Math.min(kk,smoothDamp(cm.kk,kk,cm.kv,0.26,3,dt));
      kk=cm.kk;
      var px = ctr.x + ox * kk, py = Math.max(room.base(ctr.x, ctr.z) + 0.1, ty + oy * kk), pz = ctr.z + oz * kk;
      if(me.cling?.n[1]===-1)py=Math.min(py,me.y-.18);
      camera.fov=68;
      camera.position.set(px,py,pz);
      if (!allowCover || room.blocked(px,pz,py-.09,.09,0,.18)) limitBoom(ctr,camera.position);
      else {
        const t=room.segStructure(ctr.x,ty,ctr.z,px,py,pz,.10);
        if(t<1) camera.position.lerpVectors(ctr,camera.position,t);
      }
      if(me.cling?.n[1]===-1)camera.position.y=Math.min(camera.position.y,me.y-.18);
      camera.lookAt(ctr);
    } else if (me && me.team === 'dog') {
      var eh = me.eyeH + (me.ryOff || 0), fp = !G.third;
      me.fp = fp; me.c.root.visible = !fp; if (G.vm) G.vm.visible = fp;
      var dx = Math.sin(me.yaw) * Math.cos(me.pitch), dy = Math.sin(me.pitch), dz = Math.cos(me.yaw) * Math.cos(me.pitch);
      camera.fov = G.opts.fov;
      if (me.cling) cameraAnchor(me.c.center(anchor));
      else cameraAnchor(anchor.set(me.x,me.y+eh,me.z));
      if (fp) {
        // Walking animates the held model while the camera stays at eye level.
        var ef=me.eyeF+(me.eyeFHi-me.eyeF)*me.rear;
        camera.position.set(anchor.x+Math.sin(me.yaw)*ef,anchor.y,anchor.z+Math.cos(me.yaw)*ef);
        limitBoom(anchor,camera.position);
        const eye=camera.position;
        if(room.blocked(eye.x,eye.z,eye.y-.09,.09,0,.18)){
          cameraAnchor(eye);
          if(room.blocked(eye.x,eye.z,eye.y-.09,.09,0,.18)){
            const safe=safeHunter(me.x,me.y,me.z,me.yaw);
            eye.set(safe.x,safe.y+me.eyeH,safe.z);
          }
        }
        camera.lookAt(camera.position.x+dx,camera.position.y+dy,camera.position.z+dz);
      } else {
        var t3w=camBoom(anchor.x,anchor.y,anchor.z,-dx*1.5,0.7-dy,-dz*1.5);
        cm.t3v=cm.t3v||{v:0};
        if(cm.t3==null || t3w<=cm.t3) { cm.t3=t3w; cm.t3v.v=0; }
        else cm.t3=Math.min(t3w,smoothDamp(cm.t3,t3w,cm.t3v,0.28,2,dt));
        camera.position.set(anchor.x-dx*1.5*cm.t3,anchor.y+(0.7-dy)*cm.t3,anchor.z-dz*1.5*cm.t3);
        camera.lookAt(anchor.x+dx,anchor.y+dy,anchor.z+dz);
      }
      if (G.vm) { // idle sway, walk bob, recoil kick, pump stroke during the reload interval
        G.recoil = Math.max(0, G.recoil - dt * 3.0); G.punch = Math.max(0, (G.punch || 0) - dt * 5.5); camera.rotateX(G.punch * G.punch * 0.045); camera.fov = G.opts.fov + G.punch * 2.5; /* the shot punches the view up and out */ var rc = G.recoil * G.recoil, since = (G.net?G.state.seekElapsed:G.simT) - G.state.players.you.lastShot, pu = since > 0.16 && since < 0.69 ? Math.sin((since - 0.16) / 0.53 * Math.PI) : 0, mv = me.speed > 0.2 ? 1 : 0;
        G.vm.position.set(0.31 + Math.sin(G.time * 1.3) * 0.004 + Math.sin(G.simT * 5.5) * 0.007 * mv, -0.252 + Math.sin(G.time * 1.9) * 0.004 - Math.abs(Math.sin(G.simT * 5.5)) * 0.012 * mv + pu * 0.012, -0.45 + rc * 0.072);
        if(G.state.phase==='prep'){G.vm.position.y-=.12;G.vm.position.x+=.065;}
        G.vm.rotation.set(0.055 + rc * 0.19 - pu * 0.065, 0.105 + Math.sin(G.time * 0.9) * 0.01, pu * 0.14); G.vmPump.position.z = pu * 0.082;
        G.vmFlash.visible = since < 0.06; if (G.vmFlash.visible) G.vmFlash.scale.setScalar(0.48 + rnd() * 0.31);
        if (pu > 0.5 && !G.pumped && since < 1) { G.pumped = true; bus.emit('pump'); } if (since > 1.1) G.pumped = false; }
    }
    camera.near=Math.min(camera.near,0.09/(Math.tan(camera.fov*Math.PI/360)*Math.hypot(camera.aspect,1)));
    lastCamera.copy(camera.position);
    camera.updateProjectionMatrix(); camera.updateMatrixWorld(true);
  }
  function enterReveal() {
    G.returnAt=G.simT+8;
    G.stopInput();G.paint.on = false; G.cam.free = null; G.third = true; if (G.vm) G.vm.visible = false;
    G.follow=null; G.orbiting=false; G.stroking=G.sizing=G.zooming=false;
    G.fly={p:camera.position.clone(),yaw:Math.PI,pitch:-.42};
    G.unlockPointer();
    G.ents.concat(G.decoys).forEach(function(e) {
      if(e.team!=='cat') return;
      var h=e.hide;
      if(h) {
        e.x=h.x; e.y=h.y; e.z=h.z; e.yaw=h.yaw; e.cling=h.cling;
        e.c.setPose(h.pose,h.amount); e.h=e.standH;
      }
      e.walk=e.flight=null; e.gone=false; e.speed=e.vy=e.ryOff=0; e.air=false;
      e.c.frozen=true; e.c.root.visible=true;
      place(e); e.c.settle(); e.h=e.c.measure().size[1]; place(e); fitSkin(e);
    });
    G.ents.forEach(function (e) {
      e.c.root.visible = true; e.fp = false;
      if (e.team === 'cat' && G.state.players[e.id]) { var found = G.state.players[e.id].out; e.c.root.visible = true; e.c.glow.value.setRGB(found ? 0.02 : 0.85, found ? 0.22 : 0.05, found ? 0.95 : 0.03); e.found = found; }
    });
    G.decoys.forEach(function (d) { d.c.glow.value.setRGB(0.5, 0.28, 0.05); });
    G.ents.concat(G.decoys).forEach(function (e) {
      if (e.team !== 'cat' || !e.c.root.visible) return; var owner = e.decoyOf ? ent(e.decoyOf) : e, found = owner ? !!owner.found : false;
      if (!e.shell) { e.shell = new THREE.SkinnedMesh(e.c.skin.geometry, new THREE.MeshBasicMaterial({ transparent: true, depthTest: false, depthWrite: false, blending: THREE.AdditiveBlending })); e.shell.bind(e.c.skin.skeleton, new THREE.Matrix4()); e.shell.frustumCulled = false; e.shell.renderOrder = 60; e.shell.layers.set(1); e.c.root.add(e.shell); }
      e.shell.material.color.setRGB(found ? 0.1 : 1.0, found ? 0.45 : 0.12, found ? 1.0 : 0.08); e.shell.visible = true; e.shellOn = true;
    });
    var players=G.state.players;
    var best=cats().sort(function(a,b){
      return players[b.id].score-players[a.id].score ||
        (b.outAt ?? Infinity)-(a.outAt ?? Infinity);
    })[0];
    if(best && !G.state.battle)focusCat(best,false);
    answerMarks(); G.likeT = 2 + rnd() * 3;
    bus.emit('answer', { n: cats().length });
  }
  G.focusRevealCat=function(id){
    const e=ent(id);
    if(G.state?.phase!=='reveal'||!G.fly||e?.team!=='cat')return;
    G.follow=null;focusCat(e,true);SG.ui.toast(SG.i18n.t('viewing',e.name));
  };
  function focusCat(best,manual){
      var target=cameraAnchor(best.c.center(V())), span=Math.max.apply(null,best.c.measure().size);
      var direction, clearance=-1;
      // Prefer the face, but seek a clear side when it faces a wall or a shelf.
      for(var angle of [0,.72,-.72,1.57,-1.57,Math.PI]) {
        var yaw=best.yaw+angle;
        var dir=V(Math.sin(yaw),best.cling?.n[1]===-1?-1.8:.21,Math.cos(yaw)).normalize();
        var end=target.clone().addScaledVector(dir,span*1.86);
        limitBoom(target,end);
        var space=end.distanceTo(target);
        if(space>clearance){clearance=space; direction=dir;}
        if(space>=span*1.62) break;
      }
      G.fly.mvp={id:best.id,name:best.name,t:0,target,dir:direction,span,clearance,
        from:manual?camera.position.clone():null};
  }
  function giveLike(to, from) { G.likes[to] = (G.likes[to] || 0) + 1; bus.emit('like', { id: to, from: from, n: G.likes[to] }); }
  /* answer check: a thick outline that shows through walls (solid hull drawn over everything, then the body drawn again on top
     where nothing hides it), and a line from every clone to its owner */
  function hullMat(col) { var m = new THREE.MeshBasicMaterial({ color: col, side: THREE.BackSide, depthTest: false, depthWrite: false }); m.onBeforeCompile = function (sh) { sh.vertexShader = sh.vertexShader.replace('#include <begin_vertex>', 'vec3 transformed = position + normalize(normal) * 0.022;'); }; m.customProgramCacheKey = function () { return 'hull'; }; return m; }
  function answerMarks() {
    G.ents.concat(G.decoys).forEach(function (e) {
      if (e.team !== 'cat' || !e.c.root.visible || !e.c.skin.isSkinnedMesh) return; var owner = e.decoyOf ? ent(e.decoyOf) : e, found = owner ? !!owner.found : false, col = found ? 0x2f8cff : 0xff3a22;
      if (!e.hull) { e.hull = new THREE.SkinnedMesh(e.c.skin.geometry, hullMat(col)); e.redraw = new THREE.SkinnedMesh(e.c.skin.geometry, e.c.mat); [e.hull, e.redraw].forEach(function (m, i) { m.bind(e.c.skin.skeleton, new THREE.Matrix4()); m.frustumCulled = false; m.renderOrder = 56 + i; m.castShadow = false; m.receiveShadow = true; e.c.root.add(m); }); }
      e.hull.material.color.setHex(col); e.hull.visible = e.redraw.visible = true;
      if (e.decoyOf && owner) { var a = e.c.center(V()), b = owner.c.center(V()), L = a.distanceTo(b); if (L > 0.05) { var ln = new THREE.Mesh(new THREE.BoxGeometry(0.035, 0.035, 1), new THREE.MeshBasicMaterial({ color: col, depthTest: false, depthWrite: false, transparent: true, opacity: 0.85 })); ln.position.copy(a).add(b).multiplyScalar(0.5); ln.lookAt(b); ln.scale.z = L; ln.renderOrder = 61; ln.layers.set(1); scene.add(ln); G.marks.push(ln); } }
    });
  }
  /* screen positions for name tags (reveal) */
  G.project = function (e) { var w = e.c.center(tmp).clone(), dist = w.distanceTo(camera.position); w.y += 0.45; var v = w.clone().applyMatrix4(camera.matrixWorldInverse), p = w.project(camera); return { x: (p.x * 0.5 + 0.5) * G.vw, y: (-p.y * 0.5 + 0.5) * G.vh, vis: p.z < 1, dist: dist, vx: v.x, vy: v.y, vz: v.z }; };

  /* small turntable previews drawn straight onto the canvas inside the title cards */
  var pv = { scene: new THREE.Scene(), cam: new THREE.PerspectiveCamera(28, 1, 0.05, 30), items: {} };
  (function () { var h = new THREE.HemisphereLight(0xfff4e0, 0xb09070, 1.5), d = new THREE.DirectionalLight(0xfff0d8, 2.6); d.position.set(2, 4, 3); pv.scene.add(h, d); })();
  G.setPreview = function (team, el) {
    var it = pv.items[team]; if (it) { pv.scene.remove(it.g); it.c.dispose(); }
    var c = new SG.Critter(specOf(team), { seed: team === 'cat' ? 3 : 5 }), g = new THREE.Group(), x = team === 'cat' ? -12 : 12;
    var disc = new THREE.Mesh(new THREE.CylinderGeometry(0.46, 0.5, 0.05, 40), new THREE.MeshStandardMaterial({ color: team === 'cat' ? 0xf29a4a : 0x4aa3e0, roughness: 0.6 })); disc.position.y = -0.025;
    var top = new THREE.Mesh(new THREE.CylinderGeometry(0.42, 0.42, 0.01, 40), new THREE.MeshStandardMaterial({ color: 0xf6eedc, roughness: 0.8 })); top.position.y = 0.003;
    g.add(disc, top, c.root); g.position.x = x; pv.scene.add(g);
    pv.items[team] = { c: c, g: g, el: el, x: x, h: c.center(V()).y };
    return c;
  };
  var pvR = null;
  function renderPreviews(dt) { // own tiny renderer, copied into the 2D canvases inside the title cards
    if (G.mode !== 'title') return;
    for (var t in pv.items) {
      var it = pv.items[t], el = it.el; if (!el.clientWidth) continue;
      if (!pvR) { pvR = new THREE.WebGLRenderer({ alpha: true, antialias: true, preserveDrawingBuffer: Q.get("preserve")==="1"||Q.has("shot") }); pvR.setSize(360, 300, false); pvR.toneMapping = THREE.ACESFilmicToneMapping; pvR.setClearColor(0x000000, 0); }
      if (el.width !== 360) { el.width = 360; el.height = 300; }
      it.g.rotation.y += dt * 0.7; it.c.update(dt, rnd);
      var size = Math.max(0.55, it.h * 2.4); pv.cam.aspect = 1.2; pv.cam.position.set(it.x, it.h + 0.35, size * 3.3); pv.cam.lookAt(it.x, it.h * 0.95, 0); pv.cam.updateProjectionMatrix();
      pvR.render(pv.scene, pv.cam); var g2 = el.getContext('2d'); g2.clearRect(0, 0, 360, 300); g2.drawImage(pvR.domElement, 0, 0);
    }
  }
  function render(dt) {
    if(G.lobby&&G.hall&&!G.paint.on&&!G.lobby.walk){
      G.hall.draw(post.renderer,G.time);return;
    }
    const S=G.settings,fu=post.final;
    const hunter=G.mode==='play'&&G.me?.team==='dog'&&G.state?.phase==='seek'&&!G.fly;
    if(hunter)fu.uFade.value=1;
    fu.uMono.value=hunter&&S.fMono?1:0;
    fu.uHorror.value=hunter?+S.fHorror||0:0;
    fu.uMosaic.value=hunter&&S.fMosaic?(+S.fMosaic+1)*Math.max(1,post.height/1080):0;
    const flat=G.paint.on&&G.paint.flat&&G.mode==='play',mk=camera.layers.mask,env=scene.environment;
    if(G.fx&&G.me?.c._fx)G.fx.flush(G.me.c);
    const warm=G.mode==='play'&&!flat&&!effectsReady&&prepareEffects();
    try {
      if(flat){camera.layers.mask=1|4;scene.environment=null;}
      post.render(scene,camera,G.time);
      SG.poster.frame(canvas,G);
    }finally{
      if(flat){camera.layers.mask=mk;scene.environment=env;}
      if(warm){scene.remove(warm);warm.children[0].dispose();effectsReady=true;}
    }
    bus.emit('paintView'); if (G.strokeStats.pending) { var lt = performance.now() - G.strokeStats.pending; G.strokeStats.pending = 0; G.strokeStats.lat = lt; if (lt > G.strokeStats.latMax) G.strokeStats.latMax = lt; } renderPreviews(dt || 0); }

  /* ------------------------------------------------------------------ test / capture API */
  G.step = function (sec, hz) { var n = Math.round(sec * (hz || 60)), dt = 1 / (hz || 60); for (var i = 0; i < n; i++) update(dt); if (!G.noRender) render(); };
  G.placeU = function (id, x, y, z, yaw) { G.place(id, x * SG.WS, y * SG.WS, z * SG.WS, yaw); }; // plan units
  // Apply network snapshots to the existing skinned bodies. The room owns the
  // round clock. Local movement is predicted, other bodies follow the last sample.
  function interpolate(e,dt){
    const v=e.netTarget,snap=Math.hypot(v.x-e.x,v.y-e.y,v.z-e.z)>4;
    const k=snap?1:1-Math.exp(-dt*11),look=snap?1:1-Math.exp(-dt*14);
    for(const key of ['x','y','z','speed'])e[key]=(e[key]||0)+(v[key]-(e[key]||0))*k;
    e.pitch=(e.pitch||0)+((v.pitch||0)-(e.pitch||0))*look;
    e.yaw=turn(e.yaw,v.yaw,look);
    e.air=v.air;e.cling=v.cling;e.c.earFlat=v.flat;
    e.crouch=v.pose==='crouch';e.rearT=v.pitch>.48?1:0;
    if(e.c.pose!==v.pose||e.c.poseAmount!==v.amount)e.c.setPose(v.pose,v.amount);
  }
  function discard(e){
    scene.remove(e.c.root);e.c.dispose();
    G.ents=G.ents.filter(x=>x!==e);
    G.decoys=G.decoys.filter(x=>x!==e);
  }
  function actor(p,v,team,id,snap){
    const breed=team==='cat'?p.breed:p.dog,size=team==='cat'?p.size:1;
    let e=ent(id);
    if(e&&e!==G.me&&(e.breed!==breed||e.size!==size)){discard(e);e=null;}
    if(!e){
      e=spawn(id,specOf(team,{breed}),team,{...v,breed,size,name:p.name,pid:p.id,bot:p.bot});
      if(p.bot&&team==='cat')e.c.fill([[239,140,92],[90,165,169],[238,197,83]][Number(p.id.slice(1))%3],.48,0);
      if((id==='you'&&!p.hunter)||id==='you#h'){
        if(team==='dog'){
          if(id==='you#h' && !v.cling && !v.air && (SG.inEntry(v.x,v.z)||!validAnchor(e,v.x,v.y,v.z)))
            v={...v,...safeHunter(v.x,v.y,v.z,v.yaw)};
          takeHunter(e,v.pitch);
        }else{G.me=e;e.pitch=v.pitch;}
      }
      snap=true;
    }
    if(e!==G.me||snap){
      e.netTarget=v;
      if(snap){interpolate(e,Infinity);place(e);e.c.settle();e.c.root.updateMatrixWorld(true);}
    }
    return e;
  }
  function clones(p){
    const remote=G.decoys.filter(e=>e.decoyOf===p.id);
    for(const e of remote)if(!p.clones.some(c=>c.slot===e.slot)){
      if(p.id==='you'){
        if(!e.confirmed)continue;
        G.decoySlots[e.slot].e=null;
      }
      discard(e);
    }
    for(const e of remote)if(p.clones.some(c=>c.slot===e.slot))e.confirmed=true;
    for(const c of p.clones)if(!remote.some(e=>e.slot===c.slot)){
      const id=p.id+'#c'+c.slot;
      const e=actor({...p,...c},c.v,'cat',id,true);
      G.ents.splice(G.ents.indexOf(e),1);
      e.slot=c.slot;e.decoyOf=p.id;e.c.frozen=true;e.confirmed=true;G.decoys.push(e);
      if(p.id==='you')G.decoySlots[c.slot].e=e;
    }
  }
  G.networkFrame=function(m){
    const phase=m.st.phase,was=G.state?.phase,changed=phase!==was||!G.net.initialized;
    const own=m.actors.find(p=>p.id==='you');
    if(!own)return;
    if(changed&&phase==='lobby'&&was==='reveal'&&m.actors.length===2&&!SG.party.data.wish&&
        ['basic','infection'].includes(m.settings.mode)){
      SG.net.send({type:'wish',side:G.side==='cat'?'dog':'cat'});
    }
    if(changed&&G.paint.on)G.setPaintMode(false);
    const reset=changed&&(phase==='lobby'||phase==='prep'||!G.net.initialized);
    if(reset){
      G.settings={...G.settings,...m.settings};
      SG.net.clearPaint();
      if(phase==='lobby')G.enterLobby(true);
      else G.start(own.team,null,false,true);
      G.roomSeed=m.roomSeed;room.resetProps(m.roomSeed);G.tags=phase==='lobby';
      G.likes={};G.liked=false;G.follow=null;G.net.initialized=true;
      G.keys={};G.mouse.down.fill(false);G.paintArm=null;G.stroking=false;G.viewLock=false;
      G.paint.on=false;G.paint.undo=[];G.paint.stamp=null;
      G.unlockPointer();
    }
    const remap=!reset&&phase==='lobby'&&room.map!==m.settings.map;
    if(!reset&&phase==='lobby'){
      Object.assign(G.settings,m.settings);
      if(remap){
        switchMap(m.settings.map);
        Object.assign(G.lobby,pad(room.plan.pad));
        G.mapImage(room.map);
        lobbyMat.position.set(G.lobby.x,G.lobby.y+.012,G.lobby.z);placeRules();
        G.me.vy=G.me.velx=G.me.velz=0;
        G.me.spring=G.me.slide=null;
        G.recallDecoys();
        room.resetProps(m.roomSeed);
        room.setNight(false);
        G.cam.kk=null;
        G.paint.hold=null;
      }
    }
    G.state=m.st;
    if(changed){
      changePhase(phase);
      if(phase==='prep')G.mapImage(room.map);
      G.tags=phase==='lobby'||phase==='reveal';
      if(phase==='seek'&&splats)splats.count=splatI=0;
    }
    const prev=G.me;
    for(const p of m.actors){
      const b=actor(p,p.v,p.preview&&p.id!=='you'?'dog':p.team,p.id,remap||changed&&(phase!=='seek'||!!p.hunter));
      if(p.hunter)actor(p,p.hunter,'dog',p.id+'#h',false);
      if (b === G.me && b.team === 'cat') {
        if (remap) resetStamina(b);
        if (reset && p.endurance) {
          const {stamina, exhausted, staminaDelay} = p.endurance;
          Object.assign(b, {stamina, exhausted, staminaDelay});
        }
      }
      G.likes[p.id]=p.likes;clones(p);
      if(phase==='seek'&&m.st.mode==='double'&&m.st.players.you.found.includes(p.id)){
        b.c.root.visible=false;
        for(const d of G.decoys)if(d.decoyOf===p.id)d.c.root.visible=false;
      }
      if(phase==='seek'&&m.st.mode!=='double'&&m.st.players[p.id].out){
        b.out=true;b.c.root.visible=false;
      }
    }
    if(G.lobby){
      G.lobby.roster=m;G.lobby.n=m.actors.length;G.lobby.max=m.settings.maxPlayers;
      for(const e of G.ents)if(!m.st.players[e.id])discard(e);
    }
    if(reset&&(phase==='lobby'||phase==='prep')&&Object.keys(SG.party.outfit()).length){
      const session=G.net;
      setTimeout(()=>{if(G.net===session&&G.state.phase===phase)SG.net.snapshot();},150);
    }
    if(reset)bus.emit('mode',{mode:'play',side:G.me.team,lobby:!!G.lobby,breed:G.me.breed,gameMode:m.settings.mode});
    if(prev!==G.me&&G.me.team==='dog'&&!reset)bus.emit('role',{team:'dog'});
    for(const ev of m.events){
      if(ev.type==='phase')continue;
      if(ev.type==='infected')bus.emit('infected',ev);
      else onEvent(ev);
    }
    if(changed&&phase!=='lobby'){
      if(phase==='seek'){
        G.cam.free=null;G.quietTime=0;
        if(G.paint.on)G.setPaintMode(false);
        G.net.poster=G.reverse;
      }
      if(phase==='reveal'){G.posterTime=0;enterReveal();}
      bus.emit('phase',{phase,left:m.st.left});
    }
    bus.emit('room',m);
  };
  G.networkAligned=function(){
    if(G.net.poster&&G.state.phase==='seek'){G.net.poster=false;openPoster();}
  };
  G.networkBlast=function(m){
    const d=ent(m.id+'#h')||ent(m.id);
    if(d)fire(d,V().fromArray(m.o),V().fromArray(m.dir),m);
    if(m.hit && m.slot!=null){
      const clone=G.decoys.find(e=>e.decoyOf===m.hit && e.slot===m.slot);
      popClone(clone,m.id,m.hit);
    }
  };
  G.ent = ent; G.place = function (id, x, y, z, yaw) { var e = ent(id); e.cling = null; e.ryOff = 0; e.x = x; e.y = y; e.z = z; if (yaw != null) e.yaw = yaw; e.vy = 0; place(e); e.c.root.updateMatrixWorld(true); };
  G.info = function () {
    var m = G.me, st = G.state;
    return { mode: G.mode, side: G.side, phase: st && st.phase, left: st && st.left, winner: st && st.winner, reason: st && st.reason, guide: G.guide, paintOn: G.paint.on,
      offFloor: cats().filter(function (c) { return c.bot && (c.cling || c.y - room.base(c.x, c.z) > 0.3); }).length, botCats: cats().filter(function (c) { return c.bot; }).length, gameMode: G.reverse?"reverse":st && st.mode, posterTime:G.posterTime, mirror:G.paint.mirror, lobby: G.lobby ? { t: G.lobby.t, on: G.lobby.on, n: G.lobby.n } : null, night: !!G.settings.night, splats: splatI, third: !!G.third, viewLock: !!G.viewLock, tags: !!G.tags, seeThrough: !!G.seeThrough,
      me: m && { id: m.id, team: m.team, x: m.x, y: m.y, z: m.z, yaw: m.yaw, pose: m.c.pose, embed: !!m.embed, exposed: !!m.exposed, out: m.out, speed: m.speed, sprint: false, stamina: m.stamina, exhausted: m.exhausted, staminaDelay: m.staminaDelay, cling: !!m.cling, clingN: m.cling ? m.cling.n : null, size: m.size, painted: m.team === 'cat' ? m.c.paintedRatio() : 0, sus: m.sus, fly: !!G.fly },
      players: st && st.players, undo: G.paint.undo.length, decoys: G.decoys.length, shots: G.shots.length, room: room.stats, draw: post.sceneCalls, tris: post.sceneTris };
  };

  window.render_game_to_text = function () { return JSON.stringify(G.info()); };
  window.advanceTime = function (ms) { G.step(ms/1000); };

  /* ------------------------------------------------------------------ capture states (?shot=...) */
  function freeCam(px, py, pz, tx, ty, tz, fov) { var w = SG.WS; G.cam.free = { p: V(px * w, py * w, pz * w), t: V(tx * w, ty * w, tz * w), fov: fov || 50 }; } // plan units
  function qcam(def) { var c = Q.get('cam'); var v = (c ? c.split(',').map(Number) : def); freeCam(v[0], v[1], v[2], v[3], v[4], v[5], v[6]); }
  function settle(n) { for (var i = 0; i < (n || 40); i++) G.ents.forEach(function (e) { place(e); e.c.update(0.05, rnd); }); }
  var SHOTS = {
    title: toTitle,
    room: function () { clearEnts(); G.mode = 'view'; qcam([0,1.34,-2,0,1.04,-6.8,62]); bus.emit('mode', { mode: 'view' }); },
    cats: function () { clearEnts(); G.mode = 'view'; CAT_KEYS.forEach(function (k, i) { spawn(k, SG.CATS[k], 'cat', { x: (i-1.5)*1.02, z: -4.65, yaw: 0.34-i*0.24 }); }); settle(); qcam([0,1.12,-1.94,0,0.62,-4.65,47]); bus.emit('lineup', { kind: 'cat' }); },
    dogs: function () { clearEnts(); G.mode = 'view'; DOG_KEYS.forEach(function (k, i) { spawn(k, SG.makeSpec(SG.DOGS[k], { collar: ['red', '', 'bell', 'scarf', '', 'red'][i] }), 'dog', { x: (i-1)*1.12, z: -4.65, yaw: 0.68-i*0.58 }); }); settle(); qcam([0,0.89,-2.1,0,0.39,-4.65,43]); bus.emit('lineup', { kind: 'dog' }); },
    poses: function () { G.mode = 'view'; var b = Q.get('breed') || 'mochi', row = +(Q.get('row') || 0); SG.POSE_LIST.slice(row * 3, row * 3 + 3).forEach(function (p, i) { var e = spawn('p' + i, SG.CATS[b] || SG.DOGS[b], 'cat', { x: -0.4 + i * 0.95, z: 1.75, yaw: 0.7, pose: p[0] }); demoPaint(e.c); }); settle(60); qcam([0.55, 0.8, 3.9, 0.55, 0.22, 1.75, 40]); bus.emit('lineup', { kind: 'pose', row: row }); },
    /* one pose seen from three sides (front-quarter, side, back-quarter) */
    pose3: function () { G.mode = 'view'; var b = Q.get('breed') || 'mochi', p = Q.get('pose') || 'side'; [0.6, -1.57, 2.6].forEach(function (yaw, i) { var e = spawn('p' + i, SG.CATS[b], 'cat', { x: -0.5 + i * 1.05, z: 1.75, yaw: yaw, pose: p }); e.c.frozen = Q.get('live') ? false : true; calico(e.c); }); settle(60); if (Q.get('adv')) G.ents.forEach(function (e) { e.c.frozen = false; e.c.speed = +Q.get('adv'); for (var k = 0; k < +(Q.get('n') || 7); k++) e.c.update(0.03, rnd); }); qcam([0.55, 0.85, 4.1, 0.55, 0.22, 1.75, 40]); bus.emit('lineup', { kind: 'pose3', pose: p }); },
    paint: function () { G.start('cat', Q.get('breed') || 'mochi'); G.place('you', 1.9, 0.012, 0.6, 2.3); G.cam.yaw = 2.5; G.cam.pitch = 0.22; G.cam.dist = 2.3; G.setPose(Q.get('pose') || 'sit'); G.setPaintMode(true); G.step(1.5); camera.updateMatrixWorld(true); autoCamo(G.me, 1, camera.position.clone()); G.me.c.eachTexel(function (x, y, z, n) { return /head|ear|pad|cheek|neck/.test(n) ? [255, 255, 255] : null; }); G.guide = 4; bus.emit('guide', { step: 4 }); if (SG.ui) SG.ui.P.setRGB([47, 75, 124]); },
    /* a white cat in paint mode, seen from the side: for the brush checks */
    paintblank: function () { G.start('cat', Q.get('breed') || 'mochi'); G.place('you', 1.9, 0.012, 0.6, 2.3); G.cam.yaw = 2.3 + Math.PI / 2 + (+Q.get('yaw') || 0); G.cam.pitch = Q.get('pitch') ? +Q.get('pitch') : 0.18; G.cam.dist = +Q.get('dist') || 2.0; if (Q.get('pose')) G.setPose(Q.get('pose')); G.setPaintMode(true); G.step(1.5); G.guide = 5; bus.emit('guide', { step: 5 }); },
    painted: function () { G.start('cat', Q.get('breed') || 'mochi'); G.place('you', 2.9, 0.42, 1.25, -2.0); G.setPose(Q.get('pose') || 'loaf'); G.cam.yaw = -2.2; G.cam.pitch = 0.3; G.cam.dist = 2.2; G.step(1.5); camera.updateMatrixWorld(true); autoCamo(G.me, 1, camera.position.clone()); },
    dogfp: function () { G.start('dog', Q.get('breed') || 'shiba'); G.skip(); G.place('you', -1.76, 0, -3.35, 2.51); G.me.pitch = 0.04; G.step(0.3); },
    reveal: function () { G.start('dog', 'shiba'); G.skip(); G.step(0.2); var c0 = ent('cat0'), c = c0.c.center(V()); var o = V(c.x * 0.5, 0.7, c.z * 0.5); fire(G.me, o, V().subVectors(c, o).normalize()); G.step(0.5); dispatch({ type: "tick", dt: 999 }); G.step(1.2); }
  };
  G.SHOTS = SHOTS;
  window.render_game_to_text = function () { return JSON.stringify(G.info()); };
  window.advanceTime = function (ms) { G.step(ms/1000, 90); };
})();
