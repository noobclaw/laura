/* Unity scene batches and shared, metric collision data. */
(function(SG){
  'use strict';
  SG.WS=1;
  const cache=new Map();
  function decode(s,Type){
    if(s instanceof Uint8Array)return new Type(s.buffer);
    const str=atob(s),bytes=new Uint8Array(str.length);
    for(let i=0;i<str.length;i++)bytes[i]=str.charCodeAt(i);
    return new Type(bytes.buffer);
  }
  // Restore interleaved vertex attributes without a second base64/JSON pass.
  function unpack(bytes){
    const size=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength).getUint32(0,true);
    let offset=size+4;
    const p=JSON.parse(new TextDecoder().decode(bytes.subarray(4,offset)));
    for(const [key,stride] of Object.entries({xyz:12,normals:3,uv:8,tint:4,faces:4})){
      const length=key==='faces'?bytes.length-offset:p.vertices*stride;
      if(length<1||offset+length>bytes.length||length%stride)throw Error('Invalid map buffer');
      const out=new Uint8Array(length);
      for(let j=0;j<stride;j++)for(let i=j;i<length;i+=stride)out[i]=bytes[offset++];
      p[key]=out;
    }
    const f=new Uint32Array(p.faces.buffer);
    for(let i=1;i<f.length;i++)f[i]+=f[i-1];
    return p;
  }
  async function gunzipBytes(u8){
    if(typeof Blob!=='undefined'&&Blob.prototype.stream&&window.DecompressionStream){
      try{
        const stream=new Blob([u8]).stream().pipeThrough(new window.DecompressionStream('gzip'));
        return new Uint8Array(await new Response(stream).arrayBuffer());
      }catch(error){
        if(!window.__gunzipSync)throw error;
      }
    }
    return window.__gunzipSync(u8);
  }
  SG.decodePack=async function(id,pack,signal){
    const img=new Image();img.src=pack.atlas;
    const [raw]=await Promise.all([gunzipBytes(decode(pack.mesh,Uint8Array)),img.decode()]);
    const data=pack.format==='planes1'?unpack(raw):
      JSON.parse(new TextDecoder().decode(raw));
    signal?.throwIfAborted();
    data.image=img;
    return SG.unityPacks[id]=data;
  };
  SG.texturesReady=SG.decodePack('house',SG.unityPacks.house);
  // Keep the render index intact. Partition index ranges so ties,
  // faceIndex, atlas coordinates and vertex attributes keep their original meaning.
  function buildTree(g,chunks){
    const pos=g.attributes.position.array,idx=g.index.array;
    // Contiguous faces in the pack share vertices. Treat each small run as
    // one primitive for partitioning, then intersect its triangles individually.
    const run=12;
    const order=new Uint32Array(Math.ceil(idx.length/(3*run))+chunks.length);
    // Each node occupies nine entries. Internal nodes hold two positive child
    // offsets. Leaves store the negated start, exclusive stop and chunk end.
    const tree=new Float32Array(18*order.length+9);
    let count=0,used=0;
    function branch(left,right){
      used+=9;const n=used;
      for(let i=0;i<3;i++){
        tree[n+i]=Math.min(tree[left+i],tree[right+i]);
        tree[n+i+3]=Math.max(tree[left+i+3],tree[right+i+3]);
      }
      tree[n+6]=left;tree[n+7]=right;
      return n;
    }
    function leaf(lo,hi,end){
      let x0=Infinity,y0=Infinity,z0=Infinity,x1=-Infinity,y1=-Infinity,z1=-Infinity;
      for(let i=lo;i<hi;i++){
        const t=order[i],limit=Math.min(t+3*run,end);
        for(let j=t;j<limit;j++){
          const k=idx[j]*3,x=pos[k],y=pos[k+1],z=pos[k+2];
          x0=Math.min(x0,x);y0=Math.min(y0,y);z0=Math.min(z0,z);
          x1=Math.max(x1,x);y1=Math.max(y1,y);z1=Math.max(z1,z);
        }
      }
      used+=9;const n=used;
      tree[n]=x0;tree[n+1]=y0;tree[n+2]=z0;
      tree[n+3]=x1;tree[n+4]=y1;tree[n+5]=z1;
      tree[n+6]=-lo;tree[n+7]=hi;tree[n+8]=end;
      return n;
    }
    function split(lo,hi,x0,y0,z0,x1,y1,z1,end){
      if((hi-lo)*run<=48)return leaf(lo,hi,end);
      const dx=x1-x0,dy=y1-y0,dz=z1-z0;
      const axis=dx>=dy&&dx>=dz?0:dy>=dz?1:2;
      const cut=.5*(axis===0?x0+x1:axis===1?y0+y1:z0+z1);
      let mid=lo;
      for(let i=lo;i<hi;i++){
        const t=order[i];
        if(pos[idx[t]*3+axis]+pos[idx[t+1]*3+axis]+pos[idx[t+2]*3+axis]<3*cut){
          order[i]=order[mid];order[mid++]=t;
        }
      }
      if(mid===lo||mid===hi)mid=(lo+hi)>>1;
      return branch(split(lo,mid,x0,y0,z0,axis===0?cut:x1,axis===1?cut:y1,axis===2?cut:z1,end),
        split(mid,hi,axis===0?cut:x0,axis===1?cut:y0,axis===2?cut:z0,x1,y1,z1,end));
    }
    const pieces=chunks.map(([start,end,x,y,z,X,Y,Z])=>{
      const lo=count;
      for(let j=start;j<end;j+=3*run)order[count++]=j;
      return split(lo,count,x,y,z,X,Y,Z,end);
    });
    function group(lo,hi){
      if(hi-lo===1)return pieces[lo];
      let x0=Infinity,z0=Infinity,x1=-Infinity,z1=-Infinity;
      for(let i=lo;i<hi;i++){
        const n=pieces[i];
        x0=Math.min(tree[n],x0);x1=Math.max(tree[n+3],x1);
        z0=Math.min(tree[n+2],z0);z1=Math.max(tree[n+5],z1);
      }
      const x=x1-x0>z1-z0,plane=x?x0+x1:z0+z1;
      let mid=lo;
      for(let i=lo;i<hi;i++){
        const n=pieces[i];
        if((x?tree[n]+tree[n+3]:tree[n+2]+tree[n+5])<plane){pieces[i]=pieces[mid];pieces[mid++]=n;}
      }
      if(mid===lo||mid===hi)mid=(lo+hi)>>1;
      return branch(group(lo,mid),group(mid,hi));
    }
    const root=group(0,pieces.length);
    const a=new THREE.Vector3(),b=a.clone(),c=a.clone(),point=a.clone(),bary=a.clone();
    function separated(a,b,c){
      return (a>1e-10&&b>1e-10&&c>1e-10)||(a< -1e-10&&b< -1e-10&&c< -1e-10);
    }
    function trace(ray,near,far,side,visit){
      const {origin:o,direction:d}=ray;
      const ix=1/d.x,iy=1/d.y,iz=1/d.z;
      // Slab distances in ray units. Avoid 0 * Infinity for rays on box faces.
      function entry(n){
        let lo=near,hi=far;
        if(d.x){lo=Math.max(lo,((ix>0?tree[n]:tree[n+3])-o.x)*ix);hi=Math.min(hi,((ix>0?tree[n+3]:tree[n])-o.x)*ix);}
        else if(o.x<tree[n]||o.x>tree[n+3])return Infinity;
        if(d.y){lo=Math.max(lo,((iy>0?tree[n+1]:tree[n+4])-o.y)*iy);hi=Math.min(hi,((iy>0?tree[n+4]:tree[n+1])-o.y)*iy);}
        else if(o.y<tree[n+1]||o.y>tree[n+4])return Infinity;
        if(d.z){lo=Math.max(lo,((iz>0?tree[n+2]:tree[n+5])-o.z)*iz);hi=Math.min(hi,((iz>0?tree[n+5]:tree[n+2])-o.z)*iz);}
        else if(o.z<tree[n+2]||o.z>tree[n+5])return Infinity;
        return hi+1e-10>=lo?lo:Infinity;
      }
      function walk(n,t){
        if(t===Infinity||t>far+1e-10)return;
        const left=tree[n+6],right=tree[n+7];
        if(left>0){
          const l=entry(left),r=entry(right);
          if(l<r){walk(left,l);walk(right,r);}
          else {walk(right,r);walk(left,l);}
          return;
        }
        const end=tree[n+8];
        for(let i=-left;i<right;i++)for(let base=order[i],limit=Math.min(end,base+3*run);base<limit;base+=3){
          const face=base/3,h=idx[base],j=idx[base+1],k=idx[base+2];
          a.fromArray(pos,3*h);b.fromArray(pos,3*j);c.fromArray(pos,3*k);
          // Reject small triangles outside the ray on either projected axis.
          // Signed distances are homogeneous, so no division or normalization.
          const ax=a.x-o.x,bx=b.x-o.x,cx=c.x-o.x;
          const ay=a.y-o.y,by=b.y-o.y,cy=c.y-o.y;
          const az=a.z-o.z,bz=b.z-o.z,cz=c.z-o.z;
          if(separated(ax*d.z-az*d.x,bx*d.z-bz*d.x,cx*d.z-cz*d.x) ||
             separated(ay*d.x-ax*d.y,by*d.x-bx*d.y,cy*d.x-cx*d.y) ||
             separated(ay*d.z-az*d.y,by*d.z-bz*d.y,cy*d.z-cz*d.y))continue;
          const da=ax*d.x+ay*d.y+az*d.z,db=bx*d.x+by*d.y+bz*d.z,dc=cx*d.x+cy*d.y+cz*d.z;
          if(Math.max(da,db,dc)<near-1e-10||Math.min(da,db,dc)>far+1e-10)continue;
          if(side===THREE.FrontSide&&!THREE.Triangle.isFrontFacing(a,b,c,d))continue;
          if(!(side===THREE.BackSide?ray.intersectTriangle(c,b,a,true,point):
              ray.intersectTriangle(a,b,c,side===THREE.FrontSide,point)))continue;
          const distance=o.distanceTo(point);
          if(distance<near||distance>far)continue;
          THREE.Triangle.getBarycoord(point,a,b,c,bary);
          if(visit(face,distance,h,j,k,point,bary,a,b,c))far=distance;
        }
      }
      walk(root,entry(root));
    }
    return trace;
  }
  function decodeMap(id){
    if(cache.has(id))return cache.get(id);
    const p=SG.unityPacks[id],g=new THREE.BufferGeometry(),img=p.image;
    const xyz=Float32Array.from(decode(p.xyz,Int32Array),x=>x/1000);
    g.setAttribute('position',new THREE.BufferAttribute(xyz,3));
    g.setAttribute('normal',new THREE.BufferAttribute(decode(p.normals,Int8Array),3,true));
    g.setAttribute('uv',new THREE.BufferAttribute(decode(p.uv,Float32Array),2));
    const colors=decode(p.tint,Uint8Array),tile=new Float32Array(xyz.length/3),rgb=new Float32Array(xyz.length);
    const linear=Float32Array.from({length:256},(_,i)=>new THREE.Color().setRGB(i/255,0,0,THREE.SRGBColorSpace).r);
    for(let i=0;i<tile.length;i++){
      tile[i]=colors[i*4+3];
      for(let j=0;j<3;j++)rgb[3*i+j]=linear[colors[4*i+j]];
    }
    g.setAttribute('tile',new THREE.BufferAttribute(tile,1));
    g.setAttribute('color',new THREE.BufferAttribute(rgb,3));
    g.setIndex(new THREE.BufferAttribute(decode(p.faces,Uint32Array),1));
    const trace=buildTree(g,p.chunks);
    const tex=new THREE.Texture(img);tex.colorSpace=THREE.SRGBColorSpace;tex.generateMipmaps=true;
    tex.minFilter=THREE.LinearMipmapLinearFilter;tex.magFilter=THREE.LinearFilter;
    tex.anisotropy=Math.min(16,SG.post.renderer.capabilities.getMaxAnisotropy());tex.needsUpdate=true;
    const mat=SG.matteMaterial({map:tex,roughness:.75,vertexColors:true});
    const side=p.side.toFixed(1);
    mat.customProgramCacheKey=()=>side;
    // Repeat UVs inside their own atlas cell. Preserve gradients at tile seams.
    mat.onBeforeCompile=s=>{
      s.vertexShader='attribute float tile; varying vec2 cell;\n'+s.vertexShader.replace('#include <uv_vertex>',
        '#include <uv_vertex>\ncell=vec2(mod(tile,'+side+'),'+side+'-1.-floor(tile/'+side+'));');
      s.fragmentShader='varying vec2 cell;\n'+s.fragmentShader.replace('#include <map_fragment>',
        'diffuseColor *= textureGrad(map,(cell+clamp(fract(vMapUv),.001,.999))/'+side+', dFdx(vMapUv)*0.82/'+side+',dFdy(vMapUv)*0.82/'+side+');');
    };
    // RGB atlases have no cut-outs. Opaque depth testing can reject hidden fragments.
    const ctx=document.createElement('canvas').getContext('2d');
    const res=Math.floor(Math.min(1024,img.width)/p.side),rows=Math.floor(Math.min(1024,img.height)/p.side);
    ctx.canvas.width=res*p.side;ctx.canvas.height=rows*p.side;
    ctx.drawImage(img,0,0,res*p.side,rows*p.side);
    const pixels=ctx.getImageData(0,0,res*p.side,rows*p.side).data;
    ctx.canvas.width=1;
    const data={g,mat,trace,pixels,res,rows,side:p.side};
    cache.set(id,data);
    return data;
  }
  // Visual practice props stay out of the walk grid, camera solids and paint ray layer.
  function practiceRange(map,plan,fx,segWalls){
    const root=new THREE.Group();
    root.name='prepPlay';root.visible=false;fx.add(root);
    // Five rails, then the spring. Leave the nine spawn cells clear.
    const layout={
      house:[[-4.45,-9.99],[-7.08,-6.83],[-5.66,-5.95],[-7.55,-5.83],[-9.85,-5.92],[-4.79,-6.79]],
      market:[[-9.4,-12],[-7.35,-10.1],[-8.65,-9.05],[-10.55,-8.73],[-12.92,-10.55],[-8.83,-10.54]],
      street:[[-2.55,-7.15],[-1.25,-7.48],[.15,-7.15],[1.6,-7.65],[2.12,-10],[1.32,-9.3]],
      gallery:[[-1.85,6.32],[-.56,5.98],[.88,6.1],[2.37,6.05],[3.98,7.4],[2.16,8.23]],
      garden:[[-3.1,6.6],[-1.6,6.14],[0,5.99],[1.65,6.1],[3.58,6.76],[2.08,8.1]]
    }[map];
    const textures=[],materials=new Map();
    function canvas(w,h){
      const cv=document.createElement('canvas');cv.width=w;cv.height=h;
      const map=new THREE.CanvasTexture(cv);map.colorSpace=THREE.SRGBColorSpace;
      textures.push(map);return map;
    }
    function add(parent,geo,color,x,y,z){
      if(!materials.has(color))materials.set(color,new THREE.MeshBasicMaterial(
        color.isTexture?{map:color,transparent:true,side:THREE.DoubleSide}:{color}));
      const m=new THREE.Mesh(geo,materials.get(color));
      parent.add(m);m.position.set(x,y,z);return m;
    }
    const navy=0x173554,orange=0xff8b24,mint=0x30ffed;
    const faces=[0xff4060,0x237bff,orange].map((color,i)=>{
      const tex=canvas(256,256),ctx=tex.image.getContext('2d');
      for(const [j,fill] of [navy,0xffffff,color,i===1?0xffed59:0xffffff,color].entries()){
        ctx.fillStyle='#'+fill.toString(16);ctx.beginPath();
        ctx.arc(128,128,[128,120,111,83,55][j],0,Math.PI*2);ctx.fill();
      }
      ctx.textAlign='center';ctx.fillStyle='white';ctx.font='bold 62px Arial';
      ctx.fillText(i===2?'×2':'•ᴗ•',128,148);
      return {tex,color};
    });
    const foot=new THREE.CylinderGeometry(.31,.37,.12,20),stem=new THREE.CylinderGeometry(.05,.07,1,10);
    const disc=new THREE.CircleGeometry(.43,32),ear=new THREE.ConeGeometry(.166,.33,4);
    const targets=layout.slice(0,5).map(([x,z],i)=>{
      const base=new THREE.Group(),hinge=new THREE.Group(),face=faces[[0,1,2,0,1][i]];
      root.add(base);base.add(hinge);
      const yaw=Math.atan2(plan.pad[0]-x,plan.pad[1]-z);
      base.rotation.y=yaw;
      const travel=i===1||i===3?(map==='house'?.56:.24):0;
      if(travel){
        const rail=add(root,new THREE.BoxGeometry(.68+travel*2,.06,.18),mint,x,.04,z);
        rail.rotation.y=yaw;
      }
      add(base,foot,navy,0,.07,0);add(base,foot,face.color,0,.14,0).scale.set(.84,.6,.84);
      const bar=add(base,stem,mint,0,0,0);
      for(const side of [-1,1]){
        const tip=add(hinge,ear,face.color,.27*side,.82,0);
        tip.rotation.z=-side*.4;
      }
      add(hinge,disc,face.tex,0,.46,.01);
      return {x,z,base,bar,hinge,travel,yaw,center:new THREE.Vector3(),points:i===2?200:100,down:-Infinity};
    });
    const [x,z]=layout[5],pad=new THREE.Group();
    root.add(pad);pad.position.set(x,0,z);
    const drum=new THREE.CylinderGeometry(.64,.67,.12,36);
    add(pad,drum,navy,0,.06,0);
    add(pad,drum,orange,0,.18,0).scale.set(.96,1,.96);
    const ring=add(pad,new THREE.TorusGeometry(.64,.038,8,40),mint,0,.2,0);
    ring.rotation.x=Math.PI/2;
    const arrows=canvas(256,256),a=arrows.image.getContext('2d');
    a.fillStyle='#164676';a.beginPath();a.arc(128,128,128,0,7);a.fill();
    a.strokeStyle='#51fff0';a.lineWidth=24;a.lineJoin='round';
    for(const y of [63,135]){
      a.beginPath();a.moveTo(57,y+53);a.lineTo(128,y);a.lineTo(199,y+53);a.stroke();
    }
    const cap=add(pad,new THREE.CircleGeometry(.51,32),arrows,0,.245,0);
    cap.rotation.x=-Math.PI/2;pad.rotation.y=Math.atan2(plan.pad[0]-x,plan.pad[1]-z);
    const gate=plan.gates[map==='market'||map==='street'?1:0];
    const center=new THREE.Vector3((gate.x0+gate.x1)/2,1.27,(gate.z0+gate.z1)/2);
    const sign=canvas(768,448),glass=canvas(512,512),stripe=canvas(512,40);
    const pane=glass.image.getContext('2d'),beam=stripe.image.getContext('2d');
    const tint=pane.createLinearGradient(0,0,512,0);
    for(const [stop,alpha] of [[0,.92],[.06,.5],[.5,.24],[.94,.5],[1,.92]])
      tint.addColorStop(stop,'rgba(0,190,255,'+alpha+')');
    pane.fillStyle=tint;pane.fillRect(0,0,512,512);
    pane.fillStyle='#96ffff44';
    for(let i=0;i<512;i+=12)pane.fillRect(0,i,512,2);
    pane.transform(1,0,-.47,1,0,0);pane.fillStyle='#dbffff6b';
    for(const i of [85,264,625]){
      pane.fillRect(i,0,42,512);pane.fillRect(i+53,0,10,512);
    }
    beam.fillStyle='#ffb520';beam.fillRect(0,0,512,40);
    beam.fillStyle='#162945';beam.transform(1,0,-.5,1,0,0);
    for(let i=0;i<560;i+=40)beam.fillRect(i,0,19,40);
    const doors=new THREE.Group(),leaves=[],boards=[];
    doors.name='glassGates';doors.visible=false;fx.add(doors);
    const cube=new THREE.BoxGeometry(),plane=new THREE.PlaneGeometry();
    function box(parent,x,y,z,w,h,d,color){
      const mesh=add(parent,cube,color,x,y,z);
      mesh.scale.set(w,h,d);return mesh;
    }
    for(const g of map==='house'?plan.gates:[gate]){
      const frame=new THREE.Group(),leaf=new THREE.Group();
      frame.position.set((g.x0+g.x1)/2,0,(g.z0+g.z1)/2);
      const alongX=g.x1-g.x0>g.z1-g.z0;
      frame.rotation.y=alongX?(plan.pad[1]>frame.position.z?0:Math.PI):
        (plan.pad[0]>frame.position.x?Math.PI/2:-Math.PI/2);
      const w=Math.max(g.x1-g.x0,g.z1-g.z0),h=2.56;
      doors.add(frame);frame.add(leaf);leaves.push(leaf);
      for(const side of [-1,1]){
        const edge=side*w/2;
        box(frame,edge,h/2,0,.18,h,.18,navy);
        box(frame,edge-side*.075,h/2,.1,.043,h,.05,mint);
        for(const y of [.22,1.26,2.31]){
          box(frame,edge,y,.1,.22,.34,.12,0x235183);
          for(const dy of [-.07,0,.07])box(frame,edge,y+dy,.165,.134,.026,.01,0x7effff);
        }
      }
      box(frame,0,h,0,w+.21,.26,.24,navy);
      add(frame,plane,stripe,0,h,.125).scale.set(w+.1,.18,1);
      const panel=add(leaf,plane,glass,0,h/2,0);
      panel.scale.set(w-.14,h,1);panel.material.depthWrite=false;panel.renderOrder=2;
      for(const y of [.075,1.22,h-.12]){
        box(leaf,0,y,0,w-.14,.12,.09,navy);
        box(leaf,0,y,.05,w-.14,.04,.015,mint);
      }
      const board=add(leaf,plane,sign,0,center.y,.105);
      board.renderOrder=3;boards.push({board,width:Math.min(w*.81,2.85)});
    }
    doors.traverse(o=>o.layers.set(1));
    root.traverse(o=>o.layers.set(1));
    let last,language,jumped=-Infinity,opened=null;
    function display(sec,urgent){
      last=sec;language=SG.i18n.lang;
      const g=sign.image.getContext('2d'),font=getComputedStyle(document.body).fontFamily;
      g.clearRect(0,0,768,448);
      function rect(x,y,w,h,r,color){
        g.fillStyle=color;g.beginPath();g.roundRect(x,y,w,h,r);g.fill();
      }
      const glow=urgent?'#ff672d':'#37ffff',gold='#ffdc58';
      rect(0,0,768,448,80,'#102749');rect(1,1,766,432,78,'#d4ffff');
      rect(10,10,748,414,70,'#226599');rect(30,30,708,374,52,glow);
      const bg=g.createLinearGradient(0,39,0,394);
      bg.addColorStop(0,urgent?'#af3020':'#137fbe');bg.addColorStop(.36,'#083463');bg.addColorStop(1,'#074273');
      rect(39,39,690,356,45,bg);
      g.font='900 63px '+font;
      const title=SG.i18n.t('gateTitle'),x=(768-Math.min(545,g.measureText(title).width)-75)/2;
      g.strokeStyle=gold;g.lineWidth=7;
      g.beginPath();g.arc(x+26,93,15,Math.PI,2*Math.PI);g.stroke();
      g.beginPath();g.roundRect(x+3,94,46,34,6);g.stroke();
      rect(x+23,103,7,16,3,gold);
      g.fillStyle=gold;g.textAlign='left';g.fillText(title,x+75,128,545);
      g.textAlign='center';g.font='1000 200px Arial, sans-serif';
      const digits=String(Math.floor(sec/60)).padStart(2,'0')+':'+String(sec%60).padStart(2,'0');
      g.shadowBlur=25;g.shadowColor=glow;g.fillStyle=urgent?'#ff4014':'#00beff';
      g.fillText(digits,384,330,618);g.fillStyle=urgent?'#ff9942':'#efffff';
      g.fillText(digits,384,321,618);g.shadowBlur=0;
      rect(92,353,584,22,11,'#041e42');
      const ratio=Math.min(1,sec/Math.max(1,SG.RULES.round.prepSec));
      if(ratio)rect(92,353,584*ratio,22,11,glow);
      sign.needsUpdate=true;
    }
    function lift(time){
      if(opened===null)return;
      const t=Math.min(1,Math.max(0,(time-opened)/.68));
      for(const leaf of leaves)leaf.position.y=2.85*t*t*(3-2*t);
      if(t===1){doors.visible=false;opened=null;}
    }
    function update(time,player,left){
      const sec=Math.max(0,Math.ceil(left||0)),urgent=sec<=5;
      if(last!==sec||language!==SG.i18n.lang)display(sec,urgent);
      for(const {board,width} of boards){
        const w=width*(1+(urgent?.045:.014)*Math.sin(time*(urgent?10:4)));
        board.scale.set(w,w*448/768,1);
      }
      ring.scale.setScalar(1.05+.09*Math.sin(time*5));
      const age=time-jumped;
      pad.scale.y=age<.55?1-.64*Math.cos(age*18)*Math.exp(-age*6):1;
      targets.forEach((t,i)=>{
        const d=t.travel*Math.sin(time*1.9+i),h=[1.08,1.32,2.05,.91,1.22][i]+(t.travel?0:.24*Math.sin(time*2.7+i));
        t.base.position.set(t.x+d*Math.cos(t.yaw),0,t.z-d*Math.sin(t.yaw));
        t.center.copy(t.base.position);t.center.y=h;
        t.hinge.position.y=h-.46;t.bar.scale.y=h-.46;t.bar.position.y=(h-.46)/2;
        if(player)t.hinge.rotation.y=Math.atan2(player.x-t.center.x,player.z-t.center.z)-t.yaw;
        t.hinge.rotation.order='YXZ';
        const a=time-t.down;
        t.hinge.rotation.x=a<1.3?-1.57*Math.min(1,a*8):a<1.9?-1.57*Math.exp((1.3-a)*9)*Math.cos((a-1.3)*17):0;
      });
    }
    return {root,targets,pad,update,center,lift,gate,
      seal(on,opening){
        opened=opening?SG.game.simT:null;
        doors.visible=on||!!opening;
        for(const leaf of leaves)leaf.position.y=0;
        if(opening)display(0,true);
        root.visible=on;jumped=-Infinity;
        for(const t of targets)t.down=-Infinity;
        if(on)update(0,null,SG.game.state?.left);
      },
      hit(o,dir,time){
        if(!root.visible)return;
        let nearest=Infinity,best;
        const delta=new THREE.Vector3();
        for(const t of targets){
          if(time-t.down<1.3)continue;
          const c=t.center,d=delta.subVectors(c,o).dot(dir);
          if(d>0&&d<nearest&&delta.lengthSq()-d*d<.45*.45&&segWalls(o.x,o.y,o.z,c.x,c.y,c.z,true)===1){
            nearest=d;best=t;
          }
        }
        if(best)best.down=time;
        return best;
      },
      bounce(me,time){
        if(!root.visible||me.y>.25||time-jumped<.6||Math.hypot(me.x-x,me.z-z)>.65)return false;
        jumped=time;return true;
      },
      dispose(){textures.forEach(t=>t.dispose());}
    };
  }
  function energyMesh(spans,uniforms,gate){
    const xyz=[],coords=[],indices=[],height=gate?2.65:3.8;
    for(const {axis,at,a,end,y,profile} of spans){
      const line=profile||[[a,y],[end,y]];
      for(let i=0;i<line.length;i++){
        const [s,h]=line[i],base=xyz.length/3;
        function vertex(offset,up,band){
          if(axis==='x')xyz.push(at+offset,h+up,s);
          else xyz.push(s,h+up,at+offset);
          coords.push(s,up,band);
        }
        vertex(0,0,0);vertex(0,height,0);
        vertex(-.075,.025,1);vertex(.075,.025,1);
        if(i)for(const j of [base,base+2])indices.push(j-4,j-3,j,j,j-3,j+1);
      }
    }
    const geo=new THREE.BufferGeometry();
    geo.setAttribute('position',new THREE.Float32BufferAttribute(xyz,3));
    geo.setAttribute('panel',new THREE.Float32BufferAttribute(coords,3));
    geo.setIndex(indices);
    const material=new THREE.ShaderMaterial({
      transparent:true,depthWrite:false,side:THREE.DoubleSide,forceSinglePass:true,toneMapped:false,
      uniforms:{...uniforms,uHeight:{value:height},uGate:{value:gate?1:0}},
      vertexShader:`
        attribute vec3 panel;
        varying vec3 vPanel,vWorld;
        void main(){
          vPanel=panel;
          vWorld=(modelMatrix*vec4(position,1.)).xyz;
          gl_Position=projectionMatrix*viewMatrix*vec4(vWorld,1.);
        }`,
      fragmentShader:`
        uniform float uTime,uHeight,uGate;
        uniform vec3 uPlayerPos;
        varying vec3 vPanel,vWorld;
        void main(){
          // Keep the lattice in metre space, with a pixel floor for distant lines.
          vec2 p=vec2(vPanel.x,vWorld.y)/.76;
          vec2 aa=clamp(fwidth(p),vec2(.002),vec2(.18));
          vec2 grid=1.-smoothstep(vec2(.015),.024+aa,abs(fract(p+.5)-.5));
          float wire=max(grid.x,grid.y);
          float edge=min(vPanel.y,uHeight-vPanel.y);
          float rim=1.-smoothstep(.025,.055+min(.09,fwidth(edge)),edge);
          float glow=exp(-edge*5.);
          float d=length(vWorld-uPlayerPos-vec3(0.,.52,0.));
          float nearWall=1.-smoothstep(.5,5.5,d);
          float ring=abs(fract(d*.72-uTime*.65+.5)-.5);
          float pulse=nearWall*(1.-smoothstep(.008,.065,ring));
          float warning=uGate*(1.-smoothstep(.12,.15,abs(edge-.34)))*
            smoothstep(-.14,.14,sin((vPanel.x-vPanel.y)*9.-uTime*2.));
          float rail=max(rim,vPanel.z);
          vec3 color=mix(vec3(.0,.065,1.12),vec3(.0,.48,1.9),wire);
          color+=vec3(0.,.15,.38)*(glow+nearWall+uGate);
          color=mix(color,vec3(.015,1.12,2.85),max(warning,pulse));
          color=mix(color,vec3(0.,.76,1.4),rail);
          float alpha=mix(.38,.84,wire)+.12*uGate;
          alpha=mix(alpha,.72+.12*wire,nearWall);
          gl_FragColor=vec4(color,max(alpha,max(.99*rail,.9*max(warning,pulse))));
        }`
    });
    const m=new THREE.Mesh(geo,material);
    m.name=gate?'prepGate':'boundary';
    m.layers.set(1);
    m.renderOrder=gate?2:1;
    return m;
  }
  // Key, sky fill, bounced light, rim, zenith and key intensity.
  const daylight={
    house:  [0xffefd7,0xfffdf7,0xffe9d9,0xd9edff,0,1.13],
    market: [0xffedc5,0xfffbef,0xffe4cc,0xc9e6ff,0x3297f6,1.9],
    street: [0xfff7e8,0xf0fbff,0xffeadd,0xc5e7ff,0x1f91f3,1.88],
    gallery:[0xfffaf2,0xf3fbff,0xffebdf,0xc7edff,0,1.36],
    garden: [0xffeddc,0xfff8fa,0xffdae3,0xffdeed,0x479ff9,1.74]
  };
  function dome(fx,zenith){
    const sky=new THREE.Mesh(new THREE.SphereGeometry(80,24,12),new THREE.ShaderMaterial({
      side:THREE.BackSide,depthWrite:false,
      uniforms:{blue:{value:new THREE.Color(zenith)}},
      vertexShader:`varying vec3 dir;
        void main(){dir=position;gl_Position=projectionMatrix*vec4(mat3(viewMatrix)*position,1.);}`,
      fragmentShader:`varying vec3 dir;uniform vec3 blue;
        void main(){
          vec3 d=normalize(dir);
          float sun=max(0.,dot(d,normalize(vec3(-.52,.42,-.8))));
          vec3 c=mix(vec3(1.5,1.35,1.15),blue,smoothstep(-.17,.29,d.y));
          gl_FragColor=vec4(c+vec3(1.6,1.26,.85)*(pow(sun,24.)+.8*pow(sun,220.)),1.);
        }`
    }));
    sky.layers.set(1);sky.renderOrder=1;fx.add(sky);return sky;
  }
  // One non-interactive batch per map. Time comes from the existing FX clock.
  function atmosphere(fx,id,uTime){
    const g=new THREE.BufferGeometry(),p=[],colors=[];
    let object;
    if(id==='market'||id==='street'){
      const flags=id==='market',palette=[0xff385b,0xffce29,0x20dfba,0x558cff,0xff8641];
      for(let row=0;row<3;row++)for(let i=-13;i<13;i++){
        const x=i*.84,z=4-row*6+.16*x,y=(flags?4.85:6.2)+.018*x*x;
        const c=new THREE.Color(flags?palette[(i+15+row)%5]:i%2?0xff9962:0xffdc83);
        const dy=.018*((x+.84)**2-x*x);
        p.push(x,y,z,x+.84,y+dy,z+.134,x+.84,y+dy+.024,z+.134,
          x,y,z,x+.84,y+dy+.024,z+.134,x,y+.024,z);
        for(let j=0;j<6;j++)colors.push(.21,.14,.08);
        p.push(x+.08,y,z,x+.74,y+dy,z+.12,x+.4,y-(flags?.69:.39),z+.13);
        for(let j=0;j<3;j++)colors.push(c.r,c.g,c.b);
        if(!flags){
          p.push(x+.08,y,z,x+.4,y-.39,z+.13,x+.16,y-.88,z+.21);
          for(let j=0;j<3;j++)colors.push(c.r,c.g,c.b);
        }
      }
      g.setAttribute('color',new THREE.Float32BufferAttribute(colors,3));
      object=new THREE.Mesh(g,new THREE.MeshBasicMaterial({vertexColors:true,side:THREE.DoubleSide}));
    }else if(id==='gallery'){
      for(const x of [-6,0,6])for(const z of [-4,3])
        p.push(x-1,4.87,z,x+1,4.87,z,x+3,.1,z+.3,x-1,4.87,z,x+3,.1,z+.3,x,.1,z+.3);
      g.setAttribute('uv',new THREE.Float32BufferAttribute(Array(6).fill([0,1,1,1,1,0,0,1,1,0,0,0]).flat(),2));
      object=new THREE.Mesh(g,new THREE.ShaderMaterial({
        transparent:true,depthWrite:false,side:THREE.DoubleSide,forceSinglePass:true,blending:THREE.AdditiveBlending,
        vertexShader:`varying vec2 v;void main(){v=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`,
        fragmentShader:`varying vec2 v;void main(){gl_FragColor=vec4(1.,.95,.77,.115*v.y*sin(3.14159*v.x));}`
      }));
    }else{
      const petals=id==='garden';
      for(let i=0;i<(petals?480:240);i++)p.push(Math.sin(237*i)*12,(i*.837)%6,Math.cos(47*i)*10);
      object=new THREE.Points(g,new THREE.ShaderMaterial({
        transparent:true,depthWrite:false,uniforms:{uTime,petals:{value:petals}},
        vertexShader:`uniform float uTime;uniform bool petals;varying float seed;
          void main(){
            vec3 v=position;seed=v.x+uTime;
            v.x+=sin(seed*.6)*(petals?.7:.14);
            v.y=mod(v.y+uTime*(petals?-.52:.05),petals?6.:3.3);
            gl_Position=projectionMatrix*modelViewMatrix*vec4(v,1.);
            gl_PointSize=clamp((petals?75.:12.)/gl_Position.w,1.,18.);
          }`,
        fragmentShader:`uniform bool petals;varying float seed;
          void main(){
            vec2 p=gl_PointCoord-.5;
            if(petals)p.y=p.y*1.8+p.x*sin(seed);
            float a=1.-smoothstep(.26,.5,length(p));
            gl_FragColor=petals?vec4(1.7,.41,.62,a*.86):vec4(1.6,1.2,.7,a*.38);
          }`
      }));
    }
    g.setAttribute('position',new THREE.Float32BufferAttribute(p,3));
    object.layers.set(1);object.name='atmosphere';fx.add(object);return object;
  }
  SG.buildRoom=function(scene,opt){
    const map=SG.maps.includes(opt?.map)?opt.map:'house',plan=SG.layouts[map];
    const {bounds}=plan,platforms=plan.blocks.slice(),knock=[],inv={},invRoom={},exhibits=[];
    let roundSeed=0,layoutVersion=0;
    const room=new THREE.Group(),batched=new THREE.Group(),dyn=new THREE.Group(),fx=new THREE.Group(),overhead=new THREE.Group();
    scene.add(room);room.add(batched,dyn,fx);batched.add(overhead);
    if(!SG.post.flatLight.parent)scene.add(SG.post.flatLight);
    const [key,sky,bounce,rim,zenith,strength]=daylight[map];
    const horizon=zenith&&dome(fx,zenith);
    const haze=zenith?new THREE.FogExp2(0xfff6ea,.008):null;
    scene.background=new THREE.Color(0xfff6e9);
    const data=decodeMap(map),{g,mat,trace,pixels,res,rows,side}=data;
    const mesh=new THREE.Mesh(g,mat);mesh.castShadow=mesh.receiveShadow=true;batched.add(mesh);
    // Single-sided ceilings let the architectural overview see through the roof.
    if(map==='house'||map==='gallery'){
      for(const [x,z,w,d,y] of map==='gallery'?[[0,0,26,22,4.9]]:[[-8.5,0,9,22,3.35],[8.5,0,9,22,3.35],[0,6.5,8,9,3.35],[0,-4.5,8,13,4.9]]){
        const ceiling=new THREE.Mesh(new THREE.PlaneGeometry(w,d),SG.matteMaterial({color:0xfff5db}));
        ceiling.rotation.x=Math.PI/2;
        ceiling.position.set(x,y,z);overhead.add(ceiling);
      }
    }
    const K={deck:platforms.filter(p=>p.kind==='deck'),stairs:platforms.filter(p=>p.kind==='stair'),
      route:plan.route,spots:plan.spots.map(([x,z,y])=>[x,z,Math.atan2(-x,-z),null,y]),
      displays:plan.hide.slice(0,12).map(([x,z,y])=>['street',x,y,z,Math.atan2(-x,-z),['sit','tuck','prone','pawsup','leanBack','stand']]),
      doors:[],lights:[],triggers:[]};
    for(const name of plan.fbx)inv[name]=1;
    const glow=new THREE.MeshBasicMaterial();
    const uniforms={uTime:{value:0},uPlayerPos:{value:new THREE.Vector3(0,-100,0)}};
    const decor=atmosphere(fx,map,uniforms.uTime);
    const boundary=energyMesh(plan.boundary,uniforms,false);
    boundary.visible=plan.boundary.length>0;
    const prepPlay=practiceRange(map,plan,fx,segWalls);
    const gate=energyMesh(plan.gates.filter(p=>map!=='house'&&p!==prepPlay.gate).map(p=>{
      const axis=p.x1-p.x0<p.z1-p.z0?'x':'z',along=axis==='x'?'z':'x';
      return {axis,at:(p[axis+'0']+p[axis+'1'])/2,a:p[along+'0'],end:p[along+'1'],y:plan.pad[2]};
    }),uniforms,true);
    gate.visible=false;
    fx.add(boundary,gate);
    function update(time,player,left){
      if(closed)prepPlay.update(time,player,left);else prepPlay.lift(time);
      uniforms.uTime.value=time;
      if(player)uniforms.uPlayerPos.value.copy(player);
      else uniforms.uPlayerPos.value.set(0,-100,0);
    }
    let closed=false;
    function seal(on,opening=false){
      if(closed===on)return;
      closed=on;layoutVersion++;sun.shadow.needsUpdate=true;
      gate.visible=on;prepPlay.seal(on,opening);
      for(const p of plan.gates){
        if(on)platforms.push(p);
        else platforms.splice(platforms.indexOf(p),1);
      }
    }
    const ray=new THREE.Ray(),rgb=new THREE.Color();
    const {color,uv,tile,normal}=g.attributes;
    const identity=new THREE.Matrix4();
    // Only the untransformed batch uses the fast path. Three still visits
    // the separate, one-sided ceiling and all dynamic objects normally.
    mesh.raycast=function(rc,hits){
      if(!rc.layers.test(this.layers))return;
      if(!this.matrixWorld.equals(identity)||this.material!==mat||g.drawRange.start||g.drawRange.count!==Infinity)
        return THREE.Mesh.prototype.raycast.call(this,rc,hits);
      const start=hits.length;
      // Match the direction normalization in Three's world-to-local ray transform.
      ray.copy(rc.ray).applyMatrix4(identity);
      trace(ray,rc.near,rc.far,mat.side,(faceIndex,distance,h,j,k,p,bary,a,b,c)=>{
        const n=THREE.Triangle.getInterpolatedAttribute(normal,h,j,k,bary,new THREE.Vector3());
        if(n.dot(ray.direction)>0)n.negate();
        hits.push({distance,point:p.clone(),object:this,faceIndex,barycoord:bary.clone(),normal:n,
          uv:THREE.Triangle.getInterpolatedAttribute(uv,h,j,k,bary,new THREE.Vector2()),
          face:{a:h,b:j,c:k,normal:THREE.Triangle.getNormal(a,b,c,new THREE.Vector3()),materialIndex:0}});
      });
      // Raycaster sorts by distance stably. Restore native order at shared edges.
      if(hits.length-start>1)hits.push(...hits.splice(start).sort((a,b)=>a.faceIndex-b.faceIndex));
    };
    const propRay=new THREE.Raycaster();
    function background(origin,dir,nearby){
      ray.set(origin,dir);
      if(Math.abs(dir.lengthSq()-1)>1e-10)ray.direction.normalize();
      rgb.setHex(0x98d9ff);
      let best=Infinity,first=Infinity;
      trace(ray,0,nearby?10:Infinity,THREE.FrontSide,(face,d,h,j,k,p,bary)=>{
        if(d===best&&face>=first)return false;
        const u=uv.getX(h)*bary.x+uv.getX(j)*bary.y+uv.getX(k)*bary.z;
        const v=uv.getY(h)*bary.x+uv.getY(j)*bary.y+uv.getY(k)*bary.z;
        const t=tile.getX(h),x=t%side*res+Math.floor((u-Math.floor(u))*res),
          y=(Math.floor(t/side)+1)*rows-1-Math.floor((v-Math.floor(v))*rows),o=4*(x+y*side*res);
        if(pixels[o+3]<92)return false;
        best=d;first=face;
        rgb.setRGB(pixels[o]/255,pixels[o+1]/255,pixels[o+2]/255,THREE.SRGBColorSpace);
        const tint=THREE.Triangle.getInterpolatedAttribute(color,h,j,k,bary,new THREE.Vector3());
        rgb.r*=tint.x;rgb.g*=tint.y;rgb.b*=tint.z;
        return true;
      });
      if(nearby){
        propRay.set(origin,ray.direction);propRay.far=Math.min(6,best);
        const prop=propRay.intersectObject(dynProps,true)[0];
        if(prop){best=prop.distance;rgb.copy(prop.object.material.color);}
        nearby.distance=best;
        if(!Number.isFinite(best))return null;
      }
      return rgb.convertLinearToSRGB().toArray().map(x=>Math.round(x*255));
    }
    var sun=new THREE.DirectionalLight(key,strength), hemi=new THREE.HemisphereLight(sky,bounce,1.74);
    var fill=new THREE.DirectionalLight(rim,.31);
    sun.position.set(-26,41,22); fill.position.set(2,3,-5);
    sun.castShadow=true; sun.shadow.autoUpdate=false;sun.shadow.needsUpdate=true;
    function shadowQuality(low){
      const size=low?1024:2048;
      if(sun.shadow.mapSize.x===size)return;
      sun.shadow.map?.dispose();sun.shadow.map=null;
      sun.shadow.mapSize.set(size,size);sun.shadow.needsUpdate=true;
    }
    shadowQuality(opt?.low);
    // Project the playable volume into light space, including the roof line.
    sun.updateMatrixWorld();sun.shadow.updateMatrices(sun);
    const cam=sun.shadow.camera,box=new THREE.Box3();
    const height=Math.max(4.9,...platforms.filter(p=>!p.wall).map(p=>p.y1));
    for(const x of [bounds.x0,bounds.x1])for(const z of [bounds.z0,bounds.z1])
      for(const y of [0,height])box.expandByPoint(new THREE.Vector3(x,y,z).applyMatrix4(cam.matrixWorldInverse));
    Object.assign(cam,{left:box.min.x-.25,right:box.max.x+.25,top:box.max.y+.25,bottom:box.min.y-.25,near:1,far:105});
    sun.shadow.radius=1.8; sun.shadow.camera.updateProjectionMatrix(); sun.shadow.normalBias=0.015; sun.shadow.bias=-0.00025;
    K.lights.push(sun,hemi,fill);
    K.lights.forEach(function (l) { l.layers.set(1); room.add(l); });
    function setNight(on) {
      K.night?.(on);sun.shadow.needsUpdate=true;
      scene.background.setHex(on?0x182339:0xfff6e9);scene.fog=on?null:haze;
      if(horizon)horizon.visible=!on;
      decor.visible=!on;
      sun.intensity=on?.56:strength; sun.color.setHex(on?0x93aaff:key);
      hemi.intensity=on?.42:zenith?1.28:1.62; fill.intensity=on?.12:.31;
      scene.environmentIntensity=on?0.09:.21; glow.color.setHex(on?0x637795:0xfff4d3);
    }
    setNight(false);
    function base(){return 0;}
    const dynProps=new THREE.Group();
    dyn.add(dynProps);
    let props=[];
    function propMesh(p){
      const {r,h,kind,rgb}=p,group=new THREE.Group();
      const color=new THREE.Color().setRGB(...rgb.map(v=>v/255),THREE.SRGBColorSpace);
      const mat=SG.matteMaterial({color,roughness:p.rough});
      if(kind==='balloon'||kind==='urn')mat.specularIntensity=.56;
      function part(geo,y,sx=1,sy=1,sz=sx){
        const mesh=new THREE.Mesh(geo,mat);
        mesh.scale.set(sx,sy,sz);mesh.position.y=y;
        mesh.castShadow=mesh.receiveShadow=true;
        group.add(mesh);
        return mesh;
      }
      function round(y,w,b){return part(new THREE.SphereGeometry(1,20,14),h*y,r*w,h*b);}
      function band(y,a,b,t){return part(new THREE.CylinderGeometry(r*a,r*b,h*t,24),h*y);}
      function rim(y,w,t){part(new THREE.TorusGeometry(r*w,r*t,6,24),h*y).rotation.x=Math.PI/2;}
      if(kind==='balloon'){
        round(.53,1,.47);band(.055,.07,.22,.11);rim(.075,.11,.05);
      }else if(kind==='gift'){
        const box=(w,b,d,y)=>{
          const g=new THREE.BoxGeometry(w,b,d,6,6,6),a=g.attributes.position;
          const v=new THREE.Vector3(),q=v.clone(),limit=new THREE.Vector3(w,b,d).multiplyScalar(.5).addScalar(-.032);
          for(let i=0;i<a.count;i++){
            v.fromBufferAttribute(a,i);q.copy(v);
            q.clamp(limit.clone().negate(),limit);v.sub(q).setLength(.032).add(q);a.setXYZ(i,v.x,v.y,v.z);
          }
          g.computeVertexNormals();part(g,y);
        };
        box(r*1.88,h*.8,r*1.88,h*.4);box(r*2,h*.19,r*2,h*.89);
        box(.093,h,r*2.035,h*.5);box(r*2.035,h,.093,h*.5);
      }else if(kind==='urn'){
        const points=[[0,0],[.62,0],[.69,.06],[.99,.38],[1,.55],[.88,.68],[.5,.82],[.5,.96],[.39,.96],[.38,.8],[0,.68]];
        part(new THREE.LatheGeometry(points.map(([u,v])=>new THREE.Vector2(u*r,v*h)),28),0);
        rim(.95,.53,.09);rim(.68,.88,.045);
      }else if(kind==='melon'){
        const fruit=round(.445,1,.445),a=fruit.geometry.attributes.position;
        for(let i=0;i<a.count;i++){
          const x=a.getX(i),z=a.getZ(i),s=.95+.05*Math.cos(10*Math.atan2(z,x));
          a.setXYZ(i,x*s,a.getY(i),z*s);
        }
        fruit.geometry.computeVertexNormals();band(.91,.08,.16,.18).rotation.z=.3;
      }else if(kind==='cone'){
        band(.06,1,1,.12);band(.56,.14,.81,.88);rim(.5,.52,.055);rim(.65,.41,.055);
      }else{
        const stool=kind==='stool';
        band(.42,stool?.63:.98,stool?.77:.92,.84);
        round(.813,1,.187);rim(.8,.96,.04);rim(.08,stool?.75:.91,.035);
      }
      group.position.set(p.x,p.y,p.z);group.rotation.y=p.yaw;
      dynProps.add(group);
    }
    function randomizeProps(seed){
      const materials=new Set();
      dynProps.traverse(o=>{if(o.isMesh){o.geometry.dispose();materials.add(o.material);}});
      materials.forEach(m=>m.dispose());dynProps.clear();
      for(let i=platforms.length-1;i>=0;i--)if(platforms[i].dynamicProp)platforms.splice(i,1);
      props=SG.randomClusters(map,seed);
      for(const p of props){propMesh(p);platforms.push(p.block);}
      dynProps.updateMatrixWorld(true);
      layoutVersion++;sun.shadow.needsUpdate=true;
    }

    function groundAt(x, z, y, rad) { // highest surface under the footprint that is not above y
      var g = base(x, z); rad = rad || 0;
      for (var i = 0; i < platforms.length; i++) { var p = platforms[i]; if (x > p.x0 - rad && x < p.x1 + rad && z > p.z0 - rad && z < p.z1 + rad && !p.wall && !p.noTop && p.y1 <= y + 0.001 && p.y1 > g) g = p.y1; }
      return g;
    }
    /* would a body of radius rad standing at height y collide? returns the blocking platform, or true for the outer bounds */
    function blocked(x, z, y, rad, step, height) {
      if (x < bounds.x0 + rad || x > bounds.x1 - rad || z < bounds.z0 + rad || z > bounds.z1 - rad) return true;
      if (base(x, z) > y + step) return true;
      for (var i = 0; i < platforms.length; i++) { var p = platforms[i]; if (!SG.bodyOverlap(p,y,height||.3,step)) continue; if (x > p.x0 - rad && x < p.x1 + rad && z > p.z0 - rad && z < p.z1 + rad) return p; }
      return false;
    }
    /* first wall between two points (third-person camera): returns 0..1 along a->b */
    function segWalls(ax, ay, az, bx, by, bz, all, pad, includeDeck) { // all: every solid (walls, ceilings, furniture) for the camera boom
      pad = pad || 0; var best = 1, dx = bx - ax, dy = by - ay, dz = bz - az;
      for (var i = 0; i < platforms.length; i++) {
        var p = platforms[i]; if (!all && !p.wall && !p.structure && !(includeDeck && K.deck.includes(p))) continue;
        var t0 = 0, t1 = best, lo, hi, a, d, k, t;
        for (k = 0; k < 3; k++) {
          a = k === 0 ? ax : k === 1 ? ay : az; d = k === 0 ? dx : k === 1 ? dy : dz; lo = k === 0 ? p.x0 : k === 1 ? p.y0 : p.z0; hi = k === 0 ? p.x1 : k === 1 ? p.y1 : p.z1;
          lo -= pad; hi += pad;
          if (Math.abs(d) < 1e-9) { if (a < lo || a > hi) { t0 = 2; break; } } else { var ta = (lo - a) / d, tb = (hi - a) / d; if (ta > tb) { t = ta; ta = tb; tb = t; } if (ta > t0) t0 = ta; if (tb < t1) t1 = tb; if (t0 > t1) { t0 = 2; break; } }
        }
        if (t0 <= 1 && t0 < best) best = t0;
      }
      return best;
    }

    /* ---- small rigid-body sim for the knockable props and the tennis balls ----
       bodies are discs with a height: they collide with each other and with the room, rest on each other (stacks),
       upright ones rock about their base edge and topple past the critical angle, lying cylinders roll across their axis. */
    var GRAV = 9.8, _ax = new THREE.Vector3(), _q = new THREE.Quaternion(), _q2 = new THREE.Quaternion();
    knock.forEach(initBody);
    function initBody(k) {
      k.ball = k.shape === 'ball'; k.h = k.h || (k.ball ? k.r * 2 : k.shape === 'block' ? 0.075 : k.shape === 'roly' ? 0.2 : Math.max(0.07, k.r * 2.4));
      k.hw = k.shape === 'block' ? 0.0375 : k.r * 0.8; k.m = k.m || Math.max(0.03, k.r * k.r * k.h * 900);
      k.th = 0; k.tw = 0; k.dir = 0; k.lying = false; k.sleep = true; k.q0 = k.g.quaternion.clone(); k.cool = 0;
      if (k.ball) k.y -= 0; return k;
    }
    function bodyBase(k) { return k.ball ? k.y - k.r : k.y; }
    function wake(k) { k.sleep = false; k.still = 0; }
    function tip(k, nx, nz, sp) { // horizontal impulse at mid height -> rocking
      if (k.ball || k.lying) return;
      if (Math.abs(k.th) < 0.05) k.dir = Math.atan2(nx, nz);
      var along = Math.cos(k.dir) * nz + Math.sin(k.dir) * nx;
      k.tw += along * sp * (k.shape === 'roly' ? 9 : 2.2 / Math.max(0.05, k.h)) * 0.35;
    }
    function addBall(mesh, x, y, z, vx, vy, vz) { var k = initBody({ g: mesh, type: '網球', x: x, y: y, z: z, vx: vx, vy: vy, vz: vz, r: 0.035, shape: 'ball', m: 0.25, home: [x, y, z], shot: true }); wake(k); knock.push(k); return k; }
    function kick(x, y, z, dx, dz, sp) { for (var i = 0; i < knock.length; i++) { var k = knock[i]; if (Math.abs(k.x - x) < k.r + 0.12 && Math.abs(k.z - z) < k.r + 0.12 && Math.abs(bodyBase(k) + k.h / 2 - y) < k.h / 2 + 0.15) { wake(k); k.vx += dx * sp; k.vz += dz * sp; k.vy += 0.8; tip(k, dx, dz, sp); } } }
    function resetProps(seed) { // new round
      for (var i = knock.length - 1; i >= 0; i--) { var k = knock[i]; if (k.shot) { knock.splice(i, 1); continue; } k.x = k.home[0]; k.y = k.home[1]; k.z = k.home[2]; k.vx = k.vy = k.vz = 0; k.th = k.tw = 0; k.lying = false; k.sleep = true; k.g.quaternion.copy(k.q0); k.g.position.set(k.x, k.y, k.z); }
      randomizeProps(seed == null ? ++roundSeed : seed);
    }
    function stepProps(dt, bumpers, onBump) {
      var n = knock.length, i, j, k, o;
      for (i = 0; i < n; i++) {
        k = knock[i]; if (k.cool > 0) k.cool -= dt;
        // critters, vacuum
        for (j = 0; j < bumpers.length; j++) {
          var c = bumpers[j], dx = k.x - c.x, dz = k.z - c.z, d = Math.hypot(dx, dz), rr = c.r + k.r;
          if (d < rr && bodyBase(k) < c.y + 0.4 && bodyBase(k) + k.h > c.y - 0.02) {
            var nx = d > 1e-4 ? dx / d : 1, nz = d > 1e-4 ? dz / d : 0, push = Math.max(c.speed, 0.5);
            k.x = c.x + nx * rr; k.z = c.z + nz * rr; wake(k);
            if (k.ball || k.lying) { k.vx = nx * push * 1.25; k.vz = nz * push * 1.25; } else { k.vx += nx * push * 0.5; k.vz += nz * push * 0.5; tip(k, nx, nz, push); }
            if (onBump && k.cool <= 0) { onBump(k); k.cool = 0.4; }
          }
        }
      }
      // body against body
      for (i = 0; i < n; i++) {
        k = knock[i];
        for (j = i + 1; j < n; j++) {
          o = knock[j]; if (k.sleep && o.sleep) continue;
          var ex = o.x - k.x, ez = o.z - k.z, rs = k.r + o.r; if (Math.abs(ex) > rs || Math.abs(ez) > rs) continue;
          var dd = Math.hypot(ex, ez); if (dd >= rs) continue;
          var kb = bodyBase(k), ob = bodyBase(o);
          if (ob >= kb + k.h - 0.012 || kb >= ob + o.h - 0.012) continue; // one rests on the other: handled as support
          var ux = dd > 1e-4 ? ex / dd : 1, uz = dd > 1e-4 ? ez / dd : 0, im = 1 / k.m, om = 1 / o.m, pen = rs - dd;
          k.x -= ux * pen * im / (im + om); k.z -= uz * pen * im / (im + om); o.x += ux * pen * om / (im + om); o.z += uz * pen * om / (im + om);
          var vn = (o.vx - k.vx) * ux + (o.vz - k.vz) * uz;
          if (vn < 0) { var J = -(1.5) * vn / (im + om); k.vx -= J * im * ux; k.vz -= J * im * uz; o.vx += J * om * ux; o.vz += J * om * uz; tip(k, -ux, -uz, J * im); tip(o, ux, uz, J * om); if (onBump && -vn > 0.5 && k.cool <= 0) { onBump(k, false, o); k.cool = 0.25; } }
          wake(k); wake(o);
        }
      }
      for (i = 0; i < n; i++) {
        k = knock[i]; if (k.sleep) continue;
        var base = bodyBase(k), g = groundAt(k.x, k.z, base + 0.03, 0);
        for (j = 0; j < n; j++) { // resting on another prop
          o = knock[j]; if (o === k) continue; var top = bodyBase(o) + (o.lying ? o.hw * 2 : o.h);
          if (top > g && top <= base + 0.03 && Math.hypot(o.x - k.x, o.z - k.z) < (k.hw + o.hw) * 0.9) g = top;
        }
        if (base > g + 0.002 || k.vy > 0) {
          k.vy -= GRAV * dt; k.y += k.vy * dt;
          if (bodyBase(k) <= g && k.vy <= 0) { k.y += g - bodyBase(k); if (k.vy < -1.0) { if (onBump) onBump(k, true); k.vy = -k.vy * (k.ball ? 0.5 : 0.25); if (!k.ball && !k.lying) k.tw += (k.vx * Math.sin(k.dir) + k.vz * Math.cos(k.dir)) * 2 + 0.8; } else k.vy = 0; }
        } else { k.y += g - base; k.vy = 0; }
        var sp = Math.hypot(k.vx, k.vz);
        if (sp > 1e-3) {
          var hx = k.x + k.vx * dt, hz = k.z + k.vz * dt, bb = bodyBase(k);
          if (blocked(hx, k.z, bb, k.r * 0.8, 0.02, k.h)) { k.vx *= -0.45; hx = k.x; if (onBump && sp > 1.5 && k.cool <= 0) { onBump(k, true); k.cool = 0.2; } }
          if (blocked(k.x, hz, bb, k.r * 0.8, 0.02, k.h)) { k.vz *= -0.45; hz = k.z; if (onBump && sp > 1.5 && k.cool <= 0) { onBump(k, true); k.cool = 0.2; } }
          k.x = hx; k.z = hz;
          var grounded = bodyBase(k) <= g + 0.004;
          if (k.ball) { if (grounded) { var f = Math.exp(-dt * 0.9); k.vx *= f; k.vz *= f; } _ax.set(k.vz, 0, -k.vx).normalize(); k.g.rotateOnWorldAxis(_ax, sp * dt / k.r); }
          else if (k.lying && k.shape !== 'block') { // rolls across its axis, scrapes along it
            var axx = Math.cos(k.dir), axz = -Math.sin(k.dir), al = k.vx * axx + k.vz * axz, acx = k.vx - al * axx, acz = k.vz - al * axz, fa = Math.exp(-dt * 6), fr = Math.exp(-dt * 1.1);
            if (grounded) { k.vx = acx * fr + al * fa * axx; k.vz = acz * fr + al * fa * axz; } k.roll = (k.roll || 0) + (acx * Math.sin(k.dir) + acz * Math.cos(k.dir)) * dt / k.hw;
          } else if (grounded) { var fs = Math.exp(-dt * 5); k.vx *= fs; k.vz *= fs; }
        }
        // rocking / toppling about the base edge
        if (!k.ball && !k.lying) {
          if (k.shape === 'roly') { k.tw += (-k.th * 55 - k.tw * 1.6) * dt; k.th += k.tw * dt; }
          else {
            var thc = Math.atan2(k.hw, k.h / 2), R = Math.hypot(k.hw, k.h / 2), sgn = k.th >= 0 ? 1 : -1, a = Math.abs(k.th);
            k.tw += (a < thc ? -sgn * (0.75 * GRAV / R) * Math.sin(thc - a) * (a > 0.002 ? 1 : 0) : sgn * (0.75 * GRAV / R) * Math.sin(a - thc)) * dt;
            var prev = k.th; k.th += k.tw * dt;
            if (prev * k.th < 0 || (Math.abs(k.th) < 0.004 && Math.abs(k.tw) < 0.5)) { k.tw *= -0.35; k.th = 0; if (Math.abs(k.tw) < 0.25) k.tw = 0; else if (onBump && k.cool <= 0) { onBump(k, true); k.cool = 0.15; } } // base slaps back down
            if (Math.abs(k.th) >= Math.PI / 2) { k.th = sgn * Math.PI / 2; k.tw = 0; k.lying = true; k.vx += Math.sin(k.dir) * sgn * 0.5; k.vz += Math.cos(k.dir) * sgn * 0.5; if (onBump) onBump(k, true); }
          }
        }
        if(k.g.castShadow)sun.shadow.needsUpdate=true;
        // pose the mesh
        if (!k.ball) {
          _ax.set(Math.cos(k.dir), 0, -Math.sin(k.dir)); _q.setFromAxisAngle(_ax, k.th); k.g.quaternion.copy(_q).multiply(k.q0);
          if (k.lying && k.roll) { _ax.set(Math.sin(k.dir), 0, Math.cos(k.dir)); _q2.setFromAxisAngle(_ax, k.roll * 0); }
        }
        var lift = k.ball ? 0 : (k.shape === 'roly' ? 0 : Math.sin(Math.min(Math.abs(k.th), Math.PI / 2)) * k.hw);
        k.g.position.set(k.x - (k.ball ? 0 : Math.sin(k.dir) * Math.sin(k.th) * 0), k.y + lift, k.z);
        // wake what sits on top of a moving body; fall asleep when still
        var moving = sp > 0.02 || Math.abs(k.vy) > 0.02 || Math.abs(k.tw) > 0.02 || (!k.lying && Math.abs(k.th) > 0.002);
        if (moving) { k.still = 0; for (j = 0; j < n; j++) { o = knock[j]; if (o.sleep && Math.abs(o.x - k.x) < k.r + o.r + 0.03 && Math.abs(o.z - k.z) < k.r + o.r + 0.03 && bodyBase(o) > base - 0.02 && bodyBase(o) < base + k.h + 0.3) wake(o); } }
        else { k.still = (k.still || 0) + dt; if (k.still > 0.6) { k.sleep = true; k.vx = k.vz = k.vy = 0; } }
      }
    }

    const stats={types:plan.fbx.length,items:plan.meshes,staticMeshes:plan.meshes,batches:1,tris:g.index.count/3,moving:0,knockables:0};
    const result={get props(){return props;},dynProps,plan,map,seal,prepPlay,background,displays:K.displays,get sealed(){return closed;},
      dispose(){
        seal(false);prepPlay.dispose();scene.remove(room);
        room.traverse(o=>{if(o!==mesh){o.geometry?.dispose();o.material?.dispose();o.shadow?.dispose();}});
        glow.dispose();
      },
      get layoutVersion(){return layoutVersion;},
      ceilingAt:(x,z)=>map==='house'?(Math.abs(x)<4&&z<2?4.9:3.35):plan.ceiling,
      stairs:K.stairs, deck:K.deck, exhibits:exhibits,
      group:room, batched:batched, dyn:dyn, fx:fx, overhead:overhead, platforms:platforms, bounds:bounds,
      inventory:inv, inventoryByRoom:invRoom, stats:stats, knock:knock, vac:{x:0,z:0,top:-1,active:false},
      groundAt:groundAt, blocked:blocked, base:base, stepProps:stepProps, addBall:addBall, kick:kick,
      resetProps:resetProps, randomizeProps:randomizeProps, segWalls:segWalls,
      segStructure:function(ax,ay,az,bx,by,bz,pad){return segWalls(ax,ay,az,bx,by,bz,false,pad,true);},
      segSolid:function(ax,ay,az,bx,by,bz,pad){return segWalls(ax,ay,az,bx,by,bz,true,pad);},
      triggers:K.triggers, stepTriggers:function(){}, update, route:K.route, doors:K.doors,
      lights:K.lights, sun:sun, sunLight:sun, shadowQuality, setNight:setNight, spots:K.spots, WS:SG.WS
    };
    result.raw=Object.assign({},result); // metric map and game coordinates coincide
    return result;
  };
})(window.SG);
