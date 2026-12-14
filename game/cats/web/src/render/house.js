/* Six rooms, each with a gallery entrance. Neighbours share four cross doors. */
(function (SG) {
  'use strict';
  SG.buildHouse = function (K) {
    var R=K.R, H=R.H, W=R.W, D=R.D, gallery=R.corridor/2, T=0.16, door=R.door;
    var shell=K.frame('結構',0,0), cream=0xffefcf, ink=0x354761;
    function slab(x,y,z,w,h,d,m,roof) {
      shell.box(x,y,z,w,h,d,m,0,0,roof);
      shell.solid(x,y,z,w,h,d,true);
    }
    var high=R.galleryH;
    slab(0,high,0,2*W+2*T,T,2*gallery+T,0xfff2e2,true);
    [-1,1].forEach(function(s){
      var start=gallery+T/2;
      slab(0,H,s*(D+T+start)/2,2*W+2*T,T,D+T-start,0xfff2e2,true);
      slab(0,H,s*gallery,2*W,high-H,T,0x69abb6);
      slab(s*(W+T/2),H,0,T,high-H,2*gallery+T,ink);
    });
    shell.solid(0,-T,0,2*W+2*T,T,2*D+2*T,true);
    [-1,1].forEach(function (side) {
      slab(side*(W+T/2),0,0,T,H,2*D+2*T,ink);
      slab(0,0,side*(D+T/2),2*W,H,T,ink);
    });
    // Walls and their headers share exact endpoints. Trim stays outside the clear width.
    function partition(x,z,length,across,accent) {
      var f=K.frame('門廊',x,z,across?1:0), span=(length-door)/2;
      // Recess the plaster 4 mm behind the trim. Physics keeps the clear height.
      var soffit=R.lintel+0.004;
      K.doors.push({x:x,z:z,across:across,width:door,height:R.lintel});
      [-1,1].forEach(function (side) {
        var mid=side*(door+span)/2;
        f.solid(mid,0,0,span,H,T,true);
        f.box(mid+side*0.02,0,0,span-0.04,soffit,T,0xf1d9b9);
        f.box(mid,soffit,0,span,H-soffit,T,0xf1d9b9);
        f.box(side*(door/2+0.045),0,0,0.09,R.lintel+0.003,0.21,accent,0.012);
        f.box(mid+side*0.05,0,0,span-0.1,0.11,0.19,cream);
      });
      f.solid(0,R.lintel,0,door,H-R.lintel,T,true);
      f.box(0,soffit,0,door,H-soffit,T,0xf1d9b9,0,0,true);
      f.box(0,R.lintel,0,door+0.2,0.1,0.22,accent,0.014,0,true);
      f.box(0,0,0,door,0.005,T,accent);
    }
    var sw=SG.swatch;
    var rooms=[
      ['廚房',-9,-1,0x409582,sw('tiles','#fff2cd','#71bfab',3.5,3),sw('tiles','#fff7de','#cee6cd',4,1.5)],
      ['客廳',0,-1,0xbb633d,sw('wood','#d69a63','#e6ae76',3,2),0xf6c38b],
      ['玩具房',9,-1,0xdf6280,sw('wood','#f2cda8','#ffe1be',3,2),sw('dots','#ffb8c9','#e888aa',4,1.5)],
      ['玄關',-9,1,0x376ca2,sw('tiles','#4876ab','#f6f6ec',3.5,3),sw('diamond','#a2cfe7','#e8f6f6',3,1)],
      ['洗衣房',0,1,0x3784b9,sw('tiles','#c1e7ef','#f3fcff',4,3.5),sw('tiles','#9ddced','#b9e8f2',5,2)],
      ['車庫',9,1,0xe9992e,sw('tiles','#9fa8b3','#afb7c0',1.5,1.25),sw('mural','#51627a','#ebf1fb')]
    ];
    rooms.forEach(function (r) {
      var x=r[1], sign=r[2], f=K.frame(r[0],x,5.95*sign,sign>0?2:0);
      partition(x,sign*gallery,9,false,r[3]);
      // Shallow beams over the display area, away from the cross-door axis.
      f.box(0,H-.1,-1.62,8.76,.1,.16,cream,.016,0,true);
      f.solid(0,H-.1,-1.62,8.76,.1,.16);
      [-1,1].forEach(function(side){
        var u=side*2.88;
        f.cyl(u,H-.19,-1.62,.014,.18,ink,0,null,true);
        f.solid(u,H-.28,-1.62,.028,.18,.028);
        f.cyl(u,H-.34,-1.62,.196,.15,r[3],0,.076,true);
        f.cyl(u,H-.42,-1.62,.166,.025,K.glow,0,null,true);
        f.solid(u,H-.433,-1.62,.392,.17,.392);
      });
      f.box(0,-0.04,0,9,0.04,8.1,r[4]);
      f.box(0,0,-4.04,8.99,H,0.02,r[5]);
      f.box(0,0,-4.005,8.95,0.14,0.055,cream);
      f.box(0,H-0.11,-4,8.95,0.11,0.075,cream,0,0,true);
      [-1,1].forEach(function (side) {
        var outer = x+sign*side*9 === 0 && x!==0;
        var edge = outer ? 4.49 : 4.41;
        [-1,1].forEach(function (end) {
          f.box(side*edge,0,end*2.51,0.02,H,3.04,r[5]);
          f.box(side*(edge-0.02),0,end*2.51,0.04,0.12,3.04,cream);
        });
        if(outer) f.box(side*edge,0,0,0.02,H,1.98,r[5]);
        f.box(side*2.74,0,3.96,3.46,H,0.02,r[5]);
        f.cyl(side*2.12,H-0.024,-0.4,0.34,0.044,r[3],0,null,true);
        f.cyl(side*2.12,H-0.05,-0.4,0.29,0.018,K.glow,0,null,true);
        var spot=f.point(x===-9 && sign<0 && side<0 ? -1.03 : side*1.89,1.16);
        K.spots.push([spot[0],spot[1],side*1.1,side<0?'loaf':'ball',0]);
      });
    });
    [-4.5,4.5].forEach(function (x) {
      [-5.95,5.95].forEach(function(z){partition(x,z,8.1,true,0x985c44);});
    });
    var g=K.frame('畫廊',0,0);
    g.box(0,-0.04,0,W*2,0.04,R.corridor,sw('wood','#b58061','#c48d68',9,1));
    g.box(0,0,0,26.4,0.008,2.14,sw('rug','#386784','#eabf7d',1,1));
    [-13.49,13.49].forEach(function (x) { g.box(x,0,0,0.02,high,R.corridor-T,0x719ca4); });
    for (var i=-12;i<=12;i+=3) g.cyl(i,high-0.03,0,0.24,0.058,K.glow,0,null,true);
    // North balcony. A recessed rear edge preserves the full lintel at x=0.
    var loft=K.frame('閣樓',0,0), teal=0x187f87, gold=0xffb432, red=0xf34f61;
    K.stairs=[]; K.deck=[];
    function deck(x,z,w,d){
      loft.box(x,1.94,z,w,.16,d,teal,0,0,true);
      K.deck.push(loft.solid(x,1.94,z,w,.16,d));
    }
    deck(0,-.46,7.6,1.92);
    loft.slot(-.51,2.1,-1.12,gold);
    function rail(x,z,w,h) {
      loft.box(x,2.1+h,z,w,.07,.093,gold,.025);
      loft.box(x,2.16,z,w,.07,.073,ink,.018);
      var n=Math.ceil(w/.45);
      for(var i=0;i<=n;i++) loft.cyl(x+w*(i/n-.5),2.1+h/2,z,.024,h,ink);
      loft.solid(x,2.1,z,w,h+.07,.093);
    }
    rail(0,-1.38,2.16,.69);
    rail(0,.45,7.5,.64);
    loft.box(0,1.96,.51,7.6,.102,.035,gold,.012);
    [-1,1].forEach(function(s){
      deck(s*2.44,-1.61,2.72,.38);
      loft.box(s*2.97,0,-1.63,.145,1.94,.145,teal,.03);
      loft.solid(s*2.97,0,-1.63,.145,1.94,.145);
      loft.box(s*2.97,.08,-1.63,.178,.14,.178,gold,.022);
      // Eleven broad, evenly spaced treads. Collision uses the finished top.
      for(var i=0;i<11;i++){
        var x=s*(7.76-.36*(i+.5)),y=(i+1)*2.1/11;
        loft.box(x,.009,-1.105,.36,y-.054,1.33,teal);
        loft.box(x,y-.045,-1.105,.36,.045,1.33,cream,.009);
        loft.box(x,y-.145,-.428,.325,.067,.027,i%2?gold:red,.008);
        loft.solid(x,y,-.484,.36,.62,.09);
        K.stairs.push(loft.solid(x,0,-1.105,.36,y,1.33));
        if(i%2===0) loft.cyl(x,y+.275,-.484,.027,.55,ink);
      }
      loft.box(s*5.78,1.66,-.484,4.23,.07,.09,gold,.022,-s*Math.atan2(2.1,3.96));

      // A painted dado and framed prints, with real geometry to sample behind hiders.
      loft.box(s*2.4,2.1,-1.793,2.76,.42,.048,teal);
      loft.box(s*2.4,2.52,-1.795,2.76,.68,.044,cream);
      loft.box(s*2.4,3.3,-1.768,2.56,1.24,.082,ink,.022);
      loft.box(s*2.4,3.36,-1.716,2.42,1.12,.032,sw(s<0?'pop':'beacon','#ffd777','#136081'));
      loft.furniture('空展台',s*2.54,2.1,-1.37,.68,.32,.68,red,.045);
      loft.box(s*2.54,2.37,-1.37,.692,.04,.692,cream,.012);
      for(var j=0;j<3;j++){
        var u=s*(4.8+j*1.23);
        loft.box(u,3.45,-1.777,1.03,1.04,.06,cream,.035);
        loft.box(u,3.5,-1.735,.93,.94,.04,sw(['pop','dairy','desert'][j],'#ffdb97','#136081'));
      }
      // Loft lighting stays flush with the roof.
      loft.box(0,high-.062,s*1.36,23,.06,.09,K.glow,0,0,true);
    });
    // Each room centre is also its public inspection stop.
    K.route=[[-9,5.95],[-9,1.9],[-9,0],[-8.55,-1.1],[-3.25,-.45,2.1],[0,-.45,2.1],[3.25,-.45,2.1],[8.55,-1.1],[-9,-1.9],[-9,-5.95],[-4.5,-5.95],
      [0,-5.95],[0,-1.9],[0,0],[0,1.9],[0,5.95],[4.5,5.95],[9,5.95],
      [9,1.9],[9,0],[9,-1.9],[9,-5.95],[4.5,-5.95],[1.35,-5.95],
      [0,-3.7],[0,0],[-4.5,0],[-9,0],[-9,4],[-7.5,5.95],[-4.5,5.95],
      [-1.5,5.95],[0,4],[0,0],[4.5,0],[9,0],[11.5,0]];
  };
})(window.SG);
