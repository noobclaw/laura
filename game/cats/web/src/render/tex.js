/* 貓躲狗找 — procedural textures. Everything is drawn to canvases at start-up. */
(function () {
  'use strict';
  var SG = (window.SG = window.SG || {});
  function rng(seed) {
    var a = seed >>> 0;
    return function () {
      a |= 0; a = (a + 0x6d2b79f5) | 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  SG.rng = rng;
  // Matte walls and floors reflect little of the bright studio environment.
  // Keep the same response on dark paint, where even a small white lobe shows.
  SG.matteMaterial = function (options) {
    return new THREE.MeshPhysicalMaterial({...options, specularIntensity:.08});
  };
  // Repeated swatches and unique framed prints. All colour maps are sRGB.
  var cache = {};
  SG.swatch = function (kind, a, b, repeatX, repeatY) {
    var key = [kind, a, b, repeatX, repeatY].join('/');
    if (cache[key]) return cache[key];
    var cv = document.createElement('canvas'), g = cv.getContext('2d'), rand = rng(872), i, j;
    cv.width = cv.height = 1024; g.scale(2,2);
    function rect(x,y,w,h,c) { g.fillStyle=c; g.fillRect(x,y,w,h); }
    function disc(x,y,r,c) { g.fillStyle=c; g.beginPath(); g.arc(x,y,r,0,Math.PI*2); g.fill(); }
    function polygon(points,c){
      g.fillStyle=c;g.beginPath();points.forEach(function(p){g.lineTo(p[0],p[1]);});g.closePath();g.fill();
    }
    function stroke(points,w,c){
      g.strokeStyle=c;g.lineWidth=w;g.lineCap='round';g.lineJoin='round';
      g.beginPath();points.forEach(function(p){g.lineTo(p[0],p[1]);});g.stroke();
    }
    var cream='#fff3d1',ink='#142b55',red='#fa504d',lime='#67dfae',gold='#ffe04d';
    rect(0,0,512,512,a);
    if(kind==='mondrian'){
      rect(0,0,512,512,ink);rect(0,0,122,320,red);rect(139,0,232,119,cream);
      rect(139,136,232,184,gold);rect(387,0,125,320,'#155ec9');
      rect(0,337,201,175,cream);rect(218,337,294,175,red);
    }else if(kind==='hazard'){
      rect(0,0,512,512,gold);polygon([[256,24],[478,464],[34,464]],ink);
      rect(237,155,38,168,gold);disc(256,381,24,gold);
    }else if(kind==='weave'){
      for(i=0;i<512;i+=32)rect(i,0,4,512,b);
    }else if (kind === 'tiles') {
      rect(0,0,512,512,'#968879');
      for (i=0;i<4;i++) for (j=0;j<4;j++) {
        rect(i*128,j*128,126,126,(i+j)%2 ? a : b);
        rect(i*128,j*128,128,3,'#ffffff5c'); rect(i*128,j*128+125,128,3,'#33254529');
        rect(i*128+125,j*128,3,128,'#33254524');
      }
    } else if (kind === 'wood') {
      for (i=0;i<10;i++) {
        var y = i*51.2;
        rect(0,y,512,51.2,i%3 ? a : b);
        rect(0,y,512,2,'#67301142'); rect(0,y+2,512,1,'#ffffff55');
        rect(i*197%512,y,2,51,'#582d1738');
        for(j=0;j<10;j++){
          const v=y+5+4*j;
          g.strokeStyle='#63220814';g.lineWidth=1.25;g.beginPath();g.moveTo(0,v);
          g.bezierCurveTo(188,v-6,266,v+7,512,v);g.stroke();
        }
        for (j=0;j<75;j++) rect(rand()*512,y+rand()*50,rand()*112,1,'#7230080d');
      }
    } else if (kind === 'diamond') {
      for (i=-4;i<=4;i++) for (j=-1;j<=1;j+=2) {
        g.strokeStyle=b; g.lineWidth=6; g.beginPath(); g.moveTo(i*128,0); g.lineTo(i*128+j*512,512); g.stroke();
      }
    } else if (kind === 'dots') {
      for(i=0;i<6;i++) for(j=0;j<6;j++) disc((i+0.5)*512/6,(j+0.5)*512/6,11,(i+j)%2 ? b : '#fff3dd');
    } else if (kind === 'mural') {
      // Wide spray strokes, drips and outlined starbursts.
      for(i=0;i<20;i++){
        var px=rand()*512,py=rand()*300;
        disc(px,py,6+rand()*21,i%2?ink:'#9e6ae0');
        rect(px,py,3,rand()*94,i%2?ink:'#9e6ae0');
      }
      ['#ef435d','#ffbe2b','#23c5c0','#3971c8'].forEach(function (c,k) {
        g.strokeStyle=c; g.lineWidth=33; g.beginPath(); g.moveTo(-30,380+k*32);
        g.bezierCurveTo(132,10,285,560,545,30+k*32); g.stroke();
      });
      for (i=0;i<55;i++) disc(rand()*512,rand()*512,rand()*6,b);
      for(i=0;i<3;i++){
        g.save();g.translate(80+177*i,110+85*(i%2));g.scale(.48,1);
        var star=[[0,-77],[22,-21],[88,-22],[41,14],[58,75],[0,40],[-53,75],[-43,12],[-87,-23],[-23,-22],[0,-77]];
        stroke(star,28,ink);stroke(star,13,cream);polygon(star,[gold,red,lime][i]);
        disc(-15,-6,7,ink);disc(15,-6,7,ink);
        stroke([[-15,13],[0,21],[17,11]],6,ink);g.restore();
      }
    } else if(kind==='beacon'){
      rect(0,0,512,512,'#60cdec');disc(384,135,103,gold);
      rect(0,319,512,200,b);disc(67,490,169,ink);
      polygon([[91,390],[141,111],[236,111],[286,390]],cream);
      for(i=0;i<3;i++)polygon([[134-i*16,148+89*i],[244+i*16,148+89*i],[251+i*16,190+89*i],[127-i*16,190+89*i]],red);
      rect(130,89,117,39,ink);rect(157,89,63,31,gold);polygon([[107,89],[188,22],[269,89]],ink);
      for(i=0;i<5;i++)stroke([[290+i*42,370],[310+i*42,355],[330+i*42,370]],9,cream);
    } else if(kind==='desert'){
      rect(0,0,512,512,'#ff8b65');disc(353,134,113,gold);disc(103,616,336,'#ce4e57');disc(434,590,263,ink);
      stroke([[230,416],[230,86]],91,'#067060');
      stroke([[220,249],[106,249],[106,151]],66,'#067060');
      stroke([[237,304],[363,304],[363,214]],74,'#067060');
      stroke([[209,361],[209,94]],11,lime);disc(219,48,32,red);disc(245,29,19,cream);
      for(i=0;i<4;i++)disc(240,124+i*57,6,cream);
    } else if(kind==='dairy'){
      rect(0,0,512,512,'#63b8ea');disc(431,113,74,gold);rect(0,274,512,238,lime);
      polygon([[10,242],[106,160],[201,242]],ink);rect(32,242,148,95,red);rect(78,268,56,69,cream);
      [-1,1].forEach(function(s){disc(292+121*s,183,57,ink);disc(292+88*s,118,27,cream);});
      disc(292,246,149,cream);disc(358,207,71,ink);disc(236,232,16,ink);disc(347,233,17,cream);
      stroke([[245,331],[339,331]],99,'#ff9baf');disc(254,329,12,ink);disc(331,329,12,ink);
    } else if(kind==='pop'){
      rect(0,0,512,512,ink);
      for(i=0;i<8;i++)for(j=0;j<8;j++)disc(32+i*64,32+j*64,6,'#5757b2');
      disc(366,155,125,'#ff4e91');disc(366,155,77,ink);
      polygon([[98,18],[224,18],[141,189],[260,153],[36,456],[102,248],[7,291]],gold);
      stroke([[214,417],[291,338],[357,401],[471,289]],31,lime);
    } else if (kind === 'print') {
      disc(350,138,84,'#ffc352'); disc(120,484,245,b); disc(455,542,278,'#24556b');
      for(i=0;i<9;i++) disc(65+i*35,326+Math.sin(i*0.72)*42,11,'#fff4d7');
    } else if (kind === 'rug') {
      for(i=0;i<4;i++) { g.strokeStyle=b; g.lineWidth=i%2?3:9; g.strokeRect(16+i*11,16+i*11,480-i*22,480-i*22); }
      for(i=0;i<6;i++) for(j=0;j<6;j++) disc(96+i*64,96+j*64,5,b);
    }
    if(['weave','diamond','dots'].includes(kind))for(i=0;i<512;i+=4){
      rect(0,i,512,1,'#fff3d722');rect(i,0,1,512,'#3f1f1612');
    }
    for(i=0;i<12000;i++) rect(rand()*512,rand()*512,2,2,i%2?'#ffffff12':'#3324160d');
    var tx = new THREE.CanvasTexture(cv);
    if(kind==='weave')tx.userData.wallTone=new THREE.Color(a).lerp(new THREE.Color(b),.3).convertLinearToSRGB().toArray().map(v=>Math.round(255*v));
    tx.colorSpace=THREE.SRGBColorSpace; tx.wrapS=tx.wrapT=THREE.RepeatWrapping;
    tx.repeat.set(repeatX||1,repeatY||1); tx.anisotropy=Math.min(16,SG.post.renderer.capabilities.getMaxAnisotropy());
    return cache[key] = kind==='tiles' ? new THREE.MeshStandardMaterial({map:tx,roughness:.42}) : SG.matteMaterial({map:tx,roughness:.82});
  };
})();
