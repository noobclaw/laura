/* Laundry and workshop share a doorway on the south side. */
(function (SG) {
  'use strict';
  SG.buildDecor = function (K) {
    var f=K.frame('洗衣房',0,7.18,2,.9), ivory=0xfffaf0, dark=0x22354a, steel=0x9aaec0;
    var red=0xec4146, yellow=0xffbb33, blue=0x3079d6, aqua=0x22bbbc, pink=0xff7b99;
    var colors=[red,yellow,blue,aqua,pink], half=Math.PI/2;
    function ring(x,y,z,r,t,m,rx) { f.add(new THREE.TorusGeometry(r,t,12,40),m,x,y,z,rx,0,true); }
    for(var i=0;i<4;i++) {
      var x=-2.66+i*1.18;
      f.furniture('洗衣機',x,0,-2.49,1.13,1.28,1.04,ivory,0.068);
      f.box(x,1,-1.96,1.076,0.21,0.046,colors[i],0.02);
      f.box(x-0.21,1.04,-1.92,0.42,0.115,0.045,dark,0.014);
      f.cyl(x+0.31,1.1,-1.9,0.082,0.082,ivory,half);
      ring(x,0.53,-1.93,0.361,0.069,steel);
      f.cyl(x,0.53,-1.923,0.337,0.045,dark,half);
      f.orb(x,0.53,-1.899,0.282,0.282,0.066,0x426d94);
      f.orb(x-0.11,0.64,-1.837,0.039,0.094,0.011,0xade4eb,-0.54);
      var u=x+0.19;
      f.furniture('洗衣液',u,1.28,-2.41,0.32,0.41,0.24,colors[(i+2)%5],0.079);
      f.cyl(u+0.046,1.737,-2.41,0.078,0.108,ivory);
      f.orb(u,1.48,-2.29,0.105,0.113,0.018,ivory);
    }
    f.slot(-1.81,1.28,-2.37,yellow);
    // The rail and its hanging cloth have no collider across the space beneath.
    f=K.frame('洗衣房',.35,5,2);
    f.item('晾衣架');
    f.add(new THREE.CylinderGeometry(.034,.034,2.31,16),dark,1.98,2.095,2.631,0,half);
    f.solid(1.98,2.061,2.631,2.31,.068,.068);
    [-1,1].forEach(function(s){
      f.cyl(1.98+s*1.083,1.046,2.631,.038,2.092,dark);
      f.solid(1.98+s*1.083,0,2.631,.076,2.092,.076);
    });
    for(i=0;i<4;i++){
      x=1.226+i*.50;
      var hem=i%2?.88:1.25;
      f.furniture(i%2?'床單':'上衣',x,hem,2.631,.452,2.10-hem,.096,colors[i],.035);
      f.box(x,hem+.09,2.58,.45,.051,.011,ivory);
      [-1,1].forEach(function(s){f.box(x+s*.15,2.025,2.631,.05,.155,.136,yellow,.014);});
    }
    for(i=0;i<3;i++){
      x=-2.85+i*.785;
      f.furniture('洗衣籃',x,0,2.45,.71,.87,.694,colors[4-i],.091);
      for(var j=0;j<5;j++)f.box(x,.11+.128*j,2.45,.72,.045,.71,ivory,.018);
      f.box(x,.775,2.45,.756,.082,.748,ivory,.035);
      f.orb(x,.84,2.45,.302,.145,.265,colors[i]);f.solid(x,.87,2.45,.604,.115,.53);
    }
    f=K.frame('洗衣房',-.25,7.18,2,.9);
    for(i=0;i<3;i++){
      x=1.259+i*.785;
      f.furniture('巨型洗衣液',x,0,-2.437,.691,.942,.586,colors[i+1],.144);
      f.cyl(x-.115,1.023,-2.437,.15,.21,ivory);
      f.solid(x-.115,.942,-2.437,.3,.186,.3);
      f.orb(x,.46,-2.152,.224,.249,.03,ivory);
      ring(x,.46,-2.115,.137,.028,colors[i]);
    }
    f=K.frame('車庫',9,7.15,2,.89);
    var paints=[red,yellow,blue,null,0x26ba69,pink];
    paints.forEach(function(m,i){
      if(!m)return;
      var x=(i-3)*.856-.051;
      f.item('油桶');f.solid(x,0,-2.473,.776,1.124,.776);
      f.cyl(x,.562,-2.473,.369,1.124,m);
      for(var j=0;j<=3;j++)ring(x,.028+.356*j,-2.473,.37,.021,j%3?ivory:dark,half);
      f.cyl(x+.19,1.14,-2.473,.059,.032,dark);
      f.solid(x+.19,1.124,-2.473,.118,.032,.118);
      f.box(x,.459,-2.095,.193,.193,.022,ivory,.009,Math.PI/4);
      f.box(x,.5,-2.077,.107,.107,.025,m,.007,Math.PI/4);
    });
    f.slot(-1.76,1.124,-2.47,aqua);
    // Three open bays. A tucked body fits in the centre of either lower shelf.
    f=K.frame('車庫',8.26,6.2,1);
    [-2.78,-.98].forEach(function(u){
      [-3.16,-2.346].forEach(function(z){f.furniture('架柱',u,0,z,.069,2.49,.069,dark,.012);});
    });
    for(i=0;i<3;i++){
      var y=.08+i*1.15;
      f.furniture('貨架',-1.88,y,-2.752,1.963,.086,.891,yellow,.013);
      for(j=0;j<2;j++){
        x=-2.582+1.408*j;
        f.furniture('紙箱',x,y+.086,-2.748,.477,.512,.593,i%2?0xbc7340:0xe09b5b,.023);
        f.box(x,y+.36,-2.748,.104,.238,.604,ivory);
        f.box(x,y+.19,-2.446,.268,.06,.016,dark);
      }
    }
    f=K.frame('車庫',9,6.9,2);
    for(i=0;i<2;i++){
      x=-2.738+i*.979;
      for(j=0;j<4-i;j++){
        f.item('輪胎');ring(x,.131+j*.262,-1.423,.323,.131,0x222e41,half);
        f.solid(x,j*.262,-1.423,.908,.262,.908);
      }
    }
    f=K.frame('車庫',9,5,2);
    [-2.875,-2.225,-1.575,1.605,2.255,2.905].forEach(function(x){
      f.furniture('交通錐',x,0,2.318,.541,.074,.541,0xff5725,.03);
      f.cyl(x,.409,2.318,.223,.67,0xff5725,0,.04);
      f.cyl(x,.46,2.318,.13,.13,ivory,0,.098);
      for(var q=0;q<3;q++) f.solid(x,.074+q*.223,2.318,.446-q*.122,.224,.446-q*.122);
    });
  };
})(window.SG);
