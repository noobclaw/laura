/* 貓躲狗找 — paintable vinyl bipeds. The skin, UV atlas, picking and contact solver
   share the same bind mesh. Older slab/lathe builds remain available to preview tools. */
(function () {
  'use strict';
  var SG = (window.SG = window.SG || {});
  var D2R = Math.PI / 180, PI = Math.PI;
  function lerp(a, b, t) { return a + (b - a) * t; }
  function clamp(x, a, b) { return x < a ? a : x > b ? b : x; }
  function sstep(a, b, x) { x = clamp((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); }
  function spow(v, e) { return v < 0 ? -Math.pow(-v, e) : Math.pow(v, e); }
  function capf(t, m) { t = clamp(t, 0, 1); return Math.pow(Math.max(0, 1 - Math.pow(t, m)), 1 / m); } // superellipse end profile

  /* ---------- lathe profiles (dogs): v in [0,1] -> [radius, y] ---------- */
  function ell(R, H) { return function (v) { var a = PI * v; return [R * Math.sin(a), -H * Math.cos(a)]; }; }
  function cap(L, r0, r1) {
    return function (v) {
      var a;
      if (v < 0.22) { a = v / 0.22 * PI / 2; return [r1 * Math.sin(a), -L - r1 * Math.cos(a)]; }
      if (v > 0.78) { a = (v - 0.78) / 0.22 * PI / 2; return [r0 * Math.cos(a), r0 * Math.sin(a)]; }
      var s = (v - 0.22) / 0.56; return [r1 + (r0 - r1) * s, -L * (1 - s)];
    };
  }
  function cone(h, w, pw) { return function (v) { return [w * Math.pow(1 - v, pw || 0.8) + 0.002 * (1 - v), h * (0.12 * v + 0.88 * v * v * (3 - 2 * v) * 0.5 + 0.44 * v)]; }; }

  /* ---------- builds ----------
     cats: len = torso length, hw/hh = torso half width / half height, sq = cross-section squareness (2 = ellipse, 4 = rounded
     slab, 9 = block), leg = visible leg length, headW/H/D = head half sizes, headUp = head centre above the spine.
     Shoulder height at scale 1 = leg + 2 * hh. bellyR/headR/chestR/hipR are kept for game.js (collision radius) and makeSpec. */
  /* cats are flat, ground-hugging mats with a cat's outline: len/hw/hh = slab length, half width, half thickness; plan = how round the
     corners are seen from above; stub = length of the four little legs; headW/H/D = the low head bump at the front. `leg` is only the
     jump class game.js reads (< 0.1 = low jumper). Top of the back when standing = stub + 2 * hh. */
  // Metres in bind space. Hips at y=0, +Z forward. Keep the jelly flag for saved builds.
  function vinyl(name, tag, coat, options) {
    var dog = coat !== 'jcat';
    var s = Object.assign({
      name:name, tag:tag, coat:coat, kind:dog?'dog':'cat', jelly:true,
      Rb:.165, Rh:.207, hc:.566, leg:.451, legRad:dog?.079:.072, arm:.448, armR:dog?.064:.058,
      scale:.77, depth:dog?.74:.56, headDepth:dog?.78:.70, wide:1.12, shoulder:.158, hip:.092,
      ear:{type:'point', h:.166, w:.095, spread:.61, tilt:15},
      tail:dog?{len:.30,r0:.047,r1:.041,up:107,curl:28}:false,
      eye:.026, snout:.114, collar:dog?'red':null
    },options);
    s.bellyR=s.chestR=s.hipR=s.Rb; s.headR=s.headW=s.Rh; s.len=.75;
    return s;
  }
  var CATS = {
    mochi:vinyl('長腿貓仔','標準','jcat'),
    daifuku:vinyl('圓滾胖貓','豐滿','jcat',{scale:.79,depth:.65,headDepth:.73,Rb:.284,Rh:.232,hc:.585,leg:.409,legRad:.109,arm:.367,armR:.085,shoulder:.215,hip:.132,
      ear:{type:'point',h:.147,w:.105,spread:.62,tilt:26}}),
    tofu:vinyl('方塊貓磚','方塊','jcat',{scale:.765,depth:.54,headDepth:.68,square:6,Rb:.212,Rh:.22,leg:.422,shoulder:.192,hip:.112,
      ear:{type:'point',h:.145,w:.092,spread:.67,tilt:10}}),
    origami:vinyl('稜角折紙貓','折面','jcat',{faceted:true,Rb:.19,wide:1.25,headDepth:.56,depth:.53,
      ear:{type:'point',h:.214,w:.116,spread:.67,tilt:13}}),
    muscle:vinyl('猛男肌肉貓','健美','jcat',{muscle:true,Rb:.196,Rh:.178,wide:1.18,depth:.62,
      shoulder:.291,armR:.107,arm:.472,legRad:.087,hip:.103,hc:.583,headDepth:.67}),
    azuki:vinyl('迷你小貓','迷你','jcat',{scale:.56,depth:.55,Rh:.235,ear:{type:'round',h:.153,w:.108,spread:.71,tilt:32}}),
    octopus:vinyl('章魚觸手貓','觸手','jcat',{octopus:true,Rb:.244,Rh:.268,hc:.61,wide:1.1,
      depth:.52,headDepth:.59,shoulder:.19,hip:.076,leg:.296,arm:.334,armR:.065,scale:.85,
      ear:{type:'round',h:.125,w:.088,spread:.71,tilt:25}})
  };
  var DOGS = {
    shiba:vinyl('柴犬獵手','柴色','jshiba',{scale:1.08,Rb:.18,Rh:.224,shoulder:.175,ear:{type:'point',h:.156,w:.101,spread:.61,tilt:18}}),
    corgi:vinyl('柯基獵手','短腿','jcorgi',{scale:1.10,Rb:.22,Rh:.231,leg:.338,legRad:.094,hip:.112,shoulder:.19,collar:'bell',
      ear:{type:'flop',h:.202,w:.1,spread:.86,tilt:141}}),
    husky:vinyl('二哈獵手','藍眼','jhusky',{scale:1.08,Rb:.185,Rh:.222,shoulder:.18,eye:.034,eyeColor:0x39bafa,collar:'scarf'})
  };
  SG.CATS = SG.JELLY_CATS = CATS;
  SG.DOGS = SG.JELLY_DOGS = DOGS;
  /* ears / tail / collar can be chosen separately from the build */
  SG.CRITTER_OPTIONS = {
    cat: { ear: [['', '原本'], ['point', '立耳'], ['fold', '摺耳'], ['big', '大耳'], ['round', '圓耳']] },
    dog: { ear: [['', '原本'], ['point', '立耳'], ['flop', '垂耳'], ['fold', '摺耳']], tail: [['', '原本'], ['curl', '捲尾'], ['nub', '短尾'], ['long', '長尾'], ['pom', '毛球尾']], collar: [['', '原本'], ['red', '紅項圈'], ['bell', '鈴鐺'], ['scarf', '領巾']] }
  };
  SG.makeSpec = function (base, o) {
    o = o || {}; var S = {}, k; for (k in base) S[k] = base[k];
    var HR = S.headR, L = S.len, dog = S.kind === 'dog', lr = dog ? S.legRad : S.legRad * 0.8;
    var E = { point: { type: 'point', h: HR * 0.6, w: HR * 0.42, spread: 0.72, tilt: dog ? 28 : 34 }, fold: { type: 'tab', h: HR * 0.36, w: HR * 0.4, spread: 0.76, tilt: dog ? 60 : 52 }, big: { type: 'point', h: HR * 0.95, w: HR * 0.52, spread: 0.72, tilt: 36 }, round: { type: 'round', h: HR * 0.42, w: HR * 0.42, spread: 0.74, tilt: 44 }, flop: { type: 'flop', h: HR * 0.8, w: HR * 0.46, spread: 0.8, tilt: 102 } };
    var T = { long: { len: L * 0.3, r0: lr * 0.7, r1: lr * 0.45, up: 92, curl: 2, flat: 0.5, y: 0 }, nub: { len: 0.05, r0: lr * 0.8, r1: lr * 0.7, up: 90, curl: 0, flat: 0.5, y: 0 }, curl: { len: L * 0.24, r0: lr, r1: lr * 0.9, up: 108, curl: 28, flat: 0.5, y: 0.01 }, pom: { len: L * 0.18, r0: lr * 0.6, r1: lr * 1.2, up: 100, curl: 0, bushy: true, flat: 0.8, y: 0.01 } };
    if (o.ear && E[o.ear]) { S.ear = E[o.ear]; S.earPom = false; }
    if (dog && o.tail && T[o.tail]) { S.tail = T[o.tail]; S.tailPomOff = !T[o.tail].pom; }
    if (o.collar) S.collar = o.collar;
    return S;
  };

  /* ---------- dog poses: degrees [x,y,z] per joint; sh/el/hp/kn apply to both sides (y,z mirrored) ---------- */
  var POSES = {
    stand: {},
    sit: { pivot: [-38, 0, 0], chest: [-6, 0, 0], neck: [20, 0, 0], head: [22, 0, 0], sh: [36, 0, 0], el: [6, 0, 0], hp: [-62, 0, -8], kn: [128, 0, 0], t0: [35, 40, 0], t1: [0, 30, 0], t2: [0, 30, 0], t3: [0, 25, 0] },
    loaf: { sh: [72, 0, 0], el: [-158, 0, 0], hp: [-74, 0, -8], kn: [156, 0, 0], chest: [-4, 0, 0], neck: [-6, 0, 0], head: [4, 0, 0], t0: [-30, 64, 0], t1: [0, 50, 0], t2: [0, 48, 0], t3: [0, 42, 0] },
    stretch: { pivot: [24, 0, 0], chest: [10, 0, 0], sh: [-104, 0, 0], el: [0, 0, 0], hp: [-26, 0, 0], kn: [4, 0, 0], neck: [-26, 0, 0], head: [-20, 0, 0], t0: [-30, 0, 0], t1: [-18, 0, 0], t2: [-18, 0, 0] },
    side: { pivot: [0, 0, 88], chest: [0, -6, 0], hip: [0, 6, 0], neck: [6, 0, 0], head: [0, 0, 6], shL: [-34, 0, 0], shR: [-48, 0, -18], elL: [28, 0, 0], elR: [40, 0, 0], hpL: [26, 0, 0], hpR: [38, 0, -18], knL: [-30, 0, 0], knR: [-44, 0, 0], t0: [-22, 0, 0], t1: [-10, 0, 0], t2: [-8, 0, 0] },
    curl: { pivot: [0, 0, 62], chest: [0, -58, 0], hip: [0, 58, 0], neck: [10, -50, 0], head: [20, -42, 0], sh: [-70, 0, 0], el: [120, 0, 0], hp: [-70, 0, 0], kn: [130, 0, 0], t0: [-36, 64, 0], t1: [0, 56, 0], t2: [0, 56, 0], t3: [0, 50, 0] },
    belly: { pivot: [0, 0, 176], chest: [-8, 10, 0], hip: [8, -6, 0], neck: [-30, 16, 0], head: [-34, 20, 0], shL: [-50, 0, -18], shR: [-30, 0, 18], elL: [96, 0, 0], elR: [80, 0, 0], hpL: [40, 0, -26], hpR: [26, 0, 26], knL: [-84, 0, 0], knR: [-60, 0, 0], t0: [-40, 30, 0], t1: [0, 22, 0], t2: [0, 22, 0] },
    hind: { pivot: [-78, 0, 0], chest: [-4, 0, 0], neck: [34, 0, 0], head: [40, 0, 0], shL: [58, 0, -10], shR: [58, 0, 10], el: [-96, 0, 0], hp: [74, 0, 0], kn: [4, 0, 0], t0: [86, 0, 0], t1: [-26, 0, 0], t2: [-26, 0, 0] },
    arch: { chest: [46, 0, 0], hip: [-46, 0, 0], neck: [-30, 0, 0], head: [-10, 0, 0], sh: [-42, 0, 0], el: [0, 0, 0], hp: [42, 0, 0], kn: [0, 0, 0], t0: [-70, 0, 0], t1: [-14, 0, 0], t2: [-6, 0, 0], t3: [14, 0, 0], earL: [30, 0, 0], earR: [30, 0, 0] },
    crouch: { sh: [-42, 0, 0], el: [84, 0, 0], hp: [-44, 0, 0], kn: [88, 0, 0], neck: [26, 0, 0], head: [-18, 0, 0], t0: [38, 0, 0], t1: [10, 0, 0] },
    box: { pivot: [-36, 0, 0], chest: [-8, 0, 0], neck: [24, 0, 0], head: [16, 0, 0], sh: [40, 0, 0], el: [2, 0, 0], hp: [-66, 0, -6], kn: [136, 0, 0], t0: [50, 78, 0], t1: [0, 62, 0], t2: [0, 58, 0], t3: [0, 50, 0] },
    sphinx: { sh: [-84, 0, 0], el: [0, 0, 0], hp: [-72, 0, -10], kn: [156, 0, 0], chest: [-12, 0, 0], neck: [-20, 0, 0], head: [-8, 0, 0], t0: [-20, 20, 0], t1: [0, 16, 0], t2: [0, 16, 0] },
    hang: { pivot: [26, 0, 0], chest: [26, 0, 0], neck: [34, 0, 0], head: [20, 0, 0], sh: [-36, 0, 0], el: [10, 0, 0], hp: [-70, 0, -12], kn: [150, 0, 0], t0: [-40, 0, 0], t1: [-10, 0, 0] },
    pawsup: { pivot: [-62, 0, 0], chest: [-10, 0, 0], neck: [30, 0, 0], head: [20, 0, 0], shL: [-70, 0, -8], shR: [-70, 0, 8], el: [-30, 0, 0], hp: [60, 0, 0], kn: [4, 0, 0], t0: [70, 0, 0], t1: [-20, 0, 0], t2: [-20, 0, 0] },
    roll: { pivot: [0, 0, 176], chest: [-6, 14, 0], hip: [6, -14, 0], neck: [-26, 0, 0], head: [-26, 0, 0], sh: [-40, 0, 0], el: [90, 0, 0], hp: [34, 0, 0], kn: [-74, 0, 0], t0: [-40, 0, 0], emote: true }
  };

  /* ---------- cat poses: f(amount 0..1, D = body dimensions) -> joint degrees + shape controls ----------
     keys: joints as above; pivot [x,y,z] deg; S [x,y,z] whole-figure scale; m [log, ball] shape targets 0..1;
     leg [front, hind] leg length 0..1 (0 = drawn in completely); g [zmin, zmax] = which part of the body rests on the ground */
  function L3(a, b, t) { return [lerp(a[0], b[0], t), lerp(a[1], b[1], t), lerp(a[2], b[2], t)]; }
  var CPOSE = {
    stand: { label: '站立', amt: 0.5, f: function () { return {}; } },
    crouch: { label: '壓低', amt: 0.5, f: function () { return { leg: [0.4, 0.4], S: [1.05, 0.72, 1.05] }; } },
    /* page 1: the eight simple shapes, all starting from the flat mat */
    ball: { label: '貓球', hint: '鬆 ↔ 緊', amt: 0.6, f: function (a) { return { m: [0, 1, 0], leg: [0, 0], S: [lerp(1.1, 0.93, a), lerp(0.88, 0.93, a), lerp(1.28, 0.93, a)] }; } },
    loaf: { label: '吐司', hint: '微鼓 ↔ 方塊', amt: 0.7, f: function (a) { return { m: [lerp(0.5, 1, a), 0, 0], leg: [0, 0], S: [lerp(1, 1.12, a), lerp(1, 1.05, a), lerp(0.96, 0.72, a)] }; } },
    bolster: { label: '捲筒', hint: '短粗 ↔ 細長', amt: 0.4, f: function (a) { return { m: [1, 0, 0], leg: [0, 0], S: [lerp(1, 0.74, a), lerp(1, 0.74, a), lerp(1, 1.7, a)] }; } },
    pancake: { label: '貓餅', hint: '厚 ↔ 薄', amt: 0.75, f: function (a) { return { leg: [0, 0], S: [lerp(1, 1.14, a), lerp(0.85, 0.28, a), lerp(1, 1.14, a)] }; } },
    arch: { label: '拱橋', hint: '低 ↔ 高', amt: 0.8, f: function (a) { return { m: [0, 0, lerp(0.45, 1, a)], leg: [0, 0] }; } },
    lsit: { label: '摺角', hint: '斜 ↔ 直角', amt: 0.85, f: function (a) { return { chest: [-lerp(35, 100, a), 0, 0], leg: [0, 0] }; } },
    tall: { label: '直立', hint: '板 ↔ 柱', amt: 0.3, f: function (a) { return { pivot: [-90, 0, 0], m: [a, 0, 0], leg: [0, 0] }; } },
    drape: { label: '掛邊', hint: '斜掛 ↔ 垂直', amt: 0.8, f: function (a, D) { return { chest: [lerp(40, 96, a), 0, 0], leg: [0, 0], g: [-9, D.zb2 - 0.03] }; } },
    /* page 2 */
    sit: { label: '抬頭', hint: '低 ↔ 高', amt: 0.5, f: function (a) { var p = lerp(20, 72, a); return { chest: [-p, 0, 0], neck: [p * 0.45, 0, 0], head: [p * 0.2, 0, 0] }; } },
    side: { label: '側立', hint: '伸腳 ↔ 收腳', amt: 0.6, f: function (a) { var lg = clamp((0.42 - a) / 0.08, 0, 1); return { pivot: [0, 0, 90], leg: [lg, lg] }; } },
    sphinx: { label: '趴臥', hint: '低頭 ↔ 仰頭', amt: 0.5, f: function (a) { return { neck: [-lerp(6, 40, a), 0, 0], head: [lerp(0, 12, a), 0, 0] }; } },
    stretch: { label: '斜坡', hint: '緩 ↔ 陡', amt: 0.5, f: function (a, D) { var p = lerp(8, 30, a); return { pivot: [p, 0, 0], hp: [-p, 0, 0], leg: [0, clamp(D.L * 0.86 * Math.sin(p * D2R) / D.H, 1, 9)] }; } },
    belly: { label: '翻肚', hint: '舉腳 ↔ 收腳', amt: 0.3, f: function (a) { var lg = clamp((0.42 - a) / 0.08, 0, 1); return { pivot: [0, 0, 180], leg: [lg * 1.4, lg * 1.4], shL: [-20, 0, -20], shR: [-20, 0, 20], hpL: [20, 0, -20], hpR: [20, 0, 20] }; } },
    curl: { label: '彎月', hint: '微彎 ↔ 半圈', amt: 0.6, f: function (a) { var t = lerp(22, 84, a); return { leg: [0, 0], chest: [0, t, 0], hip: [0, -t, 0], neck: [0, t * 0.35, 0] }; } },
    box: { label: '方塊', hint: '扁 ↔ 高', amt: 0.6, f: function (a) { return { m: [1, 0, 0], leg: [0, 0], S: [1.06, lerp(0.9, 1.3, a), lerp(0.52, 0.42, a)] }; } },
    pawsup: { label: '斜靠', hint: '斜 ↔ 貼牆', amt: 0.5, f: function (a) { return { pivot: [-lerp(38, 84, a), 0, 0], leg: [0, 0] }; } },
    roll: { label: '打滾', amt: 0.3, emote: true, f: function () { return { pivot: [0, 0, 180], leg: [1.4, 1.4] }; } }
  };
  // Local rotations in degrees. Paired limbs mirror about the sagittal plane.
  function pose(label,hint,f,walkable,amt) {
    return {label:label,hint:hint,f:f,walkable:!!walkable,amt:amt==null?.5:amt};
  }
  // Aim the two bones independently, then express the second rotation in elbow space.
  function reach(p,side,upper,lower){
    var down=new THREE.Vector3(0,-1,0);
    function aim(dir){return new THREE.Quaternion().setFromUnitVectors(down,new THREE.Vector3(...dir).normalize());}
    function angles(q){var v=new THREE.Euler().setFromQuaternion(q,'YXZ');return [v.x/D2R,v.y/D2R,v.z/D2R];}
    var u=aim(upper);
    p['sh'+side]=angles(u);
    p['el'+side]=angles(u.invert().multiply(aim(lower)));
    return p;
  }
  function idle(a,D) {
    if (D.dog) {
      var p=reach({},'L',[-.032,-.181,.142],[.035,.022,.21]);
      return reach(p,'R',[.032,-.181,.142],[-.035,.022,.21]);
    }
    return {sh:[3,0,-D.splay],el:[-12,0,4]};
  }
  var JPOSE = {
    stand:pose('站立','',idle),
    crouch:pose('壓低','',function(a,D){return Object.assign(idle(a,D),{hp:[-64,0,-12],kn:[116,0,0],ank:[-52,0,0],chest:[25,0,0],neck:[-23,0,0],S:[1.03,.87,1.03]});}),
    tuck:pose('縮成肉團','鬆 ↔ 緊',function(a,D){return {m:[1,0,0],leg:[.001,.001],S:[1,.93-.16*a,1],neck:[D.square?0:8,0,0],earLS:TINY,earRS:TINY};}),
    splits:pose('一字馬劈腿','左右 ↔ 前後',function(a){return {hpL:[0,90*a,-90],hpR:[0,90*a,90],sh:[0,0,-78],el:[0,0,-26],head:[-14,0,9]};},false,0),
    handstand:pose('倒立','併腿 ↔ 張腿',function(a,D){var k=Math.max(1,.455/D.arm);return {pivot:[0,0,180],shLS:[1,k,1],shRS:[1,k,1],sh:[0,0,-160],el:[0,0,-23],hp:[0,0,-4-42*a],earLS:[.7,.28,.65],earRS:[.7,.28,.65]};}),
    starfish:pose('仰躺大字','收攏 ↔ 展開',function(a){return {pivot:[-90,0,0],sh:[0,-13,-51-89*a],hp:[16,0,-10-46*a],S:[1,1,.8]};},false,.72),
    prone:pose('趴平貼地','貼身 ↔ 前伸',function(a){return {pivot:[90,0,0],sh:[-15+30*a,0,-14-151*a],el:[0,0,-13*a],hp:[-12,0,-12],ank:[72,0,0],S:[1,1,.74]};},false,.96),
    tpose:pose('魔性 T 字','併腳 ↔ 跨立',function(a){return {sh:[0,0,-90],hp:[0,0,-22*a]};},false,0),
    squat:pose('深蹲','淺 ↔ 深',function(a){var b=65+a*52;return {hp:[-b,-39,0],kn:[b+43,0,0],ank:[-43,0,0],sh:[-80,0,-23],el:[-32,0,0],chest:[21,0,0],neck:[-32,0,0]};},false,.93),
    kneel:pose('乖巧跪坐','挺直 ↔ 低頭',function(a){return {hp:[-65,0,-8],kn:[155,0,0],ank:[77,0,0],chest:[7,0,0],neck:[a*26,0,0],sh:[-12,0,-10],el:[-48,0,36]};}),
    facepalm:pose('捂臉走','下巴 ↔ 額頭',function(a,D){return reach({head:[8,0,8],shR:[2,0,D.splay],elR:[-12,0,-5]},'L',[-.042,.16*a-.04,.23],[.14,.202,.015]);},true),
    point:pose('指人走','向下 ↔ 向上',function(a,D){return {shL:[-55-70*a,0,0],shR:[12,0,D.splay],head:[0,-12,0]};},true),
    bothUp:pose('雙手舉高','張開 ↔ 併攏',function(a){return {sh:[0,0,-124-40*a],el:[0,0,-14],head:[-12,0,0]};},true,.9),
    pawsup:pose('招手挑釁','左 ↔ 右',function(a,D){return {shR:[-8,0,127],elR:[-4,0,18+52*a],shL:[0,0,-D.splay],head:[0,0,12]};},true),
    akimbo:pose('囂張叉腰','得意 ↔ 囂張',function(a){var p={chest:[-7,0,0],head:[-a*32,0,-7],hp:[0,0,-11]};
      [-1,1].forEach(function(s){reach(p,s<0?'L':'R',[s*.205,-.096,-.014],[-s*.154,-.105,.102]);});return p;},true),
    flamingo:pose('金雞獨立','低 ↔ 高',function(a){return {hpR:[-70-57*a,32,0],knR:[118,0,-28],sh:[0,0,-88],head:[-12,0,-14]};}),
    leanBack:pose('極限後仰','微仰 ↔ 下腰',function(a){var b=25+70*a;return {pivot:[-b,0,0],hp:[b-25,0,-12],kn:[38,0,0],ank:[-13,0,0],sh:[-29,0,-46],neck:[-14,0,0]};},false,.82),
    bend:pose('直角鞠躬','淺 ↔ 直角',function(a,D){var b=35+a*55,k=D.leg/(D.arm+.107);return {pivot:[b,0,0],hp:[-b,0,0],sh:[-b,0,-8],shLS:[1,k,1],shRS:[1,k,1]};},false,1),
    crossLeg:pose('盤腿打坐','放鬆 ↔ 入定',function(a){
      // Cross at different heights, then counter-rotate each ankle so the
      // long toes lie across the opposite shin instead of sticking straight up.
      return {hpL:[-94,-21,0],hpR:[-73,21,0],knL:[22,0,115],knR:[-12,0,-115],
        ankL:[72,-98,-116],ankR:[73,92,97],sh:[-20,0,-26],el:[-48,0,36],head:[a*22,0,0]};
    }),
    wallSplat:pose('壁虎貼牆','收 ↔ 張開',function(a){return {sh:[-12,0,-123],el:[-24,0,-22],hp:[-12,0,-23-a*40],kn:[16,0,16],S:[1,1,.64]};}),
    roll:{label:'打滾',amt:.3,emote:true,f:function(){return {pivot:[0,0,180]};}}
  };
  function PT(S) { return S && S.jelly ? JPOSE : CPOSE; }
  var ALIAS = {
    hind:'bothUp', hang:'bend', lieBack:'starfish', raiseArm:'pawsup', leanSide:'leanBack', armLean:'wallSplat',
    oneLeg:'flamingo', fold:'bend', ball:'tuck', loaf:'squat', pancake:'prone', bolster:'splits',
    arch:'prone', lsit:'crossLeg', tall:'bothUp', drape:'bend', sit:'kneel', side:'leanBack',
    sphinx:'prone', stretch:'bothUp', belly:'starfish', curl:'tuck', box:'tuck'
  };
  SG.POSES = POSES;
  SG.POSE_PAGES = [['tuck','splits','handstand','starfish','prone','tpose','squat','kneel'],
    ['facepalm','point','bothUp','pawsup','akimbo','flamingo','leanBack','bend','crossLeg','wallSplat']];
  SG.POSE_INFO = {};
  Object.keys(ALIAS).concat(Object.keys(JPOSE)).forEach(function(k){
    var p=JPOSE[ALIAS[k]||k];
    if(!POSES[k]) POSES[k]={};
    SG.POSE_INFO[k]={walkable:!!p.walkable,label:p.label,amount:p.amt,hint:p.hint};
  });
  SG.POSE_LIST = [['stand','站立']].concat(SG.POSE_PAGES.flat().map(function(k){return [k,JPOSE[k].label];}));

  /* =====================================================================================================
     mesh builder: joints + charts (vertices with skin weights and chart-space UVs) -> packed atlas, typed arrays,
     per-texel triangle/barycentric map (so a texel's 3D position is exactly what the renderer shows there)
     ===================================================================================================== */
  function Builder(A) {
    this.A = A; this.P = []; this.N = []; this.W = []; this.ST = []; this.CH = []; this.I = []; this.charts = [];
    this.jd = []; this.jmap = {}; this.MP = [null, null, null]; this.MN = [null, null, null]; // shape targets (absolute positions / normals for the vertices that have one)
  }
  var BP = Builder.prototype;
  BP.joint = function (name, parent, x, y, z, rx, ry, rz) {
    var m = new THREE.Matrix4().compose(new THREE.Vector3(x || 0, y || 0, z || 0), new THREE.Quaternion().setFromEuler(new THREE.Euler((rx || 0) * D2R, (ry || 0) * D2R, (rz || 0) * D2R)), new THREE.Vector3(1, 1, 1));
    var p = parent ? this.jmap[parent] : null, w = p ? p.w.clone().multiply(m) : m.clone();
    var j = { name: name, parent: p ? p.i : -1, pos: [x || 0, y || 0, z || 0], rot: [rx || 0, ry || 0, rz || 0], w: w, i: this.jd.length };
    this.jd.push(j); this.jmap[name] = j; return j;
  };
  BP.vert = function (p, n, w, s, t, ch) { this.P.push(p[0], p[1], p[2]); this.N.push(n[0], n[1], n[2]); this.W.push(w); this.ST.push(s, t); this.CH.push(ch); return this.P.length / 3 - 1; };
  BP.chart = function (name, w, h, o) {
    o = o || {}; var c = { name: name, w: w, h: h, dens: o.dens || 1, fixed: o.fixed || 0, block: o.block == null ? -1 : o.block, inner: o.inner, joint: o.joint, v0: this.P.length / 3, i0: this.I.length, id: this.charts.length, o: o.o || null, r0: o.r0 || 0, anchor: o.anchor || null };
    this.charts.push(c); return c;
  };
  BP.end = function (c) { c.v1 = this.P.length / 3; c.i1 = this.I.length; };

  /* normals of a ring grid P[(k*(NA+1)+i)*3] (column NA repeats column 0); rings that collapse to a point get the axis direction */
  function gridNormals(P, NR, NA, out) {
    var C = NA + 1, k, i, o, sgn = 0, pole = [];
    for (k = 0; k <= NR; k++) {
      var k0 = Math.max(0, k - 1), k1 = Math.min(NR, k + 1), rc = [0, 0, 0], rad = 0;
      for (i = 0; i < NA; i++) { o = (k * C + i) * 3; rc[0] += P[o] / NA; rc[1] += P[o + 1] / NA; rc[2] += P[o + 2] / NA; }
      for (i = 0; i < NA; i++) { o = (k * C + i) * 3; rad = Math.max(rad, Math.hypot(P[o] - rc[0], P[o + 1] - rc[1], P[o + 2] - rc[2])); }
      pole.push(rad < 1e-6);
      for (i = 0; i <= NA; i++) {
        var ii = i % NA, a = (k * C + (ii + 1) % NA) * 3, b = (k * C + (ii + NA - 1) % NA) * 3, d = (k1 * C + ii) * 3, e = (k0 * C + ii) * 3, q = (k * C + i) * 3;
        var ux = P[a] - P[b], uy = P[a + 1] - P[b + 1], uz = P[a + 2] - P[b + 2], vx = P[d] - P[e], vy = P[d + 1] - P[e + 1], vz = P[d + 2] - P[e + 2];
        var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, l = Math.hypot(nx, ny, nz);
        if (rad < 1e-6 || l < 1e-14) { // a ring that collapses to a point: straight away from the neighbouring ring
          var kn = k === 0 ? 1 : k === NR ? NR - 1 : k, m = [0, 0, 0];
          for (var t = 0; t < NA; t++) { var oo = (kn * C + t) * 3; m[0] += P[oo] / NA; m[1] += P[oo + 1] / NA; m[2] += P[oo + 2] / NA; }
          nx = rc[0] - m[0]; ny = rc[1] - m[1]; nz = rc[2] - m[2]; l = Math.hypot(nx, ny, nz) || 1; pole[k] = true;
        } else if (i < NA) sgn += (nx * (P[q] - rc[0]) + ny * (P[q + 1] - rc[1]) + nz * (P[q + 2] - rc[2])) / l;
        out[q] = nx / l; out[q + 1] = ny / l; out[q + 2] = nz / l;
      }
    }
    if (sgn < 0) for (k = 0; k <= NR; k++) if (!pole[k]) for (i = 0; i <= NA; i++) { o = (k * C + i) * 3; out[o] = -out[o]; out[o + 1] = -out[o + 1]; out[o + 2] = -out[o + 2]; }
    for (k = 0; k <= NR; k++) if (pole[k]) { // a pole looks the way its ring of neighbours looks on average
      var kk = k; while (kk < NR && pole[kk] && k < NR / 2) kk++; while (kk > 0 && pole[kk] && k >= NR / 2) kk--;
      var sx = 0, sy = 0, sz = 0; for (i = 0; i < NA; i++) { o = (kk * C + i) * 3; sx += out[o]; sy += out[o + 1]; sz += out[o + 2]; }
      var sl = Math.hypot(sx, sy, sz); if (sl < 1e-6) { sx = out[k * C * 3]; sy = out[k * C * 3 + 1]; sz = out[k * C * 3 + 2]; sl = Math.hypot(sx, sy, sz) || 1; }
      for (i = 0; i <= NA; i++) { o = (k * C + i) * 3; out[o] = sx / sl; out[o + 1] = sy / sl; out[o + 2] = sz / sl; }
    }
    return out;
  }
  /* skin weights along a chain of joints: bounds[i] is where names[i] hands over to names[i+1], blended over +-widths[i] */
  function chainW(names, bounds, widths, x) {
    var tt = [1], out = [], q, n = names.length;
    for (q = 0; q < n - 1; q++) tt.push(sstep(bounds[q] - widths[q], bounds[q] + widths[q], x)); tt.push(0);
    for (q = 0; q < n; q++) { var w = tt[q] * (1 - tt[q + 1]); if (w > 1e-4) out.push([names[q], w]); }
    return out;
  }
  /* ring where an end cap turns from "end face" into "side wall" (45 degrees), counted from the pole */
  function capCut(G, fromEnd) {
    var C = G.NA + 1, P = G.P, top = (G.NA >> 1), prev = null, k, n = 0;
    for (k = fromEnd ? G.NR : 0; fromEnd ? k > G.NR - 9 : k < 9; k += fromEnd ? -1 : 1, n++) {
      var o = (k * C + top) * 3, b = (k * C) * 3, r = Math.abs(P[o + 1] - P[b + 1]) / 2, z = P[o + 2];
      if (prev && n > 2 && Math.abs(z - prev[1]) > Math.abs(r - prev[0])) return fromEnd ? k + 1 : k - 1;
      prev = [r, z];
    }
    return fromEnd ? G.NR - 4 : 4;
  }
  /* is the (k,i)->(k,i+1)->(k+1,i) winding outward? */
  function gridFlip(P, Nn, NR, NA) {
    var C = NA + 1, s = 0;
    for (var k = 0; k < NR; k++) for (var i = 0; i < NA; i += 3) {
      var a = (k * C + i) * 3, b = a + 3, c = ((k + 1) * C + i) * 3;
      var ux = P[b] - P[a], uy = P[b + 1] - P[a + 1], uz = P[b + 2] - P[a + 2], vx = P[c] - P[a], vy = P[c + 1] - P[a + 1], vz = P[c + 2] - P[a + 2];
      s += (uy * vz - uz * vy) * Nn[a] + (uz * vx - ux * vz) * Nn[a + 1] + (ux * vy - uy * vx) * Nn[a + 2];
    }
    return s < 0;
  }
  /* put rings k0..k1 of a grid into a chart. type 'unroll' (u = arc length round the ring, v = length along) or 'planar' (ax = [uAxis, vAxis]) */
  BP.gridChart = function (name, G, k0, k1, type, o) {
    o = o || {}; var P = G.P, Nn = G.N, NA = G.NA, C = NA + 1, k, i, self = this;
    var ring = [], vv = [0], W = o.width || 0, mn = [1e9, 1e9], mx = [-1e9, -1e9], ax = o.ax || [0, 1];
    for (k = k0; k <= k1; k++) { // arc length round each ring, and mean distance to the previous ring
      var acc = [0], d = 0;
      for (i = 0; i < NA; i++) { var a = (k * C + i) * 3, b = (k * C + i + 1) * 3; acc.push(acc[i] + Math.hypot(P[b] - P[a], P[b + 1] - P[a + 1], P[b + 2] - P[a + 2]) * (o.uw ? o.uw(i) : 1)); }
      ring.push(acc); if (!o.width) W = Math.max(W, acc[NA]);
      if (k > k0) { for (i = 0; i < NA; i++) { a = (k * C + i) * 3; b = ((k - 1) * C + i) * 3; d += Math.hypot(P[b] - P[a], P[b + 1] - P[a + 1], P[b + 2] - P[a + 2]) / NA; } vv.push(vv[k - k0 - 1] + d); }
      for (i = 0; i < NA; i++) { a = (k * C + i) * 3; mn[0] = Math.min(mn[0], P[a + ax[0]]); mx[0] = Math.max(mx[0], P[a + ax[0]]); mn[1] = Math.min(mn[1], P[a + ax[1]]); mx[1] = Math.max(mx[1], P[a + ax[1]]); }
    }
    var H = vv[vv.length - 1], ch = type === 'planar' ? this.chart(name, mx[0] - mn[0], mx[1] - mn[1], o) : this.chart(name, W, H, o);
    var base = this.P.length / 3;
    for (k = k0; k <= k1; k++) for (i = 0; i <= NA; i++) {
      var q = (k * C + i) * 3, s, t, acc2 = ring[k - k0];
      if (type === 'planar') { s = P[q + ax[0]] - mn[0]; if (o.flip) s = (mx[0] - mn[0]) - s; t = P[q + ax[1]] - mn[1]; }
      else { s = (acc2[NA] > 1e-7 ? acc2[i] / acc2[NA] : i / NA) * W; t = vv[k - k0]; }
      var vi = this.vert([P[q], P[q + 1], P[q + 2]], [Nn[q], Nn[q + 1], Nn[q + 2]], G.W(k, i % NA), s, t, ch.id);
      if (G.M) G.M.forEach(function (M, mi) { if (!M) return; if (!self.MP[mi]) { self.MP[mi] = {}; self.MN[mi] = {}; } self.MP[mi][vi] = [M.P[q], M.P[q + 1], M.P[q + 2]]; self.MN[mi][vi] = [M.N[q], M.N[q + 1], M.N[q + 2]]; });
    }
    var flip = G.flip;
    for (k = k0; k < k1; k++) for (i = 0; i < NA; i++) {
      var A0 = base + (k - k0) * C + i, B0 = A0 + 1, C0 = A0 + C, D0 = C0 + 1;
      if (flip) this.I.push(A0, C0, B0, B0, C0, D0); else this.I.push(A0, B0, C0, B0, D0, C0);
    }
    this.end(ch); ch.vlen = H; ch.ulen = W; return ch;
  };

  /* a tube of rings in the local frame M: rings [{y, rx, rz, cx, cz, e}] (cross-section in the local xz plane, superellipse exponent e) */
  function tubeGrid(M, rings, NA, phi0, wfn) {
    var NR = rings.length - 1, C = NA + 1, P = new Float64Array((NR + 1) * C * 3), v = new THREE.Vector3();
    for (var k = 0; k <= NR; k++) {
      var r = rings[k], e = 2 / (r.e || 2);
      for (var i = 0; i <= NA; i++) {
        var ph = phi0 + (i % NA) / NA * PI * 2;
        v.set((r.cx || 0) + r.rx * spow(Math.cos(ph), e), r.y, (r.cz || 0) + r.rz * spow(Math.sin(ph), e)).applyMatrix4(M);
        var o = (k * C + i) * 3; P[o] = v.x; P[o + 1] = v.y; P[o + 2] = v.z;
      }
    }
    var Nn = gridNormals(P, NR, NA, new Float64Array(P.length));
    return { P: P, N: Nn, NR: NR, NA: NA, flip: gridFlip(P, Nn, NR, NA), W: function (k) { return wfn(rings[k], k); } };
  }

  /* ---------- the canvas cat ---------- */
  function catDims(S) {
    var D = { L: S.len, hw: S.hw, hh: S.hh, sq: S.sq || 5 }, L = D.L, hh = D.hh, hw = D.hw, blocky = D.sq > 6;
    D.leg = S.stub != null ? S.stub : S.leg;
    D.capm = blocky ? D.sq : 3; D.sqb = blocky ? D.sq : Math.max(D.sq, 6); D.hsq = blocky ? 6 : Math.min(D.sq, 3); D.lsq = blocky ? 6 : 2.6;
    D.zR = -L / 2; D.rcap = hh * (blocky ? 0.4 : 0.9); D.zc0 = D.zR + D.rcap;                    // the thin rounded edge at the back
    D.plan = clamp(S.plan == null ? 0.06 : S.plan, 0.012, L * 0.46); D.planm = S.planm || (blocky ? 6 : 2.3);  // corners seen from above
    D.hW = S.headW; D.hH = S.headH; D.hD = S.headD; D.hy = S.headUp != null ? S.headUp : D.hH - hh;   // chin level with the belly: the head is a low bump on the front edge
    D.zH = L / 2 + D.hD * 0.1; D.zF = D.zH + D.hD; D.fcap = D.hD * (blocky ? 0.5 : S.faceSq ? 0.7 : 1); D.fsq = S.faceSq || (D.hsq > 5 ? D.hsq : 3.2);
    D.zT0 = D.zH - D.hD * 1.0; D.zT1 = D.zH - D.hD * 0.1; D.zB0 = D.zT0; D.zB1 = D.zT1;
    D.rL = S.legRad; D.rP = S.paw; D.emb = 0.012; D.tuck = Math.min(hh * 0.55, 0.075); D.H = D.emb + D.leg; // leg pivot just inside the belly; a drawn-in leg is pulled up into the body
    D.zf = L / 2 - Math.max(0.065, D.plan * 0.5); D.zh = -D.zf; D.xl = planW(D, D.zf, L / 2) - D.rL - 0.016;
    D.zb1 = -0.13 * L; D.zb2 = 0.13 * L; D.bw = 0.105 * L;
    D.zb3 = D.zT0 + 0.012; D.zb4 = D.zH - D.hD * 0.45; if (D.zb3 < D.zb2 + D.bw + 0.01) D.zb3 = D.zb2 + D.bw + 0.01; if (D.zb4 < D.zb3 + 0.03) D.zb4 = D.zb3 + 0.03; D.bwn = Math.min(0.03, (D.zb4 - D.zb3) * 0.45, (D.zb3 - D.zb2 - D.bw) * 0.9);
    var hv = 8 * D.hW * D.hH * D.hD * 0.55; D.vol = 4 * hw * hh * L * 0.9 + hv;
    D.zE = L / 2 + hv / (4 * hw * hh * 0.95);                                 // front end of the head-less shapes (head volume drawn in)
    D.logS = Math.sqrt(hw * hh) * (S.logK || 1); D.logCap = D.logS * 0.85; D.logn = blocky ? 8 : 3.2;   // "log": the mat rolled up / puffed up into a bolster of the same volume
    D.archA = 172 * D2R; D.archR = (D.zE - D.zR) / D.archA;                   // "arch": the mat bent into a tent
    D.Rb = Math.pow(D.vol * 3 / (4 * PI), 1 / 3) * (blocky ? 0.84 : 1); D.bsq = blocky ? 5 : 2; D.zcb = 0.02;   // "ball"
    return D;
  }
  /* half width of the slab outline at z (rounded corners in plan); the slab runs from zR to zEnd */
  function planW(D, z, zEnd) {
    var a = D.hw;
    if (z < D.zR + D.plan) a *= capf((D.zR + D.plan - z) / D.plan, D.planm);
    if (z > zEnd - D.plan) a *= capf((z - (zEnd - D.plan)) / D.plan, D.planm);
    return a;
  }
  /* cross-section of the body at z: top, bottom, half width, exponents. mode 0 = the animal, 1 = log, 4 = plain slab without a head */
  function catSect(D, z, mode) {
    var T = D.hh, B = -D.hh, a, n = D.sq, nb = D.sqb, f = 1;
    if (mode === 1) {
      var s = D.logS, c = D.logCap; if (z > D.zE - c) f = capf((z - (D.zE - c)) / c, 2.6); if (z < D.zR + c) f = Math.min(f, capf((D.zR + c - z) / c, 2.6));
      return { T: s * f, B: -s * f, a: s * f, n: D.logn, nb: D.logn };
    }
    if (mode === 4) {
      if (z > D.zE - D.rcap) f = capf((z - (D.zE - D.rcap)) / D.rcap, D.capm); if (z < D.zc0) f = Math.min(f, capf((D.zc0 - z) / D.rcap, D.capm));
      return { T: T * f, B: B * f, a: planW(D, z, D.zE), n: n, nb: nb };
    }
    var wt = sstep(D.zT0, D.zT1, z), wb = sstep(D.zB0, D.zB1, z), aB = planW(D, z, D.L / 2), aH = D.hW * sstep(D.zT0 - D.hD * 0.5, D.zT1, z);
    a = Math.pow(Math.pow(aB, 6) + Math.pow(aH, 6), 1 / 6);
    T = lerp(D.hh, D.hy + D.hH, wt); B = lerp(-D.hh, D.hy - D.hH, wb); n = lerp(D.sq, D.hsq, wt); nb = lerp(D.sqb, Math.max(D.hsq, 4), wb);
    var zf0 = D.zF - D.fcap;
    if (z > zf0) { f = capf((z - zf0) / D.fcap, D.fsq); T = D.hy + (T - D.hy) * f; B = D.hy + (B - D.hy) * f; a *= f; }
    if (z < D.zc0) { f = capf((D.zc0 - z) / D.rcap, D.capm); T *= f; B *= f; }
    return { T: T, B: B, a: a, n: n, nb: nb };
  }
  function catBody(D, NA) {
    // ring stations
    var zs = [], j, nc = 6, nf = 7, z, zm = Math.min(D.zT0, D.zB0), zf0 = D.zF - D.fcap;
    for (j = 0; j < nc; j++) zs.push(D.zc0 - D.rcap * Math.cos(j / nc * PI / 2));
    var n1 = Math.max(5, Math.ceil((zm - D.zc0) / 0.026)); for (j = 0; j < n1; j++) zs.push(lerp(D.zc0, zm, j / n1));
    var n2 = Math.max(4, Math.ceil((zf0 - zm) / 0.02)); for (j = 0; j < n2; j++) zs.push(lerp(zm, zf0, j / n2));
    for (j = 0; j <= nf; j++) zs.push(zf0 + D.fcap * Math.sin(j / nf * PI / 2));
    var NR = zs.length - 1, C = NA + 1;
    // angles round the section: half way between even arc length and even parameter (more vertices on the rounded corners)
    var fine = 720, acc = [0], px = 0, py = -D.hh, i;
    for (i = 1; i <= fine; i++) { var ph = i / fine * PI * 2, e0 = 2 / (Math.cos(ph) > 0 ? D.sqb : D.sq), x = D.hw * spow(Math.sin(ph), e0), y = -D.hh * spow(Math.cos(ph), e0); acc.push(acc[i - 1] + Math.hypot(x - px, y - py)); px = x; py = y; }
    var phis = [], us = [], t = 0;
    for (i = 0; i <= NA; i++) { var tg = i / NA; while (t < fine && 0.5 * acc[t + 1] / acc[fine] + 0.5 * (t + 1) / fine < tg) t++; phis.push(Math.min(fine, t + (tg - (0.5 * acc[t] / acc[fine] + 0.5 * t / fine)) / Math.max(1e-9, (0.5 * (acc[Math.min(fine, t + 1)] - acc[t]) / acc[fine] + 0.5 / fine))) / fine * PI * 2); }
    phis[0] = 0; phis[NA] = PI * 2; for (i = 1; i < NA / 2; i++) phis[NA - i] = PI * 2 - phis[i]; phis[NA / 2] = PI;
    for (i = 0; i <= NA; i++) { var fi = phis[i] / (PI * 2) * fine, f0 = Math.floor(fi); us.push((acc[f0] + (acc[Math.min(fine, f0 + 1)] - acc[f0]) * (fi - f0)) / acc[fine]); }
    function fill(mode) {
      var P = new Float64Array((NR + 1) * C * 3), k, o;
      // length along the body for the ball mapping
      var sl = [0]; for (k = 1; k <= NR; k++) { var s0 = catSect(D, zs[k - 1], 0), s1 = catSect(D, zs[k], 0); sl.push(sl[k - 1] + Math.hypot(zs[k] - zs[k - 1], s1.T - s0.T)); }
      for (k = 0; k <= NR; k++) {
        var zz = zs[k];
        if (mode === 2) {
          var lat = (sl[k] / sl[NR] - 0.5) * PI, eb = 2 / D.bsq, rho = spow(Math.cos(lat), eb), zb = D.zcb + D.Rb * spow(Math.sin(lat), eb);
          if (k === 0 || k === NR) rho = 0;
          for (i = 0; i <= NA; i++) { var al = us[i % NA] * PI * 2; o = (k * C + i) * 3; P[o] = D.Rb * rho * spow(Math.sin(al), eb); P[o + 1] = -D.Rb * rho * spow(Math.cos(al), eb); P[o + 2] = zb; }
          continue;
        }
        if (mode !== 0 && zz > zm) zz = zm + (zz - zm) * (D.zE - zm) / (D.zF - zm);
        if (mode === 3) { // arch: the log bent into a half ring, thinner so the opening shows
          var sa = catSect(D, zz, 4), th = (zz - (D.zR + D.zE) / 2) / (D.zE - D.zR) * D.archA, ba = (sa.T - sa.B) / 2, aa = sa.a;
          if (k === 0 || k === NR) { aa = 0; ba = 0; }
          for (i = 0; i <= NA; i++) { var pa = phis[i % NA], ea = 2 / (Math.cos(pa) > 0 ? sa.nb : sa.n), rr = D.archR - ba * spow(Math.cos(pa), ea); o = (k * C + i) * 3; P[o] = aa * spow(Math.sin(pa), ea); P[o + 1] = rr * Math.cos(th); P[o + 2] = rr * Math.sin(th); }
          continue;
        }
        var s = catSect(D, zz, mode), cy = (s.T + s.B) / 2, b = (s.T - s.B) / 2, a = s.a, e;
        if (k === 0 || k === NR) { a = 0; b = 0; }
        for (i = 0; i <= NA; i++) { var p = phis[i % NA]; e = 2 / (Math.cos(p) > 0 ? s.nb : s.n); o = (k * C + i) * 3; P[o] = a * spow(Math.sin(p), e); P[o + 1] = cy - b * spow(Math.cos(p), e); P[o + 2] = zz; }
      }
      return { P: P, N: gridNormals(P, NR, NA, new Float64Array(P.length)) };
    }
    var base = fill(0), chain = ['hip', 'body', 'chest', 'neck', 'head'], bz = [D.zb1, D.zb2, D.zb3, D.zb4], bw = [D.bw, D.bw, D.bwn, D.bwn];
    function wz(zz) { return chainW(chain, bz, bw, zz); }
    return { P: base.P, N: base.N, NR: NR, NA: NA, zs: zs, us: us, phis: phis, flip: gridFlip(base.P, base.N, NR, NA), M: [fill(1), fill(2), fill(3)], W: function (k) { return wz(zs[k]); }, wz: wz, nc: nc, nf: nf };
  }
  function buildCat(S, B) {
    var D = catDims(S), NA = 44, L = D.L, hh = D.hh, i;
    B.joint('body', null); B.joint('chest', 'body', 0, 0, D.zb2); B.joint('hip', 'body', 0, 0, D.zb1);
    B.joint('neck', 'chest', 0, hh * 0.3, D.zb3 - D.zb2); B.joint('head', 'neck', 0, D.hy * 0.85 - hh * 0.3, D.zb4 - D.zb3);
    var G = catBody(D, NA), zs = G.zs, NR = G.NR;
    // charts: rump disc | bands of the unrolled tube (one block, no seams between them) | face disc
    function ringAt(z) { var b = 0; for (var k = 0; k <= NR; k++) if (Math.abs(zs[k] - z) < Math.abs(zs[b] - z)) b = k; return b; }
    var kc0 = capCut(G, false), kc1 = capCut(G, true), cuts = [kc0, ringAt(D.zb1), ringAt(D.zb2), ringAt(D.zb3 - D.bwn), ringAt(D.zb4), kc1], names = ['hips', 'belly', 'chest', 'neck', 'head'], W = 0, k;
    function uw(i) { return Math.cos((G.phis[i] + G.phis[i + 1]) / 2) > 0.3 ? 0.55 : 1; } // the underside gets about half the texel density: the big top plane is the canvas
    for (k = kc0; k <= kc1; k++) { var per = 0; for (i = 0; i < NA; i++) { var a = (k * (NA + 1) + i) * 3; per += Math.hypot(G.P[a + 3] - G.P[a], G.P[a + 4] - G.P[a + 1], G.P[a + 5] - G.P[a + 2]) * uw(i); } W = Math.max(W, per); }
    B.gridChart('rump', G, 0, kc0, 'planar', { ax: [0, 1], flip: true, dens: 1.2, anchor: [0, 0, D.zR] });
    for (i = 0; i < 5; i++) if (cuts[i + 1] > cuts[i]) B.gridChart(names[i], G, cuts[i], cuts[i + 1], 'unroll', { width: W, block: 1, uw: uw });
    B.gridChart('face', G, kc1, NR, 'planar', { ax: [0, 1], dens: 1.2, anchor: [0, D.hy, D.zF] });
    // legs: straight down from a pivot buried in the body, rounded sole
    var H = D.H, rL = D.rL, rP = D.rP, footH = Math.min(0.05, D.leg * 0.45), rc = Math.min(0.02, rP * 0.4, footH * 0.4);
    function legRings(side, zdir) { // local frame: pivot at the origin (just inside the belly), belly line at y = -emb, sole at y = -H
      var R = [], j, n, fz = Math.min(0.045, D.leg * 0.35), yb = -D.emb, y0 = yb - fz, fl = 0.22, top = Math.min(0.05, D.hh * 0.5);
      function ring(y, r, cz, k) { // a small fillet where the leg leaves the body, towards the middle of the body only (never outwards)
        var u = clamp((y - y0) / fz, 0, 1), m = 1 + fl * u * u; k = k == null ? 1 : k;
        R.push({ y: y, rx: r * k * (1 + (m - 1) * 0.5), rz: r * k * (1 + (m - 1) * 0.5), cx: -side * r * (m - 1) * 0.5, cz: (cz || 0) + zdir * r * (m - 1) * 0.5, e: D.lsq });
      }
      R.push({ y: top, rx: 0, rz: 0, e: 2 }); ring(top * 0.85, rL, 0, 0.55); ring(top * 0.45, rL, 0, 0.92); ring(0, rL);
      for (j = 0; j < 4; j++) ring(lerp(yb, y0, j / 4), rL);
      n = Math.max(1, Math.ceil((H - footH + y0) / 0.04)); for (j = 0; j <= n; j++) ring(lerp(y0, -(H - footH), j / n), rL);
      ring(-(H - footH * 0.45), lerp(rL, rP, 0.8), (rP - rL) * 0.9);
      for (j = 0; j <= 3; j++) { var be = j / 3 * PI / 2; ring(-H + rc * (1 - Math.sin(be)), rP - rc * (1 - Math.cos(be)), (rP - rL) * 1.2); }
      R.push({ y: -H, rx: 0, rz: 0, cz: (rP - rL) * 1.2, e: 2 });
      return R;
    }
    [['shL', 'elL', 'chest', -1, D.zf, 'legFL'], ['shR', 'elR', 'chest', 1, D.zf, 'legFR'], ['hpL', 'knL', 'hip', -1, D.zh, 'legHL'], ['hpR', 'knR', 'hip', 1, D.zh, 'legHR']].forEach(function (lg) {
      var pj = B.jmap[lg[2]], px = lg[3] * D.xl, py = -hh + D.emb, pz = lg[4];
      var up = B.joint(lg[0], lg[2], px, py, pz - pj.w.elements[14]); B.joint(lg[1], lg[0], 0, -H * 0.5, 0);
      var g = tubeGrid(up.w, legRings(lg[3], lg[2] === 'chest' ? -1 : 1), 14, lg[3] > 0 ? PI : 0, function (r) {
        var t = sstep(-H * 0.5 - H * 0.2, -H * 0.5 + H * 0.2, r.y);
        return t > 0.999 ? [[lg[0], 1]] : t < 0.001 ? [[lg[1], 1]] : [[lg[0], t], [lg[1], 1 - t]];
      });
      B.gridChart(lg[5], g, 0, g.NR, 'unroll', { dens: 0.85, anchor: [px, py, pz], inner: true, joint: lg[0] });
    });
    // tail: four joints, straight in the bind pose, pointing up and back
    var T = S.tail, tl = Math.max(0.05, T.len), tb = Math.min(0.05, D.rcap + 0.02), seg = tl / 4, r0 = T.r0, r1 = T.r1, tf = T.flat || 1;
    B.joint('t0', 'hip', 0, T.y != null ? T.y : hh * 0.5, D.zR + Math.min(0.05, D.rcap + 0.02) - D.zb1, T.up, 0, 0);
    for (i = 1; i < 4; i++) B.joint('t' + i, 't' + (i - 1), 0, -seg, 0);
    var TR = [{ y: tb, rx: 0, rz: 0 }], nt = Math.max(6, Math.ceil(tl / 0.035));
    TR.push({ y: tb * 0.9, rx: r0 * 0.7, rz: r0 * 0.7 });
    for (i = 0; i <= nt; i++) { var u = i / nt, rr = T.bushy ? r0 + (r1 - r0) * Math.sin(u * PI * 0.75) : lerp(r0, r1, u); TR.push({ y: -(tl - r1) * u, rx: rr, rz: rr }); }
    var re = TR[TR.length - 1].rx; for (i = 1; i <= 3; i++) { var bt = i / 3 * PI / 2; TR.push({ y: -(tl - r1) - r1 * Math.sin(bt), rx: re * Math.cos(bt), rz: re * Math.cos(bt) }); }
    TR.forEach(function (r) { r.rz *= tf; });
    var tg = tubeGrid(B.jmap.t0.w, TR, 10, -PI / 2, function (r) { return chainW(['t0', 't1', 't2', 't3'], [seg, seg * 2, seg * 3], [seg * 0.32, seg * 0.32, seg * 0.32], -r.y); });
    var tp = new THREE.Vector3().setFromMatrixPosition(B.jmap.t0.w);
    B.gridChart('tail', tg, 0, tg.NR, 'unroll', { dens: 0.8, anchor: [tp.x, tp.y, tp.z], inner: true, joint: 't0' });
    // ears: thin plates
    var E = S.ear, hj = B.jmap.head.w.elements;
    [-1, 1].forEach(function (s) {
      var ex = s * E.spread * D.hW * 0.86, sc = catSect(D, D.zH - D.hD * 0.1, 0), ey = sc.B + (sc.T - sc.B) * 0.5 + (sc.T - sc.B) * 0.5 * Math.pow(Math.max(0, 1 - Math.pow(Math.abs(ex) / sc.a, sc.n)), 1 / sc.n) - 0.007, ez = D.zH - D.hD * 0.1;
      var ej = B.joint(s < 0 ? 'earL' : 'earR', 'head', ex - hj[12], ey - hj[13], ez - hj[14], E.type === 'fold' ? 55 : 0, s * 24, -s * E.tilt);
      var R = [], ne = 5, th = Math.max(0.008, E.w * 0.16), j;
      R.push({ y: -0.012, rx: E.w, rz: th });
      for (j = 0; j <= ne; j++) { var t = j / ne, w = E.type === 'round' || E.type === 'fold' || E.type === 'tab' || E.type === 'flop' ? E.w * Math.sqrt(Math.max(0, 1 - t * t * 0.96)) : E.w * (Math.pow(1 - t, 0.82) * 0.94 + 0.06); R.push({ y: 0.004 + (E.h - 0.004) * t, rx: w, rz: th * (1 - 0.55 * t) }); }
      R.push({ y: E.h + th * 0.5, rx: 0, rz: 0 });
      R.forEach(function (r) { r.e = 2; });
      var g = tubeGrid(ej.w, R, 10, 0, function () { return [[ej.name, 1]]; });
      B.gridChart(s < 0 ? 'earL' : 'earR', g, 0, g.NR, 'unroll', { dens: 0.8, anchor: [ex, ey, ez], inner: false, joint: ej.name });
    });
    B.D = D; B.body = G;
    // where the simple face and the blaster go (dogs), and the anchors the game can ask for
    var fs = catSect(D, D.zH + D.hD * 0.15, 0), fx = fs.a * 0.5, fy = (fs.T + fs.B) / 2 + (fs.T - fs.B) / 2 * Math.pow(Math.max(0, 1 - Math.pow(fx / fs.a, fs.n)), 1 / fs.n), ns = catSect(D, D.zF - D.fcap * 0.18, 0);
    D.eyeP = [fx, fy - 0.004, D.zH + D.hD * 0.15]; D.noseP = [0, ns.T - 0.006, D.zF - D.fcap * 0.2]; D.mouthP = [0, (ns.T + ns.B) / 2 - (ns.T - ns.B) * 0.2, D.zF - 0.012]; D.gunY = hh; D.muzzleP = [0, hh + 0.066, 0.26];
    D.shoulder = D.leg + 2 * hh; D.top = D.leg + hh + D.hy + D.hH; D.eye = D.leg + hh + D.hy + D.hH * 0.4;
    return D;
  }

  // One continuous pelvis-to-crown surface, with a second indexed shape for the cushion.
  function buildVinyl(S, B) {
    var dog=S.kind==='dog', square=S.square, R=S.Rb, H=S.Rh, hc=S.hc, dp=S.depth;
    var ay=.289, neck=.384, head=hc-.094, W=H*S.wide, top=hc+H;
    B.MP=[{},{},{}]; B.MN=[{},{},{}];
    B.joint('body',null);
    B.joint('hip','body'); B.joint('chest','body',0,.108,0);
    B.joint('neck','chest',0,neck-.108,0); B.joint('head','neck',0,head-neck,0);

    // Radius, altitude, depth. A broad shoulder tapers into a short load-bearing neck.
    var hd=S.headDepth*S.wide;
    var profile=[
      [0,-.09,0],[R*.64,-.072,R*.66],[R*.92,-.025,R*.88],[R,.069,R],
      [R*(square?1:.95),.185,R*.94],[S.shoulder+.026,.262,R*.83],
      [S.shoulder+.005,.304,R*.72],[.136,.346,.116],[.124,.377,.109],
      [W*.78,hc-H*.69,H*.7],[W,hc-H*.18,H*.98],[W*.97,hc+H*.28,H*.94],
      [W*.79,hc+H*.68,H*.77],[W*.46,hc+H*.92,H*.45],[0,top,0]
    ];
    if(S.muscle)profile.splice(3,6,[.146,.063,.155],[.182,.154,.212],[.30,.222,.244],
      [.338,.287,.23],[.291,.331,.19],[.132,.39,.117]);
    if(square) profile.splice(7,7,[.155,.349,.153],[.143,.371,.143],[W*.89,.392,H*.9],
      [W,.439,H],[W,top-.069,H],[W*.94,top-.018,H*.94],[W*.73,top-.002,H*.74]);
    var curve=new THREE.CatmullRomCurve3(profile.map(function(p){return new THREE.Vector3().fromArray(p);}));
    var rings=[],ball=[],N=S.faceted?32:72,segments=S.faceted?8:56;
    for(var i=0;i<=N;i++){
      var p=curve.getPointAt(i/N), a=PI*i/N, f=2/(square||2.25);
      rings.push({rx:p.x,y:p.y,rz:p.z*lerp(dp,hd,sstep(.34,hc-.04,p.y)),e:square||2.32});
      var radius=(square?.303:R*.45+.236)*spow(Math.sin(a),f);
      ball.push({rx:radius,y:.285-.36*spow(Math.cos(a),f),rz:radius*.95,e:square||2.25});
    }
    var chain=['hip','body','chest','neck','head'];
    var G=tubeGrid(B.jmap.body.w,rings,segments,-PI/2,function(r){
      return chainW(chain,[.016,.148,neck-.038,head],[.09,.11,.064,.081],r.y);
    });
    G.M=[tubeGrid(B.jmap.body.w,ball,segments,-PI/2),null,null];
    B.gridChart('bottom',G,0,6,'planar',{ax:[0,2],flip:true});
    B.gridChart('body',G,6,N-8,'unroll',{dens:1.14});
    B.gridChart('top',G,N-8,N,'planar',{ax:[0,2]});

    function tube(j,name,rows,weights,offset){
      var m=B.jmap[j].w;
      if(offset) m=m.clone().multiply(new THREE.Matrix4().makeTranslation(...offset));
      var grid=tubeGrid(m,rows.map(function(p){return {y:p[0],rx:p[1],rz:p[2]||p[1],cz:p[3]||0};}),S.faceted?7:20,-PI/2,
        weights||function(){return [[j,1]];});
      // Fade the proximal cap normals into the torso's local tangent field.
      // Keep the distal rings independent so elbows and knees still articulate.
      if (/^(arm|leg)/.test(name)) {
        var arm=name.startsWith('arm'), v=new THREE.Vector3(), n=new THREE.Vector3();
        for(var i=0;i<5*(grid.NA+1)*3;i+=3) {
          v.fromArray(grid.P,i);
          var blend=1-sstep(.012,.116,(arm?ay:0)-v.y);
          v.set(v.x, (v.y-(arm?.252:.07))*1.6,v.z/(dp*dp)).normalize();
          n.fromArray(grid.N,i).lerp(v,.69*blend).normalize().toArray(grid.N,i);
        }
      }
      B.gridChart(name,grid,0,grid.NR,'unroll',{dens:.9});
    }
    // Four curved tubes per hip. Rotate each cross section along the bend
    // so even the upturned tips have usable UVs and a rounded silhouette.
    function tentacles(side,s,hip,knee,ankle,half){
      const steps=28, slices=20, V=THREE.Vector3;
      for(let i=0;i<4;i++){
        // Stagger the front and back arcs so the silhouette reads from both sides.
        const [dx,z,y]=[[.012,.175,-.235],[.317,.076,-.165],
          [.174,-.105,-.222],[.003,-.18,-.182]][i];
        const x=s*dx;
        const path=new THREE.CubicBezierCurve3(
          new V(x*.19,.063,z*.22),new V(x*.29,-.145,z*.42),
          new V(x*.62,-.36,z*.87),new V(x,y,z));
        const points=new Float64Array((steps+1)*(slices+1)*3);
        const across=new V(-z,0,x).normalize(), along=new V(), ring=new V();
        for(let k=0;k<=steps;k++){
          const t=k/steps, center=path.getPointAt(t), tangent=path.getTangentAt(t);
          along.crossVectors(tangent,across).normalize();
          const radius=(.099-.046*t)*Math.sqrt(Math.min(1,t*8,(1-t)*7));
          for(let a=0;a<=slices;a++){
            const phi=2*PI*a/slices;
            ring.copy(center).addScaledVector(across,Math.cos(phi)*radius)
              .addScaledVector(along,Math.sin(phi)*radius).applyMatrix4(B.jmap[hip].w)
              .toArray(points,3*(k*(slices+1)+a));
          }
        }
        const normals=gridNormals(points,steps,slices,new Float64Array(points.length));
        B.gridChart('tentacle'+i+side,{P:points,N:normals,NA:slices,NR:steps,
          flip:gridFlip(points,normals,steps,slices),
          W:k=>chainW([hip,knee,ankle],[half,2*half],[.065,.048],S.leg*k/steps)
        },0,steps,'unroll',{dens:.9});
      }
    }
    function limb(side,s,arm){
      var j=(arm?'sh':'hp')+side,k=(arm?'el':'kn')+side,end=(arm?'paw':'ank')+side;
      var L=arm?S.arm:S.leg-.056, r=arm?S.armR:S.legRad, half=L*.51;
      B.joint(j,arm?'chest':'hip',s*(arm?S.shoulder:S.hip),arm?ay-.108:0,.003);
      B.joint(k,j,0,-half,0); B.joint(end,k,0,half-L,0);
      if(S.octopus&&!arm)return tentacles(side,s,j,k,end,half);
      var rows=[[r*1.12,0],[r*.94,.59*r],[r*.57,.96*r],[0,r*1.09],[-L*.22,r*1.04],
        [-half+.045,r*.95],[-half+.022,r*.91],[-half,r*.9],[-half-.022,r*.91],[-half-.045,r*.95],
        [-L*.73,r*.99],[-L*.92,r*.85],[-L,r*.72],[-L-.022,0]];
      if(S.muscle&&arm)rows=rows.map(([y,width],i)=>{
        const bulge=[1,1.45,1.4,1.27,1.32,1.21,.98,.83,.96,1.08,1.05,.91,.85,1][i];
        return [y,width*bulge,width*.86];
      });
      tube(j,(arm?'arm':'leg')+side,rows,function(p){return chainW([j,k],[half],[.056],-p.y);});
      if(arm){
        tube(end,'paw'+side,[[.05,0],[.036,.055,.05],[0,.079,.069],[-.043,.085,.075],[-.078,.071,.062],[-.1,.045,.04],[-.109,0]]);
        tube(end,'thumb'+side,[[.04,0],[.027,.026],[0,.034],[-.031,.029],[-.047,0]],null,[-s*.053,-.008,.043]);
      }else{
        var w=r*1.17;
        tube(end,'foot'+side,[[.064,0],[.048,w*.64,.07,.012],[.024,w*.91,.115,.037],
          [-.008,w,.132,.045],[-.042,w*.94,.125,.045],[-.054,w*.68,.096,.045],[-.056,0,0,.045]]);
      }
    }
    [-1,1].forEach(function(s){
      var side=s<0?'L':'R', E=S.ear, flop=E.type==='flop', round=E.type==='round', w=E.w,h=E.h;
      limb(side,s,true); limb(side,s,false);
      var j='ear'+side;
      B.joint(j,'head',s*W*E.spread,hc-head+H*(flop?.4:square?.8:round?.53:.59),-.012,0,0,-s*E.tilt);
      var ear=[[-.049,0],[-.033,w*.78,w*.52],[0,w,w*.63]];
      for(var t=1;t<10;t++){
        var u=t/10, b=round||flop?Math.sqrt(1-u*u):Math.pow(1-u,.72);
        ear.push([u*h,w*b,w*b*(flop?.43:.67)]);
      }
      ear.push([h,0]); tube(j,j,ear);
    });
    if(dog){
      var T=S.tail, len=T.len, names=['t0','t1','t2','t3'], rows=[[.032,0]];
      B.joint('t0','hip',0,.043,-R*dp*.82,T.up,0,0);
      for(i=1;i<4;i++) B.joint('t'+i,'t'+(i-1),0,-len/4,0);
      for(i=0;i<=20;i++)rows.push([-len*i/20,lerp(T.r0,T.r1,i/20)]);
      rows.push([-len-T.r1*.7,T.r1*.72],[-len-T.r1,0]);
      tube('t0','tail',rows,function(p){return chainW(names,[.25,.5,.75],[.125,.125,.125],-p.y/len);});
    }
    var sn=H*hd*.83;
    if(dog) tube('head','snout',[[.068,0],[.054,.073,.075],[.016,.113,.104],[-.023,.111,.099],[-.053,.083,.078],[-.065,0]],null,[0,hc-head-.044,sn]);
    var gz=R*dp+.151;
    B.D={dog:dog,square:square,L:2*R,leg:S.leg,tuck:0,hy:hc,hH:H,zH:0,hW:W,hD:H*hd,zF:H*hd,hh:R,dp:dp,Rb:R,
      arm:S.arm,splay:R>.25?26:square?21:14,eyeP:[W*.445,hc+.026,H*hd*.874],noseP:[0,hc-.019,sn+.099],
      mouthP:[0,hc-.088,sn+.068],gunY:.085,gunZ:gz,muzzleP:[0,.151,gz+.26],
      shoulder:S.leg+ay,top:top,eye:hc+.026,zb3:0,vol:PI*(R*R*.45+W*H*H*1.33)};
    B.body=G;
    return B.D;
  }

  function lathe(B, name, jn, o) {
    var tw = o.tw || 96, th = o.th || 64, su = o.su || 20, sv = o.sv || 12, sx = o.sx || 1, sz = o.sz || 1, prof = o.prof, g = 4;
    var m = new THREE.Matrix4().compose(new THREE.Vector3().fromArray(o.pos || [0, 0, 0]), new THREE.Quaternion().setFromEuler(new THREE.Euler((o.rot ? o.rot[0] : 0) * D2R, (o.rot ? o.rot[1] : 0) * D2R, (o.rot ? o.rot[2] : 0) * D2R)), new THREE.Vector3(1, 1, 1));
    var M = B.jmap[jn].w.clone().multiply(m), v = new THREE.Vector3(), n3 = new THREE.Matrix3().setFromMatrix4(M);
    function pos(u, vv, out) { var a = u * PI * 2, p = prof(vv < 0 ? 0 : vv > 1 ? 1 : vv); out[0] = p[0] * Math.sin(a) * sx; out[1] = p[1]; out[2] = p[0] * Math.cos(a) * sz; }
    var t = [0, 0, 0], t1 = [0, 0, 0], t2 = [0, 0, 0], i, j, mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9], loc = [];
    var ch = B.chart(name, tw - 2 * g, th - 2 * g, { fixed: 1 }), base = B.P.length / 3;
    for (j = 0; j <= sv; j++) for (i = 0; i <= su; i++) {
      var u = i / su, vv = j / sv; pos(u, vv, t); loc.push(t[0], t[1], t[2]);
      for (var q = 0; q < 3; q++) { mn[q] = Math.min(mn[q], t[q]); mx[q] = Math.max(mx[q], t[q]); }
      var px = t[0], py = t[1], pz = t[2], v2 = Math.min(Math.max(vv, 0.004), 0.996);
      pos(u + 0.002, v2, t1); pos(u - 0.002, v2, t2); var ax = t1[0] - t2[0], ay = t1[1] - t2[1], az = t1[2] - t2[2];
      pos(u, v2 + 0.003, t1); pos(u, v2 - 0.003, t2); var bx = t1[0] - t2[0], by = t1[1] - t2[1], bz = t1[2] - t2[2];
      var nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx, l = Math.hypot(nx, ny, nz);
      if (l < 1e-9) { nx = 0; ny = vv < 0.5 ? -1 : 1; nz = 0; l = 1; }
      v.set(px, py, pz).applyMatrix4(M); var P3 = [v.x, v.y, v.z]; v.set(nx / l, ny / l, nz / l).applyMatrix3(n3).normalize();
      B.vert(P3, [v.x, v.y, v.z], [[jn, 1]], u * (tw - 2 * g), vv * (th - 2 * g), ch.id);
    }
    for (j = 0; j < sv; j++) for (i = 0; i < su; i++) { var a = base + j * (su + 1) + i, b = a + 1, c = a + su + 1, d = c + 1; B.I.push(a, b, c, b, d, c); }
    B.end(ch);
    var cx = (mn[0] + mx[0]) / 2, cy = (mn[1] + mx[1]) / 2, cz = (mn[2] + mx[2]) / 2, r = 0;
    for (i = 0; i < loc.length; i += 3) r = Math.max(r, Math.hypot(loc[i] - cx, loc[i + 1] - cy, loc[i + 2] - cz));
    v.set(0, 0, 0).applyMatrix4(M); ch.o = [v.x, v.y, v.z]; ch.r0 = r;
    return ch;
  }
  function dogCtx(S) {
    var dog = S.kind === 'dog', HR = S.headR, c = { nUp: dog ? 52 : 40, nl: S.neck, HR: HR, hc: [0, HR * 0.5, HR * 0.3], Rx: HR * S.headSx, Ry: HR * S.headSy, Rz: HR * 0.96 };
    c.mz = [0, c.hc[1] - HR * (dog ? 0.2 : 0.3), c.hc[2] + c.Rz * (dog ? 0.62 : 0.8)];
    c.onHead = function (dx, dy, dz, k) { var l = Math.hypot(dx, dy, dz); k = k || 1; return [c.hc[0] + dx / l * c.Rx * k, c.hc[1] + dy / l * c.Ry * k, c.hc[2] + dz / l * c.Rz * k]; };
    return c;
  }
  function buildDog(S, B) {
    var L = S.len, dog = S.kind === 'dog', X = dogCtx(S), HR = X.HR, hc = X.hc, mz = X.mz, i;
    function J(n, p, x, y, z, rx, ry, rz) { return B.joint(n, p, x, y, z, rx, ry, rz); }
    function part(n, j, o) { return lathe(B, n, j, o); }
    J('body', null);
    part('belly', 'body', { prof: ell(S.bellyR, L * 0.36), rot: [90, 0, 0], sz: 0.95, tw: 320, th: 224, su: 28, sv: 16 });
    J('chest', 'body', 0, 0, L * 0.18);
    part('chest', 'chest', { prof: ell(S.chestR, L * 0.27), rot: [90, 0, 0], pos: [0, 0.005, L * 0.07], sz: 1.0, tw: 320, th: 224, su: 28, sv: 16 });
    J('hip', 'body', 0, 0, -L * 0.18);
    part('hips', 'hip', { prof: ell(S.hipR, L * 0.27), rot: [90, 0, 0], pos: [0, 0, -L * 0.07], sz: 1.0, tw: 320, th: 224, su: 28, sv: 16 });
    J('neck', 'chest', 0, S.chestR * 0.42, L * 0.20);
    var nl = S.neck, nr = Math.min(S.chestR * 0.66, S.headR * 0.72), nUp = X.nUp;
    part('neck', 'neck', { prof: cap(nl + 0.02, nr * 0.9, nr * 1.05), rot: [180 - (90 - nUp), 0, 0], pos: [0, -0.01, -0.01], tw: 128, th: 80 });
    J('head', 'neck', 0, nl * Math.sin(nUp * D2R), nl * Math.cos(nUp * D2R));
    part('head', 'head', { prof: ell(HR, X.Ry), sx: S.headSx, sz: 0.96, pos: hc, tw: 384, th: 256, su: 32, sv: 20 });
    if (dog) part('muzzle', 'head', { prof: ell(S.muzzleR, S.muzzleL + S.muzzleR * 0.35), rot: [96, 0, 0], sx: 1.0, sz: 0.82, pos: [mz[0], mz[1], mz[2] + S.muzzleL * 0.45], tw: 128, th: 96, su: 18, sv: 10 });
    else [-1, 1].forEach(function (s) { part('pad' + (s < 0 ? 'L' : 'R'), 'head', { prof: ell(S.muzzleR * 0.62, S.muzzleR * 0.5), sz: 0.8, pos: [s * S.muzzleR * 0.46, mz[1], mz[2] + S.muzzleL * 0.3], tw: 64, th: 48, su: 14, sv: 8 }); });
    if (S.underbite) part('jaw', 'head', { prof: ell(S.muzzleR * 0.86, S.muzzleR * 0.5), sx: 1.15, pos: [0, mz[1] - S.muzzleR * 0.52, mz[2] + S.muzzleL + S.muzzleR * 0.34], tw: 96, th: 64, su: 16, sv: 8 });
    if (S.jowl) [-1, 1].forEach(function (s) { part('jowl' + s, 'head', { prof: ell(S.muzzleR * 0.62, S.muzzleR * 0.8), pos: [s * S.muzzleR * 0.7, mz[1] - S.muzzleR * 0.34, mz[2] + S.muzzleL * 0.5 + S.muzzleR * 0.1], tw: 64, th: 48, su: 14, sv: 8 }); });
    var E = S.ear;
    [-1, 1].forEach(function (s) {
      var p = X.onHead(s * E.spread, E.type === 'flop' ? 0.45 : 0.82, E.type === 'flop' ? 0.0 : -0.05, E.type === 'flop' ? 0.9 : 0.86), en = s < 0 ? 'earL' : 'earR';
      J(en, 'head', p[0], p[1], p[2], E.type === 'fold' ? 62 : (E.type === 'flop' ? 0 : -6), 0, E.type === 'flop' ? -s * 168 : -s * E.tilt);
      part(en, en, { prof: cone(E.h, E.w, E.type === 'flop' ? 0.45 : E.type === 'round' ? 0.36 : 0.8), sz: 0.42, pos: [0, -0.012, 0], tw: 80, th: 64, su: 14, sv: 8 });
      if (S.pom && S.earPom !== false) part('earPom' + s, en, { prof: ell(0.07, 0.085), pos: [0, E.h * 0.85, 0], tw: 96, th: 64, su: 14, sv: 8 });
    });
    if (S.pom) part('topPom', 'head', { prof: ell(HR * 0.72, HR * 0.6), pos: [0, hc[1] + X.Ry * 0.82, hc[2] - HR * 0.1], tw: 128, th: 96, su: 16, sv: 10 });
    if (S.fluff) part('ruff', 'chest', { prof: ell(S.chestR * 0.9, S.chestR * 0.82), pos: [0, -S.chestR * 0.3, L * 0.3], sx: 1.05, tw: 192, th: 128, su: 20, sv: 12 });
    var legF = S.leg, hipDrop = S.hipR * 0.3, shDrop = S.chestR * 0.35, legR = legF + (shDrop - hipDrop), st = S.stance || 1;
    function leg(pref, parent, x, y, z, len, fat) {
      var up = len * 0.5, lo = Math.max(0.01, len * 0.5 - S.paw * 0.75), lj = pref.replace('sh', 'el').replace('hp', 'kn');
      J(pref, parent, x, y, z); part(pref + 'U', pref, { prof: cap(up, S.legRad * fat, S.legRad * 1.12), tw: 112, th: 80, su: 14, sv: 10 });
      J(lj, pref, 0, -up, 0); part(pref + 'D', lj, { prof: cap(lo, S.legRad * 1.1, S.paw), sz: 1.12, pos: [0, 0, S.paw * 0.12], tw: 112, th: 96, su: 14, sv: 10 });
      if (S.pom) part(pref + 'P', lj, { prof: ell(S.paw * 1.35, S.paw * 1.2), pos: [0, -lo * 0.55, 0], tw: 96, th: 64, su: 14, sv: 8 });
    }
    leg('shL', 'chest', -S.chestR * 0.52 * st, -shDrop, L * 0.12, legF, 1.5); leg('shR', 'chest', S.chestR * 0.52 * st, -shDrop, L * 0.12, legF, 1.5);
    leg('hpL', 'hip', -S.hipR * 0.56 * st, -hipDrop, -L * 0.13, legR, 1.9); leg('hpR', 'hip', S.hipR * 0.56 * st, -hipDrop, -L * 0.13, legR, 1.9);
    var T = S.tail, n = T.segs || 4, sl = T.len / n, parent = 'hip';
    for (i = 0; i < n; i++) {
      J('t' + i, parent, 0, i === 0 ? S.hipR * 0.42 : -sl, i === 0 ? -L * 0.30 : 0, i === 0 ? T.up : T.curl, 0, 0);
      var k0 = i / n, k1 = (i + 1) / n, ra, rb;
      if (T.bushy) { ra = T.r0 + (T.r1 - T.r0) * Math.sin(k0 * PI * 0.8); rb = T.r0 + (T.r1 - T.r0) * Math.sin(k1 * PI * 0.8) * (i === n - 1 ? 0.6 : 1); } else { ra = T.r0 + (T.r1 - T.r0) * k0; rb = T.r0 + (T.r1 - T.r0) * k1; }
      part('tail' + i, 't' + i, { prof: cap(sl, ra, rb), tw: 80, th: 64, su: 12, sv: 8 });
      parent = 't' + i;
    }
    if ((S.pom && !S.tailPomOff) || T.pom) part('tailPom', parent, { prof: ell(0.065, 0.065), pos: [0, -sl, 0], tw: 96, th: 64, su: 14, sv: 8 });
    B.tailN = n;
    return null;
  }

  /* ---------- finish: pack the atlas, typed arrays, texel map ---------- */
  function pack(B, ppu, A, g) {
    var blocks = {}, list = [], k;
    B.charts.forEach(function (c) {
      var p = c.fixed ? A / 1024 : ppu * c.dens;
      c.pw = Math.max(2, Math.round(c.w * p)); c.ph = Math.max(2, Math.round(c.h * p));
      var key = c.block >= 0 ? 'b' + c.block : 'c' + c.id; if (!blocks[key]) { blocks[key] = { charts: [], w: 0, h: 0 }; list.push(blocks[key]); }
      blocks[key].charts.push(c);
    });
    list.forEach(function (b) { b.w = 0; b.h = 2 * g; b.charts.forEach(function (c) { b.w = Math.max(b.w, c.pw + 2 * g); b.h += c.ph; }); });
    var order = list.slice().sort(function (a, b) { return b.h - a.h; }), x = 0, y = 0, sh = 0;
    for (k = 0; k < order.length; k++) {
      var b = order[k]; if (b.w > A) return false;
      if (x + b.w > A) { x = 0; y += sh; sh = 0; }
      b.x = x; b.y = y; x += b.w; sh = Math.max(sh, b.h);
      if (y + b.h > A) return false;
    }
    list.forEach(function (b) {
      var yy = b.y;
      b.charts.forEach(function (c, i) { var first = i === 0, last = i === b.charts.length - 1; c.rx = b.x; c.ry = yy; c.gx = g; c.gy = first ? g : 0; c.tw = b.w; c.th = c.ph + (first ? g : 0) + (last ? g : 0); c.pw2 = b.w - 2 * g; yy += c.th; });
    });
    return true;
  }
  var BPC = {};
  function blueprint(S, A) {
    var key = A + ':' + JSON.stringify(S); if (BPC[key]) return BPC[key];
    var B = new Builder(A), canvas = !S.legacy, D = canvas ? (S.jelly ? buildVinyl(S, B) : buildCat(S, B)) : buildDog(S, B);
    var nv = B.P.length / 3, nt = B.I.length / 3, i, k, g = Math.max(2, Math.round((canvas ? 8 : 4) * (A || 1024) / 1024)), AA = A || 1024; // gutter: wide enough that distant mip levels do not pull in the neighbouring chart
    if (canvas) { var lo = 1, hi = 4000; for (i = 0; i < 18; i++) { var mid = (lo + hi) / 2; if (pack(B, mid, AA, g)) lo = mid; else hi = mid; } pack(B, lo, AA, g); B.ppu = lo; }
    else if (!pack(B, 0, AA, g)) console.warn('critter atlas full', S.name);
    var bp = { key: key, canvas: canvas, D: D, nv: nv, nt: nt, A: A, ppu: B.ppu || 0, tailN: canvas ? (B.jmap.t0 ? 4 : 0) : B.tailN };
    bp.pos = new Float32Array(B.P); bp.nrm = new Float32Array(B.N); bp.idx = nv > 65535 ? new Uint32Array(B.I) : new Uint16Array(B.I);
    bp.uv = new Float32Array(nv * 2); bp.si = new Uint16Array(nv * 4); bp.sw = new Float32Array(nv * 4);
    for (i = 0; i < nv; i++) {
      var c = B.charts[B.CH[i]], w = B.W[i].slice().sort(function (a, b) { return b[1] - a[1]; }).slice(0, 4), tot = 0;
      bp.uv[i * 2] = (c.rx + c.gx + B.ST[i * 2] * (c.pw / c.w)) / AA; bp.uv[i * 2 + 1] = (c.ry + c.gy + B.ST[i * 2 + 1] * (c.ph / c.h)) / AA;
      for (k = 0; k < w.length; k++) tot += w[k][1];
      for (k = 0; k < w.length; k++) { bp.si[i * 4 + k] = B.jmap[w[k][0]].i; bp.sw[i * 4 + k] = w[k][1] / tot; }
    }
    bp.joints = B.jd.map(function (j) { return { name: j.name, parent: j.parent, pos: j.pos, rot: j.rot }; });
    bp.inv0 = new Float64Array(B.jd.length * 16); B.jd.forEach(function (j, q) { bp.inv0.set(j.w.clone().invert().elements, q * 16); });
    bp.rest0 = new Float64Array(B.jd.length * 16); B.jd.forEach(function (j, q) { bp.rest0.set(j.w.elements, q * 16); });
    // shape targets as deltas; things that hang off the body (legs, tail, ears) ride along with the nearest piece of skin
    bp.morph = []; bp.shift = {};
    if (canvas) for (var m = 0; m < 3; m++) {
      var dp = new Float32Array(nv * 3), dn = new Float32Array(nv * 3), MP = B.MP[m], MN = B.MN[m], ids = Object.keys(MP);
      ids.forEach(function (vi) { vi = +vi; for (var q = 0; q < 3; q++) { dp[vi * 3 + q] = MP[vi][q] - bp.pos[vi * 3 + q]; dn[vi * 3 + q] = MN[vi][q] - bp.nrm[vi * 3 + q]; } });
      B.charts.forEach(function (ch) {
        if (!ch.anchor || MP[ch.v0]) return;
        var best = -1, bd = 1e9, a = ch.anchor, sh = [0, 0, 0], G = B.body, C = G.NA + 1, q;
        if (ch.inner !== false) { // legs and tail: carried by the middle of the nearest body ring, so that drawn in they end up inside whatever the body has become
          var kb = 0; for (var k2 = 0; k2 <= G.NR; k2++) if (Math.abs(G.zs[k2] - a[2]) < Math.abs(G.zs[kb] - a[2])) kb = k2;
          for (var i2 = 0; i2 < G.NA; i2++) for (q = 0; q < 3; q++) sh[q] += (G.M[m].P[(kb * C + i2) * 3 + q] - G.P[(kb * C + i2) * 3 + q]) / G.NA;
        } else { // ears: ride on the nearest piece of skin
          ids.forEach(function (vi) { vi = +vi; var d = Math.hypot(bp.pos[vi * 3] - a[0], bp.pos[vi * 3 + 1] - a[1], bp.pos[vi * 3 + 2] - a[2]); if (d < bd) { bd = d; best = vi; } });
          sh = [dp[best * 3], dp[best * 3 + 1], dp[best * 3 + 2]];
        }
        (bp.shift[ch.joint] = bp.shift[ch.joint] || [])[m] = sh; // the joint moves (not the vertices), so drawing the limb in still pulls it to the right place
      });
      bp.morph.push({ dp: dp, dn: dn });
    }
    bp.parts = B.charts.map(function (c) {
      var sv = [], n = c.v1 - c.v0, st = Math.max(1, Math.floor(n / 30));
      for (var q = c.v0 + (st >> 1); q < c.v1 && sv.length < 30; q += st) sv.push(q);
      return { name: c.name, rx: c.rx, ry: c.ry, tw: c.tw, th: c.th, v0: c.v0, v1: c.v1, i0: c.i0 / 3, i1: c.i1 / 3, sv: sv, o: c.o, r0: c.r0, tix: null, tb: null };
    });
    if (A) raster(bp);
    bp.charts = B.charts;
    return (BPC[key] = bp);
  }
  /* which triangle (and where in it) each texel of each chart shows; texels outside the chart copy their nearest texel inside */
  function raster(bp) {
    var A = bp.A, uv = bp.uv, idx = bp.idx;
    bp.parts.forEach(function (p) {
      var tw = p.tw, th = p.th, n = tw * th, tix = new Int32Array(n).fill(-1), tb = new Float32Array(n * 2), E = 1e-5, t, i, j;
      for (t = p.i0; t < p.i1; t++) {
        var a = idx[t * 3], b = idx[t * 3 + 1], c = idx[t * 3 + 2];
        var x0 = uv[a * 2] * A - p.rx, y0 = uv[a * 2 + 1] * A - p.ry, x1 = uv[b * 2] * A - p.rx, y1 = uv[b * 2 + 1] * A - p.ry, x2 = uv[c * 2] * A - p.rx, y2 = uv[c * 2 + 1] * A - p.ry;
        var den = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2); if (Math.abs(den) < 1e-9) continue;
        var i0 = Math.max(0, Math.floor(Math.min(x0, x1, x2) - 0.5)), i1 = Math.min(tw - 1, Math.ceil(Math.max(x0, x1, x2) - 0.5)), j0 = Math.max(0, Math.floor(Math.min(y0, y1, y2) - 0.5)), j1 = Math.min(th - 1, Math.ceil(Math.max(y0, y1, y2) - 0.5));
        for (j = j0; j <= j1; j++) for (i = i0; i <= i1; i++) {
          var px = i + 0.5, py = j + 0.5, w0 = ((y1 - y2) * (px - x2) + (x2 - x1) * (py - y2)) / den, w1 = ((y2 - y0) * (px - x2) + (x0 - x2) * (py - y2)) / den, w2 = 1 - w0 - w1;
          if (w0 >= -E && w1 >= -E && w2 >= -E) { var k = j * tw + i; tix[k] = t; tb[k * 2] = w1; tb[k * 2 + 1] = w2; }
        }
      }
      // nearest covered texel (two-pass chamfer)
      var dist = new Float32Array(n), src = new Int32Array(n), k2;
      for (k2 = 0; k2 < n; k2++) { dist[k2] = tix[k2] >= 0 ? 0 : 1e9; src[k2] = k2; }
      function relax(k, q, d) { if (dist[q] + d < dist[k]) { dist[k] = dist[q] + d; src[k] = src[q]; } }
      for (j = 0; j < th; j++) for (i = 0; i < tw; i++) { k2 = j * tw + i; if (i > 0) relax(k2, k2 - 1, 1); if (j > 0) { relax(k2, k2 - tw, 1); if (i > 0) relax(k2, k2 - tw - 1, 1.414); if (i < tw - 1) relax(k2, k2 - tw + 1, 1.414); } }
      for (j = th - 1; j >= 0; j--) for (i = tw - 1; i >= 0; i--) { k2 = j * tw + i; if (i < tw - 1) relax(k2, k2 + 1, 1); if (j < th - 1) { relax(k2, k2 + tw, 1); if (i < tw - 1) relax(k2, k2 + tw + 1, 1.414); if (i > 0) relax(k2, k2 + tw - 1, 1.414); } }
      for (k2 = 0; k2 < n; k2++) if (tix[k2] < 0 && dist[k2] < 1e8) { var s = src[k2]; tix[k2] = tix[s]; tb[k2 * 2] = tb[s * 2]; tb[k2 * 2 + 1] = tb[s * 2 + 1]; }
      p.tix = tix; p.tb = tb;
    });
  }
  /* numbers for a build: triangles, heights, texel density per region (texels per cm at scale 1) */
  SG.critterStats = function (spec, atlas) {
    var bp = blueprint(spec, atlas || 1024), A = bp.A, out = { name: spec.name, tris: bp.nt, verts: bp.nv, atlas: A, shoulder: bp.D ? bp.D.shoulder : null, top: bp.D ? bp.D.top : null, parts: [] }, used = 0;
    bp.parts.forEach(function (p) {
      var lo = [], area = 0, tex = 0, wsum = 0, an = 0, t;
      for (t = p.i0; t < p.i1; t++) {
        var a = bp.idx[t * 3], b = bp.idx[t * 3 + 1], c = bp.idx[t * 3 + 2], P = bp.pos, U = bp.uv;
        var e1 = [P[b * 3] - P[a * 3], P[b * 3 + 1] - P[a * 3 + 1], P[b * 3 + 2] - P[a * 3 + 2]], e2 = [P[c * 3] - P[a * 3], P[c * 3 + 1] - P[a * 3 + 1], P[c * 3 + 2] - P[a * 3 + 2]];
        var l1 = Math.hypot(e1[0], e1[1], e1[2]); if (l1 < 1e-9) continue;
        var ex = [e1[0] / l1, e1[1] / l1, e1[2] / l1], d = e2[0] * ex[0] + e2[1] * ex[1] + e2[2] * ex[2], ey = [e2[0] - d * ex[0], e2[1] - d * ex[1], e2[2] - d * ex[2]], l2 = Math.hypot(ey[0], ey[1], ey[2]); if (l2 < 1e-9) continue;
        var u1 = (U[b * 2] - U[a * 2]) * A, v1 = (U[b * 2 + 1] - U[a * 2 + 1]) * A, u2 = (U[c * 2] - U[a * 2]) * A, v2 = (U[c * 2 + 1] - U[a * 2 + 1]) * A;
        // J maps the triangle's own 2D frame (metres) to texels
        var j11 = u1 / l1, j21 = v1 / l1, j12 = (u2 - j11 * d) / l2, j22 = (v2 - j21 * d) / l2, s1 = j11 * j11 + j21 * j21 + j12 * j12 + j22 * j22, det = Math.abs(j11 * j22 - j12 * j21), disc = Math.sqrt(Math.max(0, s1 * s1 / 4 - det * det));
        var smax = Math.sqrt(s1 / 2 + disc), smin = Math.sqrt(Math.max(0, s1 / 2 - disc)), ar = l1 * l2 / 2;
        if (ar < 2e-6) continue;
        lo.push([smin, ar]); area += ar; tex += det * ar; wsum += smin * ar; an += (smax / Math.max(1e-6, smin)) * ar;
      }
      lo.sort(function (x, y) { return x[0] - y[0]; }); var acc = 0, p5 = lo.length ? lo[0][0] : 0; for (t = 0; t < lo.length; t++) { acc += lo[t][1]; if (acc >= area * 0.05) { p5 = lo[t][0]; break; } }
      used += tex;
      out.parts.push({ name: p.name, rect: [p.rx, p.ry, p.tw, p.th], areaCm2: Math.round(area * 1e4), mean: +(wsum / area / 100).toFixed(2), p5: +(p5 / 100).toFixed(2), aniso: +(an / area).toFixed(2) });
    });
    out.used = +(used / (A * A)).toFixed(3); out.ppu = bp.ppu;
    return out;
  };
  SG._critterBlueprint = blueprint;

  /* =====================================================================================================
     runtime
     ===================================================================================================== */
  var _v = new THREE.Vector3(), _v2 = new THREE.Vector3(), _q = new THREE.Quaternion(), _e = new THREE.Euler(), _m = new THREE.Matrix4();
  var PM = new Float64Array(16), LM = new Float64Array(16);
  function compose(te, px, py, pz, x, y, z, w, sx, sy, sz) {
    var x2 = x + x, y2 = y + y, z2 = z + z, xx = x * x2, xy = x * y2, xz = x * z2, yy = y * y2, yz = y * z2, zz = z * z2, wx = w * x2, wy = w * y2, wz = w * z2;
    te[0] = (1 - (yy + zz)) * sx; te[1] = (xy + wz) * sx; te[2] = (xz - wy) * sx; te[3] = 0;
    te[4] = (xy - wz) * sy; te[5] = (1 - (xx + zz)) * sy; te[6] = (yz + wx) * sy; te[7] = 0;
    te[8] = (xz + wy) * sz; te[9] = (yz - wx) * sz; te[10] = (1 - (xx + yy)) * sz; te[11] = 0;
    te[12] = px; te[13] = py; te[14] = pz; te[15] = 1;
  }
  function mul(o, oo, a, ao, b, bo) { // affine o = a * b
    var a0 = a[ao], a1 = a[ao + 1], a2 = a[ao + 2], a4 = a[ao + 4], a5 = a[ao + 5], a6 = a[ao + 6], a8 = a[ao + 8], a9 = a[ao + 9], a10 = a[ao + 10];
    for (var c = 0; c < 4; c++) { var b0 = b[bo + c * 4], b1 = b[bo + c * 4 + 1], b2 = b[bo + c * 4 + 2]; o[oo + c * 4] = a0 * b0 + a4 * b1 + a8 * b2; o[oo + c * 4 + 1] = a1 * b0 + a5 * b1 + a9 * b2; o[oo + c * 4 + 2] = a2 * b0 + a6 * b1 + a10 * b2; o[oo + c * 4 + 3] = 0; }
    o[oo + 12] += a[ao + 12]; o[oo + 13] += a[ao + 13]; o[oo + 14] += a[ao + 14]; o[oo + 15] = 1;
  }
  /* the stock skinning shader turns normals with the bone matrix itself, which is wrong once a pose squashes the body;
     use the cofactor matrix so a flattened cat is lit like the flat thing it is */
  var SKIN_N = ['#ifdef USE_SKINNING', 'mat4 skinMatrix = mat4( 0.0 );', 'skinMatrix += skinWeight.x * boneMatX;', 'skinMatrix += skinWeight.y * boneMatY;', 'skinMatrix += skinWeight.z * boneMatZ;', 'skinMatrix += skinWeight.w * boneMatW;',
    'skinMatrix = bindMatrixInverse * skinMatrix * bindMatrix;', 'mat3 sm3 = mat3( skinMatrix );', 'objectNormal = normalize( mat3( cross( sm3[1], sm3[2] ), cross( sm3[2], sm3[0] ), cross( sm3[0], sm3[1] ) ) * objectNormal );', '#endif'].join('\n');
  /* uGlow is the game's feedback colour (answer check, "stuck inside furniture"); it is black in play, and then this is plain PBR */
  var GLOW_F = 'float fz = pow(1.0 - saturate(dot(normal, normalize(vViewPosition))), 2.6);\noutgoingLight += uGlow * (0.18 + fz * 1.6);\n';
  var DOG_F = 'float fzr = pow(1.0 - saturate(dot(normal, normalize(vViewPosition))), 2.6);\noutgoingLight += diffuseColor.rgb * vec3(0.9,0.82,0.7) * fzr * uRim * (1.0 - metalnessFactor) * roughnessFactor;\n';

  function Critter(spec, opt) {
    opt = opt || {};
    var S = this.spec = spec, self = this, i;
    this.kind = S.kind;
    if (S.kind === 'cat') this.flatN = {value:new THREE.Vector3(0,1,0)};
    this.root = new THREE.Group();      // world position + yaw
    this.pivot = new THREE.Group();     // pose rotation + shape + ground offset
    this.root.add(this.pivot);
    this.joints = {}; this.parts = []; this.meshes = []; this.decos = [];
    this.pose = 'stand'; this.poseAmount = 0.5; this.frozen = false; this.walk = 0; this.speed = 0; this.air = 0; this.turn = 0;
    this.t = (opt.seed || 0) * 3.7; this.blinkT = 2 + (opt.seed || 0); this.flickT = 1; this.twitchT = 3; this.lookT = 2;
    this.look = [0, 0]; this.lookTo = [0, 0]; this.eyesOpen = 1; this.wag = 0;
    var bare = !!opt.bare, A = this.A = bare ? 0 : (opt.atlas || 1024);
    var bp = this.bp = blueprint(S, A), cv = this.canvas = bp.canvas; this.tailN = bp.tailN;
    var dogc = cv && S.kind === 'dog'; this._ear = 'up'; this.rearUp = 0;
    this.glow = { value: new THREE.Color(0, 0, 0) }; this.rim = { value: cv ? 0 : 0.2 }; // rim: only the old lathe dogs (spec.legacy) have the fur sheen
    if (bare) this.mat = new THREE.MeshBasicMaterial();
    else {
      this.alb = new Uint8Array(A * A * 4).fill(255);
      this.orm = new Uint8Array(A * A * 4);
      var rb = Math.round((this.spec && this.spec.jelly ? 0.205 : cv ? 0.9 : 0.82) * 255); // jelly bodies are glossy vinyl like the original's figures (owner 2026-11-26 video)
      for (i = 0; i < A * A * 4; i += 4) { this.orm[i] = 255; this.orm[i + 1] = rb; this.orm[i + 2] = 0; this.orm[i + 3] = 255; }
      this.texA = new THREE.DataTexture(this.alb, A, A, THREE.RGBAFormat); this.texA.colorSpace = THREE.SRGBColorSpace;
      this.texO = new THREE.DataTexture(this.orm, A, A, THREE.RGBAFormat);
      [this.texA, this.texO].forEach(function (t) { t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true; t.anisotropy = Math.min(16, SG.post.renderer.capabilities.getMaxAnisotropy()); t.needsUpdate = true; });
      this.mat = new THREE.MeshPhysicalMaterial({ flatShading:!!S.faceted, clearcoat: S.jelly ? .72 : 0, clearcoatRoughness:.12, map: this.texA, roughnessMap: this.texO, metalnessMap: this.texO, roughness: 1, metalness: 1 });
      if (!cv) this.mat.envMapIntensity = 0.9;
      this.mat.onBeforeCompile = function (sh) {
        if (self.flatN) {
          sh.uniforms.uBackingNormal = self.flatN;
          // PaintFX supplies the wet atlas flag. Decoys and remote snapshots
          // without this atlas still carry roughness (blank vinyl is .205).
          sh.fragmentShader = sh.fragmentShader
            .replace('#include <common>', '#include <common>\nuniform vec3 uBackingNormal;')
            .replace('#include <normal_fragment_maps>', [
              '#include <normal_fragment_maps>',
              'bool sgMatte = roughnessFactor >= 0.45;',
              '#ifdef SG_PAINT_FX',
              'sgMatte = sgMatte && sgW.b > 0.5;',
              '#endif',
              'vec3 backing = mat3(viewMatrix) * uBackingNormal;',
              'if (sgMatte) normal = normalize(mix(normal, backing, 0.96));'
            ].join('\n'))
            .replace('#include <lights_physical_fragment>', [
              '#include <lights_physical_fragment>',
              '#ifdef USE_CLEARCOAT',
              'if (sgMatte) material.clearcoat = 0.0;',
              '#endif'
            ].join('\n'))
            .replace('#include <aomap_fragment>', [
              '#include <aomap_fragment>',
              'if (sgMatte) { reflectedLight.indirectSpecular *= 0.04; reflectedLight.directSpecular *= 0.04; }'
            ].join('\n'));
        }
        sh.uniforms.uGlow = self.glow; sh.uniforms.uRim = self.rim;
        sh.vertexShader = sh.vertexShader.replace('#include <skinnormal_vertex>', SKIN_N);
        sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nuniform vec3 uGlow; uniform float uRim;').replace('#include <opaque_fragment>', (cv ? 'outgoingLight += diffuseColor.rgb * (1.0 - texture2D(roughnessMap, vRoughnessMapUv).r) * 0.68;\n' : DOG_F) + GLOW_F + '#include <opaque_fragment>');
      };
      this.mat.customProgramCacheKey = function () { return self.flatN ? 'critter-cat' : cv ? 'critter-canvas' : 'critter-dog'; };
    }
    // skeleton
    var jl = this.jl = [], names = this.names = []; this.ji = {};
    bp.joints.forEach(function (d, q) {
      var g = new THREE.Group(); g.position.set(d.pos[0], d.pos[1], d.pos[2]); g.rotation.set(d.rot[0] * D2R, d.rot[1] * D2R, d.rot[2] * D2R); g.userData.q0 = g.quaternion.clone();
      (d.parent < 0 ? self.pivot : jl[d.parent]).add(g); jl.push(g); names.push(d.name); self.joints[d.name] = g; self.ji[d.name] = q;
    });
    var nj = jl.length, nv = bp.nv;
    if (cv) this.shJ = Object.keys(bp.shift).map(function (n) { return { g: self.joints[n], i: self.ji[n], p: self.joints[n].position.toArray(), sh: bp.shift[n], leg: n.length === 3 && n !== 'hip' && (n.slice(0, 2) === 'sh' || n.slice(0, 2) === 'hp') }; });
    this.cq = jl.map(function () { return new THREE.Quaternion(); }); this.cs = jl.map(function () { return new THREE.Vector3(1, 1, 1); });
    this.pq = new THREE.Quaternion(); this.ps = new THREE.Vector3(1, 1, 1); this.cm = [0, 0, 0]; this.am = [0, 0, 0]; this.madd = [0, 0, 0]; this.gz = null;
    this.REL = new Float64Array(nj * 16); this.SM = new Float64Array(nj * 16); this.SMp = new Float64Array(nj * 16); this.ver = 0; this._mdirty = true;
    this.RV = new Float32Array(bp.pos); this.RN = new Float32Array(bp.nrm); this.PV = new Float32Array(nv * 3);
    // one skinned mesh, one material
    var geo = new THREE.BufferGeometry();
    geo.setAttribute('position', new THREE.BufferAttribute(this.RV, 3)); geo.setAttribute('normal', new THREE.BufferAttribute(this.RN, 3));
    geo.setAttribute('uv', new THREE.BufferAttribute(bp.uv, 2)); geo.setAttribute('skinIndex', new THREE.BufferAttribute(bp.si, 4)); geo.setAttribute('skinWeight', new THREE.BufferAttribute(bp.sw, 4));
    geo.setIndex(new THREE.BufferAttribute(bp.idx, 1)); geo.boundingSphere = new THREE.Sphere(new THREE.Vector3(0, 0.2, 0), 1.5);
    var sk = this.skin = new THREE.SkinnedMesh(geo, this.mat); sk.frustumCulled = false;
    sk.bind(new THREE.Skeleton(jl, jl.map(function (g, q) { return new THREE.Matrix4().fromArray(bp.inv0, q * 16); })), new THREE.Matrix4());
    this.root.add(sk); this.meshes.push(sk); sk.userData.critter = this;
    sk.castShadow = false; sk.receiveShadow = true;
    this.parts = bp.parts.map(function (b) { return { name: b.name, rx: b.rx, ry: b.ry, tw: b.tw, th: b.th, mesh: self.root, samples: new Float32Array(b.sv.length * 3), c: new THREE.Vector3(), r: 0, bp: b, tp: null, tpVer: -1, bVer: -1 }; });
    // face details: dogs only. A cat has nothing on it that is not paintable skin.
    this.eyes = []; this.face = [];
    if (!cv && !bare) this._dogFace(); else if (dogc && !bare) this._flatDogFace(); else { this.faceSkin = new THREE.Object3D(); this.root.add(this.faceSkin); }
    this.an = { sp: 0, psp: 0, acc: 0, turn: 0, loco: 0, shuf: 0, run: 0, air: 0, vy: 0, py: 0, wasAir: 0, launch: 0, bk: 0, p: 0, pv: 0 };
    this._off = new THREE.Vector3(); this.liftY = 0; this.bob = 0; this._minY = 0;
    this.scale = (opt.scale || 1) * (S.scale || 1); this.root.scale.setScalar(this.scale);
    this._blend(1); this._morph(); this._pose(); this._limbs(); this._solve(true); this._lift0 = this.liftY;
    if (S.coat && !bare) this.applyCoat(JCOATS[S.coat] || (cv ? FCOATS : COATS)[S.coat]);
    if (cv && S.collar && !bare) this._collar();
  }
  var P = Critter.prototype;
  Object.defineProperty(P, 'earMode', { get: function () { return this._ear; }, set: function (v) { this._ear = v === 'flat' ? 'flat' : 'up'; } });
  Object.defineProperty(P, 'earFlat', { get: function () { return this._ear === 'flat'; }, set: function (v) { this._ear = v ? 'flat' : 'up'; } });

  P._deco = function (joint, geo, mat, x, y, z) { var m = new THREE.Mesh(geo, mat); m.position.set(x, y, z); m.layers.set(3); joint.add(m); this.decos.push(m); return m; };
  P._dogFace = function () {
    var S = this.spec, self = this, dog = S.kind === 'dog', X = dogCtx(S), HR = X.HR, hc = X.hc, mz = X.mz, head = this.joints.head, neck = this.joints.neck, nl = X.nl, nUp = X.nUp;
    var dark = new THREE.MeshStandardMaterial({ color: S.eyeColor || 0x1b1512, roughness: 0.18, metalness: 0.0, envMapIntensity: 1.4 });
    var pink = new THREE.MeshStandardMaterial({ color: dog ? 0x241a18 : 0xe79a9a, roughness: dog ? 0.25 : 0.5 });
    [-1, 1].forEach(function (s) {
      var p = X.onHead(s * (dog ? 0.42 : 0.5), dog ? 0.2 : 0.06, 0.84, 0.985);
      var eg = new THREE.Group(); eg.position.set(p[0], p[1], p[2]); eg.lookAt(p[0] * 2 - hc[0], p[1] * 2 - hc[1] + 0.0, p[2] * 2 - hc[2]); head.add(eg);
      var e = new THREE.Mesh(new THREE.SphereGeometry(S.eye, 16, 12), dark); e.scale.set(0.9, 1.12, 0.42); eg.add(e);
      var hl = new THREE.Mesh(new THREE.SphereGeometry(S.eye * 0.26, 8, 6), new THREE.MeshBasicMaterial({ color: 0xffffff }));
      hl.position.set(-S.eye * 0.28, S.eye * 0.42, S.eye * 0.36); e.add(hl); hl.scale.set(1.1, 0.9, 2.2); hl.layers.set(3); e.layers.set(3); self.decos.push(e, hl);
      self.eyes.push(eg);
    });
    var noseP = [0, mz[1] + S.muzzleR * (dog ? 0.3 : 0.36), mz[2] + (dog ? S.muzzleL * 1.38 + S.muzzleR * 0.3 : S.muzzleL * 0.3 + S.muzzleR * 0.42)];
    this.nose = this._deco(head, new THREE.SphereGeometry(dog ? S.muzzleR * 0.34 : 0.013, 12, 8), pink, noseP[0], noseP[1], noseP[2]);
    this.nose.scale.set(1.25, 0.8, 0.8);
    this.face = [this.nose].concat(this.eyes);
    if (S.underbite) { var tm = new THREE.MeshStandardMaterial({ color: 0xfffdf4 }); [-1, 1].forEach(function (s) { self._deco(head, new THREE.ConeGeometry(0.011, 0.03, 6), tm, s * S.muzzleR * 0.42, mz[1] - S.muzzleR * 0.2, mz[2] + S.muzzleL + S.muzzleR * 0.86); }); }
    if (S.collar) { // not paintable
      var cc = { red: 0xc8452e, bell: 0x2f4b7c, scarf: 0xd9a93a }[S.collar] || 0xc8452e, cm = new THREE.MeshStandardMaterial({ color: cc, roughness: 0.6 }), nr2 = Math.min(S.chestR * 0.66, S.headR * 0.72);
      var col = self._deco(neck, new THREE.TorusGeometry(nr2 * 1.02, 0.014, 6, 20), cm, 0, nl * 0.35, nl * 0.3); col.rotation.x = PI / 2 - (90 - nUp) * PI / 180 + 1.1;
      if (S.collar === 'bell') self._deco(neck, new THREE.SphereGeometry(0.024, 10, 8), new THREE.MeshStandardMaterial({ color: 0xd9a93a, roughness: 0.3, metalness: 0.8 }), 0, nl * 0.35 - nr2 * 0.75, nl * 0.3 + nr2 * 0.75);
      if (S.collar === 'scarf') { var sc = self._deco(neck, new THREE.ConeGeometry(nr2 * 0.9, nr2 * 1.3, 3), cm, 0, nl * 0.35 - nr2 * 0.9, nl * 0.3 + nr2 * 0.8); sc.rotation.set(2.6, 0, 0); sc.scale.z = 0.25; }
    }
    if (dog) { // tongue for charm
      var tg = this._deco(head, SG.geo.rbox(S.muzzleR * 0.62, 0.012, S.muzzleR * 1.0, 0.005), new THREE.MeshStandardMaterial({ color: 0xe8788a, roughness: 0.45 }), 0, mz[1] - S.muzzleR * 0.62, mz[2] + S.muzzleL * 0.95);
      tg.rotation.x = 0.5; this.tongue = tg; this.tongue0 = tg.position.clone(); this.face.push(tg);
    }
    var ident = new THREE.Matrix4(), objs = this.decos;
    var g = SG.geo.merge(objs.map(function (o) { return [o.geometry, null, o.material.color]; })), n = g.attributes.position.count, si = new Uint16Array(n * 4), sw = new Float32Array(n * 4), k = 0;
    objs.forEach(function (o, b) { var c = o.geometry.attributes.position.count; for (var q = 0; q < c; q++, k++) { si[k * 4] = b; sw[k * 4] = 1; } });
    g.setAttribute('skinIndex', new THREE.BufferAttribute(si, 4)); g.setAttribute('skinWeight', new THREE.BufferAttribute(sw, 4));
    this.faceMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.28, envMapIntensity: 1.2 });
    var fs = this.faceSkin = new THREE.SkinnedMesh(g, this.faceMat); fs.frustumCulled = false;
    fs.bind(new THREE.Skeleton(objs, objs.map(function () { return ident.clone(); })), ident);
    this.root.add(fs); fs.userData.noShadow = true; fs.receiveShadow = true;
  };

  /* Dog face and accessories share a skinned draw call. */
  P._flatDogFace = function () {
    var S = this.spec, self = this, D = this.bp.D, head = this.joints.head, body = this.joints.body, hw = this.bp.rest0, hi = this.ji.head * 16, hx = hw[hi + 12], hy = hw[hi + 13], hz = hw[hi + 14];
    var dark = new THREE.MeshStandardMaterial({ color: S.eyeColor || 0x1b1512, roughness: 0.2 }), nose = new THREE.MeshStandardMaterial({ color: 0x241a18, roughness: 0.3 });
    [-1, 1].forEach(function (s) {
      var eg = new THREE.Group(); eg.position.set(s * D.eyeP[0] - hx, D.eyeP[1] - hy, D.eyeP[2] - hz); head.add(eg);
      var e = new THREE.Mesh(new THREE.SphereGeometry(S.eye || 0.013, 12, 8), dark); e.scale.set(1, 1.18, 1); e.layers.set(3); eg.add(e); self.decos.push(e); self.eyes.push(eg);
      if(S.eyeColor) self._deco(eg,new THREE.SphereGeometry(.017,16,12),nose,-s*.007,.004,.028);
      self._deco(eg,new THREE.SphereGeometry(0.007,8,6),new THREE.MeshStandardMaterial({color:0xffffff}),-.008,.012,S.eyeColor?.043:.024);
    });
    this.nose = this._deco(head, new THREE.SphereGeometry(.029, 16, 12), nose, D.noseP[0] - hx, D.noseP[1] - hy, D.noseP[2] - hz); this.nose.scale.set(1.2, 0.6, 0.9);
    var tg = this._deco(head, SG.geo.rbox(0.04, 0.008, 0.06, 0.003), new THREE.MeshStandardMaterial({ color: 0xe8788a, roughness: 0.45 }), D.mouthP[0] - hx, D.mouthP[1] - hy, D.mouthP[2] - hz);
    tg.scale.set(1, 1, 0.01); this.tongue = tg; this.tongue0 = tg.position.clone(); this.tongueFlat = true;
    if (S.collar) {
      var band = new THREE.MeshStandardMaterial({ color: S.collar === 'red' ? 0xed3940 : 0x2379bb });
      var ring = this._deco(this.joints.neck, new THREE.TorusGeometry(.133,.027,12,40), band, 0, -.021, 0);
      ring.rotation.x = PI / 2; ring.scale.y = .95;
      if(S.collar==='scarf'){
        band.color.setHex(0xe63961);
        self._deco(this.joints.neck,new THREE.ConeGeometry(.108,.17,3),band,0,-.103,.148).rotation.x=Math.PI;
      }
      var badge=new THREE.MeshStandardMaterial({color:0xffba24});
      if(S.collar==='bell') {
        self._deco(this.joints.neck,new THREE.SphereGeometry(.05,20,16),badge,0,-.091,.166);
        self._deco(this.joints.neck,new THREE.TorusGeometry(.049,.005,8,24),band,0,-.094,.166).rotation.x=PI/2;
      }
      self._deco(this.joints.neck,new THREE.CylinderGeometry(.053,.053,.024,6),badge,0,-.069,.164).rotation.x=PI/2;
      self._deco(this.joints.neck,new THREE.SphereGeometry(.022,12,8),band,0,-.069,.179);

    }
    if (S.gun !== false) { // Handheld paint toy
      var y0 = D.gunY, gz = D.gunZ || 0, M = function (geo, col, x, y, z, rx, r) { var m = self._deco(body, geo, new THREE.MeshStandardMaterial({ color: col, roughness: r || 0.5 }), x, y, z + gz); if (rx) m.rotation.x = rx; return m; };
      M(new THREE.CylinderGeometry(0.055, 0.07, 0.03, 16), 0x3a3f46, 0, y0 + 0.012, 0.0);
      M(SG.geo.rbox(0.147, 0.109, 0.183, 0.03), 0xf29a4a, 0, y0 + 0.06, 0.02);
      M(new THREE.CylinderGeometry(0.038, 0.038, 0.14, 20), 0x596270, 0, y0 + 0.066, 0.17, Math.PI / 2, 0.35);
      M(new THREE.CylinderGeometry(0.058, 0.058, 0.051, 24), 0x2f4b7c, 0, y0 + 0.066, 0.243, Math.PI / 2);
      M(new THREE.CylinderGeometry(0.039, 0.039, 0.01, 20), 0xffc337, 0, y0 + 0.066, 0.269, Math.PI / 2);
      M(new THREE.SphereGeometry(.073,20,16),0x27bbda,0,y0+.148,-.02,0,.25);
      this.paintBeads=[];
      for(var i=0;i<24;i++){
        var bead=M(new THREE.SphereGeometry(.014,10,8),[0xff3962,0x39f8cf,0xffce28,0x8a53ff,0x32aaff][i%5],
          i<16?(i%2?-.073:.073):.041*Math.cos(i*2.4),y0+(i<16?.036+.045*(i%4<2):.066+.041*Math.sin(i*2.4)),i<16?-.038+.019*(i>>1):.275);
        bead.scale.setScalar(.0001); this.paintBeads.push(bead);
      }
      [0xff3e71,0x23dfbe,0xffce20,0xff5177].forEach(function(col,i){
        M(new THREE.SphereGeometry(.019,10,8),col,i%2?.058:-.064,y0+.109,.074-i*.035).scale.y=1.45;
        M(new THREE.SphereGeometry(.012,10,8),col,.048*Math.cos(i*1.6),y0+.066+.048*Math.sin(i*1.6),.266);
      });
    }
    var ident = new THREE.Matrix4(), objs = this.decos;
    var g = SG.geo.merge(objs.map(function (o) { return [o.geometry, null, o.material.color]; })), n = g.attributes.position.count, si = new Uint16Array(n * 4), sw = new Float32Array(n * 4), k = 0;
    objs.forEach(function (o, b) { var c = o.geometry.attributes.position.count; for (var q = 0; q < c; q++, k++) { si[k * 4] = b; sw[k * 4] = 1; } });
    g.setAttribute('skinIndex', new THREE.BufferAttribute(si, 4)); g.setAttribute('skinWeight', new THREE.BufferAttribute(sw, 4));
    this.faceMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.4 });
    var fs = this.faceSkin = new THREE.SkinnedMesh(g, this.faceMat); fs.frustumCulled = false;
    fs.bind(new THREE.Skeleton(objs, objs.map(function () { return ident.clone(); })), ident);
    this.root.add(fs); fs.userData.noShadow = true; fs.receiveShadow = true;
  };
  /* collar: painted on (a band across the neck), so it stays flat */
  P._collar = function () {
    if (this.spec.jelly) return; var D = this.bp.D, col = { red: [200, 69, 46], bell: [47, 75, 124], scarf: [217, 169, 58] }[this.spec.collar] || [200, 69, 46], z0 = D.zb3 - 0.012, w = this.spec.collar === 'scarf' ? 0.032 : 0.016, po = this.pivot.position;
    this.root.updateMatrixWorld(true); var inv = new THREE.Matrix4().copy(this.root.matrixWorld).invert().elements;
    this.eachTexel(function (x, y, z) { var lz = inv[2] * x + inv[6] * y + inv[10] * z + inv[14] - po.z; return Math.abs(lz - z0) < w ? col : null; });
  };
  /* c.anchor('eye' | 'muzzle' | 'head', out): world position of a point on the animal as it is posed now.
     eye = between the eyes; muzzle = the blaster's muzzle on a dog, the front of the head on a cat; head = top of the head */
  P.anchor = function (name, out) {
    out = out || new THREE.Vector3(); var D = this.bp.D, po = this.pivot.position, j, p;
    if (!D) return this.center(out);
    if (name === 'muzzle' && this.kind === 'dog' && this.spec.gun !== false) { j = this.ji.body; p = D.muzzleP; }
    else { j = this.ji.head; p = name === 'muzzle' ? [0, D.hy, D.zF] : name === 'head' ? [0, D.hy + D.hH, D.zH] : [0, D.eyeP[1], D.eyeP[2]]; }
    var r0 = this.bp.rest0, M = this.REL, o = j * 16, lx = p[0] - r0[o + 12], ly = p[1] - r0[o + 13], lz = p[2] - r0[o + 14];
    this.root.updateWorldMatrix(true, false);
    return out.set(M[o] * lx + M[o + 4] * ly + M[o + 8] * lz + M[o + 12] + po.x, M[o + 1] * lx + M[o + 5] * ly + M[o + 9] * lz + M[o + 13] + po.y, M[o + 2] * lx + M[o + 6] * ly + M[o + 10] * lz + M[o + 14] + po.z).applyMatrix4(this.root.matrixWorld);
  };

  /* ---------- pose ---------- */
  function poseEuler(P0, name) {
    var v = P0[name];
    if (!v) {
      var side = name.slice(-1), base = name.slice(0, -1);
      if ((side === 'L' || side === 'R') && P0[base]) { v = P0[base]; return side === 'R' ? [v[0], -v[1], -v[2]] : v; }
      return null;
    }
    return v;
  }
  /* c.setPose(name, amount): amount 0..1 is optional (each pose has its own default); it can also be changed later through c.poseAmount */
  P.setPose = function (name, amount) {
    this._measurement=null;
    if (!POSES[name]) return;
    var d = PT(this.spec)[ALIAS[name] || name];
    if (name !== this.pose || amount != null) this.poseAmount = amount != null ? clamp(+amount, 0, 1) : d ? d.amt : 0.5;
    this.pose = name;
  };
  var TUCK = [[-30, 64, 0], [0, 50, 0], [0, 48, 0], [0, 42, 0]], ZERO3 = [0, 0, 0], ONE3 = [1, 1, 1], CURL3 = [-40, 0, 0], EARF = [68, 0, 0], TINY = [1e-4, 1e-4, 1e-4], NOM = [0, 0, 0];
  /* move the current pose towards the target by k (1 = jump). Returns true when it has arrived. */
  P._blend = function (k) {
    var S = this.spec, cv = this.canvas, posed = this.pose !== 'stand' && this.pose !== 'crouch', P0, done = true, i, n, v, sc, T = S.tail, tm = this.tailMode;
    var PTb = PT(S); if (cv) P0 = (PTb[ALIAS[this.pose] || this.pose] || PTb.stand).f(clamp(+this.poseAmount || 0, 0, 1), this.bp.D); else P0 = POSES[this.pose] || POSES.stand;
    if (cv && this.rearUp > 0 && !posed) { var ru = clamp(this.rearUp, 0, 1), Q = {}; for (var qk in P0) Q[qk] = P0[qk]; if (S.jelly) { Q.S = [1 - 0.06 * ru, 1 + 0.16 * ru, 1 - 0.06 * ru]; Q.neck = [-14 * ru, 0, 0]; } else { Q.pivot = [-38 * ru, 0, 0]; Q.chest = [-42 * ru, 0, 0]; Q.neck = [36 * ru, 0, 0]; Q.head = [34 * ru, 0, 0]; } P0 = Q; } // c.rearUp 0..1: the front end lifts to look over things
    if (cv && S.jelly && this.climb && !posed) { var Qc = {}; for (var qc in P0) Qc[qc] = P0[qc]; Qc.S=[1.04,.94,.72]; Qc.sh=[19,0,-121]; Qc.el=[11,0,-21]; Qc.hp=[-38,0,-48]; Qc.kn=[5,0,24]; P0 = Qc; } // owner 2026-11-26: climbing a wall the body is pulled up, flatter and wider, arms reaching up, feet spread
    for (i = 0; i < this.names.length; i++) {
      n = this.names[i]; v = poseEuler(P0, n); sc = null;
      var c0 = n.charAt(0), c1 = n.charAt(1);
      if (cv) {
        if (c0 === 't' && n.length === 2) {
          var ti = +c1;
          // Seated hips are almost on the floor. Bend sideways behind the pelvis
          // instead of curling the tip back between the crossed ankles.
          if (S.jelly && (this.pose === 'crossLeg' || this.pose === 'lsit')) {
            v = ti === 0 ? [56-T.up,0,32] : [ti === 1 ? 15 : 0,0,18];
            if (ti === 0 && (!tm || tm === 'tuck')) sc = [.84,.58,.84];
          } else if (posed) { var mode = tm || 'tuck'; if (mode === 'tuck') { v = ZERO3; if (ti === 0) sc = TINY; } else if (mode === 'straight') v = ti === 0 ? [90 - T.up, 0, 0] : ZERO3; else v = ti === 0 ? [112-T.up, 0, 0] : [50, 0, 0]; }
          else if (!v) v = ti === 0 ? ZERO3 : [T.curl, 0, 0];
          if ((T.none || P0.m) && ti === 0) sc = TINY;
        } else if (c0 === 'e' && c1 === 'a') { if (this._ear === 'flat') { v = [-106, 0, 0]; sc = [.85, .68, .45]; } }
        else if (P0.leg && n.length === 3 && ((c0 === 's' && c1 === 'h') || (c0 === 'h' && c1 === 'p'))) { var lg = P0.leg[c0 === 's' ? 0 : 1]; if (lg <= 0.001) sc = TINY; else if (lg !== 1) { var th = lg < 1 ? lerp(0.3, 1, sstep(0, 0.8, lg)) : 1; sc = [th, lg, th]; } }
      } else {
        if (tm && posed && n.length === 2 && c0 === 't') v = tm === 'tuck' ? TUCK[Math.min(3, +c1)] : tm === 'straight' ? ZERO3 : CURL3;
        if (this._ear === 'flat' && (n === 'earL' || n === 'earR')) v = EARF;
      }
      if (P0[n + 'S']) sc = P0[n + 'S'];
      if (v) { _e.set(v[0] * D2R, v[1] * D2R, v[2] * D2R, 'YXZ'); _q.setFromEuler(_e); } else _q.identity();
      var cq = this.cq[i], cs = this.cs[i], sx = sc ? sc[0] : 1, sy = sc ? sc[1] : 1, sz = sc ? sc[2] : 1;
      if (k >= 1 || (1 - Math.abs(cq.dot(_q)) < 1e-7 && Math.abs(cs.x - sx) + Math.abs(cs.y - sy) + Math.abs(cs.z - sz) < 2e-4)) { cq.copy(_q); cs.set(sx, sy, sz); }
      else { cq.slerp(_q, k); cs.x += (sx - cs.x) * k; cs.y += (sy - cs.y) * k; cs.z += (sz - cs.z) * k; done = false; }
    }
    var pv = P0.pivot || ZERO3, s3 = P0.S || ONE3, m = P0.m || NOM, ps = this.ps, cm = this.cm;
    _e.set(pv[0] * D2R, pv[1] * D2R, pv[2] * D2R, 'YXZ'); _q.setFromEuler(_e);
    var m2 = m[2] || 0, dd = Math.abs(ps.x - s3[0]) + Math.abs(ps.y - s3[1]) + Math.abs(ps.z - s3[2]) + Math.abs(cm[0] - m[0]) + Math.abs(cm[1] - m[1]) + Math.abs(cm[2] - m2);
    if (k >= 1 || (1 - Math.abs(this.pq.dot(_q)) < 1e-7 && dd < 2e-4)) { this.pq.copy(_q); ps.set(s3[0], s3[1], s3[2]); cm[0] = m[0]; cm[1] = m[1]; cm[2] = m2; }
    else { this.pq.slerp(_q, k); ps.x += (s3[0] - ps.x) * k; ps.y += (s3[1] - ps.y) * k; ps.z += (s3[2] - ps.z) * k; cm[0] += (m[0] - cm[0]) * k; cm[1] += (m[1] - cm[1]) * k; cm[2] += (m2 - cm[2]) * k; done = false; }
    this.gz = P0.g || null; this._emote = cv ? !!(PTb[this.pose] && PTb[this.pose].emote) : !!P0.emote;
    return done;
  };
  /* shape targets are blended on the CPU into the rest mesh, so every mesh that shares this geometry (see-through ghost, answer-check shell) follows */
  P._morph = function () {
    var bp = this.bp, cm = this.cm, am = this.am; if (!bp.morph.length) return;
    var md = this.madd, a = cm[0] + md[0], b = cm[1] + md[1], c = cm[2] + md[2];
    if (Math.abs(a - am[0]) < 1e-5 && Math.abs(b - am[1]) < 1e-5 && Math.abs(c - am[2]) < 1e-5) return;
    var RV = this.RV, RN = this.RN, p0 = bp.pos, n0 = bp.nrm, d0 = bp.morph[0], d1 = bp.morph[1], d2 = bp.morph[2], n = bp.nv * 3, i;
    for (i = 0; i < n; i++) { RV[i] = p0[i] + a * d0.dp[i] + b * d1.dp[i] + c * d2.dp[i]; RN[i] = n0[i] + a * d0.dn[i] + b * d1.dn[i] + c * d2.dn[i]; }
    am[0] = a; am[1] = b; am[2] = c; this._mdirty = true;
    var g = this.skin.geometry; g.attributes.position.needsUpdate = true; g.attributes.normal.needsUpdate = true;
  };
  P._pose = function () {
    for (var i = 0; i < this.jl.length; i++) { var j = this.jl[i]; if (this.spec.jelly && this.names[i].startsWith('ear')) j.position.y=this.bp.joints[i].pos[1]-.285*this.cm[0]; j.quaternion.copy(j.userData.q0).multiply(this.cq[i]); j.scale.copy(this.cs[i]); }
    this.pivot.quaternion.copy(this.pq); this.pivot.scale.copy(this.ps); this._off.set(0, 0, 0); this.bob = 0;
  };
  P._limbs = function () {
    var i;
    if (this.canvas) { // limbs ride on the body's shape targets; a drawn-in leg also goes up inside the body, all of it
      var cm = this.am, SJ = this.shJ;
      for (i = 0; i < SJ.length; i++) { var q = SJ[i], h = q.sh, g = q.g, k; g.position.set(q.p[0], q.p[1], q.p[2]); for (k = 0; k < 3; k++) if (cm[k] && h[k]) { g.position.x += cm[k] * h[k][0]; g.position.y += cm[k] * h[k][1]; g.position.z += cm[k] * h[k][2]; } if (q.leg) { var sy = this.cs[q.i].y; if (sy < 1) g.position.y += (1 - sy) * this.bp.D.tuck; } }
    }
  };
  /* bone matrices -> posed vertices (CPU, same maths as the GPU) -> ground contact, sample points */
  P._solve = function (snap) {
    var bp = this.bp, jl = this.jl, nj = jl.length, REL = this.REL, SM = this.SM, SMp = this.SMp, i, k;
    var pq = this.pivot.quaternion, psc = this.pivot.scale;
    compose(PM, 0, 0, 0, pq.x, pq.y, pq.z, pq.w, psc.x, psc.y, psc.z);
    for (i = 0; i < nj; i++) {
      var j = jl[i], p = j.position, q = j.quaternion, s = j.scale, par = bp.joints[i].parent;
      compose(LM, p.x, p.y, p.z, q.x, q.y, q.z, q.w, s.x, s.y, s.z);
      if (par < 0) mul(REL, i * 16, PM, 0, LM, 0); else mul(REL, i * 16, REL, par * 16, LM, 0);
      mul(SM, i * 16, REL, i * 16, bp.inv0, i * 16);
    }
    var ch = this._mdirty; for (i = 0; i < nj * 16 && !ch; i++) if (Math.abs(SM[i] - SMp[i]) > 1e-7) ch = true;
    var gz = this.gz, g0 = gz ? gz[0] : -1e9, g1 = gz ? gz[1] : 1e9;
    if (ch || g0 !== this._g0 || g1 !== this._g1) {
      SMp.set(SM); this.ver++; this._mdirty = false; this._g0 = g0; this._g1 = g1;
      var RV = this.RV, PV = this.PV, si = bp.si, sw = bp.sw, nv = bp.nv, minY = 1e9, B0 = bp.pos;
      for (var v = 0; v < nv; v++) {
        var x = RV[v * 3], y = RV[v * 3 + 1], z = RV[v * 3 + 2], ox = 0, oy = 0, oz = 0;
        for (k = 0; k < 4; k++) { var w = sw[v * 4 + k]; if (w === 0) break; var m = si[v * 4 + k] * 16; ox += w * (SM[m] * x + SM[m + 4] * y + SM[m + 8] * z + SM[m + 12]); oy += w * (SM[m + 1] * x + SM[m + 5] * y + SM[m + 9] * z + SM[m + 13]); oz += w * (SM[m + 2] * x + SM[m + 6] * y + SM[m + 10] * z + SM[m + 14]); }
        PV[v * 3] = ox; PV[v * 3 + 1] = oy; PV[v * 3 + 2] = oz;
        if (oy < minY) { var bz = B0[v * 3 + 2]; if (bz >= g0 && bz <= g1) minY = oy; }
      }
      this._minY = minY;
    }
    // keep the lowest point of the body on the surface it stands on (floor, wall or ceiling: the root's own "up"), whatever the pose
    var target = -this._minY, d; if (this._airK > 0.001 && this._lift0 > target) target += (this._lift0 - target) * this._airK; // in the air the body keeps its standing height over the root; the legs are free
    d = target - this.liftY;
    if (snap || this.spec.jelly || Math.abs(d) < 2e-5) { this.liftY = target; this._grounded = true; } else { this.liftY += d * 0.5; this._grounded = false; }
    var po = this.pivot.position; po.set(this._off.x, this.liftY + this.bob + this._off.y, this._off.z);
    var PV2 = this.PV;
    for (i = 0; i < this.parts.length; i++) { var pt = this.parts[i], sv = pt.bp.sv, sm = pt.samples; for (k = 0; k < sv.length; k++) { var a = sv[k] * 3; sm[k * 3] = PV2[a] + po.x; sm[k * 3 + 1] = PV2[a + 1] + po.y; sm[k * 3 + 2] = PV2[a + 2] + po.z; } }
    this.root.updateMatrixWorld(true);
  };

  function addRot(j, x, y, z) { _e.set(x, y, z, 'XYZ'); _q.setFromEuler(_e); j.quaternion.multiply(_q); }

  /* c.update(dt, rnd). Inputs read every frame (all set by the game, all optional): c.speed (m/s over the ground),
     c.turn (yaw rate, rad/s), c.air (0/1), c.squash (set to 1 on landing), c.frozen, c.wag, c.tilt, c.fidget.
     Vertical speed for the jump pose is measured from the root's own movement. */
  P.update = function (dt, r) {
    r = r || Math.random; if (!(dt > 0)) dt = 0; if (dt > 0.1) dt = 0.1;
    var cv = this.canvas, posed = this.pose !== 'stand' && this.pose !== 'crouch';
    if (this.blank && this.faceSkin.visible) this.faceSkin.visible = false;
    var sig = this.pose + '|' + this.poseAmount + '|' + this.tailMode + '|' + this._ear + '|' + (this.frozen ? 1 : 0) + '|' + (this.rearUp || 0) + '|' + (this.climb ? 1 : 0);
    if (sig !== this._sig) { this._sig = sig; this._still = false; }
    const idle = this.frozen || (this.speed < .001 && !this.air && !this.squash && !this.turn);
    const motion=[this.scanYaw,this.tilt,this.wag,this.earFlat,this.earMode,this.eyesOpen,this.root.rotation.y].join('|');
    if(!idle || this._motion!==motion){this._motion=motion;this._still=false;this._rest=0;}
    var busy = this.fidget > 0 || !!this._stroke;
    if(busy) this._still=false;
    if (idle && this._still && !busy) return; // a frozen, settled animal costs nothing and moves nothing
    this.t += dt;
    var settled = this._blend(1 - Math.exp(-dt * 9));
    this._pose();
    if (this.frozen) { this.madd[0] = this.madd[1] = this.madd[2] = 0; var A = this.an; A.loco = A.shuf = A.run = A.air = A.bk = A.p = A.pv = A.launch = A.acc = A.flip = A.airT = 0; A.sp = A.psp = this.speed || 0; A.py = this.root.position.y; this.squash = 0; this._airK = 0; this.lag = this.lagV = 0; }
    else this._animate(dt, r, posed, this._stroke ? 0 : 1);
    this._morph(); this._limbs();
    var J = this.joints;
    if (this.fidget > 0) { this.fidget -= dt; var fq = Math.sin(this.fidget * 26) * 0.35; if (J.earL) { addRot(J.earL, fq, 0, 0); } if (this.tailN) addRot(J['t' + (this.tailN - 1)], 0, 0, fq * 1.4); if (cv) addRot(J.body, 0, fq * 0.03, fq * 0.05); } // a tell: a quick twitch
    if (this.faceMat) this.faceSkin.visible = !this.blank && this.eyesOpen > 0.5 && (!cv || this.am[0] + this.am[1] + this.am[2] < 0.3); // the face and the blaster do not follow the shape targets, so they hide when the body becomes a ball or a roll
    this._solve(false);
    if (idle && settled && !busy && this._grounded) {
      this._rest=(this._rest||0)+dt;
      if(this.frozen || this._rest>.32)this._still=true;
    }
  };

  P._animate = function (dt, r, posed, live) {
    var S = this.spec, J = this.joints, cv = this.canvas, dog = this.kind === 'dog', A = this.an, i, k, t = this.t, TN = this.tailN;
    var RU = (SG.RULES && SG.RULES[dog ? 'dog' : 'cat']) || {}, vWalk = (dog ? RU.speed : RU.walkSpeed) || 2.4, vRun = RU.runSpeed || 5;
    var sp = Math.max(0, this.speed || 0), crouch = this.pose === 'crouch', loco = (!posed || (S.jelly && SG.POSE_INFO[this.pose] && SG.POSE_INFO[this.pose].walkable)) && sp > 0.05, moving = sp > 0.05;
    var e12 = 1 - Math.exp(-dt * 12), e8 = 1 - Math.exp(-dt * 8);
    var acc = dt > 0 ? clamp((sp - A.psp) / dt, -40, 40) : 0; A.psp = sp; A.acc += (acc - A.acc) * e12; A.sp += (sp - A.sp) * e12;
    var turn = clamp(this.turn || 0, -9, 9); A.turn += (turn - A.turn) * e12;
    var turning = !posed && !loco && Math.abs(turn) > 0.8 && this.pose === 'stand';
    A.loco += ((loco ? 1 : 0) - A.loco) * (1 - Math.exp(-dt * (loco ? 16 : 10)));
    A.shuf += ((turning ? 1 : 0) - A.shuf) * e12;
    A.run += ((crouch ? 0 : sstep(vWalk + (vRun - vWalk) * 0.3, vWalk + (vRun - vWalk) * 0.72, sp)) - A.run) * e8;
    var wT = A.loco * (1 - A.run) + A.shuf * 0.45 * (1 - A.loco), wG = A.loco * A.run, sc = this.scale;
    var LG = cv ? this.bp.D.leg : S.leg, fT = clamp(sp / ((0.3 + 1.1 * LG) * sc), 2.4, cv ? 7.5 : 6.4), fG = clamp(sp / ((0.9 + 2.4 * LG) * sc), 2.4, 4.2), f = lerp(fT, fG, A.run), md = this.madd; md[0] = md[1] = md[2] = 0;
    if(S.jelly) f=this.climb ? 1.72 : lerp(clamp(sp/(1.16*sc),1.7,2.9),clamp(sp/(1.28*sc),3.6,4.7),A.run);
    if (!loco && A.shuf > 0.01) f = 5;
    if (A.loco > 0.01 || A.shuf > 0.01) this.walk += dt * PI * 2 * f;
    var ph = this.walk, hS = Math.sqrt(Math.max(0.05, LG) / 0.18), pitch = 0, roll = 0, sx = 1, sy = 1, sz = 1, s, c, e, lift;
    var hasEar = !!J.earL, flop = S.ear && S.ear.type === 'flop';
    if (S.jelly && wT + wG > 0.003) {
      var wJ = Math.min(1, wT + wG), R = A.run, sP = Math.sin(ph), cP = Math.cos(ph), up2 = Math.cos(ph * 2);
      var gait=wJ*(1-A.air)*(crouch ? .34 : 1), stride=sP*gait, gesture=ALIAS[this.pose]||this.pose;
      if(this.climb){
        // Opposite hands and feet reach together. Local +Z points into the surface.
        for(i=0;i<2;i++){
          var side=i?'R':'L', sign=i?1:-1;
          addRot(J['sh'+side],-.16*stride*sign,0,.46*stride);
          addRot(J['el'+side],.25*stride*sign,0,-.28*stride);
          addRot(J['hp'+side],-.26*stride*sign,0,.48*stride);
          addRot(J['kn'+side],.32*stride*sign,0,-.36*stride);
        }
        addRot(J.hip,0,.12*stride,.11*stride);
      }else{
        roll += stride*(.025+.009*R);
        pitch += (.03+.075*R)*gait;
        addRot(J.hip,0,.06*stride,-.019*stride);
        addRot(J.body,0,-.023*stride,0);
        for(i=0;i<2;i++){
          side=i?'R':'L'; sign=i?1:-1;
          var swing=sign*stride,knee=Math.max(0,-sign*cP)*gait*(.78+.49*R);
          addRot(J['hp'+side],swing*(.48+.21*R)-knee*.72,0,sign*.065*gait);
          addRot(J['kn'+side],knee,0,0);
          addRot(J['ank'+side],-swing*.49-knee*.24,0,0);
          if(!dog && (!posed || (i && (gesture==='facepalm'||gesture==='point')))){
            addRot(J['sh'+side],-swing*(.72+.35*R)+.33*R*gait,0,sign*(.12+.24*R)*gait);
            addRot(J['el'+side],-Math.max(0,swing)*(.43+.55*R),0,0);
          }
        }
        if(gesture==='pawsup')addRot(J.elR,0,0,.52*Math.sin(t*17)*gait);
        if(gesture==='bothUp'){addRot(J.elR,0,0,.27*stride);addRot(J.elL,0,0,.27*stride);}
        addRot(J.head,Math.sin(ph*2-.7)*.021*gait-.04*R*gait,-stride*.024,-stride*.031);
        sy*=1-up2*.009*gait; sx*=1+up2*.005*gait; sz*=1+up2*.005*gait;
        for(k=0;k<TN;k++)addRot(J['t'+k],Math.cos(ph-k*.5)*.14*gait,0,.24*Math.sin(ph-k*.64)*gait);
      }
      if (hasEar) { e = Math.sin(ph * 2 + 1.2) * 0.04 * wJ; if (flop) { addRot(J.earL, 0, 0, -Math.abs(e) * 2); addRot(J.earR, 0, 0, Math.abs(e) * 2); } else { addRot(J.earL, e, 0, -e * 0.5); addRot(J.earR, e, 0, e * 0.5); } }
      wT = 0; wG = 0;
    }
    if (wT > 0.003) { // trot: diagonal pairs, quick and bouncy, hips wiggle, tail whips
      var AT = (crouch ? 0.34 : 0.58) * (loco ? clamp(0.45 + sp / (vWalk * 1.5), 0.5, 1) : 0.6);
      var seq = [['shL', 'elL', 0], ['hpR', 'knR', 0.3], ['shR', 'elR', PI], ['hpL', 'knL', PI + 0.3]];
      for (i = 0; i < 4; i++) { s = Math.sin(ph + seq[i][2]); c = Math.cos(ph + seq[i][2]); lift = Math.max(0, c); addRot(J[seq[i][0]], -s * AT * wT, 0, 0); addRot(J[seq[i][1]], lift * AT * 1.5 * wT, 0, 0); J[seq[i][0]].scale.y *= 1 - lift * 0.15 * wT; }
      this.bob += Math.abs(Math.sin(ph)) * 0.03 * hS * wT * (crouch ? 0.4 : 1);
      if (cv) { // a mat scuttling: the whole flat body wobbles from side to side and a ripple runs along it
        addRot(J.body, Math.sin(ph * 2) * 0.03 * wT, 0, Math.sin(ph) * 0.11 * wT);
        addRot(J.hip, Math.sin(ph * 2 + 1.6) * 0.1 * wT, Math.sin(ph) * 0.26 * wT, -Math.cos(ph) * 0.12 * wT); addRot(J.chest, Math.sin(ph * 2) * 0.1 * wT, -Math.sin(ph) * 0.2 * wT, Math.cos(ph) * 0.1 * wT);
        addRot(J.neck, 0, Math.sin(ph) * 0.12 * wT, 0);
      } else {
        addRot(J.body, Math.sin(ph * 2) * 0.03 * wT, 0, Math.sin(ph) * 0.06 * wT);
        addRot(J.hip, 0, Math.sin(ph) * 0.17 * wT, -Math.cos(ph) * 0.1 * wT); addRot(J.chest, 0, -Math.sin(ph) * 0.09 * wT, 0);
      }
      addRot(J.head, Math.sin(ph * 2 + 0.6) * 0.06 * wT, Math.sin(ph) * 0.05 * wT, -Math.sin(ph) * 0.06 * wT);
      for (k = 0; k < TN; k++) addRot(J['t' + k], 0, 0, Math.sin(ph - 0.9 * k) * (0.14 + 0.07 * k) * wT);
      if (hasEar) { e = Math.sin(ph * 2 + 1) * 0.1 * wT; if (flop) { addRot(J.earL, 0, 0, -Math.abs(e) * 2); addRot(J.earR, 0, 0, Math.abs(e) * 2); } else { addRot(J.earL, e, 0, 0); addRot(J.earR, e, 0, 0); } }
    }
    if (wG > 0.003) { // gallop: fore pair and hind pair, the whole body stretches out and gathers up
      var ext = Math.cos(ph), fo = [['shL', 'elL', 0.2], ['shR', 'elR', -0.2]], hi = [['hpL', 'knL', 0.75], ['hpR', 'knR', 0.4]];
      for (i = 0; i < 2; i++) { e = Math.cos(ph + fo[i][2]); c = Math.max(0, -e); addRot(J[fo[i][0]], (-(e > 0 ? e * 1.05 : e * 0.6) - 0.06) * wG, 0, 0); addRot(J[fo[i][1]], c * 0.55 * wG, 0, 0); J[fo[i][0]].scale.y *= 1 - c * 0.26 * wG; }
      for (i = 0; i < 2; i++) { e = Math.cos(ph + hi[i][2]); c = Math.max(0, -e); addRot(J[hi[i][0]], ((e > 0 ? e * 1.05 : e * 0.7) + 0.04) * wG, 0, 0); addRot(J[hi[i][1]], c * 0.6 * wG, 0, 0); J[hi[i][0]].scale.y *= 1 - c * 0.26 * wG; }
      var gk = cv ? 0.45 : 1; if (cv) md[2] = Math.max(0, -ext) * 0.62 * wG; // the mat humps up like an inch-worm, then slaps down flat and long
      addRot(J.chest, -ext * 0.24 * gk * wG, 0, 0); addRot(J.hip, ext * 0.28 * gk * wG, 0, 0); addRot(J.neck, ext * 0.16 * wG, 0, 0); addRot(J.head, ext * 0.08 * wG, 0, 0);
      if (cv) roll += Math.sin(ph) * 0.06 * wG;
      pitch += (Math.sin(ph + 0.9) * 0.1 - 0.03) * wG;
      sx *= 1 - ext * 0.04 * wG; sy *= 1 - ext * 0.09 * wG; sz *= 1 + ext * 0.14 * wG;
      this.bob += (0.5 + 0.5 * Math.cos(ph - 0.25)) * (cv ? 0.05 : 0.13 * hS) * wG; // the stretched-out moment is the top of the bound
      addRot(J.t0, (90 - S.tail.up) * D2R * (cv ? 0.5 : 0.75) * wG, 0, 0);
      for (k = 1; k < TN; k++) addRot(J['t' + k], Math.sin(ph - 0.7 * k - 1) * 0.22 * wG - (cv ? S.tail.curl * D2R * 0.8 * wG : 0), 0, 0);
      if (hasEar) { if (flop) { e = (0.55 + 0.45 * Math.sin(ph + 1)) * 1.0 * wG; addRot(J.earL, 0, 0, -e); addRot(J.earR, 0, 0, e); } else { e = (-0.55 + Math.sin(ph * 2) * 0.12) * wG; addRot(J.earL, e, 0, 0); addRot(J.earR, e, 0, 0); } }
    }
    if (this.tongue && this.tongueFlat) { var tf2 = this.tongue; tf2.scale.set(1, 1, 1 + A.run * A.loco); tf2.rotation.set(0.25 * wG, Math.sin(ph * 0.5) * 0.7 * wG, 0); tf2.position.z = this.tongue0.z + 0.03 * wG; tf2.position.x = Math.sin(ph * 0.5) * 0.02 * wG; }
    else if (this.tongue) { var tg = this.tongue, tw = Math.sin(ph * 0.5); tg.scale.set(1, 1, 1 + 1.4 * wG); tg.rotation.set(0.5 - 0.25 * wG, tw * 0.9 * wG, Math.sin(ph) * 0.3 * wG); tg.position.x = this.tongue0.x + tw * S.muzzleR * 0.45 * wG; }
    if (!posed) { // lean into turns, the spine bends into them, the tail lags behind
      roll += clamp(-A.turn * 0.05 * (0.25 + Math.min(1.6, A.sp / 2.2)), -0.5, 0.5) * (0.2 + 0.8 * A.loco) * (cv ? 0.4 : 1);   // a mat turns by pivoting flat
      var yb = clamp(A.turn * (cv ? 0.075 : 0.045), -0.45, 0.45) * (0.4 + 0.6 * A.loco);
      addRot(J.chest, 0, yb, 0); addRot(J.hip, 0, -yb * 0.9, 0); addRot(J.head, 0, yb * 1.1, 0);
    }
    if (S.jelly && !posed) roll=clamp(roll,-.035,.035);
    var lagT = posed ? 0 : clamp(-A.turn * 0.13, -0.9, 0.9);
    this.lagV = (this.lagV || 0) + ((lagT - (this.lag || 0)) * 60 - (this.lagV || 0) * 7) * dt; this.lag = (this.lag || 0) + this.lagV * dt;
    if (Math.abs(this.lag) > 0.003) for (k = 0; k < TN; k++) addRot(J['t' + k], 0, 0, this.lag * (0.5 + k * 0.3));
    // speeding up tips the nose down, braking sits back on the haunches with the front legs braced (a skid), then it springs back
    var brake = posed ? 0 : clamp(-A.acc / 12, 0, 1) * clamp(A.sp / 1.2, 0, 1), go = posed ? 0 : clamp(A.acc / 14, 0, 1);
    A.bk += (brake - A.bk) * (1 - Math.exp(-dt * (brake > A.bk ? 30 : 7)));
    A.pv += ((-A.bk * 0.3 + go * 0.14 - A.p) * 160 - A.pv * 15) * dt; A.p += A.pv * dt; pitch += A.p * (S.jelly ? .22 : 1);
    if (!dog && !this.climb && A.bk > 0.01) { e = A.bk; addRot(J.shL, -e * 0.7, 0, 0); addRot(J.shR, -e * 0.7, 0, 0); addRot(J.hpL, -e * 0.55, 0, 0); addRot(J.hpR, -e * 0.55, 0, 0); J.hpL.scale.y *= 1 - e * 0.22; J.hpR.scale.y *= 1 - e * 0.22; sz *= 1 - e * 0.07; sy *= 1 - e * 0.04; if (hasEar && !flop) { addRot(J.earL, -e * 0.5, 0, 0); addRot(J.earR, -e * 0.5, 0, 0); } }
    // in the air: pop off the ground, stretch on the way up, reach for the floor on the way down
    var yw = this.root.position.y, vy = dt > 0 ? clamp((yw - A.py) / dt, -12, 12) : 0; A.py = yw; var inAir = this.air > 0.02 ? 1 : 0; if (!inAir) vy = 0;
    A.vy += (vy - A.vy) * (1 - Math.exp(-dt * 20)); if (inAir && !A.wasAir) A.launch = 1; A.wasAir = inAir;
    A.air += (inAir - A.air) * (1 - Math.exp(-dt * 16));
    if(S.jelly) {
      if(!this.climb && A.air>.002){
        var jump=A.air;
        addRot(J.hpL,-1.05*jump,0,-.28*jump); addRot(J.knL,1.24*jump,0,0);
        addRot(J.hpR,.37*jump,0,.22*jump); addRot(J.knR,.8*jump,0,0);
        if(!dog&&!posed){addRot(J.shL,-.35*jump,0,-1.34*jump);addRot(J.shR,-.45*jump,0,1.82*jump);}
        if(TN) addRot(J.t0,.34*jump,0,0);
        pitch+=.14*jump;
      }
    } else if (cv) { // a jumping mat is a tossed pancake: it flips in the air and settles flat when it lands
      if (inAir) { A.airT = (A.airT || 0) + dt; if (A.airT > 0.07) A.flip = (A.flip || 0) + dt * PI * 2 / 0.85; }
      else { A.airT = 0; if (A.flip) { var ft = Math.round(A.flip / (PI * 2)) * PI * 2; A.flip += (ft - A.flip) * (1 - Math.exp(-dt * 18)); if (Math.abs(ft - A.flip) < 0.002) A.flip = 0; } }
      if (A.flip) pitch -= A.flip;
      if (A.air > 0.003) { var uu = clamp(A.vy / (2.5 * Math.sqrt(sc)), -1, 1); sz *= 1 + 0.1 * Math.max(0, uu) * A.air; sy *= 1 - 0.1 * Math.max(0, uu) * A.air; }
    } else if (A.air > 0.003) {
      var u = clamp(A.vy / (2.5 * Math.sqrt(sc)), -1, 1), up = Math.max(0, u), dn = Math.max(0, -u), a = A.air;
      addRot(J.shL, (-1.0 * up - 0.5 * dn) * a, 0, 0); addRot(J.shR, (-1.0 * up - 0.5 * dn) * a, 0, 0); addRot(J.elL, 0.5 * dn * a, 0, 0); addRot(J.elR, 0.5 * dn * a, 0, 0);
      addRot(J.hpL, (0.85 * up - 0.5 * dn) * a, 0, 0); addRot(J.hpR, (0.85 * up - 0.5 * dn) * a, 0, 0); addRot(J.knL, 0.7 * dn * a, 0, 0); addRot(J.knR, 0.7 * dn * a, 0, 0);
      pitch += (-0.28 * up + 0.24 * dn) * a; sz *= 1 + 0.15 * up * a; sy *= 1 - 0.08 * up * a; sx *= 1 - 0.04 * up * a;
      addRot(J.t0, -0.5 * a, 0, 0);
    }
    if (A.launch > 0) { A.launch = Math.max(0, A.launch - dt / 0.24); e = 1 - A.launch; var q0 = e < 0.3 ? -Math.sin(e / 0.3 * PI) * 0.2 : Math.sin((e - 0.3) / 0.7 * PI) * 0.14; sy *= 1 + q0; sx *= 1 - q0 * 0.5; sz *= 1 - q0 * 0.5; }
    if (this.squash > 0) { this.squash = Math.max(0, this.squash - dt * 5.5); var q2 = Math.sin(this.squash * PI) * (cv ? 0.45 : 0.26); sy *= 1 - q2; sx *= 1 + q2 * 0.45; sz *= 1 + q2 * 0.45; } // splat
    if (this.jig > 0) { this.jig = Math.max(0, this.jig - dt * 2.4); var wj = Math.sin(t * 24) * this.jig * (cv ? 0.09 : 0.05); sy *= 1 + wj; sx *= 1 - wj * 0.55; sz *= 1 - wj * 0.55; } // jelly wobble while being painted (owner 2026-11-26: painting must feel good)
    if (this._emote && live) { roll += Math.sin(t * 3.4) * 0.95; addRot(J.shL, Math.sin(t * 6.8) * 0.3, 0, 0); addRot(J.shR, -Math.sin(t * 6.8) * 0.3, 0, 0); addRot(J.hpL, -Math.sin(t * 6.8) * 0.25, 0, 0); addRot(J.hpR, Math.sin(t * 6.8) * 0.25, 0, 0); }
    if (this.tilt || this.scanYaw || this.scanPitch) addRot(J.head, -(this.scanPitch || 0), this.scanYaw || 0, this.tilt || 0);
    if (live) { // idle life: only ever on a body that is not frozen
      var br = Math.sin(t * 2.2) * (1 - A.loco);
      if (cv) { J.chest.scale.x *= 1 + br * 0.008; J.chest.scale.y *= 1 + br * 0.01; J.body.scale.x *= 1 + br * 0.008; J.body.scale.y *= 1 + br * 0.01; }
      else { J.chest.scale.setScalar(1 + br * 0.012); J.body.scale.set(1 + br * 0.01, 1 + br * 0.014, 1); }
      this.flickT -= dt; if (this.flickT < 0) { this.flickT = 2.5 + r() * 4; this.flick = 1; }
      this.flick = Math.max(0, (this.flick || 0) - dt * 1.6);
      var wagA = this.wag ? 0.55 : 0.0, tw2 = Math.sin(t * (this.wag ? 13 : 1.7)) * (0.07 + wagA) + Math.sin(t * 9) * 0.5 * this.flick;
      for (k = 0; k < TN; k++) addRot(J['t' + k], 0, 0, tw2 * (0.5 + k * 0.35) * (dog && !this.wag ? 0.5 : 1));
      this.twitchT -= dt; if (this.twitchT < 0) { this.twitchT = 2 + r() * 5; this.twitch = 1; this.twSide = r() < 0.5 ? 'earL' : 'earR'; }
      this.twitch = Math.max(0, (this.twitch || 0) - dt * 5);
      if (this.twitch > 0 && J[this.twSide]) { addRot(J[this.twSide], Math.sin(this.twitch * 12) * 0.3, 0, 0); if (cv && !S.jelly && !moving) addRot(J[this.twSide === 'earL' ? 'hpR' : 'shL'], Math.sin(this.twitch * 12) * 0.5, 0, 0); } // an ear, and a corner of the mat
      this.blinkT -= dt; if (this.blinkT < 0) this.blinkT = 2.2 + r() * 4;
      var bl = this.blinkT < 0.14 ? 0.12 : 1;
      this.lookT -= dt; if (this.lookT < 0) { this.lookT = 1.5 + r() * 3.5; this.lookTo = [(r() - 0.5) * 0.7, (r() - 0.5) * 0.3]; }
      this.look[0] += (this.lookTo[0] - this.look[0]) * Math.min(1, dt * 4); this.look[1] += (this.lookTo[1] - this.look[1]) * Math.min(1, dt * 4);
      var lk = cv ? Math.max(0, 1 - this.cm[0] - this.cm[1] - this.cm[2]) : 1;
      if (!moving && lk > 0.01) addRot(J.head, this.look[1] * lk, this.look[0] * lk, 0);
      for (i = 0; i < this.eyes.length; i++) this.eyes[i].scale.set(1, bl * this.eyesOpen + 0.02, 1);
    } else if (!cv) { J.chest.scale.setScalar(1); J.body.scale.setScalar(1); }
    this._airK = posed ? 0 : A.air;
    if (pitch || roll) addRot(this.pivot, pitch, 0, roll);
    var ps = this.pivot.scale; ps.x *= sx; ps.y *= sy; ps.z *= sz;
  };

  /* ---------- painting ---------- */
  P._bsphere = function () {
    if (this._bsVer === this.ver) return;
    var PV = this.PV, n = this.bp.nv * 3, mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9], i, q, r = 0;
    for (i = 0; i < n; i += 3) for (q = 0; q < 3; q++) { var v = PV[i + q]; if (v < mn[q]) mn[q] = v; if (v > mx[q]) mx[q] = v; }
    var c = this._bc || (this._bc = [0, 0, 0]); c[0] = (mn[0] + mx[0]) / 2; c[1] = (mn[1] + mx[1]) / 2; c[2] = (mn[2] + mx[2]) / 2;
    this._br = Math.hypot(mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]) / 2; this._bmn = mn; this._bmx = mx; this._bsVer = this.ver;
  };
  P._bounds = function (p) {
    if (p.bVer === this.ver) return;
    var PV = this.PV, b = p.bp, mn = [1e9, 1e9, 1e9], mx = [-1e9, -1e9, -1e9], i, q, r = 0;
    for (i = b.v0 * 3; i < b.v1 * 3; i += 3) for (q = 0; q < 3; q++) { var v = PV[i + q]; if (v < mn[q]) mn[q] = v; if (v > mx[q]) mx[q] = v; }
    p.c.set((mn[0] + mx[0]) / 2, (mn[1] + mx[1]) / 2, (mn[2] + mx[2]) / 2); p.r = Math.hypot(mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]) / 2; p.bVer = this.ver;
  };
  /* posed position of every texel of a part (pivot space), from the triangle it shows */
  P._tp = function (p) {
    if (p.tp && p.tpVer === this.ver) return p.tp;
    var b = p.bp, n = p.tw * p.th, tp = p.tp || (p.tp = new Float32Array(n * 3)), tix = b.tix, tb = b.tb, idx = this.bp.idx, PV = this.PV;
    for (var k = 0; k < n; k++) {
      var t = tix[k]; if (t < 0) { tp[k * 3] = 1e9; continue; }
      var a = idx[t * 3] * 3, bb = idx[t * 3 + 1] * 3, c = idx[t * 3 + 2] * 3, w1 = tb[k * 2], w2 = tb[k * 2 + 1], w0 = 1 - w1 - w2;
      tp[k * 3] = w0 * PV[a] + w1 * PV[bb] + w2 * PV[c]; tp[k * 3 + 1] = w0 * PV[a + 1] + w1 * PV[bb + 1] + w2 * PV[c + 1]; tp[k * 3 + 2] = w0 * PV[a + 2] + w1 * PV[bb + 2] + w2 * PV[c + 2];
    }
    p.tpVer = this.ver; return tp;
  };
  /* nearest hit of a ray on the body as it is posed right now. Returns { distance, point, part, faceIndex, face: { normal } } (world space) or null */
  P.raycast = function (raycaster) {
    this.root.updateWorldMatrix(true, false);
    _m.copy(this.root.matrixWorld).invert();
    var ray = raycaster.ray, po = this.pivot.position, o = _v.copy(ray.origin).applyMatrix4(_m), d = _v2.copy(ray.origin).add(ray.direction).applyMatrix4(_m).sub(o), len = d.length();
    d.multiplyScalar(1 / len); o.sub(po);
    this._bsphere();
    var bc = this._bc, cx = bc[0] - o.x, cy = bc[1] - o.y, cz = bc[2] - o.z, tc = cx * d.x + cy * d.y + cz * d.z, d2 = cx * cx + cy * cy + cz * cz - tc * tc;
    if (d2 > this._br * this._br) return null;
    var far = (raycaster.far == null ? Infinity : raycaster.far) * len, near = (raycaster.near || 0) * len, best = far, bt = -1;
    if (tc - this._br > far) return null;
    var PV = this.PV, idx = this.bp.idx, nt = this.bp.nt, ox = o.x, oy = o.y, oz = o.z, dx = d.x, dy = d.y, dz = d.z;
    for (var t = 0; t < nt; t++) {
      var a = idx[t * 3] * 3, b = idx[t * 3 + 1] * 3, c = idx[t * 3 + 2] * 3, ax = PV[a], ay = PV[a + 1], az = PV[a + 2];
      var e1x = PV[b] - ax, e1y = PV[b + 1] - ay, e1z = PV[b + 2] - az, e2x = PV[c] - ax, e2y = PV[c + 1] - ay, e2z = PV[c + 2] - az;
      var px = dy * e2z - dz * e2y, py = dz * e2x - dx * e2z, pz = dx * e2y - dy * e2x, det = e1x * px + e1y * py + e1z * pz;
      if (det < 1e-14) continue;
      var tx = ox - ax, ty = oy - ay, tz = oz - az, u = tx * px + ty * py + tz * pz; if (u < 0 || u > det) continue;
      var qx = ty * e1z - tz * e1y, qy = tz * e1x - tx * e1z, qz = tx * e1y - ty * e1x, v = dx * qx + dy * qy + dz * qz; if (v < 0 || u + v > det) continue;
      var tt = (e2x * qx + e2y * qy + e2z * qz) / det; if (tt > near && tt < best) { best = tt; bt = t; }
    }
    if (bt < 0) return null;
    var dist = best / len, part = null, i;
    for (i = 0; i < this.parts.length; i++) if (bt >= this.parts[i].bp.i0 && bt < this.parts[i].bp.i1) { part = this.parts[i]; break; }
    a = idx[bt * 3] * 3; b = idx[bt * 3 + 1] * 3; c = idx[bt * 3 + 2] * 3;
    var nrm = new THREE.Vector3().set((PV[b + 1] - PV[a + 1]) * (PV[c + 2] - PV[a + 2]) - (PV[b + 2] - PV[a + 2]) * (PV[c + 1] - PV[a + 1]), (PV[b + 2] - PV[a + 2]) * (PV[c] - PV[a]) - (PV[b] - PV[a]) * (PV[c + 2] - PV[a + 2]), (PV[b] - PV[a]) * (PV[c + 1] - PV[a + 1]) - (PV[b + 1] - PV[a + 1]) * (PV[c] - PV[a])).transformDirection(this.root.matrixWorld);
    return { distance: dist, point: ray.origin.clone().addScaledVector(ray.direction, dist), object: this.skin, part: part, faceIndex: bt, face: { normal: nrm } };
  };
  /* 3D brush: every texel within `radius` of the world point is painted, on every part — seams and joints just work */
  /* pat (optional): { type: 'stripe'|'check'|'wood'|'dots', dir, perp (world unit vectors: along / across the stroke), rgb2, scale } */
  P.paint = function (wp, radius, rgb, rough, metal, hard, pat, opacity) {
    if (!this.alb) return false;
    var A = this.A, alb = this.alb, orm = this.orm, any = false, R = radius / this.scale, R2 = R * R, po = this.pivot.position;
    hard = hard == null ? 0.7 : hard;
    var inner = R * hard, span = Math.max(1e-5, R - inner), rb = Math.round(rough * 255), mb = Math.round(metal * 255);
    this.root.updateWorldMatrix(true, false);
    var E = this.root.matrixWorld.elements;
    _m.copy(this.root.matrixWorld).invert(); _v.copy(wp).applyMatrix4(_m);
    var lx = _v.x - po.x, ly = _v.y - po.y, lz = _v.z - po.z, cr = rgb[0], cg = rgb[1], cb = rgb[2];
    if (pat) { var D = pat.dir, Q = pat.perp, sc = pat.scale, c2 = pat.rgb2;
      var dlx = E[0] * D.x + E[1] * D.y + E[2] * D.z, dly = E[4] * D.x + E[5] * D.y + E[6] * D.z, dlz = E[8] * D.x + E[9] * D.y + E[10] * D.z, dof = (E[12] + E[0] * po.x + E[4] * po.y + E[8] * po.z) * D.x + (E[13] + E[1] * po.x + E[5] * po.y + E[9] * po.z) * D.y + (E[14] + E[2] * po.x + E[6] * po.y + E[10] * po.z) * D.z;
      var plx = E[0] * Q.x + E[1] * Q.y + E[2] * Q.z, ply = E[4] * Q.x + E[5] * Q.y + E[6] * Q.z, plz = E[8] * Q.x + E[9] * Q.y + E[10] * Q.z, pof = (E[12] + E[0] * po.x + E[4] * po.y + E[8] * po.z) * Q.x + (E[13] + E[1] * po.x + E[5] * po.y + E[9] * po.z) * Q.y + (E[14] + E[2] * po.x + E[6] * po.y + E[10] * po.z) * Q.z; }
    for (var pi = 0; pi < this.parts.length; pi++) {
      var p = this.parts[pi];
      this._bounds(p);
      if (Math.hypot(lx - p.c.x, ly - p.c.y, lz - p.c.z) > R + p.r) continue;
      var tp = this._tp(p), tw = p.tw, th = p.th, k = 0, saved = !this._stroke;
      for (var j = 0; j < th; j++) {
        var row = ((p.ry + j) * A + p.rx) * 4;
        for (var i = 0; i < tw; i++, k += 3) {
          var dx = tp[k] - lx; if (dx > R || dx < -R) continue;
          var dy = tp[k + 1] - ly, dz = tp[k + 2] - lz, d2 = dx * dx + dy * dy + dz * dz;
          if (d2 > R2) continue;
          if (!saved) { this._save(pi); saved = true; }
          var d = Math.sqrt(d2), a = d <= inner ? 1 : 1 - (d - inner) / span;
          a = a * a * (3 - 2 * a) * (opacity ?? 1);
          var o = row + i * 4;
          if (pat) { // pattern coordinates are world-space, so the pattern runs unbroken across body parts
            var sC = tp[k] * dlx + tp[k + 1] * dly + tp[k + 2] * dlz + dof, tC = tp[k] * plx + tp[k + 1] * ply + tp[k + 2] * plz + pof, m = 0, v;
            if (pat.type === 'stripe') m = Math.floor(tC / sc) & 1;
            else if (pat.type === 'check') m = (Math.floor(sC / sc) + Math.floor(tC / sc)) & 1;
            else if (pat.type === 'wood') { v = tC / sc * 2.2 + Math.sin(sC * 11) * 0.22 + Math.sin(sC * 3.1 + tC * 40) * 0.1; var fv = v - Math.floor(v), hv = Math.sin(Math.floor(v) * 127.1) * 43758.5; m = fv < 0.16 ? 1 : (hv - Math.floor(hv)) * 0.4; }
            else if (pat.type === 'dots') { var u=sC/sc, w=tC/sc; m=Math.hypot(u-Math.round(u),w-Math.round(w))<0.26 ? 1 : 0; }
            cr = rgb[0] + (c2[0] - rgb[0]) * m; cg = rgb[1] + (c2[1] - rgb[1]) * m; cb = rgb[2] + (c2[2] - rgb[2]) * m;
          }
          alb[o] += (cr - alb[o]) * a; alb[o + 1] += (cg - alb[o + 1]) * a; alb[o + 2] += (cb - alb[o + 2]) * a;
          orm[o] += ((this._stroke && this._stroke.luminous ? 0 : 255) - orm[o]) * a;
          orm[o + 1] += (rb - orm[o + 1]) * a; orm[o + 2] += (mb - orm[o + 2]) * a;
          if (this._fx && a > .35) this._fx.wet[o+2]=255;
          any = true;
        }
      }
    }
    if (any && this._fx) this._fx.tex.needsUpdate=true;
    if (any) { this.texA.needsUpdate = true; this.texO.needsUpdate = true; }
    return any;
  };
  P._save = function (pi) {
    var st = this._stroke; if (!st || st.parts[pi]) return;
    var p = this.parts[pi], A = this.A, n = p.tw * 4, a = new Uint8Array(n * p.th), o = new Uint8Array(n * p.th);
    for (var j = 0; j < p.th; j++) { var off = ((p.ry + j) * A + p.rx) * 4; a.set(this.alb.subarray(off, off + n), j * n); o.set(this.orm.subarray(off, off + n), j * n); }
    var w = null;
    if (this._fx) {
      w = new Uint8Array(n * p.th);
      for (j = 0; j < p.th; j++) {
        off = ((p.ry + j) * A + p.rx) * 4;
        w.set(this._fx.wet.subarray(off, off + n), j * n);
      }
    }
    // Freeze the progress of older trails along with this part's texels.
    // Undo can then resume them without replaying the cancelled stroke.
    var trails = this._fx ? this._fx.drips.filter(function (d) {return d.pi === pi;})
      .map(function (d) {return Object.assign({},d);}) : [];
    st.parts[pi] = { a:a, o:o, wet:w, trails:trails, time:this._fx && this._fx.clock.t };
  };
  P.beginStroke = function (luminous) {
    this._stroke = { parts: {}, luminous: !!luminous };
  };
  P.endStroke = function () { var s = this._stroke; this._stroke = null; if(s) for(var i in s.parts) delete s.parts[i].cover; return s && Object.keys(s.parts).length ? s : null; };
  P.undoStroke = function (st) {
    var A = this.A;
    var fx = this._fx;
    if (fx) fx.drips = fx.drips.filter(function (d) { return !st.parts[d.pi]; });
    for (var pi in st.parts) {
      var p = this.parts[pi], n = p.tw*4, rec = st.parts[pi];
      // Do not revive wet timestamps after the texture clock has wrapped.
      var dry = fx && fx.clock.t - rec.time >= 2;
      for (var j = 0; j < p.th; j++) {
        var off = ((p.ry+j)*A+p.rx)*4;
        this.alb.set(rec.a.subarray(j*n, j*n+n), off);
        this.orm.set(rec.o.subarray(j*n, j*n+n), off);
        if (rec.wet) {
          fx.wet.set(rec.wet.subarray(j*n, j*n+n), off);
          if (dry) for (var i=off; i<off+n; i+=4) fx.wet[i] = fx.wet[i+1] = 0;
        }
      }
      if (fx && !dry) fx.drips.push.apply(fx.drips,rec.trails);
    }
    if (fx) { fx.tex.needsUpdate = true; fx.live = true; }
    this.texA.needsUpdate = true; this.texO.needsUpdate = true;
  };
  P.copyPaintFrom = function (other) { if (other.A !== this.A || other.bp !== this.bp) console.warn('copyPaintFrom: different build or atlas size'); this.alb.set(other.alb); this.orm.set(other.orm); this.texA.needsUpdate = true; this.texO.needsUpdate = true; };
  P.fill = function (rgb, rough, metal) {
    if (this._stroke) for (var q = 0; q < this.parts.length; q++) this._save(q);
    var alb = this.alb, orm = this.orm, rb = Math.round(rough * 255), mb = Math.round(metal * 255);
    for (var pi = 0; pi < this.parts.length; pi++) { var p = this.parts[pi]; for (var j = 0; j < p.th; j++) { var i = ((p.ry + j) * this.A + p.rx) * 4, e = i + p.tw * 4; for (; i < e; i += 4) { alb[i] = rgb[0]; alb[i + 1] = rgb[1]; alb[i + 2] = rgb[2]; orm[i] = 255; orm[i + 1] = rb; orm[i + 2] = mb; } } }
    this.texA.needsUpdate = true; this.texO.needsUpdate = true;
  };
  P.snapshot = function () { return { a: this.alb.slice(), o: this.orm.slice() }; };
  P.restore = function (s) { this.alb.set(s.a); this.orm.set(s.o); this.texA.needsUpdate = true; this.texO.needsUpdate = true; };
  /* visit every texel with its current world position: fn(x,y,z, partName, i, j) -> [r,g,b] or null */
  P.eachTexel = function (fn, step) {
    var A = this.A, alb = this.alb, po = this.pivot.position, idx = this.bp.idx, PV = this.PV;
    this.root.updateMatrixWorld(true);
    var e = this.root.matrixWorld.elements;
    for (var pi = 0; pi < this.parts.length; pi++) {
      var p = this.parts[pi], b = p.bp, tix = b.tix, tb = b.tb, tw = p.tw, th = p.th;
      for (var j = 0; j < th; j++) for (var i = 0; i < tw; i++) {
        var k = j * tw + i, t = tix[k]; if (t < 0) continue;
        var a = idx[t * 3] * 3, bb = idx[t * 3 + 1] * 3, cc = idx[t * 3 + 2] * 3, w1 = tb[k * 2], w2 = tb[k * 2 + 1], w0 = 1 - w1 - w2;
        var x = w0 * PV[a] + w1 * PV[bb] + w2 * PV[cc] + po.x, y = w0 * PV[a + 1] + w1 * PV[bb + 1] + w2 * PV[cc + 1] + po.y, z = w0 * PV[a + 2] + w1 * PV[bb + 2] + w2 * PV[cc + 2] + po.z;
        var c = fn(e[0] * x + e[4] * y + e[8] * z + e[12], e[1] * x + e[5] * y + e[9] * z + e[13], e[2] * x + e[6] * y + e[10] * z + e[14], p.name, i, j);
        if (c) { var o = ((p.ry + j) * A + p.rx + i) * 4; alb[o] = c[0]; alb[o + 1] = c[1]; alb[o + 2] = c[2]; }
      }
    }
    this.texA.needsUpdate = true;
  };
  /* fraction of texels that are no longer plain white (for the tutorial + stats) */
  // Includes fills, stamps, network paint and undo. Texture writes bump version.
  P.paintStats = function () {
    if(this._paintStats?.version===this.texA.version)return this._paintStats;
    let r=0,g=0,b=0,n=0,total=0;
    const a=this.alb;
    for(const p of this.parts)for(let j=0;j<p.th;j+=4)for(let i=0;i<p.tw;i+=4){
      const k=4*((p.ry+j)*this.A+p.rx+i);
      total++;
      if(a[k]>=240 && a[k+1]>=240 && a[k+2]>=240)continue;
      r+=a[k];g+=a[k+1];b+=a[k+2];n++;
    }
    return this._paintStats={version:this.texA.version,ratio:n/(total||1),rgb:n?[r/n,g/n,b/n]:[255,255,255]};
  };
  P.paintedRatio = function () {return this.paintStats().ratio;};
  /* world-space bounding spheres of the parts (ball hits, dog vision framing) */
  P.spheres = function () {
    var out = [], po = this.pivot.position;
    this.root.updateWorldMatrix(true, false);
    for (var i = 0; i < this.parts.length; i++) { var p = this.parts[i]; this._bounds(p); out.push({ c: p.c.clone().add(po).applyMatrix4(this.root.matrixWorld), r: p.r * this.scale * 0.85 }); }
    return out;
  };
  P.center = function (out) {
    out = out || new THREE.Vector3(); var b = this.ji.body * 16, po = this.pivot.position;
    this.root.updateWorldMatrix(true, false);
    if(this.spec.jelly){
      // The bind origin is now at the pelvis. Aim at the posed silhouette, not the hips.
      this._bsphere();
      return out.fromArray(this._bc).add(po).applyMatrix4(this.root.matrixWorld);
    }
    return out.set(this.REL[b + 12] + po.x, this.REL[b + 13] + po.y, this.REL[b + 14] + po.z).applyMatrix4(this.root.matrixWorld);
  };
  /* size of the body as posed right now, in world units: { min, max, size } along the root's own axes (y = away from the surface it is on) */
  P.measure = function () {
    const cache=this._measurement;
    if(this.frozen && cache && this.ver===cache.ver && this.scale===cache.scale &&
       this.pose===cache.pose && this.poseAmount===cache.amount && this.earFlat===cache.flat)return cache.bounds;
    this._bsphere(); var s = this.scale, mn = this._bmn, mx = this._bmx, po = this.pivot.position;
    const bounds={ min: [(mn[0] + po.x) * s, (mn[1] + po.y) * s, (mn[2] + po.z) * s], max: [(mx[0] + po.x) * s, (mx[1] + po.y) * s, (mx[2] + po.z) * s], size: [(mx[0] - mn[0]) * s, (mx[1] - mn[1]) * s, (mx[2] - mn[2]) * s] };
    if(this.frozen)this._measurement={ver:this.ver,scale:this.scale,pose:this.pose,amount:this.poseAmount,flat:this.earFlat,bounds};
    return bounds;
  };
  /* jump straight to the pose (no blending): for spawning already-posed bodies, icons and tests */
  P.settle = function () { this.madd[0] = this.madd[1] = this.madd[2] = 0; this._blend(1); this._morph(); this._pose(); this._limbs(); this._solve(true); };

  /* ---------- dog coats (drawn into the same atlas the cats paint on) ---------- */
  function h3(x, y, z) { var s = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453; return s - Math.floor(s); }
  function vnoise(x, y, z) {
    var xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z), xf = x - xi, yf = y - yi, zf = z - zi;
    xf = xf * xf * (3 - 2 * xf); yf = yf * yf * (3 - 2 * yf); zf = zf * zf * (3 - 2 * zf);
    function L(a, b, t) { return a + (b - a) * t; }
    return L(L(L(h3(xi, yi, zi), h3(xi + 1, yi, zi), xf), L(h3(xi, yi + 1, zi), h3(xi + 1, yi + 1, zi), xf), yf),
      L(L(h3(xi, yi, zi + 1), h3(xi + 1, yi, zi + 1), xf), L(h3(xi, yi + 1, zi + 1), h3(xi + 1, yi + 1, zi + 1), xf), yf), zf);
  }
  SG.vnoise = vnoise;
  function mix3(a, b, t) { t = t < 0 ? 0 : t > 1 ? 1 : t; return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t]; }
  var COATS = {
    // p = rest position relative to body centre (y up, z forward), h = height above ground 0..1, name = part
    shiba: function (p, h, name, S) {
      var tan = [214, 136, 62], cream = [250, 240, 222];
      var under = (0.36 - h) * 9 + vnoise(p[0] * 30, p[1] * 30, p[2] * 30) * 0.6;
      if (name === 'muzzle' || name.indexOf('jowl') === 0) under = 2;
      if (name === 'head') under = Math.max(under, (Math.abs(p[0]) > S.headR * 0.5 && p[1] < S.headY ? 1.5 : -1));
      if (name === 'chest') under = Math.max(under, (p[2] - S.len * 0.33) * 30);
      if (name.slice(-1) === 'D') under = Math.max(under, 0.8);
      if (name.indexOf('tail') === 0) under = Math.max(under, p[2] > -S.len * 0.42 ? 1 : -1);
      var c = mix3(tan, cream, under);
      var n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 14 - 7; return [c[0] + n, c[1] + n, c[2] + n];
    },
    corgi: function (p, h, name, S) {
      var or = [226, 150, 72], wh = [252, 248, 240];
      var w = (0.30 - h) * 10;
      if (name === 'muzzle') w = 2;
      if (name === 'head') w = (S.headR * 0.2 - Math.abs(p[0])) * 60;
      if (name === 'chest' || name === 'neck') w = Math.max(w, (p[2] - S.len * 0.3) * 22 + (0.0 - (p[1])) * 8);
      if (name.slice(-1) === 'D' || name.slice(-1) === 'U' && name.indexOf('sh') === 0) w = 2;
      if (name.indexOf('ear') === 0) w = -1;
      var c = mix3(or, wh, w), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 12 - 6; return [c[0] + n, c[1] + n, c[2] + n];
    },
    bull: function (p, h, name, S) {
      var wh = [248, 244, 236], br = [128, 86, 58];
      var n = vnoise(p[0] * 7 + 3.1, p[1] * 7, p[2] * 7 + 1.7);
      var w = (n - 0.52) * 14;
      if (name === 'muzzle' || name.indexOf('jowl') === 0 || name === 'jaw') w = -2;
      if (name === 'head') w = p[0] > S.headR * 0.12 ? 2 : -2;
      if (name === 'earR') w = 2;
      if (name.slice(-1) === 'D') w = -2;
      var c = mix3(wh, br, w), k = vnoise(p[0] * 80, p[1] * 80, p[2] * 80) * 10 - 5; return [c[0] + k, c[1] + k, c[2] + k];
    },
    dachs: function (p, h, name, S) {
      var br = [112, 62, 36], tan = [206, 150, 96];
      var w = (0.22 - h) * 10; if (name === 'muzzle') w = p[1] < S.headY - S.headR * 0.25 ? 2 : -1; if (name.slice(-1) === 'D') w = 2; if (name === 'chest') w = Math.max(w, (p[2] - S.len * 0.36) * 30);
      var c = mix3(br, tan, w), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 10 - 5; return [c[0] + n, c[1] + n, c[2] + n];
    },
    husky: function (p, h, name, S) {
      var gr = [96, 102, 112], wh = [250, 250, 246];
      var w = (0.42 - h) * 9 + vnoise(p[0] * 20, p[1] * 20, p[2] * 20) * 0.8;
      if (name === 'muzzle') w = 2; if (name === 'head') w = Math.max((S.headR * 0.5 - Math.abs(p[0])) * 30 - (p[1] - S.headY) * 40 - 1.2, (S.headY - p[1]) * 30); if (name.slice(-1) === 'D' || name === 'ruff') w = 2; if (name.indexOf('ear') === 0) w = -1;
      if (name.indexOf('tail') === 0) w = p[1] < 0.1 ? 1.5 : -1;
      var c = mix3(gr, wh, w), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 12 - 6; return [c[0] + n, c[1] + n, c[2] + n];
    },
    poodle: function (p, h, name, S) {
      var a = [226, 180, 142], b = [196, 146, 108];
      var n = vnoise(p[0] * 60, p[1] * 60, p[2] * 60), n2 = vnoise(p[0] * 150 + 9, p[1] * 150, p[2] * 150);
      return mix3(b, a, n * 0.8 + n2 * 0.5 - 0.1);
    }
  };
  /* coats for the flat dogs. p = rest position relative to the middle of the slab (x across, y up, z forward), name = atlas part, D = body dimensions */
  function under(p, D, name) { return name.indexOf('leg') === 0 ? 2 : (-p[1] / D.hh - 0.15) * 4; } // > 0 on the underside and the stubs
  var FCOATS = {
    shiba: function (p, h, name, D) { var u = Math.max(under(p, D, name), (p[2] - (D.zH + D.hD * 0.45)) * 40, name === 'tail' ? (-p[2] - D.L / 2 - 0.05) * 60 : -1) + vnoise(p[0] * 30, p[1] * 30, p[2] * 30) * 0.5 - 0.25, c = mix3([214, 136, 62], [250, 240, 222], u), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 12 - 6; return [c[0] + n, c[1] + n, c[2] + n]; },
    corgi: function (p, h, name, D) { var blaze = p[2] > D.zb3 - 0.02 ? (D.hW * 0.28 - Math.abs(p[0])) * 60 : -1, u = Math.max(under(p, D, name), blaze, (p[2] - (D.zH + D.hD * 0.55)) * 40), c = mix3([226, 150, 72], [252, 248, 240], u), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 10 - 5; return [c[0] + n, c[1] + n, c[2] + n]; },
    bull: function (p, h, name, D) { var w = (vnoise(p[0] * 6 + 3.1, p[1] * 6, p[2] * 6 + 1.7) - 0.5) * 16; if (name === 'head' || name === 'face' || name === 'neck') w = p[0] > D.hW * 0.1 && p[2] < D.zH + D.hD * 0.4 ? 2 : -2; if (name === 'earR') w = 2; if (name.indexOf('leg') === 0) w = -2; var c = mix3([248, 244, 236], [128, 86, 58], w), k = vnoise(p[0] * 80, p[1] * 80, p[2] * 80) * 8 - 4; return [c[0] + k, c[1] + k, c[2] + k]; },
    poodle: function (p) { return mix3([196, 146, 108], [226, 180, 142], vnoise(p[0] * 60, p[1] * 60, p[2] * 60) * 0.8 + vnoise(p[0] * 150 + 9, p[1] * 150, p[2] * 150) * 0.5 - 0.1); },
    dachs: function (p, h, name, D) { var u = Math.max(under(p, D, name), (p[2] - (D.zH + D.hD * 0.3)) * 30 - (p[1] > D.hy ? 3 : 0)), c = mix3([112, 62, 36], [206, 150, 96], u), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 10 - 5; return [c[0] + n, c[1] + n, c[2] + n]; },
    husky: function (p, h, name, D) { var mask = p[2] > D.zb4 ? (D.hW * 0.42 - Math.abs(p[0])) * 50 + (p[2] - D.zH) * 20 : -1, u = Math.max(under(p, D, name) + vnoise(p[0] * 20, p[1] * 20, p[2] * 20) * 0.8 - 0.4, mask, name === 'tail' ? (-p[2] - D.L / 2 - 0.07) * 50 : -1), c = mix3([96, 102, 112], [250, 250, 246], u), n = vnoise(p[0] * 90, p[1] * 90, p[2] * 90) * 10 - 5; if (name.indexOf('ear') === 0) c = [96, 102, 112]; return [c[0] + n, c[1] + n, c[2] + n]; }
  };
  // The full cat atlas is white, including the face and ears.
  var JCOATS = {
    jcat: function () { return [255, 255, 255]; },
    jshiba:function(p,h,n,D){return markings(p,n,D,0);},
    jcorgi:function(p,h,n,D){return markings(p,n,D,1);},
    jhusky:function(p,h,n,D){return markings(p,n,D,2);}
  };
  function markings(p,n,D,breed){
    var x=Math.abs(p[0]),y=p[1]-D.hy,z=p[2],white=[255,244,222];
    var base=[[224,132,63],[246,149,47],[65,79,107]][breed];
    if(n.startsWith('ear'))return z>.017 && x<D.hW*.84?[253,166,145]:base;
    if(n==='snout'||/^(foot|paw|thumb)/.test(n))return white;
    if(z>0 && n==='body'){
      if(y<-.22 && x<D.Rb*.68)return white;
      if(y>-.22 && (y<-.045+.05*Math.sin(x*10) || (breed && x<.028+Math.max(0,.08-y)*.21)))return white;
      if(Math.hypot((x-.106)*.78,(y-.093)*1.32)<.026)return white;
      if(breed===2 && Math.hypot(x-.112,y-.014)<.061)return white;
    }
    return base;
  }
  P.applyCoat = function (fn) {
    var self = this, S = this.spec, ext = { len: S.len, headR: S.headR }, po = this.pivot.position;
    this.root.updateMatrixWorld(true);
    var inv = new THREE.Matrix4().copy(this.root.matrixWorld).invert(), bi = this.ji.body * 16, hi = this.ji.head * 16;
    var by = this.REL[bi + 13] + po.y, bz = this.REL[bi + 14] + po.z, hy = this.REL[hi + 13] + po.y, top = 0;
    ext.headY = hy - by + S.headR * 0.42; ext.neckY = hy - by;
    this.parts.forEach(function (p) { var y; if (p.bp.o) y = p.bp.o[1] + po.y + p.bp.r0; else { self._bounds(p); y = p.c.y + po.y + p.r; } if (y > top) top = y; });
    var e = inv.elements, pp = [0, 0, 0];
    this.eachTexel(function (x, y, z, name) {
      var lx = e[0] * x + e[4] * y + e[8] * z + e[12], ly = e[1] * x + e[5] * y + e[9] * z + e[13], lz = e[2] * x + e[6] * y + e[10] * z + e[14];
      pp[0] = lx; pp[1] = ly - by; pp[2] = lz - bz;
      var c = fn(pp, ly / top, name, self.canvas ? self.bp.D : ext);
      return [Math.max(0, Math.min(255, c[0])), Math.max(0, Math.min(255, c[1])), Math.max(0, Math.min(255, c[2]))];
    });
  };
  P.dispose = function () {
    if (this._fx) this._fx.tex.dispose();
    if (this.texA) { this.texA.dispose(); this.texO.dispose(); } this.mat.dispose(); this.skin.geometry.dispose(); this.skin.skeleton.dispose();
    if (this.faceMat) { this.faceMat.dispose(); this.faceSkin.geometry.dispose(); this.faceSkin.skeleton.dispose(); this.decos.forEach(function (m) { m.geometry.dispose(); }); }
    this.parts.forEach(function (p) { p.tp = null; });
  };

  /* ---------- pose icons: a small picture of the real mesh in each pose, drawn on a 2D canvas (no extra GL context) ----------
     SG.poseIcon(pose, { size = 96, spec = SG.CATS.mochi, amount, yaw = 0.75, pitch = 0.42, tail = 'tuck', ears = 'flat', color = '#f6f3ec', line = 'rgba(54,40,30,0.9)' }) -> canvas
     SG.poseIconURL(pose, opts) -> data URL (cached) */
  var ICONC = {}, ICONU = {};
  SG.poseIcon = function (pose, o) {
    o = o || {}; var size = o.size || 96, spec = o.spec || CATS.mochi, yaw = o.yaw == null ? 0.75 : o.yaw, pit = o.pitch == null ? 0.42 : o.pitch, key = JSON.stringify(spec);
    var c = ICONC[key] || (ICONC[key] = new Critter(spec, { bare: true }));
    c.tailMode = o.tail || 'tuck'; c.earMode = o.ears || 'flat'; c.setPose(pose, o.amount); if (o.amount == null) c.setPose(pose, (PT(spec)[ALIAS[pose] || pose] || PT(spec).stand).amt); c.settle();
    var cvs = document.createElement('canvas'); cvs.width = cvs.height = size * 2;
    var g = cvs.getContext('2d'), PV = c.PV, idx = c.bp.idx, nt = c.bp.nt, nv = c.bp.nv, X = new Float32Array(nv), Y = new Float32Array(nv), Z = new Float32Array(nv), i;
    var cy = Math.cos(yaw), sy = Math.sin(yaw), cp = Math.cos(pit), sp = Math.sin(pit), mnx = 1e9, mxx = -1e9, mny = 1e9, mxy = -1e9;
    for (i = 0; i < nv; i++) { var x = PV[i * 3], y = PV[i * 3 + 1] + c.liftY, z = PV[i * 3 + 2], xr = x * cy - z * sy, zr = x * sy + z * cy, yr = y * cp - zr * sp, zz = y * sp + zr * cp; X[i] = xr; Y[i] = yr; Z[i] = zz; if (xr < mnx) mnx = xr; if (xr > mxx) mxx = xr; if (yr < mny) mny = yr; if (yr > mxy) mxy = yr; }
    var span = Math.max(o.span || 0, mxx - mnx, mxy - mny), k = size * 2 * 0.86 / span, ox = size - (mnx + mxx) / 2 * k, oy = size + (mny + mxy) / 2 * k;
    var tris = [];
    for (i = 0; i < nt; i++) {
      var a = idx[i * 3], b = idx[i * 3 + 1], d = idx[i * 3 + 2], ux = X[b] - X[a], uy = Y[b] - Y[a], uz = Z[b] - Z[a], vx = X[d] - X[a], vy = Y[d] - Y[a], vz = Z[d] - Z[a];
      var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, l = Math.hypot(nx, ny, nz); if (l < 1e-12 || nz <= 0) continue; // faces turned to the viewer only
      tris.push([Z[a] + Z[b] + Z[d], a, b, d, clamp(0.3 + 0.7 * ((nx * -0.35 + ny * 0.75 + nz * 0.56) / l), 0, 1)]);
    }
    tris.sort(function (p, q) { return p[0] - q[0]; });
    function path(t) { g.beginPath(); g.moveTo(ox + X[t[1]] * k, oy - Y[t[1]] * k); g.lineTo(ox + X[t[2]] * k, oy - Y[t[2]] * k); g.lineTo(ox + X[t[3]] * k, oy - Y[t[3]] * k); g.closePath(); }
    g.lineJoin = 'round'; g.strokeStyle = g.fillStyle = o.line || 'rgba(54,40,30,0.9)'; g.lineWidth = Math.max(3, size * 0.07);
    for (i = 0; i < tris.length; i++) { path(tris[i]); g.stroke(); }
    var col = o.color || '#f6f3ec', r0 = parseInt(col.slice(1, 3), 16), g0 = parseInt(col.slice(3, 5), 16), b0 = parseInt(col.slice(5, 7), 16);
    g.lineWidth = 1.2;
    for (i = 0; i < tris.length; i++) { var sh = 0.66 + 0.34 * tris[i][4]; g.fillStyle = g.strokeStyle = 'rgb(' + Math.round(r0 * sh) + ',' + Math.round(g0 * sh) + ',' + Math.round(b0 * sh) + ')'; path(tris[i]); g.fill(); g.stroke(); }
    var out = document.createElement('canvas'); out.width = out.height = size; var g2 = out.getContext('2d'); g2.imageSmoothingQuality = 'high'; g2.drawImage(cvs, 0, 0, size, size);
    return out;
  };
  SG.poseIconURL = function (pose, o) { var key = pose + JSON.stringify(o || {}); return ICONU[key] || (ICONU[key] = SG.poseIcon(pose, o).toDataURL()); };

  SG.Critter = Critter;
  // Procedural toy shapes adapted from the approved V1.0.7 board.
  (function(){
    const T=THREE,pi=Math.PI,white='#fffaf1',milk='#fff1cc',navy='#233457',ink='#271c34',gold='#ffad15',aqua='#19c8b1',pink='#ff7989',red='#ff5143',blue='#328ff1',wood='#d97f48',sun='#ffd044',cream='#ffdb95',purple='#9661ff',mint='#72e2c5',sides=[-1,1]
    const geo={},materials={}
    let rr,root
    function put(m,x,y,z){root.add(m);m.position.set(x,y,z);return m}
    function group(x,y,z,fn,ry=0,rz=0,rx=0){
     const old=root,g=put(new T.Group(),x,y,z);root=g;fn();root=old;g.rotation.set(rx,ry,rz,'YXZ');return g
    }
    function obj(g,c,x,y,z){
     const mat=typeof c=='string'?materials[c]??=(c.startsWith('!')?new T.MeshBasicMaterial({color:c.slice(1)}):new T.MeshPhongMaterial({color:c,shininess:28,specular:0x202028})):c
     const m=put(new T.Mesh(g,mat),x,y,z);return m
    }
    function cached(key,fn){if(!geo[key]){geo[key]=fn();geo[key].keep=true}return geo[key]}
    function ball(x,y,z,a,b,d,c){
     const m=obj(cached('s',()=>new T.SphereGeometry(1,20,14)),c,x,y,z);m.scale.set(a,b,d);return m
    }
    function box(x,y,z,w,h,d,c,r=1){
     r=Math.min(r,w/2-.001,h/2-.001,d/2-.001)
     let shape=cached([w,h,d,r].join(),()=>{
     const n=r>3?6:2,g=new T.BoxGeometry(w,h,d,n,n,n),a=g.attributes.position,b=g.attributes.normal,p=new T.Vector3(),q=new T.Vector3(),mx=new T.Vector3(w/2-r,h/2-r,d/2-r),mn=mx.clone().negate()
     for(let i=0;i<a.count;i++){p.fromBufferAttribute(a,i);q.copy(p).clamp(mn,mx);p.sub(q).normalize();b.setXYZ(i,...p);q.addScaledVector(p,r);a.setXYZ(i,...q)}return g})
     return obj(shape,c,x,y,z)
    }
    function cyl(x,y,z,r,h,c,r2=r){return obj(cached('c'+[r,h,r2],()=>new T.CylinderGeometry(r,r2,h,32)),c,x,y,z)}
    function disk(x,y,z,r,h,c){const o=cyl(x,y,z,r,h,c);o.rotation.x=pi/2;return o}
    function ring(x,y,z,r,t,c){return obj(cached('t'+[r,t],()=>new T.TorusGeometry(r,t,14,32)),c,x,y,z)}
    function curve(points,r,c){return obj(cached('tube'+points.join()+'_'+r,()=>new T.TubeGeometry(new T.CatmullRomCurve3(points.map(p=>new T.Vector3(...p))),12,r,6,false)),c,0,0,0)}
    function poly(x,y,z,pts,c,r=1,h=1){
     let s=new T.Shape(pts.map(p=>new T.Vector2(...p)));s.closePath()
     return obj(cached("poly"+pts.join()+[r,h],()=>new T.ExtrudeGeometry(s,{depth:h,bevelThickness:r,bevelSize:r,bevelSegments:2})),c,x,y,z)
    }
    function star(x,y,z,r,c){return poly(x,y,z,Array.from({length:10},(_,i)=>[Math.sin(i*pi/5)*r*(i%2?.53:1),Math.cos(i*pi/5)*r*(i%2?.53:1)]),c,r*.1)}
    function paw(x,y,z,r,c){
     ball(x,y-r*.2,z,r*.55,r*.39,r*.12,c)
     for(let i=0;i<4;i++)ball(x+(i-1.5)*r*.45,y+(i==0||i==3?.23:.55)*r,z,r*.18,r*.24,r*.11,c).rotation.z=(1.5-i)*.44
    }
    function crown(y){
     group(0,y,7,()=>{
     cyl(0,0,0,16,6,gold,15);ring(0,-2,0,15,2,sun).rotation.x=pi/2
     for(let i=0;i<6;i++)group(0,0,0,()=>{
     poly(0,1,12,[[-7,0],[0,12],[7,0]],gold,1.4,2);ball(0,13,13,2.5,2.5,2.5,sun)
     },i*pi/3)
     box(0,3,16,6,6,3,'#1be8fe',1).rotation.z=pi/4
     })
    }
    function blaster(main=aqua,trim=gold){
     box(5,0,0,80,38,34,main,11);box(29,-2,0,32,41,35,white,9)
     box(22,-25,0,18,35,22,navy,6).rotation.z=.27
     for(let i=0;i<4;i++)cyl(-29-i*8,1,0,18+i*1.5,10,[navy,trim,white,trim][i]).rotation.z=1.571
     cyl(-60,1,0,14,6,navy).rotation.z=1.571
     cyl(-64,1,0,8,4,'!#83ffff').rotation.z=1.571
     box(-4,17,0,22,13,20,navy,4)
     ball(-4,30,0,19,19,19,trim);ball(-10,39,12,5,3,3,white)
     cyl(-4,22,0,20,5,white)
     sides.forEach(s=>{disk(16,0,s*17,13,4,navy);paw(16,0,s*20,11,sun)
     for(let i=0;i<3;i++)box(-20+i*7,0,s*17,4,14,2,white,1).rotation.z=-.24})
    }
    function headwear(hat,accent=pink){
     if(hat===1)crown(28)
     if(hat===2){
     for(let i of sides)ball(i*7+10,26,14,9,7,5,accent).rotation.z=i*.55
     ball(10,26,19,5,5,4,sun)}
     if(hat===3||hat===7){ball(0,23,0,28,11,23,accent);ball(0,24,20,26,3,16,accent);ball(0,34,0,4,3,4,gold);star(0,29,21,6,sun)}
     if(hat===4){cyl(0,30,0,10,22,accent,18);cyl(0,23,0,24,4,gold);star(0,32,14,6,white)}
     if(hat===5){for(let i of sides){ball(i*12,32,0,8,19,7,white).rotation.z=-i*.24;ball(i*12,33,5,4,14,3,pink).rotation.z=-i*.24}}
     if(hat===6){curve([[0,25,0],[0,32,0],[4,38,0]],1.5,aqua);for(let i of sides)ball(i*7,37,0,9,4,4,'#75d847').rotation.z=i*.42}
     if(hat===8){ring(0,37,0,20,2.4,sun).rotation.x=pi/2}
     if(hat===9)for(let i of sides){disk(i*15,3,31,12,3,navy);ring(i*15,3,33,12,1.8,gold);box(0,4,32,9,3,2,gold)}
     if(hat===10)for(let i of sides){ball(i*33,2,0,8,14,16,accent);disk(i*34,1,12,7,5,gold)}

     if(hat===11)for(const i of sides)cyl(i*22,33,9,1,22,red,8).rotation.z=-i*.34
     if(hat===12){
       ball(0,34,2,14,11,14,sun);ball(0,45,6,10,10,10,sun);ball(0,43,15,6,3,5,red)
       for(const i of sides)ball(i*4,47,14,1.8,2,2,ink)
     }
     if(hat===13){poly(0,22,8,[[-30,13],[-19,-3],[19,-3],[30,13],[13,9],[0,20],[-13,9]],navy,2,10);paw(0,30,21,10,white)}
     if(hat===14){ring(0,0,0,44,3,white);for(const i of sides)box(i*41,0,0,11,22,20,blue,5)}
     if(hat===15){cyl(0,33,0,15,20,white);for(let i=-1;i<2;i++)ball(i*11,45-3*Math.abs(i),0,11,10,14,white)}
     if(hat===16){cyl(0,25,0,29,4,navy);cyl(0,40,0,1,33,purple,20);star(0,33,18,6,sun)}
     if(hat===17)for(let i=0;i<12;i++)group(0,23,0,()=>{
       for(let j=0;j<5;j++)ball(Math.cos(j*1.257)*4,Math.sin(j*1.257)*4,25,3,3,3,i%2?pink:white)
       ball(0,0,28,2,2,2,gold)
     },i*pi/6)
     if(hat===18)bolt(18,15,26)
     if(hat===19)for(const i of sides)ball(i*22,22,0,13,13,9,ink)
     if(hat===20)for(let i=0;i<3;i++)cyl(0,30-i*6,-i*13,0,14,sun,8)
     if(hat===21)for(const i of sides){curve([[12*i,20,0],[15*i,35,0],[21*i,42,0]],1.5,ink);ball(i*21,42,0,5,5,5,gold)}
     if(hat===22)for(const i of sides)obj(cached('gem',()=>new T.OctahedronGeometry(12)),aqua,i*17,30,2).scale.y=1.55
    }
    function bolt(x,y,z){poly(x,y,z,[[-1,10],[-9,-1],[-2,-1],[-5,-12],[9,3],[2,3],[6,10]],sun)}
    const hats=[1,8,11,9,10,2,12,6,3,13,14,15,16,17,4,18]
    function backpack(k){
     const hue=[red,gold,sun,mint,blue,purple,pink]
     for(const i of sides){
       if([0,4,14].includes(k))for(let j=0;j<4;j++){
         const x=i*(23+j*7),y=3+j*7
         const m=k===14?obj(cached('ice',()=>new T.OctahedronGeometry(7)),j%2?aqua:blue,x,y,0):ball(x,y,0,8,k===4?18:14,4,k===0?white:hue[j+3])
         m.rotation.z=-i*(.9-j*.14);if(k===14)m.scale.y=2.8
       }
       if(k===1)group(0,0,0,()=>poly(0,0,0,[[3,4],[31,33],[54,13],[39,13],[44,-5],[31,2],[29,-11]],purple,1.4,4)).scale.x=i
       if(k===2||k===7){
         box(i*12,0,0,18,32,19,navy,6);cyl(i*12,-16,0,8,8,gold);cyl(i*12,-27,0,7,14,'!#45edff',1)
         if(k===7)box(i*31,5,0,12,45,9,blue,3).rotation.z=-i*.9
       }
       if(k===8){cyl(0,42,0,2,80,wood);ball(i*18,81,0,21,2,8,aqua)}
     }
     if(k===3){box(0,0,0,34,35,18,pink,6);box(0,-6,-9,28,16,7,red,4);star(0,6,-12,6,sun)}
     if([5,6,12,13].includes(k)){
       poly(0,0,0,[[-16,18],[-31,-28],[0,-21],[31,-28],[16,18]],[pink,navy,red,gold][[5,6,12,13].indexOf(k)],2,3)
       if(k===5)for(const i of sides)ball(10*i,5,-5,12,9,6,red).rotation.z=i*.48
       if(k===6)for(let j=0;j<9;j++)star(Math.sin(j*7)*15,Math.cos(j*5)*14-4,-5,3,hue[j%7])
       if(k===12)bolt(0,0,-6)
       if(k===13)star(0,0,-6,13,white)
     }
     if(k===9||k===15)for(let j=0;j<7;j++){
       const x=(j-3)*14,y=k===9?2+Math.abs(j-3)*7:70+18*(j%2)
       if(k===15)curve([[0,0,0],[x*.45,34,0],[x,y,0]],.65,white)
       ball(x,y,-7,k===9?8:11,k===9?25:14,8,hue[j]).rotation.z=(3-j)*.22
     }
     if(k===10){ring(0,0,0,23,8,pink);for(let j=0;j<10;j++)box(23*Math.cos(j*.628),23*Math.sin(j*.628),-8,3,6,2,hue[j%7]).rotation.z=j}
     if(k===11){cyl(0,0,0,15,44,'#ff8324',2);for(let j=-1;j<2;j++)ball(j*6,24,0,5,11,6,'#48bc59').rotation.z=-j*.5}
    }
    const guns=[[aqua,gold],[pink,mint],[blue,'#66e8ff'],[purple,sun],[navy,gold],['#6221cb','#42ff81'],['#73cfff',white],['#ff7099','#fff1da']]
    SG.gunColors=id=>guns[SG.party.product(id)?.i||0]
    const colors=('272078/ad6bff/fff4af 173475/05ffb8/fd4cbd fff4df/ff5435/ffb52a 6be996/ff5868/50274b 241e38/e49220/fff390 ff87ad/ffe5e3/fffcef fff9ea/392e48/554466 69ae56/cef59a/fff8d9 ff8e85/ffd4bd/ffffff 332579/08daff/fff22c 76e1b1/9d6146/452a35 7451d2/ff768e/ffe37e 126bd6/1bd3ee/eaffff fff242/f4c324/fffff0 ff496e/fff7dc/ffb8bc 4934d1/26e4ff/ff71dc 006359/50d98d/cbffcf 261034/7872e9/fff7bd ff657e/39ccff/ffdb39 ffb21e/ffe092/d97a22 21212b/524126/ffc42a cb6524/ffce67/fff4bc a51248/f95b78/ffbf93 2169d4/a2f3ff/ffffff e32349/ff903c/ffed73 244e4a/9bce64/467143 61c5fe/ffb5fa/ffffff 443299/9d83ee/42247a ffba25/ffde77/438459 151336/792fac/66faff').split(' ').map(row=>row.split('/').map(rgb))
    function rgb(hex){return hex.replace('#','').match(/../g).map(c=>parseInt(c,16))}
    function pigment(i,x,y,z){
     const [a,b,c]=colors[i],u=x*6+z*4,v=y*6,w=Math.sin(u*4+Math.cos(v*3))+Math.cos(v*5+z*6)
     const dx=u-Math.round(u),dy=v-Math.round(v),r=dx*dx+dy*dy
     const wave=.5+.47*Math.sin(v*1.24+u*.67)
     switch(i){
     case 1:case 25:return w>.65?b:w<-.4?a:c
     case 2:case 6:case 27:return w>.43?b:w<-1.4?c:a
     case 3:return y<.25?a:r<.012?c:b
     case 4:case 16:return Math.abs(w)<.11?c:mix3(a,b,wave*.74)
     case 5:case 8:case 12:case 13:case 26:return Math.abs(r-.065)<.023?c:mix3(a,b,wave)
     case 7:case 14:case 21:return Math.sin(v*3+Math.sin(4*u))>.52?c:mix3(a,b,wave)
     case 9:case 24:return Math.sin(4*v+3*Math.abs(dx))>.56?c:mix3(a,b,wave)
     case 10:return r<.045?c:r<.07?b:a
     case 18:return [a,b,c,mix3(a,b,.5),[100,239,148]][Math.floor((u+v+20)*2)%5]
     case 19:case 28:return Math.abs(dx)<.06||Math.abs(dy)<.06?c:dx*dy>0?a:b
     case 20:case 22:return Math.sin((u+v)*4)>.72?c:mix3(a,b,wave)
     default:return Math.abs(dx*dy)<.007&&r<.058?c:mix3(a,b,wave)
     }
    }
    const cats=[[white,gold,1,1,true],[white,pink,2,4],['#7abafa',blue,3,1],[gold,red,0,1],[pink,aqua,5],['#b2f59b',aqua,6,3],['#fff7f0','#91c4ff',0,4],['#83ebff',purple,4,3],[white,blue,14,3],['#2bb99e',sun,20,2],[sun,ink,21,2],[white,ink,19,4],['#b494ff',aqua,22,3]]
    const dogs=[['#ffbd44',gold,1,2],[blue,gold,10,1,true],['#745245',pink,9,4],[white,sun,8,3],[navy,blue,3,1],[pink,white,17,4],['#fc9638',red,13,1],['#524287',aqua,10,3],[white,ink,0,4]]
    // Original breeds use their existing play rigs. Keep the same silhouettes
    // in the compact studio without adding new network breed identifiers.
    const classic={
      mochi:[white,pink,0,0],daifuku:['#ffaf54','#ad5429',0,1],
      tofu:['#ffe8be','#ed9248',0,4],origami:['#79bbef',navy,0,3],
      muscle:['#da8852','#8d483a',0,2],azuki:['#ffcecb','#e96a93',0,4],octopus:['#b590fa',purple,0,3],
      shiba:['#ee9345','#aa4c25',0,1],corgi:['#f6b449','#da6629',0,4],husky:[navy,'#7eb1db',0,4]
    }
    function look(o,team){return (team==='cat'?cats:dogs)[SG.party.product(o[team])?.i]}
    function attachments(o,style,dog,head,back){
     const [fur,accent,hat,pattern,mech]=style||[white,blue,0]
     const type=o.head?hats[SG.party.product(o.head).i]:hat
     root=head;headwear(type,o.head?pink:accent)
     if(mech){
       box(0,0,17,66,43,28,navy,12)
       for(const i of sides){
         box(i*33,0,0,10,22,29,gold,5)
         ball(i*14,1,31,6,8,3,'!#64faff');ball(i*14-1,4,34,2,2,1,white)
       }
       ball(0,-6,32,3,2,2,gold)
     }
     if(o.back){root=back;backpack(SG.party.product(o.back).i)}
     if(dog){root=back;group(0,-4,48,()=>blaster(...SG.gunColors(o.gun)),pi/2,0,0).scale.setScalar(.57)}
    }
    function dress(cr,o,coat=true){
     const dog=cr.kind==='dog',style=look(o,cr.kind),skin=SG.party.product(o.skin)
     cr.outfit={...o}
     const S=cr.spec
     if(coat&&(skin||style)){
       const a=style&&rgb(style[0]),b=style&&rgb(style[1]),cream=[255,244,226]
       cr.applyCoat(([x,y,z],h,n,D)=>{
         const dx=Math.abs(x),v=y-S.hc
         if(!dog&&z>.035&&n==='body'){
           const d=((dx-S.Rh*.41)/.036)**2+((v-.012)/.045)**2
           if(d<1)return d<.22&&v>.015?[255,255,255]:[34,26,54]
           if(Math.hypot(x,v+.038)<.018)return [65,38,50]
           if(Math.hypot(dx-.128,v+.034)<.022)return [255,124,130]
         }
         if(/^(foot|paw|thumb|snout)/.test(n))return cream
         if(skin)return pigment(skin.i,x,y,z)
         if(style[3]===4&&Math.sin(x*24)+Math.sin(y*31+z*7)>1.04)return b
         if(style[3]===3&&Math.sin((x+y)*46)*Math.sin(z*39)>.71)return b
         if(style[3]===2&&Math.sin(y*39)>.38)return b
         if(style[3]===1&&v>.076&&Math.cos(x*64)>.38)return b
         return z>0&&dx<.102&&v<-.05?cream:a
       })
     }
     const head=new T.Group(),back=new T.Group()
     cr.joints.head.add(head);cr.joints.chest.add(back)
     head.scale.set(S.Rh*S.wide/34,S.Rh/27,S.Rh*S.wide*S.headDepth/26);head.position.y=.094
     back.scale.setScalar(.007);back.position.set(0,.09,-S.Rb*S.depth)
     attachments(o,style,dog,head,back)
     root=null
    }
    SG.dress=dress
    function pet(fur,accent,hat=0,dog=false,pose=0,mech=false,pattern=0){
     const base=mech?navy:fur, bib=mech?'#bdeaff':white
     curve([[8,19,-7],[29,13,-9],[42,22,-12],[42,38,-15],[36,40,-15]],6,base);ball(36,40,-15,6.1,6.3,6.4,accent)
     for(const i of sides){
     ball(i*11,10,i*pose*3,9,10,10,base);box(i*11,6,4+i*pose*3,18,12,22,mech?gold:bib,5)
     if(mech)box(i*11,4,5,19,5,23,navy,2)
     }
     ball(0,27,0,21,22,17,base);ball(0,25,6,16,16,13,bib)
     for(let i of sides){
     const wave=i*pose>0
     group(i*21,32,2,()=>{
     ball(0,-5,1,7.5,13,8,base);ball(0,-12,3,8.1,8,8.4,mech?gold:bib)
     if(wave)paw(0,-13,11,6,pink)
     if(mech){box(0,2,0,19,14,22,fur,5);box(0,1,10,10,4,3,'!#87ffff')}
     },0,wave?i*2.08:i*.36)
     }
     cyl(0,38,0,21,7,accent,20);disk(0,34,19,6,4,gold);star(0,34,22,4,white)
     group(0,65,0,()=>{
     for(let i of sides){
     group(i*22,21,-3,()=>{
     poly(0,0,-5,[[-12,-6],[-4,12],[0,16],[4,12],[12,-6]],mech?gold:fur,3,10)
     poly(0,0,7,[[-7,-4],[0,10],[7,-4]],mech?navy:pink,1,1)
     },0,-i*.32)
     }
     box(0,0,0,69,54,53,fur,22)
     if(mech){
     for(let i of sides){
     box(i*33,0,0,11,28,34,navy,5);box(i*36,1,2,9,20,23,gold,4);box(i*36,1,13,6,12,4,'!#82fcff',2)}
     box(0,-1,17,65,42,26,navy,12);box(0,-1,20,61,38,24,'#192547',11)
     }
     if(pattern===1||pattern===2){
     for(let i=-1;i<=1;i++)ball(i*8,20-Math.abs(i)*1.5,20,3.2,pattern==2?10:8,4.2,accent).rotation.z=i*-.2
     for(let i of sides)for(let j=0;j<2;j++)ball(i*31,j*7,14,5,2.3,6,accent)
     }
     if(pattern===3)for(let i of sides)star(21*i,13,24,6,accent)
     if(pattern===4){ball(-15,8,21,16,15,6,accent);ball(18,20,15,10,7,8,accent)}
     if(!mech){
     ball(0,-13,17,dog?28:22,dog?13:11,10,bib)
     if(dog)for(let i of sides)ball(i*14,12,26,5,2.5,2,bib).rotation.z=i*.24
     }
     const z=mech?32:26.7
     for(let i of sides){
     if(pose===2&&i===-1)curve([[-20,0,z+2],[-14,4,z+3],[-8,0,z+2]],1.9,ink)
     else{
     ball(i*14,2,z,5.5,7.1,3.2,mech?'!#66faff':ink)
     ball(i*14-1.4,4.6,z+2.9,1.9,2,1,'!#ffffff')
     ball(i*14+2,-.6,z+2.7,.93,.93,.75,mech?white:'#cc9d85')}
     ball(i*21,-6,z-1,4.7,2.35,1.85,mech?gold:'#ff877d')
     if(!dog&&!mech)for(let j=0;j<2;j++)curve([[i*23,-9-3*j,24],[i*29,-9-4*j,23],[i*34,-7-7*j,22]],.7,'#76452e')
     }
     if(!mech)for(let i of sides)ball(i*4.7,-7,26,6.8,5,3,bib)
     const lip=mech?'!#81fffe':ink
     if(pose||dog){
     ball(0,-11,z+1,4,4.9,2.4,ink);ball(0,-13,z+2.7,3,2.7,1.3,pink)
     }
     for(let i of sides)curve([[0,-6,z+3.4],[i*3,-8.5,z+3.3],[i*6,-7,z+3]],.85,lip)
     ball(0,-4,z+3.3,dog?4:2.8,dog?3:1.9,1.8,mech?gold:ink)
     headwear(hat,accent)
     },0,pose===2?.13:pose===1?-.06:0)
    }
    function label(x,y,z,t,s,c=white){
     let a=document.createElement('canvas');a.width=a.height=256;let ctx=a.getContext('2d')
     ctx.fillStyle=c;ctx.font='1000 205px Arial';ctx.textAlign='center';ctx.fillText(t,128,200)
     let map=new T.CanvasTexture(a);map.colorSpace=T.SRGBColorSpace;obj(new T.PlaneGeometry(s,s),new T.MeshBasicMaterial({map,transparent:true}),x,y,z)
    }
    function block(x,y,z,h,c,t,angle=.15){
     group(x,y+h/2,z,()=>{
     box(0,0,0,h,h,h,c,7)
     box(0,0,h*.49,h*.81,h*.81,3,milk,1.5)
     box(0,0,h*.51,h*.73,h*.73,3,c,1.5)
     if(t)label(0,0,h*.54,t,h*.78)
     else paw(0,0,h*.53,h*.35,white)
     },angle)
    }
    function sofa(x,z,w,c){
     group(x,0,z,()=>{
     for(let i of sides)box(i*w*.4,12,0,23,24,73,wood,5)
     box(0,46,0,w,68,125,c,24);box(0,103,-49,w,140,58,c,26)
     for(let i of sides){
     box(i*(w/2-21),75,0,56,96,137,c,26)
     box(i*(w/4-16),74,4,w/2-48,33,109,c,16)
     box(i*(w/4-16),131,-29,w/2-40,94,54,c,22).rotation.x=-.16
     box(i*(w/2-83),124,8,79,79,32,i<0?sun:pink,16).rotation.set(-.2,i*-.3,i*-.28)
     }
     })
    }
    function plant(x,z){
     group(x,0,z,()=>{
     cyl(0,26,0,35,52,white,24);cyl(0,48,0,38,14,gold)
     for(let i=0;i<9;i++)group(0,48,0,()=>{ball(0,40+i%3*14,24,19,55,13,[aqua,'#72cd58','#0caf78'][i%3]).rotation.x=.45+i%3*.12},i*2.4)
     })
    }
    function lounge(k){
     const wall=-410
     for(let j=0;j<19;j++)for(let i=-2;i<=2;i++){
     box(375*i+(j%2?155:0),-7,335-66*j,374,14,65.5,['#ffbd78','#ffc581','#ffcc93','#ffbe76','#ffc884'][(i+10+3*j)%5],1.4)
     }
     box(0,240,wall,2100,520,30,'#ffdfa0')
     for(let i=-13;i<=13;i++)box(i*72,250,wall+14,34,500,3,'#ffedba')
     box(0,57,wall+22,1960,115,15,'#67cbd2')
     for(let i=-17;i<=17;i++)box(i*54,56,wall+31,5,94,4,'#45b4c8')
     for(let i of [10,112])box(0,i,wall+38,1900,17,21,white,6)
     for(let i of [-1,0,1])group(i*505,255,wall+34,()=>{
     box(0,0,0,325,282,19,white,8);box(0,0,13,296,251,12,'!#94e5ff')
     for(let j of sides){ball(j*94,-42,21,55,30,3,'!#eafff6');ball(j*52,-57,22,44,15,3,'!#eafff6')}
     for(let j of sides){box(52*j,0,26,12,260,14,white)
     for(let b=0;b<3;b++)ball(j*(141+b*16),10,38,24,153,19,i==0?'#ff8762':aqua).rotation.z=j*.14
     box(j*143,-35,49,59,19,29,sun,6)}
     box(0,10,27,311,11,13,white);box(0,-134,23,351,22,58,white,6)
     })
     for(let j of sides){
     group(j*255,186,wall+36,()=>{
     box(0,0,0,115,112,10,wood,4);box(0,0,5,99,96,10,milk,4)
     if(j>0)paw(0,0,13,47,pink);else star(0,0,12,37,gold)
     },0,j*.055)
     }
     for(let i=-12;i<=12;i++){
     let x=i*65,y=285+Math.pow(Math.sin(i*.44),2)*48
     if(i<12)curve([[x,y,wall+130],[x+33,285+Math.sin((i+.5)*.44)**2*48,wall+130],[x+65,285+Math.sin((i+1)*.44)**2*48,wall+130]],2,wood)
     poly(x,y-5,wall+130,[[-24,0],[0,-43],[24,0]],[pink,blue,aqua,gold][(i+12)%4],1)
     }
     sofa(0,-284,390,'#24bbb6')
     plant(-298,-268);plant(307,-279)
     for(let i of sides)group(523*i,0,-229,()=>{
     box(0,105,-20,254,210,76,'#ae5e3a',7)
     for(let j of [-1,0,1])box(j*117,110,16,15,219,70,cream,6)
     for(let j=0;j<4;j++)box(0,12+j*69,17,260,15,80,cream,6)
     for(let j=0;j<3;j++){
     for(let a=0;a<5;a++)box(-97+17*a,44+69*j,36,14,42+11*Math.sin(a+3*j),33,[pink,aqua,blue,gold,white][(a+j)%5],2)
     box(57,44+69*j,33,87,48,45,[red,blue,aqua][j],8);box(57,48+69*j,56,30,9,3,white)
     }
     ball(0,255,0,38,38,38,sun);ring(0,255,0,38,2,red)
     },-i*.25)
     group(-36,2,-7,()=>{
     for(let i=0;i<4;i++)cyl(0,i*.9,0,1-i*.044,1,['#25a6ba',white,'#12bfc2','#74ddd4'][i]).scale.set(323,1,209)
     for(let i=0;i<18;i++)group(0,5,0,()=>{star(0,0,0,11,milk).rotation.x=-1.57},i*.35).position.set(Math.cos(i*.349)*264,6,Math.sin(i*.349)*168)
     })
     if(k<=1){
     block(-372,0,-74,98,red,'A');block(-368,98,-74,77,sun,'B',-.2);block(-288,0,-69,69,blue,'C',-.26)
     block(404,0,-71,111,blue,'B');block(330,0,-126,76,gold,'',-.2)
     for(let i of sides)for(let j=0;j<3;j++){
     let x=i*(368+j*39),y=212+j%2*54,z=-144+j*18
     curve([[i*391,5,-100],[x-i*12,144,z],[x,y,z]],1.4,white)
     ball(x,y,z,30,36,30,[pink,sun,blue][j]);ball(x-10,y+14,z+25,6,10,4,white)
     }
     for(let i=0;i<20;i++)box(Math.cos(i*37)*283,7,Math.sin(i*7)*193,14,2,6,[pink,blue,white,sun][i%4]).rotation.y=i*3
     if(k===1){
     for(let i=0;i<3;i++)cyl(248,5+i*3,14,102-7*i,4,['#ff9c18','!#fffede','!#ffca43'][i]).scale.z=.83
     ring(248,13,14,106,2,'!#fff9a1').rotation.x=pi/2
     for(let i=0;i<14;i++)ball(248+Math.cos(i*1.2)*87,17+i%4*7,14+Math.sin(i*1.2)*60,2,3,2,'!#ffffbf')
     for(let i=0;i<9;i++)ball(-163+i*16,7,41+16*Math.sin(i*.69),13,1,13,pink)
     for(let i=0;i<11;i++)ball(-154+i*14,7,68+22*Math.cos(i*.69),5,1,5,sun)
     }else{
     group(60,6,36,()=>pet(gold,red,1,false,1,false,1),-.4).scale.setScalar(1.47)
     group(-87,6,-16,()=>pet(white,blue,3,true,2),.27).scale.setScalar(1.24)
     }
     }
    }

    function stage(w,h,depth=0){
     const sc=new T.Scene(),cam=depth?new T.PerspectiveCamera(2*Math.atan(390/1020)*180/pi,w/h,5,2400):new T.OrthographicCamera(-w/2,w/2,h/2,-h/2,1,1500)
     cam.position.set(0,depth?248:56,depth||600);cam.rotation.x=depth?-.291:0
     const lit=(c,p,x,y,z)=>{let l=new T.DirectionalLight(c,p);l.position.set(x,y,z);sc.add(l);return l}
     sc.add(new T.HemisphereLight(0xfff5fb,0xffd1cc,1.62))
     lit(0xfff1d5,2.03,-350,650,340)

     lit(0xc0dcff,.74,430,160,180);lit(0xfff8d4,1.55,80,270,-500)
     root=sc
     return {sc,cam}
    }
    function cleanup(node){
     node.traverse(m=>{
       if(m.geometry&&!m.geometry.keep)m.geometry.dispose()
       if(m.material?.map?.isCanvasTexture){m.material.map.dispose();m.material.dispose()}
     })
    }
    function figure(o,team,pose=1){
     const dog=team==='dog',style=look(o,team),key=o[team]||(dog?'shiba':'mochi')
     const [fur,accent,hat,pattern,mech]=style||classic[key]||classic.mochi
     const model=new T.Group()
     root=model
     const skin=SG.party.product(o.skin)
     const body=group(0,0,0,()=>pet(fur,accent,o.head?hats[SG.party.product(o.head).i]:hat,dog,pose,mech,skin?0:pattern))
     if(key==='daifuku'||key==='panda'||key==='corgi')body.scale.set(1.13,.88,1.06)
     if(key==='azuki')body.scale.setScalar(.79)
     if(key==='tofu')box(0,65,-1,70,53,50,fur,6)
     if(!skin&&(key==='origami'||key==='crystal'))body.traverse(m=>{if(m.material===materials[fur])m.material=facets[fur]||(facets[fur]=new T.MeshPhongMaterial({color:fur,flatShading:true}))})
     if(key==='muscle')for(const i of sides)ball(i*24,30,5,13,12,13,fur)
     if(key==='octopus')for(let i=0;i<8;i++)group(0,10,0,()=>curve([[0,10,0],[0,0,19],[0,-4,34],[0,1,39]],5,pink),i*pi/4)
     if(o.back)group(0,26,-18,()=>backpack(SG.party.product(o.back).i))
     if(dog&&o.gun)group(0,25,32,()=>blaster(...SG.gunColors(o.gun)),-.45).scale.setScalar(.52)
     if(skin){
       model.updateMatrixWorld(true)
       body.traverse(m=>{
         if(!m.isMesh||m.material!==materials[fur])return
         const g=m.geometry=m.geometry.clone(),a=g.attributes.position,col=[],point=new T.Vector3(),tmp=new T.Color()
         for(let j=0;j<a.count;j++){
           point.fromBufferAttribute(a,j).applyMatrix4(m.matrixWorld)
           const c=pigment(skin.i,point.x*.007,point.y*.009,point.z*.007)
           col.push(...tmp.setRGB(c[0]/255,c[1]/255,c[2]/255,T.SRGBColorSpace).toArray())
         }
         g.setAttribute('color',new T.Float32BufferAttribute(col,3));m.material=paintMat
       })
     }
     root=null
     return model
    }
    const facets={},paintMat=new T.MeshPhongMaterial({vertexColors:true,shininess:28})
    function miniature(i){
     const hue=[aqua,gold,blue,pink,purple][i]
     cyl(0,13,0,59,10,hue)
     box(0,41,-23,76,47,34,white,6)
     if(i===0||i===3)poly(0,60,-40,[[-45,0],[0,33],[45,0]],i===0?red:pink,2,39)
     for(const j of sides){
       box(j*21,46,-5,15,16,4,hue,3)
       if(i===3){cyl(j*42,36,9,4,38,wood);ball(j*42,55,9,16,16,16,pink)}
       else block(j*36,18,18,24,j<0?sun:blue,'',j*.2)
     }
     if(i===4){block(0,64,-12,32,red,'A');block(0,18,28,22,gold,'B')}
     if(i===1)for(let j=-3;j<4;j++)box(j*11,64,2,11,13,28,j%2?red:milk,4).rotation.x=.23
     if(i===2)for(const j of sides)box(j*24,73,-24,22,42,24,navy,3)
     box(0,30,0,16,24,6,wood,2)
    }
    const thumbs=new Map()
    function display(el,row,o={},interactive=false,team='cat'){
     const item=row?.id
     if(!interactive&&item&&thumbs.has(item)){el.src=thumbs.get(item);return}
     if(!rr)rr=new T.WebGLRenderer({antialias:true,alpha:true})
     const span=o.back==='balloons'?153:125
     const {sc,cam}=stage(span,span)
     let yaw=row?.slot==='back'?2.65:-.28
     const obj=new T.Group();sc.add(obj);root=obj
     if(row?.slot==='gun')group(0,55,0,()=>blaster(...SG.gunColors(item)),0,-.22).scale.setScalar(.95)
     else if(row?.slot==='map')miniature(row.i)
     else obj.add(figure(o,team,item==='bowCat'?2:1))
     root=null
     function draw(){
       obj.rotation.set(row?.slot==='map'?.35:.115,yaw,0,'YXZ')
       const n=interactive?360:192
       if(rr.domElement.width!==n)rr.setSize(n,n,false)
       rr.render(sc,cam)
       el.src=rr.domElement.toDataURL()
     }
     draw()
     if(!interactive){
       if(item)thumbs.set(item,el.src)
       cleanup(sc);return
     }
     let x=null,frame=0
     el.onpointerdown=e=>{e.preventDefault();el.setPointerCapture(e.pointerId);x=e.clientX}
     el.onpointermove=e=>{if(x!=null){yaw+=(e.clientX-x)*.027;x=e.clientX;if(!frame)frame=requestAnimationFrame(()=>{frame=0;draw()})}}
     el.onlostpointercapture=el.onpointerup=el.onpointercancel=()=>{x=null}
     return ()=>{cancelAnimationFrame(frame);el.onpointerdown=el.onpointermove=el.onlostpointercapture=el.onpointerup=el.onpointercancel=null;cleanup(sc)}
    }
    const shade=new T.MeshBasicMaterial({color:0x632d13,transparent:true,opacity:.16,depthWrite:false})
    function hall(actors){
     const {sc,cam}=stage(844,390,520)
     sc.background=new T.Color('#ffe8bb');sc.fog=new T.FogExp2('#fff3d9',.00038)
     lounge(1)
     const seats=[[-198,30],[-68,-105],[80,34],[216,-48]]
     const rows=Math.ceil(actors.length/4),cols=Math.ceil(actors.length/rows)
     const players=actors.map((a,i)=>{
       const row=Math.floor(i/cols),col=i%cols
       const [x,z]=actors.length===2?[i?127:-127,12]:rows===1?seats[i]:[0,46-row*90]
       root=sc
       const shadow=ball(x,8,z,43,.8,21,shade),m=figure(a.outfit,a.team,i%3)
       m.scale.setScalar(1.14);m.position.set(x,7,z);sc.add(m)
       return {m,a,x,z,row,col,shadow}
     })
     root=null
     return {draw(renderer,time){
       cam.aspect=SG.game.vw/SG.game.vh;cam.updateProjectionMatrix()
       for(const {m,a,x,z,row,col,shadow} of players){
         const bounce=Math.max(0,1-(time-a.jump)*2)
         let floor=actors.length===4&&col===3?15:9
         // Tiered group portrait. Keep the same projected spacing between
         // rows at every depth, reserving a band for each nameplate.
         if(rows>1){
           const step=198/rows,py=288-row*step
           floor=248-(520-z)*Math.tan(.291+Math.atan((py-195)/510))
           const scale=((520-z)*Math.cos(.291)+(248-floor)*Math.sin(.291))/510
           const pitch=Math.min(cols===4?154:196,cam.aspect*390*.178*(4/cols))
           m.position.x=((col-(cols-1)/2)*pitch-14)*scale
           m.scale.setScalar((step-26)/100*scale)
           shadow.scale.set(38*m.scale.x,.8,19*m.scale.x)
           a.tag.style.top=((py-step+23)/3.9)+'%'
         }
         shadow.position.set(m.position.x,floor-.8,z)
         m.position.y=floor+Math.sin(time*2+m.position.x)*1.2+Math.sin(bounce*pi)*36*m.scale.x
         m.rotation.y=-m.position.x*.0012+Math.sin(time*1.7+m.position.x)*.09+bounce*2*pi
       }
       renderer.render(sc,cam)
       for(const {m,a} of players){
         const q=m.position.clone()
         const height=a.team==='cat'&&a.outfit.cat==='azuki'?88:a.team==='dog'?121:115
         q.y=m.position.y+height*m.scale.x;q.project(cam)
         a.tag.style.left=(50+50*q.x)+'%'
         if(rows===1)a.tag.style.top=(50-50*q.y)+'%'
       }
     },dispose(){cleanup(sc)}}
    }
    let poster
    function cover(){
     if(poster)return poster
     if(!rr)rr=new T.WebGLRenderer({antialias:true,alpha:true})
     const {sc,cam}=stage(844,390,520)
     lounge(0);root=null
     rr.setSize(1350,624,false);rr.render(sc,cam)
     poster=rr.domElement.toDataURL('image/jpeg',.94);cleanup(sc)
     return poster
    }
    SG.studio={hall,display,cover}
  })();
})();
