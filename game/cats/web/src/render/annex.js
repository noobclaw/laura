/* Room furnishings. Coordinates run left to right when looking at the feature wall. */
(function (SG) {
  'use strict';
  SG.buildAnnex = function (K) {
    var ivory=0xfff1cf, walnut=0x814933, oak=0xd79351, ink=0x26394a, mint=0x42b8a0;
    var coral=0xf45754, gold=0xffbd35, blue=0x427bea, rose=0xee86a6, purple=0xa180ce;
    var colors=[coral,gold,mint,blue,rose,purple], half=Math.PI/2;
    var f,b,c,o,unit;
    function use(frame) { f=frame; b=f.box; c=f.cyl; o=f.orb; unit=f.furniture; }
    function print(x,y,z,w,h,i) {
      f.item('畫框');
      b(x,y,z,w,h,0.06,walnut,0.022);
      b(x,y+0.04,z+0.033,w-0.08,h-0.08,0.015,ivory);
      b(x,y+0.095,z+0.048,w-0.19,h-0.19,0.012,SG.swatch('print',['#87cdda','#ffb4a0','#87c1af'][i],['#ee6250','#9354a4','#309ca2'][i]));
    }
    function bottle(x,y,z,m,scale) {
      f.item('彩瓶');
      f.solid(x,y,z,.204*scale,.26*scale,.204*scale);
      f.solid(x,y+.26*scale,z,.094*scale,.11*scale,.094*scale);
      var p=[[0,0],[0.095,0],[0.1,0.22],[0.052,0.27],[0.04,0.32],[0.04,0.36],[0,0.36]];
      f.add(SG.geo.lathe(p).scale(scale,scale,scale),m,x,y,z,0,0,true);
      c(x,y+0.34*scale,z,0.046*scale,0.06*scale,ivory);
      c(x,y+0.14*scale,z,0.102*scale,0.085*scale,ivory);
    }
    function shelf(x,z,w,toys) {
      f.item(toys?'玩具架':'書架'); f.solid(x,0,z,w,1.88,0.46);
      b(x,0,z-0.19,w,1.88,0.06,toys?rose:walnut);
      [-1,1].forEach(function(s){b(x+s*(w/2-0.04),0,z,0.08,1.88,0.46,toys?ivory:oak,0.02);});
      for(var j=0;j<5;j++) {
        var y=j*0.45; b(x,y,z,w,0.08,0.46,toys?ivory:oak,0.018);
        if(j===4) break;
        for(var i=0;i<(toys?3:8);i++) {
          var u=x+(i-(toys?1:3.5))*(w-0.19)/(toys?3:8), m=colors[(i+2*j)%6];
          if (toys) {
            if((i+j)%2) o(u,y+0.204,z+0.06,0.123,0.123,0.123,m);
            else b(u,y+0.08,z+0.06,0.24,0.25,0.24,m,0.035);
          } else {
            var h=0.25+((7*i+3*j)%5)*0.022;
            b(u,y+0.08,z+0.028,0.111,h,0.302,m,0.008);
            b(u,y+0.13,z+0.181,0.095,0.018,0.008,ivory);
          }
        }
      }
    }
    function bench(x,z,w,m) {
      unit('矮櫃',x,0,z,w,0.68,0.49,m,0.034);
      b(x,0.68,z,w+0.04,0.06,0.52,oak,0.023);
      for(var j=-1;j<=1;j++) {
        b(x+j*w/3,0.09,z+0.246,w/3-0.028,0.54,0.035,ivory,0.015);
        o(x+j*w/3,0.45,z+0.27,0.033,0.033,0.033,walnut);
      }
      f.solid(x,0.68,z,w,0.06,0.49);
    }
    function plant(x,y,z) {
      f.item('盆栽'); c(x,y+0.127,z,0.127,0.254,0xe5724a,0,0.18);
      c(x,y+0.248,z,0.19,0.055,ivory);
      for(var i=-2;i<=2;i++) o(x+i*0.09,y+0.46-Math.abs(i)*0.038,z+i%2*0.06,0.076,0.256,0.068,i%2?0x348556:0x66b063,-i*0.47);
    }
    function table(label,x,z,w,d,y,m){
      unit(label,x,y,z,w,.094,d,m,.045);
      [-1,1].forEach(function(a){[-1,1].forEach(function(s){
        unit('桌腳',x+a*(w/2-.1),0,z+s*(d/2-.1),.104,y,.104,walnut,.026);
      });});
    }
    function vase(x,y,z,m,k){
      f.item('彩釉花瓶');
      var p=[[0,0],[.16,0],[.18,.056],[.265,.35],[.245,.54],[.12,.77],[.1,.98],[.145,1.02],[.142,1.065],[.092,1.055],[.088,.92]];
      f.add(SG.geo.latheS(p,32).scale(k,k,k),m,x,y,z,0,0,true);
      c(x,y+.38*k,z,.271*k,.078*k,ivory);
      c(x,y+.48*k,z,.261*k,.024*k,gold);
      f.solid(x,y,z,.54*k,.635*k,.54*k);f.solid(x,y+.635*k,z,.32*k,.435*k,.32*k);
    }
    // Bake from the same painted-skin rig, so a player can complete the row.
    function statue(x,z,pose,color){
      var cat=new SG.Critter(SG.CATS.mochi,{bare:true});
      cat.setPose(pose);cat.settle();
      var g=cat.skin.geometry.clone();
      g.attributes.position.array.set(cat.PV);
      g.translate(0,cat.pivot.position.y,0).scale(cat.scale,cat.scale,cat.scale);
      g.computeVertexNormals();g.computeBoundingBox();
      f.item('波普貓雕塑');f.add(g,color,x,.21,z,0,0,K.vinyl);
      // Separate horizontal slices leave the spaces beside raised arms open.
      var p=g.attributes.position, height=g.boundingBox.max.y;
      for(var y=0;y<height;y+=.19){
        var box=new THREE.Box3(), pt=new THREE.Vector3();
        for(var k=0;k<p.count;k++){
          pt.fromBufferAttribute(p,k);
          if(pt.y>=y-.014 && pt.y<=y+.204) box.expandByPoint(pt);
        }
        if(!box.isEmpty()){
          var mid=box.getCenter(pt), size=box.getSize(new THREE.Vector3());
          f.solid(x+mid.x,.21+y,z+mid.z,size.x,Math.min(.19,height-y),size.z);
        }
      }
      cat.dispose();
    }
    use(K.frame('客廳',0,-6.9));
    var poses=['akimbo','pawsup',null,'bothUp','facepalm'];
    var glaze=[0x02b6a7,0xf64d60,0xffb41d,0x5070ed,0xcb65c5];
    var i,j,x,y;
    for(i=0;i<5;i++){
      x=(i-2)*1.03;
      // Scalloped niches with a two-tone enamel plinth.
      f.item('展台');
      b(x,0,-3,.99,1.91,.078,ivory);
      c(x,1.91,-2.997,.495,.078,ivory,half);
      b(x,.14,-2.954,.89,1.77,.022,glaze[i]);
      c(x,1.91,-2.951,.445,.022,glaze[i],half);
      c(x,1.86,-2.925,.216,.024,ivory,half);
      b(x,1.765,-2.903,.19,.19,.026,glaze[i],.012,Math.PI/4);
      f.solid(x,0,-2.975,.99,2.405,.154);
      c(x,.075,-2.39,.445,.15,glaze[i]);
      c(x,.158,-2.39,.459,.028,ink);
      c(x,.191,-2.39,.465,.038,ivory);
      f.solid(x,0,-2.39,.93,.21,.93);
      if(poses[i])statue(x,-2.39,poses[i],glaze[i]);
    }
    b(0,0,-1.32,4.9,.012,2.5,SG.swatch('rug','#c45458','#ffdb8e'),.005);
    // Face the sofa into the display, leaving the cross-door axis open.
    use(K.frame('客廳',-.95,-6.9,1));
    unit('沙發',1.88,0,-2.83,2.02,.45,.91,0x188581,.127);
    unit('靠背',1.88,.38,-3.15,2.04,.71,.31,0x188581,.138);
    [-1,1].forEach(function(s){
      unit('扶手',1.88+s*.91,.32,-2.78,.25,.4,.83,0x249b93,.112);
      f.solid(1.88+s*.394,.45,-2.71,.78,.109,.65);
      f.solid(1.88+s*.56,.559,-2.89,.46,.464,.19);
      b(1.88+s*.394,.405,-2.71,.78,.154,.65,0x42bdac,.072);
      b(1.88+s*.56,.56,-2.89,.42,.44,.19,s<0?gold:coral,.09,-.16*s);
      o(1.88+s*.56,.78,-2.795,.037,.037,.017,ivory);
    });
    use(K.frame('客廳',0,-6.9));
    table('茶几',-1.44,-1.24,1.53,.75,.63,oak);
    f.slot(-1.12,.724,-1.25,blue);bottle(-1.92,.724,-1.25,mint,.78);
    vase(2.97,0,-2.42,purple,1.22);vase(2.78,0,-1.66,mint,.91);vase(2.15,0,-1.31,coral,1.05);
    for(i=0;i<3;i++){
      x=2.19+i*.38;y=[1.79,2.085,1.78][i];
      f.item('氣球');o(x,y,-1.88,.19,.246,.19,colors[i]);
      c(x,y/2,-1.88,.005,y,ivory);f.solid(x,y-.25,-1.88,.38,.5,.38);
    }
    f.item('落地燈');c(3.044,.85,-1.088,.038,1.7,walnut);
    c(3.044,.045,-1.088,.21,.09,walnut);c(3.044,1.59,-1.088,.29,.39,gold,0,.164);
    f.solid(3.044,0,-1.088,.42,.09,.42);f.solid(3.044,0,-1.088,.076,1.4,.076);f.solid(3.044,1.395,-1.088,.58,.39,.58);
    use(K.frame('客廳',0,-5,2));
    shelf(1.88,-2.7,1.5,false);bench(-1.99,-2.68,1.86,walnut);print(-1.99,1,-2.9,1.55,1.12,0);
    f.item('衣帽架');c(2.96,.86,-2.48,.05,1.72,oak);c(2.96,.052,-2.48,.25,.104,walnut);
    b(2.96,1.27,-2.48,.68,.083,.09,walnut,.04);
    f.solid(2.96,0,-2.48,.5,.105,.5);f.solid(2.96,0,-2.48,.1,1.72,.1);f.solid(2.96,1.27,-2.48,.68,.083,.09);

    use(K.frame('玩具房',9,-6.9));
    b(0,0,-1.69,5.85,.015,2.65,SG.swatch('rug','#b991dd','#fff1ba'),.007);
    for(i=0;i<6;i++)f.add(new THREE.TorusGeometry(1.21-i*.129,.069,12,64,Math.PI),colors[i],0,1.31,-2.978);
    [-1,1].forEach(function(s){
      for(var j=-1;j<=1;j++)o(s*1.02+j*.267,1.38,-2.905,.31,j?.16:.255,.086,ivory);
      for(j=0;j<5;j++)b(s*(1.64+j*.28),1.66+(j%3)*.305,-2.967,.144,.144,.066,colors[j],.02,Math.PI/4);
    });
    f.solid(0,1.14,-2.93,3.2,1.46,.22);
    use(K.frame('玩具房',9,-7.27,0,.82));
    function plush(x,type,m){
      var z=-2.335, peng=type===2,bunny=type===1;
      f.item(['泰迪熊','白兔','企鵝'][type]);
      o(x,.434,z,.343,.415,.303,m);
      o(x,.877,z,.394,.343,.328,m);
      o(x,.405,z+.19,.257,.323,.142,bunny?0xffcfda:ivory);
      [-1,1].forEach(function(s){
        if(!peng){
          var ex=x+s*(bunny?.19:.282);
          o(ex,1.14,z,bunny?.094:.143,bunny?.317:.143,.095,m,-s*.17);
          o(ex,1.15,z+.048,bunny?.058:.092,bunny?.25:.09,.061,0xff9ba5,-s*.17);
        }else o(x+s*.102,.87,z+.205,.177,.237,.131,ivory);
        o(x+s*.157,.914,z+.306,.035,.046,.036,ink);
        o(x+s*.157-.009,.933,z+.333,.011,.014,.012,ivory);
        o(x+s*.24,.844,z+.259,.049,.023,.019,rose);
        o(x+s*.203,.135,z+.196,.163,.128,.193,peng?gold:m);
        o(x+s*.36,.511,z,.121,.216,.144,m,s*.51);
        o(x+s*.075,.614,z+.29,.089,.061,.074,coral,s*.23);
      });
      o(x,.616,z+.345,.054,.058,.042,gold);
      if(!peng)o(x,.812,z+.313,.129,.086,.063,ivory);
      o(x,.833,z+.359,peng?.113:.046,peng?.052:.032,.047,peng?gold:walnut);
      f.solid(x,0,z+.04,.72,1.21,.72);
      f.solid(x,.3,z,1,.44,.29);
      if(!peng) f.solid(x,1.21,z,bunny?.62:.84,bunny?.25:.073,.19);
    }
    plush(-2.2,0,0xcf8755);plush(-.94,1,0xfff8ee);plush(.96,2,0x2a4466);
    x=2.22;var z=-2.35;
    unit('積木機器人',x,.22,z,.599,.522,.42,blue,.075);
    unit('機器人頭',x,.762,z,.79,.51,.47,mint,.086);
    b(x,.851,z+.229,.63,.291,.064,ink,.029);
    [-1,1].forEach(function(s){
      unit('積木腳',x+s*.166,0,z,.261,.23,.46,coral,.06);
      unit('方臂',x+s*.39,.32,z,.181,.372,.31,gold,.041);
      o(x+s*.143,1.013,z+.264,.045,.069,.026,ivory);
      c(x+s*.172,.493,z+.208,.057,.035,rose,half);
    });
    c(x,1.338,z,.024,.14,ink);o(x,1.457,z,.077,.077,.077,coral);f.solid(x,1.27,z,.154,.264,.154);
    // Front bars stop short of the middle. The mattress and rails are separate supports.
    use(K.frame('玩具房',9,-5,2));
    unit('嬰兒床',2.064,0,-2.29,2.17,.23,1.23,0xffd99e,.066);
    unit('床墊',2.064,.23,-2.29,2.08,.116,1.16,rose,.05);
    unit('床頭',2.064,.32,-2.854,2.16,.61,.102,ivory,.032);
    [-1,1].forEach(function(s){
      unit('側欄',2.064+s*1.04,.23,-2.29,.09,.74,1.24,ivory,.024);
      for(var k=0;k<3;k++)unit('護欄',2.064+s*(.584+k*.194),.34,-1.707,.054,.592,.067,ivory,.023);
      unit('扶欄',2.064+s*.78,.9,-1.707,.594,.088,.106,ivory,.035);
    });
    use(K.frame('玩具房',9,-6.9));
    for(i=0;i<3;i++)for(j=0;j<3-i;j++)unit('彩色積木',-2.947+i*.408,j*.391,-1.34,.39,.391,.39,colors[i*2+j],.045);
    for(i=0;i<5;i++)c(2.83,.087+i*.174,-1.375,.35-i*.05,.174,colors[4-i]);
    f.solid(2.83,0,-1.375,.7,.87,.7);
    f.slot(-1.33,.015,-1.19,gold);f.slot(.56,.015,-1.19,coral);
    use(K.frame('玩具房',9,-5));
    unit('球池',2.11,0,2.31,2.04,.283,1.24,blue,.111);
    for(i=0;i<8;i++)for(j=0;j<4;j++){
      x=1.27+i*.24;z=1.962+j*.238;
      o(x,.308,z,.126,.126,.126,colors[(i+3*j)%6]);
    }
    f.solid(2.11,.283,2.31,1.96,.151,.98);
    unit('池邊',2.11,.253,1.752,2.03,.185,.17,gold,.075);

    use(K.frame('玄關',-9,5,2));
    // Matching carry-ons flank the lobby entrance, clear of the line-up.
    [-2.91,-2.1,-1.29,1.29,2.1,2.91].forEach(function(x,i){
      var y=.94+.075*(i%3);
      unit('旅行箱',x,0,2.674,.68,y,.46,colors[i],.108);
      [-1,1].forEach(function(side){
        b(x+side*.19,.025,2.674,.053,y-.05,.468,ivory,.017);
        c(x+side*.115,y+.098,2.674,.016,.196,ink);
      });
      b(x-.05,.53,2.434,.16,.112,.026,ivory,.016,.16);
      b(x,y+.171,2.674,.284,.05,.056,ink,.023);
      f.solid(x,y,2.674,.284,.221,.056);
    });
    use(K.frame('玄關',-9,6.9,2));
    bench(-1.63,-2.73,2.31,0x34688d); plant(-2.37,0.74,-2.74);
    f.slot(-1.42,0.74,-2.69,coral); print(-1.55,1.04,-2.99,1.35,1,1);
    unit('長凳',0.94,0,-2.65,1.84,0.42,0.62,oak,0.065);
    b(0.94,0.42,-2.65,1.86,0.11,0.62,gold,0.05);
    f.item('衣帽架'); c(2.6,0.91,-2.49,0.049,1.82,walnut);
    c(2.6,0.06,-2.49,0.34,0.12,walnut); f.solid(2.6,0,-2.49,0.46,1.92,0.46);
    [-1,1].forEach(function(s){b(2.6+0.17*s,1.18,-2.49,0.06,0.5,0.06,walnut,0.024,-s*0.77);});
    c(2.6,1.81,-2.49,0.29,0.045,coral); c(2.6,1.91,-2.49,0.18,0.2,coral);

    use(K.frame('廚房',-9,-6.9));
    unit('冰箱',-2.61,0,-2.55,1.08,2.18,0.88,0x66bec0,0.105);
    b(-2.61,1.32,-2.105,1,0.024,0.016,ink);
    [0.63,1.62].forEach(function(y){b(-2.26,y,-2.07,0.052,0.32,0.077,ivory,0.021);});
    unit('流理台',0.6,0,-2.65,4.92,0.91,0.79,0x308579,0.055);
    f.solid(.6,.91,-2.65,5,.054,.86);
    f.solid(.62,.964,-2.62,.6,.35,.6);
    b(0.6,0.88,-2.65,5,0.084,0.86,ivory,0.024);
    for(i=0;i<6;i++) {
      x=-1.43+i*0.81;
      b(x,0.1,-2.24,0.77,0.71,0.04,mint,0.02);
      unit('吊櫃',x,1.67,-2.83,0.79,0.72,0.48,ivory,0.025);
      [0.69,1.78].forEach(function(y,j){b(x,y,j?-2.58:-2.2,0.22,0.038,0.036,walnut,0.012);});
    }
    b(-0.89,0.965,-2.61,1.16,0.015,0.54,ink);
    f.add(new THREE.TorusGeometry(0.16,0.026,8,24,Math.PI),ink,-0.9,1.05,-2.91);
    for(i=0;i<4;i++) bottle(1.64+i*0.31,0.968,-2.62,colors[i],0.83+i*0.1);
    c(0.62,1.11,-2.62,0.28,0.29,coral); c(0.62,1.28,-2.62,0.3,0.055,ivory);
    o(0.62,1.34,-2.62,0.065,0.05,0.065,ink);
    use(K.frame('廚房',-9,-5));
    table('餐桌',-2.235,2.24,1.96,1.01,.795,oak);
    use(K.frame('廚房',-9,-6.65));
    unit('中島',.39,0,-1.29,2.51,.96,.62,0x22665f,.038);
    unit('吧台',.39,.96,-1.29,2.79,.09,.81,ivory,.037);
    for(i=0;i<3;i++){
      x=-.46+i*.86;
      f.item('高腳凳');
      c(x,.04,-.673,.223,.08,ink);c(x,.37,-.673,.05,.66,ink);
      c(x,.737,-.673,.256,.117,colors[i]);
      f.solid(x,0,-.673,.446,.08,.446); f.solid(x,.08,-.673,.1,.601,.1); f.solid(x,.678,-.673,.512,.118,.512);
    }
    use(K.frame('廚房',-9,-5));
    for(i=0;i<3;i++){
      x=1.27+i*.808;
      f.item('調味罐');
      c(x,.48,2.5,.342,.96,colors[i+2]);
      c(x,1.018,2.5,.37,.116,ivory);o(x,1.115,2.5,.09,.08,.09,walnut);
      c(x,.559,2.5,.347,.18,ivory);
      b(x,.482,2.147,.144,.146,.032,colors[i+2],.012,Math.PI/4);
      f.solid(x,0,2.5,.716,1.076,.716);f.solid(x,1.076,2.5,.18,.119,.18);
    }
    for(i=0;i<2;i++) {
      x=-2.79+i*0.86;
      unit('餐椅',x,0,1.376,0.53,0.49,0.47,coral,0.045);
      f.solid(x,.49,1.17,.52,.37,.078);
      f.solid(x,.889,2.03,.436,.176,.436);
      b(x,0.48,1.17,0.52,0.38,0.078,coral,0.028);
      c(x,0.977,2.03,0.107,0.176,colors[i],0,0.218);
    }
    use(K.frame('廚房',-9,-6.9));
    f.slot(0.04,0.964,-2.62,gold);
    // Four painted panels, two flat animal standees, three low display tables per side.
    function cutout(x,m){
      f.item('動物立牌');
      var path=new THREE.Shape();
      path.moveTo(-.24,0);path.lineTo(-.25,.56);path.lineTo(-.45,.87);path.lineTo(-.39,.96);
      path.lineTo(-.17,.78);path.lineTo(-.306,1.02);path.lineTo(-.254,1.351);
      path.lineTo(-.088,1.216);path.lineTo(.106,1.216);path.lineTo(.275,1.366);
      path.lineTo(.317,.98);path.lineTo(.19,.78);path.lineTo(.44,.63);path.lineTo(.41,.512);
      path.lineTo(.23,.571);path.lineTo(.23,0);path.closePath();
      f.add(new THREE.ExtrudeGeometry(path,{depth:.045,bevelThickness:.012,bevelSize:.012,bevelSegments:2}),m,x,.043,.18);
      b(x,0,.18,.73,.05,.351,ink,.016);
      [-1,1].forEach(function(s){o(x+s*.121,1.062,.245,.038,.059,.012,ink);});
      b(x,.68,.24,.44,.063,.025,gold);
      f.solid(x,0,.18,.73,.05,.351);f.solid(x,.05,.21,.51,.49,.077);
      f.solid(x,.54,.21,.92,.407,.077);f.solid(x,.947,.21,.65,.48,.077);
    }
    [-1,1].forEach(function(s){
      use(K.frame('畫廊',0,-1.81*s,s===1?0:2));
      var art=['beacon','desert','dairy','pop'];
      [-11.5,-6.5,-2.5,2.5,6.5,11.5].forEach(function(x,i){
        if(s===1 && Math.abs(x)<8) return; // north wall belongs to the mezzanine
        var theme=art[(i+(s===1?0:2))%4];
        f.item('壁畫');
        b(x,.17,.035,1.862,2.311,.07,ink,.024);
        b(x,.215,.079,1.78,2.22,.02,SG.swatch(theme,'#ffdb97','#136081'));
        f.solid(x,.17,.045,1.862,2.311,.09);
        if(i%2===0){
          unit('展示櫃',x,0,.274,1.5,.43,.364,0x348884,.035);
          vase(x-.4,.43,.273,colors[i],.666);f.slot(x+.32,.43,.274,colors[i+1]);
        }
      });
      use(K.frame('畫廊',0,-1.81*s,s===1?0:2,.73));
      if(s<0) cutout(4.5/.73,rose);
    });
  };
})(window.SG);
