import {translator} from '../examples/strings.js';
import { playFrameFor,viewTransform,worldToScreen,screenToWorld } from '../src/view.js';
import { resolvePose } from '../src/poses.js';
import { roomFrame } from '../src/room-frame.js';
import React, { Suspense, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { Canvas, useFrame, useThree } from '@react-three/fiber';
import { OrthographicCamera } from '@react-three/drei/core/OrthographicCamera.js';
import { RoundedBox } from '@react-three/drei/core/RoundedBox.js';
import { Line } from '@react-three/drei/core/Line.js';
import { Physics, RigidBody, CuboidCollider, BallCollider, CylinderCollider } from '@react-three/rapier';
import { Texture, SRGBColorSpace, Vector2, Vector4, Matrix4, MeshBasicMaterial, DataTexture, RGBAFormat, AdditiveBlending, NoToneMapping, PCFShadowMap, LinearFilter, MirroredRepeatWrapping, ClampToEdgeWrapping } from 'three';
import { EffectComposer, RenderPass, EffectPass, BloomEffect } from 'postprocessing';
import { BatchedRenderer, ParticleSystem, ConstantValue, IntervalValue, ConstantColor, SphereEmitter, RenderMode } from 'three.quarks';

// Lighter rendering for weak WebViews (TapTap H5 build sets <html data-tier="lite">): no bloom, no shadows, lower
// resolution, and the home toy box drawn at 30 fps. Gameplay and art are unchanged.
const lite = () => document.documentElement.dataset.tier === 'lite';
const motionAllowed = () => !lite() && localStorage.getItem('sorting-motion') !== 'off' && !matchMedia('(prefers-reduced-motion: reduce)').matches;
const recoveryWords=()=>{const t=translator(document.documentElement.lang);return [t('frameHaltedTitle'),t('reload')];};
function GraphicsRecovery({ bridge }) {
  useEffect(() => { bridge.host.dataset.graphics = 'lost'; return () => { delete bridge.host.dataset.graphics; }; }, [bridge]);
  const words = recoveryWords();
  return <div className="graphics-recovery" role="alert"><p>{words[0]}</p><button type="button" onClick={() => location.reload()}>{words[1]}</button></div>;
}
class GraphicsGuard extends React.Component {
  state = { failed: false };
  static getDerivedStateFromError() { return { failed: true }; }
  render() { return this.state.failed ? <GraphicsRecovery bridge={this.props.bridge} /> : this.props.children; }
}
function sparkTexture() {
  const pixels = new Uint8Array(32 * 32 * 4);
  for (let y = 0; y < 32; y++) for (let x = 0; x < 32; x++) {
    const dx=Math.abs(x-15.5)/16,dy=Math.abs(y-15.5)/16;
    const d = Math.min(Math.hypot(dx,dy),Math.pow(dx,.55)+Math.pow(dy,.55)), i = (y * 32 + x) * 4;
    pixels[i] = pixels[i + 1] = pixels[i + 2] = 255;
    const ray=Math.max(0,1-Math.min(dx*8+dy,dy*8+dx));
    pixels[i + 3] = Math.round(Math.min(1,Math.max(0,1-d)**3+ray*.55)*255);
  }
  const texture = new DataTexture(pixels, 32, 32, RGBAFormat); texture.needsUpdate = true;
  return texture;
}
function Pipeline({ bridge }) {
  const { gl, scene, camera, size } = useThree();
  const composer = useMemo(() => {
    // The board has no post effects: render directly at the native drawing-buffer resolution.
    if(bridge.board||lite())return null;
    const value = new EffectComposer(gl, { multisampling: 0 });
    value.addPass(new RenderPass(scene, camera));
    if(!bridge.board)value.addPass(new EffectPass(camera, new BloomEffect({ intensity: .12, luminanceThreshold: .92, luminanceSmoothing: .18, mipmapBlur: false })));
    return value;
  }, [gl, scene, camera]);
  useEffect(() => { composer?.setSize(size.width, size.height); }, [composer, size]);
  useEffect(() => () => composer?.dispose(), [composer]);
  const measurements = useRef({ seconds: 0, frames: 0, time: performance.now() });
  useFrame((_, dt) => {
    if (document.hidden || bridge.host.dataset.graphics === 'lost') return;
    gl.info.reset();if(composer)composer.render(Math.min(dt,.05));else gl.render(scene,camera);
    const meter = measurements.current;
    meter.seconds += dt; meter.frames++;
    if (meter.seconds >= 1) {
      bridge.metrics = { fps: Math.round(meter.frames / meter.seconds), calls: gl.info.render.calls,
        textures: gl.info.memory.textures, geometries: gl.info.memory.geometries,
        pixelRatio: gl.getPixelRatio(), buffer: [gl.domElement.width,gl.domElement.height], postBuffer: composer?[composer.inputBuffer.width,composer.inputBuffer.height]:null,
        pipeline:composer?'postprocessing':'native-direct',
        particles: bridge.particleCount ?? 0, bodies: bridge.bodies ?? 0 };
      bridge.host.dataset.renderStats = JSON.stringify(bridge.metrics);
      meter.frames = 0; meter.seconds = 0;
    }
  }, 1);
  return null;
}
function Sparks({ bridge, unit = 1 }) {
  const { scene } = useThree();
  const resource = useMemo(() => ({ renderer: new BatchedRenderer(), texture: sparkTexture(), effects: [] }), []);
  useEffect(() => {
    scene.add(resource.renderer);
    return () => {
      resource.effects.forEach(({ system, material }) => { resource.renderer.deleteSystem(system); system.dispose(); material.dispose(); });
      resource.renderer.batches.forEach(batch => { batch.geometry?.dispose(); batch.material?.dispose(); });
      resource.texture.dispose(); scene.remove(resource.renderer);
    };
  }, [scene, resource]);
  useFrame((_, delta) => {
    if (document.hidden) return;
    const dt = Math.min(delta, .05), queue = bridge.sparks.splice(0);
    if (motionAllowed()) for (const event of queue.slice(-4)) {
      if (resource.effects.length >= 10) break;
      const count = event.large ? 24 : 9;
      const material = new MeshBasicMaterial({ map: resource.texture, transparent: true, depthWrite: false, blending: AdditiveBlending, toneMapped: false });
      const system = new ParticleSystem({ duration: .1, looping: false, autoDestroy: false,
        startLife: new IntervalValue(.28, .65), startSpeed: new IntervalValue(65 * unit, 150 * unit),
        startSize: new IntervalValue(9 * unit, 23 * unit), startColor: new ConstantColor(new Vector4(1, .76, .22, 1)),
        emissionOverTime: new ConstantValue(0), emissionBursts: [{ time: 0, count: new ConstantValue(count), cycle: 1, interval: .01, probability: 1 }],
        shape: new SphereEmitter({ radius: 5 * unit }), material, renderMode: RenderMode.BillBoard, worldSpace: true,
      });
      system.emitter.position.set(event.x, event.y, 20 * unit);
      scene.add(system.emitter); resource.renderer.addSystem(system); system.play();
      resource.effects.push({ system, material, age: 0, count });bridge.host.dataset.effectsCreated=String(Number(bridge.host.dataset.effectsCreated??0)+1);
    }
    resource.renderer.update(dt);
    resource.effects = resource.effects.filter(effect => {
      effect.age += dt;
      if (effect.age < .9) return true;
      resource.renderer.deleteSystem(effect.system); scene.remove(effect.system.emitter); effect.system.dispose(); effect.material.dispose();
      return false;
    });
    bridge.host.dataset.activeEffects=String(resource.effects.length);
    bridge.particleCount = resource.effects.reduce((sum, effect) => sum + effect.count, 0);
  });
  return null;
}
// Cool only the lower floor region. Furniture, sprites and hit geometry retain
// their original colors and coordinates; floor continuation uses the same grade.
function quietFloorShader(shader) {
  shader.fragmentShader=shader.fragmentShader.replace('#include <map_fragment>', `
    #include <map_fragment>
    float floorMask = 1.0 - smoothstep(0.58, 0.78, vMapUv.y);
    float floorLuma = dot(diffuseColor.rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 quietWood = mix(diffuseColor.rgb, vec3(floorLuma), 0.68);
    quietWood *= vec3(0.91, 0.98, 1.08);
    diffuseColor.rgb = mix(diffuseColor.rgb, quietWood, floorMask);
  `);
}
const floorMaterialProps={onBeforeCompile:quietFloorShader,customProgramCacheKey:()=> 'quiet-floor-v1'};
function softShadowMaterial(texture) {
  return {customProgramCacheKey:()=> 'soft-silhouette-v1',onBeforeCompile:shader=>{
    const image=texture.image;
    // Keep the softness visible at gameplay scale when a 768px source is shown
    // at only 46-64 CSS pixels; a fixed three source texels becomes too sharp.
    shader.uniforms.shadowStep={value:new Vector2(Math.max(3/(image.width||1),.016),Math.max(3/(image.height||1),.016))};
    shader.fragmentShader='uniform vec2 shadowStep;\n'+shader.fragmentShader;
    shader.fragmentShader=shader.fragmentShader.replace('#include <map_fragment>',`
      vec2 p=vMapUv; vec2 d=shadowStep;
      float a=texture2D(map,p).a*4.0;
      a+=2.0*(texture2D(map,p+vec2(d.x,0.0)).a+texture2D(map,p-vec2(d.x,0.0)).a+texture2D(map,p+vec2(0.0,d.y)).a+texture2D(map,p-vec2(0.0,d.y)).a);
      a+=texture2D(map,p+d).a+texture2D(map,p-d).a+texture2D(map,p+vec2(d.x,-d.y)).a+texture2D(map,p+vec2(-d.x,d.y)).a;
      diffuseColor.a*=a/16.0;
    `);
  }};
}
function PicturePlane({ texture, extent, position = [0, 0, 0], stretch = [1, 1], heading = 0, order = 0, quietFloor = false, softShadow = false, tint = 'white', opacity = 1 }) {
  return <mesh position={position} rotation={[0, 0, heading * Math.PI / 180]} scale={[stretch[0], stretch[1], 1]} renderOrder={order}>
    <planeGeometry args={extent} />
    <meshBasicMaterial map={texture} color={tint} opacity={opacity} transparent depthWrite={false} toneMapped={false} {...(softShadow?softShadowMaterial(texture):quietFloor?floorMaterialProps:{})} />
  </mesh>;
}
function ContactShadows({payload,ids}) {
  const mesh=useRef();
  const texture=useMemo(()=>{
    const pixels=new Uint8Array(64*64*4);
    for(let y=0;y<64;y++)for(let x=0;x<64;x++){
      const radius=Math.hypot((x-31.5)/31.5,(y-31.5)/31.5),i=(y*64+x)*4;
      pixels[i]=53;pixels[i+1]=43;pixels[i+2]=31;pixels[i+3]=Math.round(Math.max(0,1-radius)**1.7*96);
    }
    const map=new DataTexture(pixels,64,64,RGBAFormat);map.needsUpdate=true;return map;
  },[]);
  useEffect(()=>()=>texture.dispose(),[texture]);
  useLayoutEffect(()=>{
    if(!mesh.current)return;
    ids.forEach((id,index)=>{
      const raw=payload.stage.specimens[id],token=resolvePose(raw,payload.forms[raw.form],id),extent=payload.forms[token.form].extent;
      const matrix=new Matrix4().makeRotationZ(token.heading*Math.PI/180);
      const scale=new Matrix4().makeScale(extent[0]*Math.abs(token.stretch[0])*.92,extent[1]*Math.abs(token.stretch[1])*.73,1);
      matrix.multiply(scale);matrix.setPosition(token.at[0]+3,token.at[1]-7,-.5);
      mesh.current.setMatrixAt(index,matrix);
    });
    mesh.current.count=ids.length;mesh.current.instanceMatrix.needsUpdate=true;
  },[ids,payload]);
  return <instancedMesh ref={mesh} args={[null,null,payload.stage.specimens.length]} renderOrder={-.5} frustumCulled={false}>
    <planeGeometry args={[1,1]}/><meshBasicMaterial map={texture} transparent depthWrite={false} toneMapped={false}/>
  </instancedMesh>;
}
function RoomBackdrop({ texture, extent: [width, height], quietFloor = true, floorTop, floorBoundary }) {
  const room = useRef();
  useFrame(({ camera, size }) => {
    if (!room.current) return;
    if(!quietFloor && Number.isFinite(floorTop) && floorBoundary>0){
      const pose=roomFrame({extent:[width,height],center:[camera.position.x,camera.position.y],viewExtent:[size.width/camera.zoom,size.height/camera.zoom],floorTop,floorBoundary,clearance:12/camera.zoom});
      room.current.scale.set(...pose.scale);room.current.position.set(...pose.at);return;
    }
    // Fit a single room across the visible width. Repeating the entire room
    // duplicates furniture; only FloorContinuation may tile its empty floor band.
    const visibleRight = Math.abs(camera.position.x) + size.width / (2 * camera.zoom);
    const top = Math.max(height / 2, camera.position.y + size.height / (2 * camera.zoom));
    const extraHeight = top - height / 2;
    room.current.scale.set(Math.max(1, visibleRight * 2 / width), 1 + extraHeight / height, 1);
    // The approved room art reserves a shallow furnishing band. Lift that band
    // above the highest allowed sprite edge; move floor continuation with it.
    room.current.position.y = extraHeight / 2 + (quietFloor ? 0 : height * .08);
  });
  return <group ref={room}>
    <FloorContinuation texture={texture} extent={[width, height]} quietFloor={quietFloor} />
    <PicturePlane texture={texture} extent={[width, height]} position={[0, 0, -2]} order={-1} quietFloor={quietFloor} />
  </group>;
}
function FloorContinuation({ texture, extent: [width, height], quietFloor = true }) {
  // Extend only the lowest floor band of the room image. The room and specimens
  // retain their shared world coordinates, including during camera zoom/pan.
  const strips = useMemo(() => [0, 1].map(direction => {
    const tile = texture.clone();
    tile.wrapS = MirroredRepeatWrapping;
    tile.repeat.set(7, direction ? .04 : -.04);
    tile.offset.set(-3, direction ? 0 : .04);
    tile.needsUpdate = true;
    return tile;
  }), [texture]);
  useEffect(() => () => strips.forEach(tile => tile.dispose()), [strips]);
  const planes = useRef();
  useFrame(({ camera, size }) => {
    if (!planes.current) return;
    const halfView=size.height/(2*camera.zoom),halfStrip=height*.02;
    // Culling must use the same parent transform as drawing (including the room lift).
    planes.current.updateWorldMatrix(true,false);
    const world=planes.current.matrixWorld.elements,offset=world[13],scale=world[5];
    const bottom=(camera.position.y-halfView-offset)/scale,top=(camera.position.y+halfView-offset)/scale;
    for(const mesh of planes.current.children)mesh.visible=mesh.position.y+halfStrip>=bottom&&mesh.position.y-halfStrip<=top;
  });
  return <group ref={planes}>{Array.from({ length: 64 }, (_, index) => <PicturePlane key={index}
    texture={strips[index % 2]} extent={[width * 7, height * .04]}
    position={[0, -height / 2 - (index + .5) * height * .04, -3]} order={-2} quietFloor={quietFloor} />)}</group>;
}
// A gentle directional wash gives the quiet floor tonal depth without adding
// grain or obscuring collectible colors. Baked art and this wash remain 2.5D.
function RoomLightWash(){
  const plane=useRef();
  const texture=useMemo(()=>{
    const pixels=new Uint8Array(64*128*4);
    for(let y=0;y<128;y++)for(let x=0;x<64;x++){
      const u=x/63,v=y/127,warm=Math.exp(-((u-.16)**2*3+(v-.85)**2*2));
      const shade=(u*.65+(1-v)*.35)**1.7,at=(y*64+x)*4;
      pixels[at]=Math.round(244*warm+53*(1-warm));
      pixels[at+1]=Math.round(224*warm+79*(1-warm));
      pixels[at+2]=Math.round(180*warm+88*(1-warm));
      pixels[at+3]=Math.round(warm*18+shade*13);
    }
    const map=new DataTexture(pixels,64,128,RGBAFormat);map.colorSpace=SRGBColorSpace;map.magFilter=LinearFilter;map.minFilter=LinearFilter;map.needsUpdate=true;return map;
  },[]);
  useEffect(()=>()=>texture.dispose(),[texture]);
  useFrame(({camera,size})=>{if(!plane.current)return;plane.current.position.set(camera.position.x,camera.position.y,-1.9);plane.current.scale.set(size.width/camera.zoom,size.height/camera.zoom,1);});
  return <mesh ref={plane} renderOrder={-.75} frustumCulled={false}><planeGeometry args={[1,1]}/><meshBasicMaterial map={texture} transparent depthWrite={false} toneMapped={false}/></mesh>;
}
function HintOutline({ token, form, order, focused }) {
  const light = useRef();
  const points = useMemo(() => [...form.outline, form.outline[0]].map(([x,y]) => [x,y,0]), [form]);
  useFrame(({clock}) => {
    if (light.current) light.current.material.opacity = motionAllowed() ? .82 + .18 * Math.sin(clock.elapsedTime * 4) : 1;
  });
  return <group position={[...token.at, 8]} rotation={[0, 0, token.heading * Math.PI / 180]} scale={[...token.stretch, 1]}>
    <Line points={points} color="#174d57" lineWidth={10} renderOrder={order} depthTest={false} depthWrite={false} transparent toneMapped={false}/>
    <Line ref={light} points={points} color={focused ? '#ffffff' : '#fff36b'} lineWidth={5} renderOrder={order+1} depthTest={false} depthWrite={false} transparent toneMapped={false}/>
  </group>;
}
function BoardWorld({ bridge, payload, pictures, state, focusToken }) {
  const { camera, size } = useThree();
  const textures = useMemo(() => new Map([...pictures].map(([path, image]) => {
    const texture = new Texture(image); texture.generateMipmaps=false;texture.minFilter=LinearFilter;texture.magFilter=LinearFilter;texture.wrapS=ClampToEdgeWrapping;texture.wrapT=ClampToEdgeWrapping;texture.colorSpace = SRGBColorSpace; texture.needsUpdate = true;
    return [path, texture];
  })), [pictures]);
  useEffect(() => () => textures.forEach(texture => texture.dispose()), [textures]);
  useEffect(() => {
    const view=viewTransform(bridge.frame,size.width,size.height,bridge.magnification,bridge.pan);camera.zoom=view.zoom;camera.position.set(...view.center,2000);camera.updateProjectionMatrix();bridge.zoom=view.zoom;
  }, [camera, size, payload, bridge]);
  useFrame(()=>{const view=viewTransform(bridge.frame,size.width,size.height,bridge.magnification,bridge.pan);camera.zoom=view.zoom;camera.position.set(...view.center,2000);camera.updateProjectionMatrix();});
  return <>
    <RoomBackdrop texture={textures.get(payload.scene.background)} extent={payload.scene.extent} floorTop={payload.scene.floorTop} floorBoundary={payload.scene.floorBoundary} quietFloor={!payload.scene.background.includes('/polish-20261129/')} />
    <RoomLightWash />
    {(payload.scene.decorations??[]).map(prop=><group key={prop.name}>
      <PicturePlane texture={textures.get(prop.path)} extent={prop.extent} position={[prop.at[0]+prop.extent[0]*.018,prop.at[1]-prop.extent[1]*.025,-.7]} order={-.65} tint="#263a40" opacity={.19} softShadow />
      <PicturePlane texture={textures.get(prop.path)} extent={prop.extent} position={[...prop.at,-.4]} order={-.4}/>
    </group>)}
    <ContactShadows payload={payload} ids={state.board}/>
    {state.board.map(id => {
      const raw=payload.stage.specimens[id],form=payload.forms[raw.form],token=resolvePose(raw,form,id);
      const span=Math.max(form.extent[0]*Math.abs(token.stretch[0]),form.extent[1]*Math.abs(token.stretch[1]));
      const marked = state.promptToken === id || state.scanTokens.includes(id) || focusToken === id;
      return <group key={id}>
        {/* A silhouette-matched cast shadow separates pale/warm objects from wood.
            This is 2.5D presentation; it never changes collision or stacking. */}
        <PicturePlane texture={textures.get(payload.scene.sprites[token.form])} extent={form.extent}
          position={[token.at[0]+span*.038,token.at[1]-span*.052,id*.01-.001]} stretch={token.stretch} heading={token.heading}
          order={id-.01} tint="#263a40" opacity={.29} softShadow />
        <PicturePlane texture={textures.get(payload.scene.sprites[token.form])} extent={form.extent} position={[...token.at, id * .01]} stretch={token.stretch} heading={token.heading} order={id} />
        {marked && <HintOutline token={token} form={form} order={payload.stage.specimens.length+100} focused={focusToken===id}/> }
      </group>;
    })}
    <Sparks bridge={bridge} />
    <Pipeline bridge={bridge} />
  </>;
}
function Toy({ at, color, bridge, index }) {
  const body = useRef(), seen = useRef(bridge.toss);
  useFrame(() => {
    if(!body.current)return;
    const p=body.current.translation();if(p.y<-5||Math.abs(p.x)>4||Math.abs(p.z)>4){body.current.setTranslation({x:at[0],y:at[1],z:at[2]},true);body.current.setLinvel({x:0,y:0,z:0},true);}
    if(seen.current===bridge.toss)return;
    seen.current = bridge.toss;
    if (!motionAllowed()) return;
    body.current.applyImpulse({ x: (index % 2 ? 1 : -1) * .6, y: 1.6 + index * .1, z: (index % 3 - 1) * .3 }, true);
    body.current.applyTorqueImpulse({ x: .12, y: .18, z: .08 }, true);
  });
  const type=index%3;
  const hit=event=>{event.stopPropagation();};
  return <RigidBody ref={body} position={at} colliders={false} restitution={type===1?.52:.18} friction={type===2?.42:.78} linearDamping={.35} angularDamping={.5}>
    {type===0&&<><CuboidCollider args={[.325,.325,.325]} mass={.18}/><RoundedBox args={[.65,.65,.65]} radius={.08} smoothness={3} castShadow receiveShadow onPointerDown={hit}><meshStandardMaterial color="#d7ad71" roughness={.82}/></RoundedBox></>}
    {type===1&&<><BallCollider args={[.34]} mass={.12}/><mesh castShadow receiveShadow onPointerDown={hit}><sphereGeometry args={[.34,24,16]}/><meshStandardMaterial color={color} roughness={.68}/></mesh></>}
    {type===2&&<><CylinderCollider args={[.35,.26]} mass={.3}/><mesh castShadow receiveShadow onPointerDown={hit}><cylinderGeometry args={[.26,.26,.7,24]}/><meshStandardMaterial color="#d5e1df" roughness={.28} metalness={.7}/></mesh></>}
  </RigidBody>;
}
function PackingWorld({ bridge }) {
  const { size } = useThree();
  const toyPositions = motionAllowed() ? [[.1,.8,0],[-.65,.7,.15],[.65,1.5,-.3],[0,2.0,.3],[-.55,2.6,-.3],[.55,3.0,.2]]
    : [[-.7,-.55,-.25],[0,-.55,-.25],[.7,-.55,-.25],[-.7,.12,.15],[0,.12,.15],[.7,.12,.15]];
  const [hidden,setHidden]=useState(document.hidden);
  useEffect(()=>{const change=()=>setHidden(document.hidden);document.addEventListener('visibilitychange',change);return()=>document.removeEventListener('visibilitychange',change);},[]);
  useEffect(() => { bridge.bodies = 7; return () => { bridge.bodies = 0; }; }, [bridge]);
  return <>
    <OrthographicCamera makeDefault position={[4, 3, 8]} zoom={size.width / 6.4} near={.1} far={100} onUpdate={camera => camera.lookAt(0, 0, 0)} />
    <ambientLight intensity={1.8} />
    <directionalLight position={[-3,6,5]} intensity={3.2} color="#fff1cf" castShadow shadow-mapSize={[512,512]} shadow-bias={-.001} />
    <mesh rotation={[-Math.PI/2,0,0]} position={[0,-1.16,0]} receiveShadow><planeGeometry args={[9,9]}/><shadowMaterial transparent opacity={.2}/></mesh>
    <Suspense fallback={null}>
      <Physics gravity={[0,-7,0]} timeStep={1/60} paused={hidden||!motionAllowed()} colliders={false}>
        <RigidBody type="fixed" position={[0,-1,0]} colliders={false}>
          <CuboidCollider args={[1.4,.12,1]} />
          <RoundedBox args={[2.8,.24,2]} radius={.08} smoothness={3}><meshStandardMaterial color="#b97531" /></RoundedBox>
          {[[0,.45,-1.03],[0,.45,1.03]].map((at,i) => <group key={i} position={at}>
            <CuboidCollider args={[1.45,.55,.10]} /><RoundedBox args={[2.9,1.1,.20]} radius={.05} smoothness={2}><meshStandardMaterial color={i ? '#d7994a' : '#e0b16d'} /></RoundedBox>
          </group>)}
          {[[-1.42,.45,0],[1.42,.45,0]].map((at,i) => <group key={i} position={at}>
            <CuboidCollider args={[.10,.55,1.05]} /><RoundedBox args={[.2,1.1,2.1]} radius={.04} smoothness={2}><meshStandardMaterial color="#ce964f" /></RoundedBox>
          </group>)}
        </RigidBody>
        {toyPositions.map((at,index) => <Toy key={index} index={index} at={at} color={['#6ec7b5','#f4927e','#ffd36a'][index%3]} bridge={bridge} />)}
      </Physics>
    </Suspense>
    <Sparks bridge={bridge} unit={.01} /><Pipeline bridge={bridge} />
  </>;
}
function canvasProps(host, bridge) {
  const light = lite();
  return { shadows: bridge.board || light ? false : {type:PCFShadowMap}, dpr: light ? (bridge.board ? [1, 1.5] : [1, 1]) : bridge.board ? [1, 3] : [1, 1.5], gl: { antialias: !light, alpha: true, powerPreference: 'high-performance' },
    fallback: <div className="graphics-fallback">{recoveryWords()[0]}</div>,
    onCreated: ({ gl }) => {
      gl.info.autoReset=false;gl.outputColorSpace = SRGBColorSpace; gl.toneMapping = NoToneMapping; gl.setClearColor('#000000', 0);
      host.dataset.renderer = 'three.js'; host.dataset.presentation = 'r3f+rapier+quarks+postprocessing';
      bridge.canvas = gl.domElement;
      let recovery;
      const restored = () => { recovery?.remove(); recovery = null; delete host.dataset.graphics; };
      const lost = event => {
        event.preventDefault(); host.dataset.graphics = 'lost';
        if (recovery) return;
        const words = recoveryWords();
        recovery = document.createElement('div'); recovery.className = 'graphics-recovery'; recovery.setAttribute('role','alert');
        const text = document.createElement('p'); text.textContent = words[0];
        const button = document.createElement('button'); button.type = 'button'; button.textContent = words[1];
        button.onclick = () => location.reload(); recovery.append(text, button); host.append(recovery);
      };
      gl.domElement.addEventListener('webglcontextlost', lost);
      gl.domElement.addEventListener('webglcontextrestored', restored);
      bridge.cleanupGraphics = () => { gl.domElement.removeEventListener('webglcontextlost', lost); gl.domElement.removeEventListener('webglcontextrestored', restored); restored(); };
    },
  };
}
export function attachPacking(host,{onToss}={}) {
  const root = createRoot(host), bridge = { host, sparks: [], toss: 0 };
  root.render(<GraphicsGuard bridge={bridge}><Canvas {...canvasProps(host, bridge)}><PackingWorld bridge={bridge} /></Canvas></GraphicsGuard>);
  const words=translator(document.documentElement.lang)('toyBounce');
  host.setAttribute('aria-label',words);host.setAttribute('role','button');host.tabIndex=0;
  const toss=()=>{bridge.toss++;host.dataset.tosses=String(bridge.toss);bridge.sparks.push({x:0,y:.8,large:true});onToss?.();};
  const key=event=>{if(!['Enter',' '].includes(event.key))return;event.preventDefault();toss();};
  host.addEventListener('click',toss);host.addEventListener('keydown',key);
  return { dispose: () => { host.removeEventListener('click',toss);host.removeEventListener('keydown',key);bridge.cleanupGraphics?.(); root.unmount(); }, metrics: () => bridge.metrics };
}
export function attachThreeBoard(host, { payload, pictures, currentRound, onPick, label }) {
  const root = createRoot(host), bridge = { host, sparks: [], zoom: 1, board: true,frame:playFrameFor(payload),magnification:1,pan:[0,0] };
  let focusToken = null;
  const props=canvasProps(host,bridge),camera={position:[0,0,2000],zoom:1,near:.1,far:5000};
  const project = tokenId => {
    const raw = payload.stage.specimens[tokenId]; if (!raw) return null;
    const token=resolvePose(raw,payload.forms[raw.form],tokenId);
    const bounds = host.getBoundingClientRect();
    const view=viewTransform(bridge.frame,bounds.width,bounds.height,bridge.magnification,bridge.pan),zoom=view.zoom;
    const [x,y]=worldToScreen(token.at,view,bounds.width,bounds.height);
    const form = payload.forms[token.form];
    const width=form.extent[0]*Math.abs(token.stretch[0])*zoom;
    const height=form.extent[1]*Math.abs(token.stretch[1])*zoom;
    return {x:bounds.left+x,y:bounds.top+y,width,height,rotation:-token.heading,size:Math.max(width,height)};
  };
  function draw() {
    const round = currentRound(); if (!round || !host.isConnected) return;
    root.render(<GraphicsGuard bridge={bridge}><Canvas {...props} orthographic camera={camera}>
      <BoardWorld bridge={bridge} payload={payload} pictures={pictures} state={round.inspect()} focusToken={focusToken} />
    </Canvas></GraphicsGuard>);
  }
  let drag;
  const down=event=>{if(event.button!==0||event.target.closest?.('.graphics-recovery'))return;const r=host.getBoundingClientRect(),v=viewTransform(bridge.frame,r.width,r.height,bridge.magnification,bridge.pan);bridge.pan=v.center.map((x,i)=>x-bridge.frame.center[i]);drag={x:event.clientX,y:event.clientY,lastX:event.clientX,lastY:event.clientY,moved:false};host.setPointerCapture(event.pointerId);};
  const move=event=>{if(!drag||bridge.magnification===1)return;const dx=event.clientX-drag.x,dy=event.clientY-drag.y;if(Math.hypot(dx,dy)>6)drag.moved=true;if(!drag.moved)return;const r=host.getBoundingClientRect(),v=viewTransform(bridge.frame,r.width,r.height,bridge.magnification,bridge.pan);const pan=[bridge.pan[0]-(event.clientX-drag.lastX)/v.zoom,bridge.pan[1]+(event.clientY-drag.lastY)/v.zoom];const bounded=viewTransform(bridge.frame,r.width,r.height,bridge.magnification,pan);bridge.pan=bounded.center.map((x,i)=>x-bridge.frame.center[i]);drag.lastX=event.clientX;drag.lastY=event.clientY;};
  const pointer=event=>{if(!drag)return;const moved=drag.moved;drag=null;if(moved)return;
    const rect=host.getBoundingClientRect(),v=viewTransform(bridge.frame,rect.width,rect.height,bridge.magnification,bridge.pan);
    onPick(screenToWorld([event.clientX-rect.left,event.clientY-rect.top],v,rect.width,rect.height),(event.pointerType==='touch'?22:event.pointerType==='pen'?16:12)/v.zoom);
  };
  const cancel=()=>{drag=null;};
  const keyboard = event => {
    if (event.target.closest?.('.graphics-recovery')) return;
    const round = currentRound();
    if (!round || !['ArrowRight','ArrowLeft','ArrowUp','ArrowDown','Enter',' '].includes(event.key)) return;
    event.preventDefault();
    const choices = round.inspect().board.filter(id => !round.isObstructed(id)); if (!choices.length) return;
    if (['Enter',' '].includes(event.key)) { const id = choices.includes(focusToken) ? focusToken : choices[0]; onPick(round.tokenInfo(id).at,0,id); }
    else { const step = ['ArrowLeft','ArrowUp'].includes(event.key) ? -1 : 1, index = choices.indexOf(focusToken);
      focusToken = choices[index<0 ? (step>0?0:choices.length-1) : (index+step+choices.length)%choices.length];
      host.setAttribute('aria-label',`${label} · ${choices.indexOf(focusToken)+1}/${choices.length}`); }
    draw();
  };
  host.addEventListener('pointerdown',down);host.addEventListener('pointermove',move);host.addEventListener('pointerup',pointer);host.addEventListener('pointercancel',cancel);host.addEventListener('keydown',keyboard);
  draw();
  return { draw, project, metrics: () => bridge.metrics,
    toggleZoom:()=>{bridge.magnification=bridge.magnification===1?1.6:1;bridge.pan=[0,0];host.dataset.magnification=bridge.magnification;return bridge.magnification;},
    burst: (tokenId,large=false) => { const token=payload.stage.specimens[tokenId];const at=token&&resolvePose(token,payload.forms[token.form],tokenId).at;if(at)bridge.sparks.push({x:at[0],y:at[1],large}); },
    dispose: () => { host.removeEventListener('pointerdown',down);host.removeEventListener('pointermove',move);host.removeEventListener('pointerup',pointer);host.removeEventListener('pointercancel',cancel);host.removeEventListener('keydown',keyboard);bridge.cleanupGraphics?.();root.unmount(); }
  };
}
