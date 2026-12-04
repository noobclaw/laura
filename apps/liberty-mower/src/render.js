// ================= 畫面層：Three.js + postprocessing + three.quarks + Rapier =================
// 規則和數值在 osim.js（原版移植，不依賴引擎）。這裡只負責把狀態畫出來、放特效、跑碎片物理。
import * as THREE from 'three';
import { EffectComposer, RenderPass, EffectPass, BloomEffect, ToneMappingEffect, ToneMappingMode, VignetteEffect, ChromaticAberrationEffect, FXAAEffect, ShockWaveEffect } from 'postprocessing';
import * as QC from 'quarks.core';
import * as QT from 'three.quarks';
import RAPIER from '@dimforge/rapier3d-compat';
const Q = { ...QC, ...QT };

export const U = 0.375; // 原版 1 單位 = 畫面 0.375 單位
const LITE = () => STORE.fx === 'lite' || window.AUTOLITE; // AUTOLITE：連續掉幀時自動降特效
const MOBILE = Math.min(innerWidth, innerHeight) < 700 || /Android|iPhone|iPad/i.test(navigator.userAgent);

// ---------- renderer / scene ----------
const canvas = $('#gl');
export const renderer = new THREE.WebGLRenderer({ canvas, antialias: false, stencil: false, powerPreference: 'high-performance', preserveDrawingBuffer: false });
// iOS 切到別的 App 再回來，或記憶體吃緊時，WebGL 顯示資源會被系統收走（畫面全黑、按鈕還在）。記下來，交給 ui 決定恢復或重載
let ctxLost = false, ctxLostAt = 0;
canvas.addEventListener('webglcontextlost', e => { e.preventDefault(); ctxLost = true; ctxLostAt = performance.now(); }, false);
canvas.addEventListener('webglcontextrestored', () => { ctxLost = false; try { mowTex.needsUpdate = true; resize(); } catch (e) { } }, false);
export function ctxLostFor() { return ctxLost ? performance.now() - ctxLostAt : -1; }
renderer.shadowMap.enabled = __TAP__ ? document.documentElement.dataset.tier !== 'lite' : true; /* TapTap 低畫質檔（html[data-tier=lite]）不畫陰影；改檔後下次開遊戲生效 */ renderer.shadowMap.type = THREE.PCFShadowMap;
renderer.outputColorSpace = THREE.SRGBColorSpace;
const scene = new THREE.Scene();
scene.background = new THREE.Color(0x060914);
scene.fog = new THREE.Fog(0x0a1022, 700, 1900);
const camera = new THREE.PerspectiveCamera(34, innerWidth / innerHeight, 20, 6000);
const hemi = new THREE.HemisphereLight(0x7f92e8, 0x14240c, .75); scene.add(hemi);
const moon = new THREE.DirectionalLight(0xaebcff, 1.35); moon.castShadow = true;
moon.shadow.mapSize.set(MOBILE ? 1024 : 2048, MOBILE ? 1024 : 2048); moon.shadow.bias = -0.0006; moon.shadow.normalBias = 1.2;
scene.add(moon); scene.add(moon.target);
const NPL = MOBILE ? 4 : 8, PLS = [];
for (let i = 0; i < NPL; i++) { const l = new THREE.PointLight(0xffaa66, 0, 520, 1.3); scene.add(l); PLS.push(l); }
const LQ = []; // light requests per frame [x,h,z,color,intensity,dist]
function LT(x, y, h, dist, col, inten) { LQ.push([x, h, -y, col, inten, dist]); }

// ---------- 後處理 ----------
const composer = new EffectComposer(renderer, { frameBufferType: THREE.HalfFloatType });
composer.addPass(new RenderPass(scene, camera));
const shock = new ShockWaveEffect(camera, new THREE.Vector3(), { speed: 1.4, maxRadius: .9, waveSize: .25, amplitude: .06 });
const bloom = new BloomEffect({ mipmapBlur: true, intensity: .42, luminanceThreshold: .93, luminanceSmoothing: .08, radius: .5 });
const tone = new ToneMappingEffect({ mode: ToneMappingMode.ACES_FILMIC });
const vign = new VignetteEffect({ darkness: .5, offset: .32 });
const chroma = new ChromaticAberrationEffect({ offset: new THREE.Vector2(0, 0), radialModulation: true, modulationOffset: .25 });
// 手機只留「泛光＋色調＋暗角」一道：少三道全螢幕後處理，省下來的效能拿去提高解析度；FXAA 會把畫面抹糊，手機不用
if (!MOBILE) composer.addPass(new EffectPass(camera, shock));
composer.addPass(new EffectPass(camera, bloom, tone, vign));
if (!MOBILE) { composer.addPass(new EffectPass(camera, chroma)); composer.addPass(new EffectPass(camera, new FXAAEffect())); }

// ---------- 小貼圖 ----------
function canvasTex(sz, draw) { const c = document.createElement('canvas'); c.width = c.height = sz; draw(c.getContext('2d'), sz); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t; }
const TEX = {
  swoosh: canvasTex(256, (x, s) => { const c = s / 2; for (let i = 0; i < 60; i++) { const k = i / 60, a0 = -(k + 1 / 60) * 1.05, a1 = -k * 1.05, al = Math.pow(1 - k, 1.8); const g = x.createRadialGradient(c, c, 0, c, c, s * .49); g.addColorStop(0, 'rgba(255,255,255,0)'); g.addColorStop(.5, 'rgba(255,255,255,0)'); g.addColorStop(.78, `rgba(255,255,255,${al * .22})`); g.addColorStop(.93, `rgba(255,255,255,${al * .95})`); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.beginPath(); x.moveTo(c, c); x.arc(c, c, s * .5, a0, a1 + .01); x.closePath(); x.fill(); } }),
  soft: canvasTex(64, (x, s) => { const g = x.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2); g.addColorStop(0, 'rgba(255,255,255,1)'); g.addColorStop(.35, 'rgba(255,255,255,.55)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, s, s); }),
  dot: canvasTex(32, (x, s) => { const g = x.createRadialGradient(s / 2, s / 2, 0, s / 2, s / 2, s / 2); g.addColorStop(0, 'rgba(255,255,255,1)'); g.addColorStop(.5, 'rgba(255,255,255,.9)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, s, s); }),
  ring: canvasTex(128, (x, s) => { const g = x.createRadialGradient(s / 2, s / 2, s * .3, s / 2, s / 2, s / 2); g.addColorStop(0, 'rgba(255,255,255,0)'); g.addColorStop(.75, 'rgba(255,255,255,1)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, s, s); }),
  smoke: canvasTex(64, (x, s) => { for (let i = 0; i < 9; i++) { const a = i / 9 * 6.28, r = s * .18, cx = s / 2 + Math.cos(a) * r * .8, cy = s / 2 + Math.sin(a) * r * .8; const g = x.createRadialGradient(cx, cy, 0, cx, cy, r * 1.4); g.addColorStop(0, 'rgba(255,255,255,.5)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; x.fillRect(0, 0, s, s); } }),
  star: canvasTex(64, (x, s) => { x.translate(s / 2, s / 2); const g = x.createRadialGradient(0, 0, 0, 0, 0, s / 2); g.addColorStop(0, 'rgba(255,255,255,1)'); g.addColorStop(1, 'rgba(255,255,255,0)'); x.fillStyle = g; for (const r of [0, Math.PI / 2]) { x.save(); x.rotate(r); x.beginPath(); x.ellipse(0, 0, s / 2, s / 14, 0, 0, 6.29); x.fill(); x.restore(); } x.beginPath(); x.arc(0, 0, s / 7, 0, 6.29); x.fill(); }),
};

// ---------- MB → BufferGeometry ----------
function geomFromMB(mb) {
  const g = new THREE.BufferGeometry(), n = mb.p.length / 3;
  const col = new Float32Array(n * 3), em = new Float32Array(n), gl = new Float32Array(n);
  for (let i = 0; i < n; i++) { col[i * 3] = mb.c[i * 4]; col[i * 3 + 1] = mb.c[i * 4 + 1]; col[i * 3 + 2] = mb.c[i * 4 + 2]; em[i] = mb.c[i * 4 + 3]; gl[i] = mb.m[i * 2]; }
  g.setAttribute('position', new THREE.Float32BufferAttribute(mb.p, 3));
  g.setAttribute('normal', new THREE.Float32BufferAttribute(mb.n, 3));
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  g.setAttribute('aEm', new THREE.BufferAttribute(em, 1));
  g.setAttribute('aGl', new THREE.BufferAttribute(gl, 1));
  g.setIndex(mb.idx); g.computeBoundingSphere(); g.computeBoundingBox();
  return g;
}
function propMat() {
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .62, metalness: .04 });
  m.onBeforeCompile = sh => {
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nattribute float aEm; attribute float aGl; attribute vec4 iTint; varying float vEm; varying float vGl; varying vec4 vTint;')
      .replace('#include <begin_vertex>', '#include <begin_vertex>\nvEm = aEm; vGl = aGl; vTint = iTint;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vEm; varying float vGl; varying vec4 vTint;')
      .replace('#include <color_fragment>', '#include <color_fragment>\nvec3 tn = (vTint.r + vTint.g + vTint.b) > 0.001 ? vTint.rgb : vec3(1.0); diffuseColor.rgb *= tn;')
      .replace('#include <roughnessmap_fragment>', '#include <roughnessmap_fragment>\nroughnessFactor = clamp(1.0 - vGl * 0.75, 0.18, 1.0);')
      .replace('#include <emissivemap_fragment>', '#include <emissivemap_fragment>\ntotalEmissiveRadiance += diffuseColor.rgb * vEm * .9; totalEmissiveRadiance += vec3(1.0, 0.97, 0.92) * vTint.a * 1.4; diffuseColor.rgb = mix(diffuseColor.rgb, vec3(1.0), clamp(vTint.a, 0.0, 1.0) * 0.6);');
  };
  m.customProgramCacheKey = () => 'propMat1';
  return m;
}
const OUTLINE_MAT = (() => {
  const m = new THREE.MeshBasicMaterial({ color: 0x06050c, side: THREE.BackSide });
  m.onBeforeCompile = sh => { sh.uniforms.uOut = { value: 1 }; m.userData.sh = sh; sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform float uOut;').replace('#include <begin_vertex>', '#include <begin_vertex>\ntransformed += normalize(normal) * uOut;'); };
  return m;
})();
// 實例化網格：和舊版 inst() 同樣的參數，矩陣直接寫進 instanceMatrix
class IM {
  constructor(mb, cap, o = {}) {
    this.g = mb instanceof THREE.BufferGeometry ? mb : geomFromMB(mb); this.cap = cap;
    this.tint = new THREE.InstancedBufferAttribute(new Float32Array(cap * 4), 4); this.tint.setUsage(THREE.DynamicDrawUsage); this.g.setAttribute('iTint', this.tint);
    this.mesh = new THREE.InstancedMesh(this.g, o.mat || propMat(), cap); this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
    this.mesh.castShadow = o.shadow !== false; this.mesh.receiveShadow = !!o.receive; this.mesh.frustumCulled = false; this.mesh.count = 0; scene.add(this.mesh);
    if (o.outline) { const om = OUTLINE_MAT.clone(); const w = o.outline; om.onBeforeCompile = sh => { sh.vertexShader = sh.vertexShader.replace('#include <begin_vertex>', `#include <begin_vertex>\ntransformed += normalize(normal) * ${w.toFixed(2)};`); }; om.customProgramCacheKey = () => 'ol' + w; this.ol = new THREE.InstancedMesh(this.g, om, cap); this.ol.instanceMatrix = this.mesh.instanceMatrix; this.ol.frustumCulled = false; this.ol.count = 0; scene.add(this.ol); }
    const bb = this.g.boundingBox; this.r = Math.max(bb.max.x, -bb.min.x, bb.max.z, -bb.min.z); this.n = 0;
  }
  add(x, y, z, ry, s, flash, sx, sy, sz, rx, rz, tint) {
    if (this.n >= this.cap) return; const o = this.n * 16, A = this.mesh.instanceMatrix.array; s = s || 1;
    const X = (sx || 1) * s, Y = (sy || 1) * s, Z = (sz || 1) * s;
    if (rx || rz) { _m.makeRotationFromEuler(_e.set(rx || 0, ry || 0, rz || 0, 'YXZ')); _m.scale(_v.set(X, Y, Z)); _m.setPosition(x, y, z); A.set(_m.elements, o); }
    else { const c = Math.cos(ry || 0), sn = Math.sin(ry || 0); A[o] = c * X; A[o + 1] = 0; A[o + 2] = -sn * X; A[o + 3] = 0; A[o + 4] = 0; A[o + 5] = Y; A[o + 6] = 0; A[o + 7] = 0; A[o + 8] = sn * Z; A[o + 9] = 0; A[o + 10] = c * Z; A[o + 11] = 0; A[o + 12] = x; A[o + 13] = y; A[o + 14] = z; A[o + 15] = 1; }
    const T = this.tint.array, t = this.n * 4; if (tint) { T[t] = tint[0]; T[t + 1] = tint[1]; T[t + 2] = tint[2]; } else T[t] = T[t + 1] = T[t + 2] = 0; T[t + 3] = flash || 0;
    this.n++;
  }
  end() { this.mesh.count = this.n; if (this.ol) this.ol.count = this.n; this.mesh.instanceMatrix.needsUpdate = true; this.tint.needsUpdate = true; this.mesh.instanceMatrix.clearUpdateRanges?.(); this.n = 0; }
}
const _m = new THREE.Matrix4(), _e = new THREE.Euler(), _v = new THREE.Vector3(), _q = new THREE.Quaternion();
// 發光實例（加法混色，用 instanceColor）
class GlowIM {
  constructor(geom, cap, tex, o = {}) {
    const mat = new THREE.MeshBasicMaterial({ map: tex || null, transparent: true, blending: THREE.AdditiveBlending, depthWrite: false, toneMapped: false, side: THREE.DoubleSide, fog: false });
    this.mesh = new THREE.InstancedMesh(geom, mat, cap); this.mesh.instanceMatrix.setUsage(THREE.DynamicDrawUsage); this.mesh.frustumCulled = false; this.mesh.count = 0; this.mesh.renderOrder = o.order || 5;
    this.mesh.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(cap * 3), 3); this.cap = cap; this.n = 0; scene.add(this.mesh);
  }
  set(m4, r, g, b) { if (this.n >= this.cap) return; this.mesh.setMatrixAt(this.n, m4); const C = this.mesh.instanceColor.array, i = this.n * 3; C[i] = r; C[i + 1] = g; C[i + 2] = b; this.n++; }
  flat(x, h, z, sz, rot, r, g, b) { if (GQ !== 1) { r *= GQ; g *= GQ; b *= GQ; } _m.makeRotationFromEuler(_e.set(-Math.PI / 2, 0, rot || 0)); _m.scale(_v.set(sz, sz, sz)); _m.setPosition(x, h, z); this.set(_m, r, g, b); }
  end() { this.mesh.count = this.n; this.mesh.instanceMatrix.needsUpdate = true; this.mesh.instanceColor.needsUpdate = true; this.n = 0; }
}

// ---------- 模型 ----------
const MBS = {};
for (const k in WB) MBS[k] = WB[k];
for (const k in MODELS) MBS['m_' + k] = MODELS[k];
const MD = {};
function im(key, cap, o) { const f = MBS[key]; MD[key] = new IM(f(), cap, o); return MD[key]; }
im('m_dad', 2, { outline: .9 }); for (const k of ['dad', 'santa', 'baby', 'earl', 'barb']) im('m_r_' + k, 2, { outline: .9 }); for (const k of CAR_IDS) im('m_car_' + k, 2, { outline: .9 }); im('m_santa', 2, { outline: .9 }); im('m_baby', 2, { outline: .9 }); im('m_earl', 2, { outline: .9 }); im('m_barb', 2, { outline: .9 }); im('crown', 2, { outline: .5 }); for (let i = 0; i < 20; i++) im('b' + i, 2, { outline: .9 });
for (const k of ['m_weed', 'm_puff', 'm_gnome', 'm_trap', 'thorn', 'spitter']) im(k, 460, { outline: .75 });
for (let c = 1; c <= 4; c++) for (const k of ['weed', 'puff', 'gnome', 'brute', 'thorn', 'spitter']) im('c' + c + '_' + k, 460, { outline: .75 }); // v2.38：第 2～5 章的新雜兵
for (let c = 0; c <= 4; c++) im('el' + c, 120, { outline: .75 }); // v2.38：每章的精英模型
im('blade', 32, { outline: .4 }); for (let i = 0; i < 20; i++) im('blade' + i, 400, { outline: i === 19 ? .25 : .4 }); for (let f = 0; f < 4; f++) for (let g = 1; g <= 4; g++) im('bf' + f + g, 400, { outline: .35 }); im('gear', 10, { outline: .4 }); im('eblade', 300, { outline: .35 }); for (let i = 0; i < 6; i++) im('eb' + i, 220, { outline: .4 }); im('club', 12, { outline: .45 }); im('eagle', 6, { outline: .5 });
for (const k of ['gemB', 'gemG', 'gemR', 'star', 'magnet', 'nuke', 'turkey', 'bladeDrop', 'coin']) im(k, k.startsWith('gem') ? 700 : 80, { outline: .35, shadow: false });
im('chest', 8, { outline: .6 }); im('trash', 8, { outline: .55 });
im('m_lamp', 40, { outline: .5 }); im('m_bush', 260, { outline: .5, receive: true }); im('m_mailbox', 40, { outline: .45 }); im('flagpole', 40, { outline: .4 }); im('m_grill', 30, { outline: .45 }); im('m_fence', 520, { outline: .4, receive: true });
const CHUNK = new IM((() => { const m = new MB(); m.mat([1, 1, 1], .4).rbox(3, 3, 3, 1.2, 2); return m; })(), 240, { outline: .3 });
// 敵人換皮：原版 prefab → 我們的模型
const SKIN = { weed: 'm_weed', puff: 'm_puff', gnome: 'm_gnome', brute: 'm_trap', thorn: 'thorn', spitter: 'spitter' };
for (let c = 1; c <= 4; c++) for (const k of ['weed', 'puff', 'gnome', 'brute', 'thorn', 'spitter']) SKIN['c' + c + '_' + k] = 'c' + c + '_' + k; for (let c = 0; c <= 4; c++) SKIN['el' + c] = 'el' + c;

// ---------- 地面：程式生成草地 + 割草紀錄貼圖 ----------
const MOWN = 512, MOWS = 6144; // v2：512×512 格覆蓋 4608 畫面單位（= 一塊草坪 12288 原版單位），四方循環，和覆蓋率同一塊地
const mowData = new Uint8Array(MOWN * MOWN), mowTex = new THREE.DataTexture(mowData, MOWN, MOWN, THREE.RedFormat, THREE.UnsignedByteType);
mowTex.wrapS = mowTex.wrapT = THREE.RepeatWrapping; mowTex.magFilter = mowTex.minFilter = THREE.LinearFilter; mowTex.needsUpdate = true;
let mowDirty = false, regrowT = 0;
export function mowStamp(x, z, r) { // world x,z
  const cs = MOWS / MOWN, cx = x / cs, cz = z / cs, rr = r / cs;
  for (let j = Math.floor(cz - rr); j <= Math.ceil(cz + rr); j++) for (let i = Math.floor(cx - rr); i <= Math.ceil(cx + rr); i++) {
    const d = Math.hypot(i - cx, j - cz); if (d > rr) continue; const idx = (((j % MOWN) + MOWN) % MOWN) * MOWN + (((i % MOWN) + MOWN) % MOWN); const v = 255 * Math.min(1, (rr - d) / 1.2 + .3); if (v > mowData[idx]) { mowData[idx] = v; mowDirty = true; }
  }
}
export function clearMow() { mowData.fill(0); mowTex.needsUpdate = true; }
const UNI = { uTG: { value: new THREE.Vector3(1, 1, 1) }, uTGa: { value: new THREE.Vector3(0, 0, 0) }, uTM: { value: new THREE.Vector3(1, 1, 1) }, uTMa: { value: new THREE.Vector3(0, 0, 0) }, uTC: { value: new THREE.Vector3(1, 1, 1) }, uMow: { value: mowTex }, uMowSize: { value: MOWS }, uTime: { value: 0 }, uBlk: { value: 1536 * U * 2 }, uWalk: { value: 27 } };
const ground = (() => {
  const g = new THREE.PlaneGeometry(3400, 3400, 1, 1); g.rotateX(-Math.PI / 2);
  const m = new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .95, metalness: 0 });
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, UNI);
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vWP;').replace('#include <worldpos_vertex>', '#include <worldpos_vertex>\nvWP = (modelMatrix * vec4(transformed, 1.0)).xyz;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', `#include <common>
varying vec3 vWP; uniform sampler2D uMow; uniform float uMowSize; uniform float uBlk; uniform float uWalk; uniform vec3 uTG; uniform vec3 uTGa; uniform vec3 uTM; uniform vec3 uTMa; uniform vec3 uTC;
float h21(vec2 p){ return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p){ vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f); return mix(mix(h21(i), h21(i+vec2(1,0)), f.x), mix(h21(i+vec2(0,1)), h21(i+vec2(1,1)), f.x), f.y); }`)
      .replace('#include <color_fragment>', `#include <color_fragment>
vec2 w = vWP.xz;
float n1 = vn(w*.012), n2 = vn(w*.06), n3 = vn(w*.35);
vec3 grass = mix(vec3(.035,.11,.03), vec3(.07,.2,.05), n1*.7 + n2*.3) * (.85 + .3*n3);
float cut = texture2D(uMow, w / uMowSize).r;
float stripe = step(.5, fract(w.x / 46.0));
vec3 mown = mix(vec3(.11,.33,.07), vec3(.25,.56,.13), stripe) * (.9 + .2*n3);
grass = grass * uTG + uTGa; mown = mown * uTM + uTMa;
grass = mix(grass, mown, smoothstep(.15, .6, cut));
vec2 q = abs(mod(w + uBlk*.5, uBlk) - uBlk*.5);
float walk = 1.0 - smoothstep(uWalk - 1.0, uWalk + 1.0, min(q.x, q.y));
float seam = step(.94, fract((q.x < q.y ? w.y : w.x) / 34.0)) * walk;
vec3 conc = vec3(.32,.33,.36) * uTC * (.85 + .25*n2) - seam*.08;
float edge = (1.0 - smoothstep(uWalk - 1.0, uWalk + 4.0, min(q.x, q.y))) - walk;
diffuseColor.rgb = mix(grass, conc, walk) - edge * .05;`);
  };
  const mesh = new THREE.Mesh(g, m); mesh.receiveShadow = true; scene.add(mesh); return mesh;
})();
// 草叢：每一叢的位置在 shader 裡由 gl_InstanceID 算出，割過的地方變矮
const GRASS = (() => {
  const cols = MOBILE ? 80 : 110, sp = MOBILE ? 15 : 12;
  const base = new THREE.BufferGeometry(), P = [], C = [], N = [];
  for (let b = 0; b < 6; b++) { const a = b / 6 * Math.PI * 2 + .3, ox = Math.cos(a) * 2.6, oz = Math.sin(a) * 2.6, px = -Math.sin(a) * .75, pz = Math.cos(a) * .75, hgt = 10 + (b * 7 % 5) * 2.2, lean = Math.cos(a) * 3;
    P.push(ox - px, 0, oz - pz, ox + px, 0, oz + pz, ox + lean, hgt, oz); for (let k = 0; k < 3; k++) N.push(0, 1, 0); C.push(.045, .12, .03, .045, .12, .03, .22, .48, .11); }
  base.setAttribute('position', new THREE.Float32BufferAttribute(P, 3)); base.setAttribute('normal', new THREE.Float32BufferAttribute(N, 3)); base.setAttribute('color', new THREE.Float32BufferAttribute(C, 3));
  const g = new THREE.InstancedBufferGeometry().copy(base); g.instanceCount = cols * cols;
  const m = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide });
  const u = { uOrigin: { value: new THREE.Vector2() }, uSp: { value: sp }, uCols: { value: cols } };
  m.onBeforeCompile = sh => {
    Object.assign(sh.uniforms, UNI, u);
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nuniform vec2 uOrigin; uniform float uSp; uniform int uCols; uniform sampler2D uMow; uniform float uMowSize; uniform float uTime; varying float vCut;')
      .replace('#include <begin_vertex>', `#include <begin_vertex>
int id = gl_InstanceID; vec2 cell = vec2(float(id % uCols), float(id / uCols));
vec2 bp = uOrigin + cell * uSp;
float h1 = fract(sin(dot(bp, vec2(12.9898, 78.233))) * 43758.5453), h2 = fract(sin(dot(bp, vec2(39.346, 11.135))) * 24634.6345);
bp += (vec2(h1, h2) - .5) * uSp * .95;
float cut = texture(uMow, bp / uMowSize).r; vCut = cut;
float hh = mix(1.0, .16, smoothstep(.1, .5, cut)) * (.6 + .8 * h1);
float an = h2 * 6.2831; float ca = cos(an), sa = sin(an);
transformed.xz = vec2(ca * transformed.x - sa * transformed.z, sa * transformed.x + ca * transformed.z);
transformed.y *= hh;
transformed.x += sin(uTime * 1.8 + bp.x * .03 + bp.y * .021) * transformed.y * .16;
transformed.xz += bp;`);
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying float vCut;').replace('#include <color_fragment>', '#include <color_fragment>\ndiffuseColor.rgb = mix(diffuseColor.rgb, diffuseColor.rgb * vec3(1.25, 1.35, .9), smoothstep(.1, .5, vCut));');
  };
  const mesh = new THREE.Mesh(g, m); mesh.frustumCulled = false; mesh.receiveShadow = true; scene.add(mesh);
  return { mesh, u, cols, sp };
})();

// ---------- 發光層 ----------
const QUAD = new THREE.PlaneGeometry(1, 1);
const HALO = new GlowIM(QUAD, 600, TEX.soft, { order: 3 });
const RINGG = new GlowIM(QUAD, 220, TEX.ring, { order: 4 });
const STARG = new GlowIM(QUAD, 200, TEX.star, { order: 6 });
const SWOOSH = new GlowIM(QUAD, 40, TEX.swoosh, { order: 4 });
const BEAMG = new GlowIM(new THREE.CylinderGeometry(1, 1, 1, 8, 1, true).rotateZ(Math.PI / 2), 120, null, { order: 6 });
const BOLT = new GlowIM(new THREE.BoxGeometry(1, 1, 1), 300, null, { order: 6 });
const PILLAR = new GlowIM(new THREE.CylinderGeometry(1, 1.4, 1, 16, 1, true), 12, null, { order: 2 });

// ---------- three.quarks 粒子 ----------
const BR = new Q.BatchedRenderer(); scene.add(BR);
function pmat(tex, add = true) { return new THREE.MeshBasicMaterial({ map: tex, transparent: true, blending: add ? THREE.AdditiveBlending : THREE.NormalBlending, depthWrite: false, toneMapped: false, fog: false }); }
const V4 = (r, g, b, a = 1) => new Q.Vector4(r, g, b, a);
const fadeOut = () => new Q.ColorOverLife(new Q.Gradient([[new Q.Vector3(1, 1, 1), 0], [new Q.Vector3(1, 1, 1), 1]], [[1, 0], [1, .6], [0, 1]]));
const shrink = (a = 1, b = 0) => new Q.SizeOverLife(new Q.PiecewiseBezier([[new Q.Bezier(a, a * .8 + b * .2, a * .3 + b * .7, b), 0]]));
const gravity = (g) => new Q.ApplyForce(new Q.Vector3(0, -1, 0), new Q.ConstantValue(g));
function psys(o) {
  const ps = new Q.ParticleSystem({
    duration: 1, looping: true, worldSpace: true, emissionOverTime: new Q.ConstantValue(0),
    startLife: o.life, startSpeed: o.speed, startSize: o.size, startColor: new Q.ConstantColor(V4(1, 1, 1, 1)), startRotation: o.rot || new Q.IntervalValue(0, 6.28),
    shape: o.shape || new Q.SphereEmitter({ radius: 1, thickness: 1 }), material: o.mat, renderMode: o.mode ?? Q.RenderMode.BillBoard,
    behaviors: o.beh || [fadeOut(), shrink()], speedFactor: o.speedFactor, rendererEmitterSettings: o.res,
  });
  scene.add(ps.emitter); BR.addSystem(ps); return ps;
}
const PSY = {
  hit: psys({ life: new Q.IntervalValue(.12, .26), speed: new Q.IntervalValue(120, 320), size: new Q.IntervalValue(3, 6), mat: pmat(TEX.dot), mode: Q.RenderMode.StretchedBillBoard, speedFactor: .03 }),
  goo: psys({ life: new Q.IntervalValue(.35, .7), speed: new Q.IntervalValue(60, 220), size: new Q.IntervalValue(5, 11), mat: pmat(TEX.soft, false), beh: [fadeOut(), shrink(1, .2), gravity(520)], shape: new Q.HemisphereEmitter({ radius: 4 }) }),
  clip: psys({ life: new Q.IntervalValue(.35, .7), speed: new Q.IntervalValue(80, 200), size: new Q.IntervalValue(2.2, 4), mat: pmat(TEX.dot, false), beh: [fadeOut(), gravity(600), new Q.RotationOverLife(new Q.IntervalValue(-8, 8))], shape: new Q.HemisphereEmitter({ radius: 3 }) }),
  spark: psys({ life: new Q.IntervalValue(.2, .45), speed: new Q.IntervalValue(260, 620), size: new Q.IntervalValue(4, 8), mat: pmat(TEX.dot), mode: Q.RenderMode.StretchedBillBoard, speedFactor: .04, beh: [fadeOut(), shrink(), gravity(500)] }),
  zap: psys({ life: new Q.IntervalValue(.15, .4), speed: new Q.IntervalValue(150, 480), size: new Q.IntervalValue(3, 7), mat: pmat(TEX.dot), mode: Q.RenderMode.StretchedBillBoard, speedFactor: .05 }),
  smoke: psys({ life: new Q.IntervalValue(.6, 1.2), speed: new Q.IntervalValue(20, 80), size: new Q.IntervalValue(18, 40), mat: pmat(TEX.smoke, false), beh: [fadeOut(), shrink(.6, 1.4), new Q.ApplyForce(new Q.Vector3(0, 1, 0), new Q.ConstantValue(40))] }),
  trail: psys({ life: new Q.IntervalValue(.18, .32), speed: new Q.ConstantValue(0), size: new Q.IntervalValue(6, 10), mat: pmat(TEX.soft), shape: new Q.PointEmitter() }),
  fw: psys({ life: new Q.IntervalValue(.9, 1.7), speed: new Q.IntervalValue(200, 460), size: new Q.IntervalValue(9, 16), mat: pmat(TEX.star), beh: [fadeOut(), shrink(1, .3), gravity(160)] }),
  rise: psys({ life: new Q.IntervalValue(.5, 1), speed: new Q.IntervalValue(40, 120), size: new Q.IntervalValue(4, 8), mat: pmat(TEX.star), beh: [fadeOut(), shrink(), new Q.ApplyForce(new Q.Vector3(0, 1, 0), new Q.ConstantValue(420))], shape: new Q.CircleEmitter({ radius: 30, thickness: .2 }) }),
  coin: psys({ life: new Q.IntervalValue(.25, .45), speed: new Q.IntervalValue(40, 120), size: new Q.IntervalValue(3, 6), mat: pmat(TEX.star) }),
};
const _bm = new THREE.Matrix4();
let hitBudget = 0;
let GQ = 1, PQ = 1; // 平常主角身邊的光和粒子壓到很低，放技能時才全開
function burst(ps, x, h, z, n, col) { if (PQ <= 0) return; if (LITE()) n = Math.ceil(n * .35); if (col) ps.startColor.color.set(col[0], col[1], col[2], 1); _bm.makeTranslation(x, h, z); ps.spawn(n, ps.emissionState, _bm); }

// ---------- Rapier：碎片物理 ----------
let RW = null, DEB = [], PLAYER_KB = null;
export async function initPhysics() {
  try {
    await RAPIER.init();
    RW = new RAPIER.World({ x: 0, y: -620, z: 0 });
    RW.createCollider(RAPIER.ColliderDesc.cuboid(1e5, 10, 1e5).setTranslation(0, -10, 0).setFriction(.8).setRestitution(.35));
    PLAYER_KB = RW.createRigidBody(RAPIER.RigidBodyDesc.kinematicPositionBased().setTranslation(0, 14, 0));
    RW.createCollider(RAPIER.ColliderDesc.capsule(10, 22).setRotation({ x: 0, y: 0, z: Math.SQRT1_2, w: Math.SQRT1_2 }), PLAYER_KB);
    for (let i = 0; i < 160; i++) {
      const b = RW.createRigidBody(RAPIER.RigidBodyDesc.dynamic().setTranslation(0, -500, 0).setLinearDamping(.4).setAngularDamping(.6).setCcdEnabled(false));
      RW.createCollider(RAPIER.ColliderDesc.cuboid(3, 3, 3).setRestitution(.45).setFriction(.7).setDensity(.4), b);
      b.setEnabled(false); DEB.push({ b, life: 0, col: [1, 1, 1], s: 1, on: false });
    }
    return true;
  } catch (e) { console.warn('Rapier 初始化失敗，碎片物理關閉', e); RW = null; return false; }
}
let debI = 0;
function debris(x, h, z, n, col, spd, s) {
  if (!RW) return;
  for (let k = 0; k < n; k++) {
    const d = DEB[debI++ % DEB.length]; const a = Math.random() * TAU, v = spd * (.5 + Math.random() * .7);
    d.b.setEnabled(true); d.b.setTranslation({ x: x + Math.cos(a) * 4, y: h + 4, z: z + Math.sin(a) * 4 }, true);
    d.b.setLinvel({ x: Math.cos(a) * v, y: 160 + Math.random() * 220, z: Math.sin(a) * v }, true);
    d.b.setAngvel({ x: rnd(-12, 12), y: rnd(-12, 12), z: rnd(-12, 12) }, true);
    d.life = 1.6 + Math.random() * .8; d.col = col; d.s = (s || 1) * rnd(.7, 1.3); d.on = true;
  }
}
function physStep(dt) {
  if (!RW) return;
  if (P) PLAYER_KB.setNextKinematicTranslation({ x: P.x * U, y: 14, z: -P.y * U });
  RW.timestep = Math.min(dt, 1 / 30); RW.step();
  for (const d of DEB) if (d.on) { d.life -= dt; if (d.life <= 0) { d.on = false; d.b.setEnabled(false); } }
}
function shockPush(x, z, r, f) { if (!RW) return; for (const d of DEB) if (d.on) { const t = d.b.translation(), dx = t.x - x, dz = t.z - z, l = Math.hypot(dx, dz); if (l < r) d.b.applyImpulse({ x: dx / (l || 1) * f, y: f * .6, z: dz / (l || 1) * f }, true); } }

// ---------- 鏡頭：短邊半寬 = 原版 787 ----------
const CAM = { pitch: 56, fov: 34 };
function viewAt(d) {
  const p = CAM.pitch * Math.PI / 180, v = CAM.fov * Math.PI / 180, asp = innerWidth / innerHeight;
  const Hc = Math.sin(p) * d, dTop = Hc / Math.tan(Math.max(.05, p - v / 2)), dBot = Hc / Math.tan(p + v / 2), sTop = Hc / Math.sin(Math.max(.05, p - v / 2));
  return [d * Math.tan(v / 2) * asp, (dTop - dBot) / 2, sTop * Math.tan(v / 2) * asp];
}
let CAMD = 1000;
export function updateView() {
  const port = innerHeight > innerWidth; CAM.pitch = port ? 64 : 56;
  const p = CAM.pitch * Math.PI / 180, tv = Math.tan(CAM.fov * Math.PI / 360), asp = innerWidth / innerHeight, short = 787 * U;
  CAMD = port ? short / (tv * asp) : short * Math.sin(p) / tv;
  const v = viewAt(CAMD); G.view = [v[2] / U, v[1] / U];
}
const _pv = new THREE.Vector3();
export function projO(x, y, h) { _pv.set(x * U, h, -y * U).project(camera); return [(_pv.x * .5 + .5) * innerWidth, (-_pv.y * .5 + .5) * innerHeight, _pv.z]; }

// ---------- 模擬事件 → 特效 ----------
let lastSpark = 0, zoomPunch = 0, chromaK = 0, ambientFW = 2;
const _tc = new THREE.Color(), _tv = new THREE.Vector3();
function applyTheme(dt) { const T = theme(), k = 1 - Math.exp(-2.2 * dt); UNI.uBlk.value = 1536 * U * T.look.blk; UNI.uWalk.value += (T.look.walk - UNI.uWalk.value) * k; UNI.uTG.value.lerp(_tv.set(...T.g), k); UNI.uTGa.value.lerp(_tv.set(...T.ga), k); UNI.uTM.value.lerp(_tv.set(...T.m), k); UNI.uTMa.value.lerp(_tv.set(...T.ma), k); UNI.uTC.value.lerp(_tv.set(...T.c), k);
  hemi.color.lerp(_tc.set(T.sky), k); hemi.groundColor.lerp(_tc.set(T.gnd), k); moon.color.lerp(_tc.set(T.sun), k); moon.intensity += (T.sunI - moon.intensity) * k; scene.fog.color.lerp(_tc.set(T.fog), k); scene.background.lerp(_tc.set(T.bg), k);
  GRASS.mesh.material.color.lerp(_tc.setRGB(T.tuft[0], T.tuft[1], T.tuft[2]), k);
  if (theme().base === THEME[3] && G.state === 'play' && P && !LITE()) for (let i = 0; i < 2; i++) burst(PSY.coin, P.x * U + rnd(-420, 420), 120 + Math.random() * 200, -P.y * U + rnd(-520, 420), 1, [1, 1, 1]); }
// v2.18：解析度自動調整。以前只要有 3 秒低於 30 幀（開場編譯、iPhone 低耗電模式固定 30 幀都算）就整局降到 1.5 倍，3 倍螢幕上看起來很糊。
// 現在：預設用螢幕原生倍數（最高 3 倍）；開場 6 秒不算；平均低於 24 幀持續 4 秒才降一階；降到底還慢才精簡特效；夠快 25 秒會升回去
let slowT = 0, fastT = 0, RSI = 0, rsUps = 0, playT = 0, ft = 1 / 60; const RS = [1, .85, .7, .58];
export function updVisual(dt) {
  if (G.state === 'play' && !window.__PR) { playT += dt; ft += (dt - ft) * .05;
    if (playT > 6) { slowT = ft > 1 / 24 ? slowT + dt : Math.max(0, slowT - dt); fastT = ft < 1 / 50 ? fastT + dt : 0;
      if (slowT > 4) { slowT = 0; fastT = 0; if (RSI < RS.length - 1) { RSI++; try { resize(); } catch (e) { } } else window.AUTOLITE = true; }
      else if (fastT > 25 && RSI > 0 && rsUps < 2) { RSI--; rsUps++; fastT = 0; try { resize(); } catch (e) { } } } }
  applyTheme(dt);
  if (G.flash[3] > 0) G.flash[3] = Math.max(0, G.flash[3] - dt * 2.5);
  G.trauma = Math.max(0, Math.min(.7, G.trauma) - dt * 2.2); zoomPunch *= Math.exp(-6 * dt); chromaK = Math.max(0, chromaK - dt * 3);
  while (FXQ.length) fxEvent(FXQ.shift());
  let popB = 10;
  for (const e of DY) if (!e.fxd) { e.fxd = 1; const c = skinCol(e); if (popB-- > 0) RINGS.push({ x: e.x * U, y: e.y * U, r0: 4, r1: e.elite ? 90 : 30, life: .22, m: .22, col: [c[0] * .8 + .4, c[1] * .8 + .4, c[2] * .8 + .4] }); burst(PSY.goo, e.x * U, 10, -e.y * U, e.elite ? 26 : 9, c); debris(e.x * U, 10, -e.y * U, e.elite ? 7 : 2, c, e.elite ? 200 : 120, e.elite ? 1.4 : 1); if (e.elite) { G.trauma = Math.min(1, G.trauma + .3); shock.position.set(e.x * U, 10, -e.y * U); shock.explode(); } }
  // 每次命中：小火花（每幀上限，避免滿屏）
  hitBudget = 40;
  if (G.state === 'play' && !LITE() && P && P.moving && W.knife && Math.random() < .7) { const k = W.knife.arr[Math.floor(Math.random() * W.knife.arr.length)]; if (k) { const a = k.a * Math.PI / 180, r = 40 + Math.random() * 100; burst(PSY.clip, P.x * U + Math.cos(a) * r, 4, -(P.y * U + Math.sin(a) * r), 2, [.25, .55, .12]); } }
  // 背景煙火（獨立日之夜）
  ambientFW -= dt; if (ambientFW <= 0 && G.state !== 'title') { ambientFW = rnd(1.6, 3.4); const a = Math.random() * TAU; firework(G.cam[0] * U + Math.cos(a) * 520, G.cam[1] * U + 380 + Math.random() * 300, 260 + Math.random() * 120, pick(FWC), 46); }
  physStep(dt);
  // v2：割過的草不再長回來，條紋留到這一局結束，和覆蓋率一致
}
const FWC = [[1, .25, .3], [1, 1, 1], [.35, .55, 1], [1, .8, .3]];
function firework(x, y, h, col, n) { burst(PSY.fw, x, h, -y, n, col); burst(PSY.rise, x, h, -y, 6, [1, 1, 1]); FWL.push({ x, y, h, col, t: .35 }); }
const FWL = [];
export function onHitFx(e) { if (hitBudget-- <= 0) return; burst(PSY.hit, e.x * U, 18, -e.y * U, 5, [1, .95, .7]); if (e.elite || e.maxhp > 400) RINGS.push({ x: e.x * U, y: e.y * U, r0: 4, r1: 34, life: .16, m: .16, col: [1, 1, .85] }); }
function fxEvent(f) {
  const px = P ? P.x * U : 0, py = P ? P.y * U : 0;
  switch (f.k) {
    case 'spark': { const x = f.x * U, y = f.y * U; burst(PSY.spark, x, 22, -y, 12, [1, .85, .45]); RINGS.push({ x, y, r0: 6, r1: 70, life: .3, m: .3, col: [1, .9, .6] }); debris(x, 20, -y, 1, [.55, .3, .7], 220, .8); { const tn = performance.now() / 1000; if (0) { lastSpark = tn; } } if (0) { chromaK = Math.max(chromaK, .2); G.trauma = Math.min(.5, G.trauma + .08); } break; }
    case 'pot': { const x = f.x * U, y = f.y * U; burst(PSY.smoke, x, 14, -y, 6, [.5, .52, .56]); debris(x, 16, -y, 6, [.5, .55, .62], 170, 1.2); RINGS.push({ x, y, r0: 6, r1: 60, life: .3, m: .3, col: [1, .9, .6] }); break; }
    case 'lvup': RINGS.push({ x: px, y: py, r0: 10, r1: 170, life: .6, m: .6, col: [.5, .85, 1] }); burst(PSY.rise, px, 4, -py, 40, [.6, .9, 1]); shock.position.set(px, 10, -py); shock.explode(); zoomPunch = .06; break;
    case 'heal': RINGS.push({ x: px, y: py, r0: 10, r1: 90, life: .5, m: .5, col: [.4, 1, .5] }); burst(PSY.rise, px, 4, -py, 24, [.4, 1, .5]); break;
    case 'magnet': RINGS.push({ x: px, y: py, r0: 10, r1: 420, life: .6, m: .6, col: [.25, .45, .8] }); break;
    case 'newlawn': clearMow(); break;
    case 'blink': { const x = f.x * U, y = f.y * U; RINGS.push({ x, y, r0: 10, r1: 150, life: .3, m: .3, col: [.5, .9, 2] }); burst(PSY.spark, x, 26, -y, 22, [.6, .9, 1]); LT(f.x, f.y, 60, 380, 0x66aaff, 2.4); break; }
    case 'aggro': { const x = f.x * U, y = f.y * U; RINGS.push({ x, y, r0: 20, r1: 130, life: .35, m: .35, col: [2, .4, .3] }); break; }
    case 'pickblade': RINGS.push({ x: px, y: py, r0: 10, r1: 160, life: .35, m: .35, col: [1, .9, .9] }); burst(PSY.spark, px, 20, -py, 12, [1, 1, 1]); break;
    case 'die': chromaK = 1; G.trauma = 1; break;
    case 'zap': { const x = f.x * U, y = f.y * U; burst(PSY.zap, x, 8, -y, 14, [.75, .9, 1]); burst(PSY.spark, x, 14, -y, 6, [1, 1, .7]); debris(x, 12, -y, 1, [.3, .3, .35], 260, 1); STARG.flat(x, 30, -y, 150, 0, .7, .8, 1.2); RINGS.push({ x, y, r0: 8, r1: f.r * U * 2.2, life: .5, m: .5, col: [1, 1, 1.4] });    RINGS.push({ x, y, r0: 8, r1: f.r * U * 1.3, life: .35, m: .35, col: [.7, .85, 1] });  break; }
    case 'hurt': chromaK = Math.max(chromaK, .7); G.trauma = Math.min(1, G.trauma + .22); break;
    case 'perk': { RINGS.push({ x: px, y: py, r0: 10, r1: 300, life: .6, m: .6, col: [.4, 1, .6] }); burst(PSY.rise, px, 4, -py, 50, [.5, 1, .6]); zoomPunch = .06; G.flash = [.4, 1, .6, .15]; AU.S.evolve(); break; }
    case 'gift': { burst(PSY.coin, px, 60, -py, 20, [1, .3, .3]); burst(PSY.coin, px, 60, -py, 20, [.3, 1, .4]); AU.S.chest(); break; }
    case 'blizzard': { RINGS.push({ x: px, y: py, r0: 20, r1: 520 * U, life: .6, m: .6, col: [.6, .9, 1.6] }); for (let i = 0; i < 40; i++) { const a = Math.random() * TAU, d = Math.random() * 520 * U; burst(PSY.coin, px + Math.cos(a) * d, 30 + Math.random() * 60, -(py + Math.sin(a) * d), 1, [.9, .95, 1]); } break; }
    case 'honk': { if (f.hero === 'earl') { G.flash = [1, 1, .8, .3]; RINGS.push({ x: px, y: py, r0: 20, r1: 900, life: .7, m: .7, col: [1.4, 1.3, .6] }); burst(PSY.smoke, px, 60, -py, 26, [.9, .9, .9]); G.trauma = 1; zoomPunch = .08; break; } if (f.hero === 'barb') { burst(PSY.spark, px, 24, -py, 30, [1, 1, 1]); RINGS.push({ x: px, y: py, r0: 10, r1: 160, life: .3, m: .3, col: [1.6, .6, 1] }); G.trauma = Math.min(1, G.trauma + .3); break; } if (f.hero === 'santa') { G.flash = [.7, .9, 1, .4]; for (let i = 0; i < 80; i++) burst(PSY.coin, px + rnd(-500, 500), 40 + Math.random() * 200, -py + rnd(-600, 500), 1, [.9, .97, 1]); RINGS.push({ x: px, y: py, r0: 20, r1: 900, life: .7, m: .7, col: [.6, .9, 1.8] }); G.trauma = Math.min(1, G.trauma + .3); zoomPunch = .06; break; } if (f.hero === 'baby') { RINGS.push({ x: px, y: py, r0: 20, r1: f.R * U, life: .6, m: .6, col: [1.6, .6, 1] }); RINGS.push({ x: px, y: py, r0: 20, r1: f.R * U * .66, life: .45, m: .45, col: [1.6, .6, 1] }); RINGS.push({ x: px, y: py, r0: 20, r1: f.R * U * .33, life: .3, m: .3, col: [1.6, .6, 1] }); shock.position.set(px, 10, -py); shock.explode(); G.trauma = 1; zoomPunch = .1; G.flash = [1, .6, .8, .2]; break; } RINGS.push({ x: px, y: py, r0: 20, r1: HORN_R * U, life: .45, m: .45, col: [1, .85, .3] }); RINGS.push({ x: px, y: py, r0: 10, r1: HORN_R * U * .7, life: .32, m: .32, col: [1, 1, 1] }); shock.position.set(px, 10, -py); shock.explode(); G.trauma = Math.min(1, G.trauma + .4); zoomPunch = .07; burst(PSY.spark, px, 26, -py, 30, [1, .9, .4]); burst(PSY.smoke, px, 8, -py, 8, [.7, .7, .7]); G.flash = [1, .9, .5, .12]; break; }
    case 'streak': { const n = 2 + f.tier * 2; for (let i = 0; i < n; i++) { const a = Math.random() * TAU, r = 120 + Math.random() * 260; firework(px + Math.cos(a) * r, py + Math.sin(a) * r, 150 + Math.random() * 120, pick(FWC), 40 + f.tier * 10); } RINGS.push({ x: px, y: py, r0: 10, r1: 240 + f.tier * 60, life: .5, m: .5, col: [1, .85, .3] }); zoomPunch = .05 + f.tier * .012; G.trauma = Math.min(1, G.trauma + .18 + f.tier * .05); G.flash = [1, .85, .3, .1 + f.tier * .03]; break; }
    case 'elitekill': { const x = f.x * U, y = f.y * U; for (let i = 0; i < 3; i++) firework(x + rnd(-60, 60), y + rnd(-60, 60), 90 + i * 50, pick(FWC), 46); RINGS.push({ x, y, r0: 10, r1: 300, life: .55, m: .55, col: [1, .5, .9] }); chromaK = 1; zoomPunch = .09; G.flash = [1, 1, 1, .22]; AU.S.elite(); break; }
    case 'evolve': { for (let i = 0; i < 9; i++) firework(px + rnd(-300, 300), py + rnd(-200, 320), 140 + Math.random() * 200, pick(FWC), 60); RINGS.push({ x: px, y: py, r0: 10, r1: 520, life: .8, m: .8, col: [1, .85, .3] }); RINGS.push({ x: px, y: py, r0: 10, r1: 300, life: .5, m: .5, col: [1, 1, 1] }); shock.position.set(px, 10, -py); shock.explode(); burst(PSY.rise, px, 4, -py, 80, [1, .85, .3]); zoomPunch = .13; chromaK = 1; G.trauma = Math.min(1, G.trauma + .6); G.flash = [1, .9, .5, .35]; break; }
    case 'skfx': { const x = f.x * U, y = f.y * U, c = f.c, c1 = [Math.min(1, c[0]), Math.min(1, c[1]), Math.min(1, c[2])]; RINGS.push({ x, y, r0: 10, r1: f.R * U, life: .45, m: .45, col: c }); RINGS.push({ x, y, r0: 10, r1: f.R * U * .55, life: .3, m: .3, col: [1.6, 1.6, 1.6] }); burst(PSY.spark, x, 24, -y, 26, c1); burst(PSY.rise, x, 4, -y, 18, c1); for (let i = 0; i < (f.fw || 0); i++) firework(x + rnd(-260, 260), y + rnd(-160, 260), 120 + Math.random() * 160, pick(FWC), 46); zoomPunch = Math.max(zoomPunch, f.punch || .045); G.trauma = Math.min(1, G.trauma + (f.shake || .22)); if (f.punch) { G.flash = [c1[0], c1[1], c1[2], .08]; AU.S.boom(1); } break; }
    case 'fwboom': { const x = f.x * U, y = f.y * U, c = hex3(f.col); firework(x, y, 40, c, 54); RINGS.push({ x, y, r0: 8, r1: 270 * U, life: .35, m: .35, col: c }); burst(PSY.spark, x, 20, -y, 18, c); G.trauma = Math.min(1, G.trauma + .14); AU.S.boom(1); AU.S.crackle(); break; }
    case 'altar': { G.flash = [1, .3, .2, .12]; AU.S.react(); break; }
    case 'flee': { burst(PSY.smoke, px, 14, -py, 20, [.8, .8, .8]); RINGS.push({ x: px, y: py, r0: 10, r1: 300, life: .5, m: .5, col: [.7, .9, 1.2] }); break; }
    case 'eskill': { const x = f.x * U, y = f.y * U; RINGS.push({ x, y, r0: 10, r1: 110, life: .35, m: .35, col: f.c }); burst(PSY.spark, x, 22, -y, 14, [Math.min(1, f.c[0]), Math.min(1, f.c[1]), Math.min(1, f.c[2])]); break; }
    case 'bosswarn': { G.flash = [1, .1, .1, .25]; G.trauma = Math.min(1, G.trauma + .3); break; }
    case 'bossin': { const x = f.x * U, y = f.y * U; burst(PSY.smoke, x, 14, -y, 20, [.6, .5, .45]); debris(x, 20, -y, 12, [.4, .3, .2], 320, 1.6); RINGS.push({ x, y, r0: 10, r1: 360, life: .6, m: .6, col: [1, .3, .2] }); shock.position.set(x, 10, -y); shock.explode(); G.trauma = 1; zoomPunch = .1; AU.S.boom(2); break; }
    case 'bosstele': { const x = f.x * U, y = f.y * U; RINGS.push({ x, y, r0: 200, r1: 20, life: .8, m: .8, col: [1, .2, .15] }); AU.S.react(); break; }
    case 'bossland': { const x = f.x * U, y = f.y * U; burst(PSY.smoke, x, 10, -y, 12, [.6, .55, .5]); RINGS.push({ x, y, r0: 10, r1: 260, life: .4, m: .4, col: [1, .7, .4] }); G.trauma = Math.min(1, G.trauma + .45); AU.S.boom(1); break; }
    case 'bossseed': { const x = f.x * U, y = f.y * U; burst(PSY.goo, x, 30, -y, 30, [.95, .92, .6]); RINGS.push({ x, y, r0: 10, r1: 200, life: .4, m: .4, col: [.9, .9, .5] }); break; }
    case 'bossdead': { const x = f.x * U, y = f.y * U; for (let i = 0; i < 14; i++) firework(x + rnd(-320, 320), y + rnd(-240, 320), 120 + Math.random() * 240, pick(FWC), 64); debris(x, 30, -y, 30, [.9, .8, .4], 420, 1.8); burst(PSY.goo, x, 30, -y, 60, [1, .9, .5]); RINGS.push({ x, y, r0: 10, r1: 700, life: 1, m: 1, col: [1, .85, .3] }); shock.position.set(x, 10, -y); shock.explode(); G.trauma = 1; zoomPunch = .16; chromaK = 1; G.flash = [1, 1, 1, .5]; AU.S.elite(); AU.S.boom(2); AU.S.crackle(); break; }
    case 'block': { const a = f.a * Math.PI / 180, x = px + Math.cos(a) * 130, y = py + Math.sin(a) * 130; burst(PSY.spark, x, 22, -y, 30, [.6, .9, 1]); RINGS.push({ x, y, r0: 6, r1: 90, life: .3, m: .3, col: [.6, 1, 1.6] }); STARG.flat(x, 26, -y, 160, 0, .8, 1.3, 2); break; }
    case 'ult': { const c = BLADE_TIER[f.T][1] || [1, 1, 1], mx = Math.max(c[0], c[1], c[2]); G.flash = [c[0] / mx, c[1] / mx, c[2] / mx, .28]; zoomPunch = .09; G.trauma = Math.min(1, G.trauma + .45); shock.position.set(px, 10, -py); shock.explode(); RINGS.push({ x: px, y: py, r0: 20, r1: 300, life: .4, m: .4, col: c }); if (f.T === 3) AU.S.od(); else if (f.T === 5) { AU.S.whistle(); AU.S.crackle(); } else AU.S.boom(1); break; }
    case 'goldkill': { const x = f.x * U, y = f.y * U; burst(PSY.coin, x, 20, -y, 16, [1, .85, .3]); burst(PSY.rise, x, 6, -y, 8, [1, .8, .25]); RINGS.push({ x, y, r0: 4, r1: 60, life: .25, m: .25, col: [1.4, 1.1, .3] }); break; }
    case 'shard': { const x = f.x * U, y = f.y * U; if (f.big) { RINGS.push({ x, y, r0: 10, r1: 190 * U * 1.6, life: .4, m: .4, col: [1.2, .5, 1.8] }); G.trauma = Math.min(1, G.trauma + .15); AU.S.boom(1); } debris(x, 20, -y, f.big ? 12 : 7, [.72, .4, 1], 300, 1.3); burst(PSY.goo, x, 20, -y, 14, [.8, .5, 1]); STARG.flat(x, 26, -y, 150, 0, 1, .5, 1.6); burst(PSY.spark, x, 20, -y, 22, [.8, .45, 1]); RINGS.push({ x, y, r0: 6, r1: 190 * U, life: .25, m: .25, col: [.8, .4, 1.2] }); break; }
    case 'tierup': { const c = BLADE_TIER[bladeTier()][1] || [1, 1, 1]; for (let i = 0; i < 6; i++) firework(px + rnd(-240, 240), py + rnd(-160, 260), 140 + Math.random() * 160, [Math.min(1, c[0]), Math.min(1, c[1]), Math.min(1, c[2])], 56); RINGS.push({ x: px, y: py, r0: 10, r1: 420, life: .7, m: .7, col: c }); shock.position.set(px, 10, -py); shock.explode(); zoomPunch = .1; G.trauma = Math.min(1, G.trauma + .5); G.flash = [Math.min(1, c[0]), Math.min(1, c[1]), Math.min(1, c[2]), .3]; V2.hs = Math.max(V2.hs, .1); V2.slow = .5; break; }
    case 'temper': { RINGS.push({ x: px, y: py, r0: 140, r1: 20, life: .4, m: .4, col: BLADE_TIER[bladeTier()][1] || [1, 1, 1] }); burst(PSY.spark, px, 22, -py, 36, [1, .9, .5]); zoomPunch = .05; G.trauma = Math.min(1, G.trauma + .2); break; }
    case 'evobox': { RINGS.push({ x: px, y: py, r0: 10, r1: 360, life: .7, m: .7, col: [1, .85, .3] }); G.flash = [1, .85, .3, .15]; break; }
    case 'blackout': G.flash = [0, 0, .04, .42]; break;
    case 'win': { for (let i = 0; i < 10; i++) firework(px + rnd(-400, 400), py + rnd(-300, 400), 160 + Math.random() * 200, pick(FWC), 60); break; }
  }
}
const RINGS = [];
export function resetVisual() { RINGS.length = 0; FWL.length = 0; for (const d of DEB) { d.on = false; d.b.setEnabled(false); } clearMow(); }

// ---------- 畫各種東西 ----------
function skinOf(e) { return e.sk || OSKIN[e.D.prefab] || OSKIN[1]; }
function skinCol(e) { const s = skinOf(e), b = { weed: [.35, .85, .3], puff: [.95, .92, .6], gnome: [.3, .5, .95], thorn: [.75, .4, .25], spitter: [.7, .35, .9], brute: [.4, .85, .3] }[s[0]] || [.5, .9, .5]; const t = s[1] || [1, 1, 1]; return [Math.min(1, b[0] * t[0]), Math.min(1, b[1] * t[1]), Math.min(1, b[2] * t[2])]; }
function drawWorld(t) {
  const TH = theme(), KB = TH.look.blk, BI = TH.biome, TILE = 1536 * U, m = 160, cx = G.cam[0] * U, cy = G.cam[1] * U, vx = G.view[0] * U + m, vy = G.view[1] * U + m * 2;
  for (let tx = Math.floor((cx - vx) / TILE); tx <= Math.floor((cx + vx) / TILE); tx++) for (let ty = Math.floor((cy - vy) / TILE); ty <= Math.floor((cy + vy) / TILE); ty++) {
    const rn = mulberry(((tx * 7919 + ty * 104729) ^ 0x5bd1e995 ^ TH.seed) >>> 0), bx = tx * TILE, by = ty * TILE;
    if ((((tx % KB) + KB) % KB) === 0 && (((ty % KB) + KB) % KB) === 0) { MD.m_lamp.add(bx + 34, 0, -(by + 34), 0, 1); LT(bx + 34, by + 34, 105, 520, theme().lamp, 2.2); }
    // 一段白籬笆
    if (rn() < BI.fence) { const fx = bx + 120 + rn() * (TILE - 300), fy = by + 80 + rn() * (TILE - 160), horiz = rn() < .5; for (let k = 0; k < 4; k++) MD.m_fence.add(horiz ? fx + k * 38 : fx, 0, -(horiz ? fy : fy + k * 38), horiz ? 0 : Math.PI / 2, 1); }
    const n = Math.round((7 + Math.floor(rn() * 5)) * TH.look.dens), c1 = BI.bush, c2 = c1 + BI.pink, c3 = c2 + BI.flag, c4 = c3 + BI.mail, c5 = c4 + BI.yel;
    for (let i = 0; i < n; i++) {
      const x = bx + 60 + rn() * (TILE - 120), y = by + 60 + rn() * (TILE - 120), s = rn(), k = rn();
      if (Math.abs(x - cx) > vx || Math.abs(y - cy) > vy) continue;
      if (k < c1) MD.m_bush.add(x, 0, -y, s * 6.28, .7 + s * .6, 0, 1, 1, 1, 0, 0, TH.bush);
      else if (k < c2) MD.m_bush.add(x, 0, -y, s * 6.28, .5, 0, 1, .6, 1, 0, 0, [1.4, .55, .75]);
      else if (k < c3) MD.flagpole.add(x, 0, -y, 0, .9);
      else if (k < c4) MD.m_mailbox.add(x, 0, -y, s * 6, 1);
      else if (k < c5) MD.m_bush.add(x, 0, -y, s * 6.28, BI.yel > .3 ? .8 + s * .5 : .45, 0, 1, BI.yel > .3 ? 1.5 : .5, 1, 0, 0, [1.3, 1.2, .5]);
    }
  }
}
function drawEnemy(e, t, dying) {
  const s = skinOf(e), mesh = e.boss && (MD[e.bmesh] || (e.BD && MD[e.BD.alt])) || MD[SKIN[s[0]]]; if (!mesh) return;
  const x = e.x * U, y = e.y * U, rr = e.r * U;
  let sc = e.boss ? e.vs * (1 + (e.ch === 1 ? Math.sin(t * 60) * .05 : 0)) : rr * 1.15 / mesh.r * (e.elite ? 1.9 : 1);
  const sq = 1 + (e.sq > 0 ? e.sq * .25 : 0), bob = Math.abs(Math.sin(e.t * 9 + e.uid)) * 3;
  let tint = s[1]; const gold = e.D.drop[0] && e.D.drop[0].i === 1012;
  if (gold) tint = [1.6, 1.25, .45];
  if (e.trait) tint = e.trait === 'pois' ? [.5, 1.9, .4] : e.trait === 'boom' ? [2.2, .5, .3] : [2, 1.8, .4];
  if (e.mini || e.capt) tint = e.et.c; else if (e.rank === 2) tint = [1.5, 1.15, .75];
  if (e.boss) { MD.crown.add(x, e.vs * ({ b0: 92, b1: 68, b2: 70, b3: 114, b4: 92, b5: 94, b6: 80, b7: 92, b8: 104, b9: 88, b10: 104, b11: 86, b12: 96, b13: 72, b14: 70, b15: 90, b16: 70, b17: 50, b18: 92, b19: 64 }[MD[e.bmesh] ? e.bmesh : e.BD && e.BD.alt] || 90) + 10 + Math.sin(t * 3) * 4, -y, t * 1.5, e.vs * .55); tint = e.ch === 1 || e.ch === 3 ? [2.2, .5, .4] : e.btint || (!MD[e.bmesh] && e.BD && e.BD.alt ? e.BD.tint : null); { const R2 = e.koff2 ? (e.koff2 + e.klen2 / 2) * U : e.r * U * 2, pu = 1 + Math.sin(t * 4) * .06; HALO.flat(x, 2, -y, R2 * 2.3 * pu, t, .16, .02, .02); RINGG.flat(x, 3, -y, R2 * 2.05, t * .6, .7, .1, .08); RINGG.flat(x, 3.5, -y, R2 * 1.2, -t * .9, .5, .18, .06); if (e.ph2) RINGG.flat(x, 4, -y, R2 * 2.3 * pu, t * 1.4, .8, .3, .1); LT(x, y, 90, 700, 0xff4030, 1.2); if (e.beamT > 0) { const warn = e.beamT >= 3; for (let i = 1; i <= 22; i++) { const bx = x + Math.cos(e.beamA) * i * 68 * U, by = y + Math.sin(e.beamA) * i * 68 * U; if (warn) HALO.flat(bx, 6, -by, 30, 0, .5, .1, .1); else { HALO.flat(bx, 8, -by, 60, 0, .8, .15, .1); STARG.flat(bx, 9, -by, 44, t * 9 + i, 1, .45, .2); } } } } }
  if (e.burn > 0 && !dying) { tint = [2.2, .7, .15]; burst(PSY.rise, x + rnd(-8, 8), 16, -y, 1, Math.random() < .5 ? [1, .4, .05] : [1, .8, .2]); if (Math.random() < .1) burst(PSY.smoke, x, 34, -y, 1, [.2, .18, .18]); HALO.flat(x, 2, -y, rr * 4.5, t * 4, .7, .25, .03); }
  if (e.frz > 0) { e.frz -= .016; tint = [.5, 1.2, 1.9]; } else if (e.stun > 0) { const b = tint || [1, 1, 1]; tint = [b[0] * .6 + .7, b[1] * .6 + .6, b[2] * .6 + .15]; }
  let fl = e.flash > 0 ? e.flash : 0;
  if (dying) { const k = clamp(e.dt / .8, 0, 1); tint = [lerp(1, .2, k), lerp(1, 1.4, k), lerp(1, 1.5, k)]; fl = (1 - k) * .4; sc *= 1 - k * .7; }
  if (!e.b0) e.b0 = t; const ag = t - e.b0; if (ag < .32 && !dying) { const q = ag / .32 - 1; sc *= 1 + 2.70158 * q * q * q + 1.70158 * q * q; }
  let rx = 0, rz = Math.sin(e.t * 9 + e.uid) * .17, hop = 0;
  if (e.stun > 0) rz = Math.sin(t * 34 + e.uid) * .32;
  if (dying) { const k = clamp(e.dt / .8, 0, 1); hop = Math.sin(k * Math.PI) * 46; rx = k * 7; rz = k * 3; }
  mesh.add(x, (s[0] === 'puff' ? 8 : 0) + bob + hop, -y, e.face, sc, fl, sq, 1 / sq, sq, rx, rz, tint);
  if (dying) return;
  if (gold && !e.boss) { HALO.flat(x, 1.5, -y, rr * 4, t, .9, .7, .25); LT(x, y, 40, 260, 0xffc84a, 1.6); }
  if (e.elite || e.mini) HALO.flat(x, 1.5, -y, rr * 5.5, t, ...(e.mini ? [.9, .5, .1] : e.kn.length ? [.6, .25, .8] : [.9, .2, .1]));
  if (e.kn.length) { const B = EBLADE[e.kb] || EBLADE.thorn, spin = e.spinT > 0, off = (e.koff || OCOL.eknife.off) * (spin && !e.elite ? 1.6 : 1), len = e.klen || OCOL.eknife.len, hero = B.m !== 'eblade', r0 = hero ? 0 : (off - len / 2) * U, ks = hero ? (off + len / 2) * U / 170 : len / OCOL.eknife.len;
    for (const q of e.kn) { const a = (q.ring ? q.a - e.ka * .7 : q.a + e.ka) * Math.PI / 180, kq = q.ring ? (e.koff2 + e.klen2 / 2) * U / 170 : ks; if (e.boss) { const RR = (q.ring ? e.koff2 + e.klen2 / 2 : (e.koff || 0) + (e.klen || 0) / 2) * U, gx = x + Math.cos(a) * RR, gy = y + Math.sin(a) * RR; STARG.flat(gx, 34, -gy, q.ring ? 70 : 52, t * 3, 1.5, .4, .2); HALO.flat(gx, 6, -gy, q.ring ? 60 : 44, t * 2, .8, .12, .08); } MD[B.m] /* v2.38：怪的刀模型一律跟名字（刀階）走，系別不換模型 */.add(x + Math.cos(a) * r0, e.boss ? (q.ring ? 30 : 46) : 22, -(y + Math.sin(a) * r0), a, kq * (spin ? 1.2 : 1), spin ? .3 : e.kcd > .1 ? .2 : 0, 1, hero ? 1.5 : 1, 1, 0, 0, e.bel && BFAM[e.bel.f].t && !hero ? BFAM[e.bel.f].t : B.m === 'eblade' && e.et ? e.et.c : e.boss ? [1, .82, .78] : null); if (q.ring && e.boss) SWOOSH.flat(x, 28, -y, (e.koff2 + e.klen2 / 2) * U * 2.05, -a - .55, .5, .12, .1); }
    if (e.elite) LT(x, y, 50, 260, 0xb05cff, 1.2); }
}
function drawEnemies(t) {
  const vx = G.view[0] + 220, vy = G.view[1] + 280;
  for (const e of EN) { if (Math.abs(e.x - G.cam[0]) > vx || Math.abs(e.y - G.cam[1]) > vy) continue; drawEnemy(e, t, false); }
  for (const e of DY) drawEnemy(e, t, true);
}
function drawPlayer(t) {
  const x = P.x * U, y = P.y * U, dead = G.state === 'dying' || G.state === 'revive' || (G.state === 'result' && !G.won);
  const blink = (P.inv > 0 && Math.floor(t * 16) % 2 === 0) ? .8 : P.hitT > .2 ? .6 : 0, bob = P.moving ? Math.abs(Math.sin(t * 16)) * 1.4 : 0;
  const hk = P.honkT > 0 ? Math.sin((1 - P.honkT / .35) * Math.PI) : 0;
  let dfc = P.face - (drawPlayer.f === undefined ? P.face : drawPlayer.f); while (dfc > Math.PI) dfc -= TAU; while (dfc < -Math.PI) dfc += TAU; drawPlayer.f = P.face; drawPlayer.roll = (drawPlayer.roll || 0) * .86 + clamp(dfc * 2.2, -.4, .4) * .14;
  const eng = Math.sin(t * 46) * .7 + (P.moving ? Math.sin(t * 23) * .5 : 0);
  if (P.moving && !dead && !LITE() && Math.random() < .22) burst(PSY.smoke, x - Math.cos(P.face) * 34, 16, -(y - Math.sin(P.face) * 34), 1, [.55, .56, .6]);
  const HR = V2.hero || HERO[0]; if (HR.id === 'santa' && !LITE() && Math.random() < .5) burst(PSY.coin, x + rnd(-40, 40), 60 + Math.random() * 40, -y + rnd(-40, 40), 1, [1, 1, 1]);
  { const car = carId(); if (car !== 'mower' && MD['m_car_' + car]) { MD['m_car_' + car].add(x, bob + eng, -y, P.face, HR.sc * .8, blink, 1 + hk * .28, 1 - hk * .22, 1 + hk * .28, dead ? 1.2 : drawPlayer.roll, 0, null); MD['m_r_' + HR.mesh.slice(2)].add(x, bob + eng, -y, P.face, HR.sc * .8, blink, 1 + hk * .28, 1 - hk * .22, 1 + hk * .28, dead ? 1.2 : drawPlayer.roll, 0, null); } else MD[HR.mesh].add(x, bob + eng, -y, P.face, HR.sc * .8, blink, 1 + hk * .28, 1 - hk * .22, 1 + hk * .28, dead ? 1.2 : drawPlayer.roll, 0, PAINT[STORE.paint || 0][1]); }
  if (P.hornCd <= 0 && G.state === 'play') HALO.flat(x, 1.2, -y, 150, t * 1.5, .5, .4, .1);
  LT(x + Math.cos(P.face) * 90, y + Math.sin(P.face) * 90, 34, 420, 0xfff1d6, 2.4);
  if (MAGNET_T > 0) HALO.flat(x, 2, -y, 260, t * 2, .12, .22, .45);
  if (P.moving) mowStamp(x, -y, 34);
}
const _up = new THREE.Vector3(0, 1, 0), _p3 = new THREE.Vector3(), _s3 = new THREE.Vector3();
function ax0(A, B, k, i) { const j = k < 1 ? (Math.sin((A[0] + B[1]) * .37 + k * 9 + clock.t * 40) * 14) : 0; return i === 0 ? lerp(A[0], B[0], k) * U + j : -lerp(A[1], B[1], k) * U + j; }
const SWA = 0; // 殘影貼圖相對刀身的角度
function drawWeapons(t) {
  const hot = V2.fxT > 0 || V2.stormT > 0 || V2.shieldT > 0, DIMT = hot ? null : [.7, .7, .7]; GQ = hot ? 1 : .1; PQ = hot ? 1 : 0;
  try { drawWeapons0(t, DIMT); } finally { GQ = 1; PQ = 1; }
}
function drawWeapons0(t, DIMT) {
  const px = P.x * U, py = P.y * U, K = W.knife;
  if (K) for (const k of K.arr) {
    const a = k.a * Math.PI / 180, ca = Math.cos(a), sa = Math.sin(a);
    const TR = bladeTier(), BTm = myBt(), EL = null, bt = BLADE_TIER[TR][1], BLn = TR === 19 ? 172 : TR === 0 ? 108 : 146;
    if (k.flash > 0) k.flash -= .016;
    MD['blade' + TR].add(px, 15, -py, a, 1.12, k.flash > 0 ? .3 : 0, 1, 1.5, 1, 0, 0, DIMT); /* v2.38：附魔不改刀的樣子，只在頭上顯示附魔和秒數 */ if (BTm.f < 4 && Math.random() < .16 + .04 * BTm.g) { const f = BTm.f; if (f === 0) burst(PSY.rise, px, 18, -py, 2, [2, .7, .15]); else if (f === 1) burst(PSY.spark, px, 18, -py, 2, [.6, 1.6, 2.2]); else if (f === 2) burst(PSY.zap, px, 18, -py, 2, [2, 1.8, .4]); else burst(PSY.goo, px, 18, -py, 2, [.5, 1.9, .4]); } /* v2.38：附魔只加特效：火焰火星、冰霜晶光、雷電電花、毒液泡泡 */
    if (bt) { const mx = Math.max(bt[0], bt[1], bt[2]), sk = Math.min(1, 5 / K.arr.length) * (TR >= 3 ? 1.1 : .75); SWOOSH.flat(px, 17, -py, BLn * 2.25, a + SWA, (bt[0] / mx) ** 2.4 * sk, (bt[1] / mx) ** 2.4 * sk, (bt[2] / mx) ** 2.4 * sk); }
    if (!LITE()) { const rr = 50 + Math.random() * (BLn - 50), bx = px + ca * rr, bz = -(py + sa * rr), tx = px + ca * BLn, tz = -(py + sa * BLn);
      if (TR === 1) burst(PSY.trail, tx, 17, tz, 1, [.3, .6, 1]);
      if (TR === 2) { burst(PSY.coin, bx, 18, bz, 1, [.85, .5, 1]); if (Math.random() < .12) STARG.flat(tx, 22, tz, 46, t * 5, .9, .5, 1.4); }
      if (TR === 3) { burst(PSY.rise, bx, 14, bz, 2, Math.random() < .5 ? [1, .4, .05] : [1, .8, .2]); burst(PSY.goo, tx, 16, tz, 1, [1, .5, .1]); if (Math.random() < .35) burst(PSY.smoke, bx, 26, bz, 1, [.22, .18, .18]); HALO.flat(px + ca * 90, 16, -(py + sa * 90), 130, t * 3, .8, .28, .04); }
      if (TR === 4) { burst(PSY.coin, bx, 20, bz, 1, [1, .85, .3]); STARG.flat(tx, 24, tz, 30 + 26 * Math.abs(Math.sin(t * 7 + k.uid)), t * 2, 1.2, .95, .35); }
      if (TR === 5) { burst(PSY.trail, bx, 17, bz, 1, [[1, .2, .25], [1, 1, 1], [.25, .45, 1]][(k.uid + (t * 8 | 0)) % 3]); STARG.flat(tx - ca * 16, 24, tz + sa * 16, 70, -a, 1.3, 1.3, 1.5); }
      if (TR === 19) { HALO.flat(px + ca * 100, 17, -(py + sa * 100), 150, 0, .3, .6, .85); burst(PSY.trail, bx, 17, bz, 2, [.75, .95, 1]); } }
    for (const f of [.4, .7, .97]) mowStamp(px + ca * 140 * f, -(py + sa * 140 * f), 13);
    if (!LITE()) { if (Math.random() < .35) burst(PSY.clip, px + ca * 120, 5, -(py + sa * 120), 2, Math.random() < .5 ? [.3, .7, .15] : [.5, .9, .25]); }
  }
  if (V2.ring && K) for (const k of V2.ring.arr) { const a = k.a * Math.PI / 180; MD.blade.add(px, 21, -py, a, .64, .35); burst(PSY.trail, px + Math.cos(a) * 86, 22, -(py + Math.sin(a) * 86), 1, [1, .8, .3]); }
  if (V2.ring && K) { RINGG.flat(px, 3, -py, 190, 0, .5, .36, .1); LT(px, py, 30, 240, 0xffc040, 1.4); }
  if (K && bladeTier() >= BT_MAX && K.arr.length > 1) { const pts = K.arr.map(k => { const a = k.a * Math.PI / 180; return [P.x + Math.cos(a) * 375 * 1.25, P.y + Math.sin(a) * 375 * 1.25]; }); pts.push(pts[0]); V2.arcDraw = { pts, t: .2 }; } else V2.arcDraw = null;
  // 外圈齒輪
  if (K && V2.gearN) { const R = gearR() * U, c = BLADE_TIER[bladeTier()][1] || [1, 1, 1], mx = Math.max(c[0], c[1], c[2]); for (let i = 0; i < V2.gearN; i++) { const a = (V2.gearA + i * 360 / V2.gearN) * Math.PI / 180, gx = px + Math.cos(a) * R, gy = py + Math.sin(a) * R; MD.gear.add(gx, 15, -gy, -t * 16 + i, 1.15, 0, 1, 1.4, 1, 0, 0, [c[0] / mx * 1.5 + .2, c[1] / mx * 1.5 + .2, c[2] / mx * 1.5 + .2]); mowStamp(gx, -gy, 26); HALO.flat(gx, 3, -gy, 70, t * 6, c[0] / mx * .3, c[1] / mx * .3, c[2] / mx * .3); if (!LITE()) { burst(PSY.trail, gx, 16, -gy, 1, [Math.min(1, c[0] / mx), Math.min(1, c[1] / mx), Math.min(1, c[2] / mx)]); if (Math.random() < .5) burst(PSY.clip, gx, 5, -gy, 2, [.4, .8, .2]); } } RINGG.flat(px, 2.2, -py, R * 2.1, 0, .05, .07, .1); }
  // 大招
  GQ = 1; PQ = 1; // 以下是技能、敵人招式、首領標記：照常顯示
  for (const w of V2.waves) { const x = w.x * U, y = w.y * U, k = 1 - w.r / w.max, c = w.coin ? [1.6, 1.2, .3] : [.5, .9, 1.8]; RINGG.flat(x, 6, -y, w.r * U * 2, 0, c[0] * (.4 + k), c[1] * (.4 + k), c[2] * (.4 + k)); RINGG.flat(x, 6, -y, w.r * U * 1.8, 0, c[0] * k * .6, c[1] * k * .6, c[2] * k * .6); for (let i = 0; i < 6; i++) { const a = Math.random() * TAU; burst(w.coin ? PSY.coin : PSY.spark, x + Math.cos(a) * w.r * U, 14, -(y + Math.sin(a) * w.r * U), 2, w.coin ? [1, .85, .3] : [.7, .9, 1]); } LT(x, y, 60, 700, w.coin ? 0xffd24a : 0x9fd0ff, 4 * k + 1); }
  for (const c of V2.rain) { const x = c.x * U, y = c.y * U, k = clamp(c.t / c.t0, 0, 1), h = 30 + k * 520; STARG.flat(x, h, -y, 90, t * 6, 1.1, .5, 1.8); HALO.flat(x, 2, -y, 150 * (1 - k) + 30, 0, .4, .15, .6); burst(PSY.trail, x, h, -y, 2, [.85, .5, 1]); }
  if (V2.breath) { const b = V2.breath, ba = b.a * Math.PI / 180, bx = Math.cos(ba), by = Math.sin(ba); for (let i = 0; i < 16; i++) { const d = (60 + Math.random() * 800) * U, sp = (Math.random() - .5) * .62 * d, fx = px + bx * d - by * sp, fy = py + by * d + bx * sp; burst(PSY.rise, fx, 10 + Math.random() * 20, -fy, 1, Math.random() < .4 ? [1, .3, .04] : Math.random() < .6 ? [1, .6, .1] : [1, .9, .4]); if (i < 3) burst(PSY.goo, fx, 20, -fy, 2, [1, .5, .1]); } for (const f of [.25, .5, .78]) HALO.flat(px + bx * 860 * U * f, 8, -(py + by * 860 * U * f), 260 * (.6 + f), t * 5, 1.1, .4, .05); LT(px + bx * 300 * U, py + by * 300 * U, 60, 900, 0xff6a1a, 7); G.trauma = Math.max(G.trauma, .3); }
  for (const f of V2.fires) { const x = f.x * U, y = f.y * U, k = Math.min(1, f.t / .6); HALO.flat(x, 2, -y, 95 * k, t * 2 + f.x, .9 * k, .3 * k, .04 * k); if (Math.random() < .5) burst(PSY.rise, x + rnd(-14, 14), 4, -y + rnd(-14, 14), 1, Math.random() < .5 ? [1, .35, .05] : [1, .75, .15]); if (Math.random() < .06) burst(PSY.smoke, x, 20, -y, 1, [.2, .17, .17]); }
  if (V2.fires.length) { const f = V2.fires[V2.fires.length - 1]; LT(f.x * U, f.y * U, 30, 380, 0xff6a1a, 2.6); }
  for (const c of (V2.arcDraw ? V2.chains.concat([V2.arcDraw]) : V2.chains)) { const al = c.t / .28; for (let i = 0; i + 1 < c.pts.length; i++) { const A = c.pts[i], B = c.pts[i + 1]; let ax = A[0] * U, az = -A[1] * U; const bx = B[0] * U, bz = -B[1] * U; for (let s = 1; s <= 4; s++) { const k = s / 4, nx = ax0(A, B, k, 0) , nz = ax0(A, B, k, 1); _v.set(nx - ax, 0, nz - az); const L = _v.length() || 1; _q.setFromUnitVectors(_up, _v.normalize()); _m.compose(_p3.set((ax + nx) / 2, 24, (az + nz) / 2), _q, _s3.set(5 * al + 1, L, 5 * al + 1)); BOLT.set(_m, 2.4 * al, 2.6 * al, 3 * al); ax = nx; az = nz; } } }
  if (K && K.arr.length) { const TR = bladeTier(); if (TR === 3) LT(px, py, 36, 420, 0xff7a1a, 3.2); if (TR === 4) LT(px, py, 36, 380, 0xffd24a, 2.2); if (TR === 19) LT(px, py, 40, 520, 0xcfefff, 4); if (TR === 2) LT(px, py, 36, 360, 0xb77bff, 2); }
  { const cx = G.cam[0], cy = G.cam[1], vx = G.view[0] + 300, vy = G.view[1] + 500, E = HB + 60; // 地圖邊界的圍籬
    for (const sx of [-1, 1]) if (Math.abs(sx * E - cx) < vx) for (let y = Math.max(-E, Math.floor((cy - vy) / 110) * 110); y <= Math.min(E, cy + vy); y += 110) MD.m_fence.add(sx * E * U, 0, -y * U, Math.PI / 2, 1.5, 0, 1, 1.6, 1, 0, 0, [1.3, 1.1, .9]);
    for (const sy of [-1, 1]) if (Math.abs(sy * E - cy) < vy) for (let x = Math.max(-E, Math.floor((cx - vx) / 110) * 110); x <= Math.min(E, cx + vx); x += 110) MD.m_fence.add(x * U, 0, -sy * E * U, 0, 1.5, 0, 1, 1.6, 1, 0, 0, [1.3, 1.1, .9]); }
  if (V2.shieldT > 0) { RINGG.flat(P.x * U, 30, -P.y * U, 150, t * 2, .5, 1.2, 2); HALO.flat(P.x * U, 28, -P.y * U, 150, 0, .1, .3, .6); }
  if (0 && V2.arena) { const A = V2.arena, n = 112, up = A.up, ek = 1 - (1 - up) * (1 - up); for (let i = 0; i < n; i++) { const a = i / n * TAU, fx = (A.x + Math.cos(a) * ARENA_R) * U, fy = (A.y + Math.sin(a) * ARENA_R) * U; MD.m_fence.add(fx, -40 * (1 - ek), -fy, -a + Math.PI / 2, 1.35, 0, 1, 1.5, 1, 0, 0, [2.6, 2.5, 2.4]); } }
  // 首領祭壇：光柱加光圈
  if (V2.altar) { const x = V2.altar.x * U, y = V2.altar.y * U, pu = .7 + .3 * Math.sin(t * 5); _m.compose(_v.set(x, 300, -y), _q.identity(), _s3.set(26, 600, 26)); PILLAR.set(_m, .45 * pu, .08 * pu, .05 * pu); RINGG.flat(x, 3, -y, 170 + 20 * Math.sin(t * 4), 0, .7, .15, .1); HALO.flat(x, 2, -y, 260, t, .3, .06, .04); STARG.flat(x, 60, -y, 120, t * 2, .6, .18, .12); LT(x, y, 80, 600, 0xff4030, 3); if (Math.random() < .4) burst(PSY.rise, x + rnd(-40, 40), 4, -y + rnd(-40, 40), 1, [1, .3, .2]); }
  // 敵人的子彈、跳砸落點
  for (const s of V2.shots) { const x = s.x * U, y = s.y * U; if (s.bl) { MD.blade4.add(x, 20, -y, t * 14 + s.x, .45, .2); HALO.flat(x, 18, -y, 40, 0, 1.6, .9, .2); } else if (s.slow) { HALO.flat(x, 18, -y, 34, t * 9, .3, .8, 1.8); STARG.flat(x, 18, -y, 46, t * 6, .5, .9, 1.6); } else { HALO.flat(x, 18, -y, 34, t * 9, 1.6, .25, .2); STARG.flat(x, 18, -y, 46, t * 6, 1.4, .5, .3); } }
  for (const p of V2.pools || []) { const x = p.x * U, y = p.y * U, k = Math.min(1, (p.t0 - p.t) / .6) * Math.min(1, p.t / .5), R = p.r * U * 2; HALO.flat(x, 2.5, -y, R * 1.1, t * .3, .12 * k, .5 * k, .08 * k); RINGG.flat(x, 3, -y, R * k, t * .5, .35, 1.3, .25); if (Math.random() < .2) burst(PSY.rise, x + rnd(-p.r, p.r) * U * .7, 6, -y + rnd(-p.r, p.r) * U * .7, 1, [.4, 1, .25]); }
  if (V2.slowT > 0) HALO.flat(P.x * U, 3, -P.y * U, 110, t * 2, .15, .7, .15);
  for (const s of V2.slams) { const x = s.x * U, y = s.y * U, k = 1 - s.t / s.t0; RINGG.flat(x, 3, -y, s.r * U * 2, 0, 1.4, .2, .15); RINGG.flat(x, 3, -y, s.r * U * 2 * k, 0, 1.6, .5, .2); HALO.flat(x, 2, -y, s.r * U * 2 * k, 0, .5 * k, .08, .05); }
  for (const b of V2.bombs || []) { const k = .5 + .5 * Math.sin(t * 22); HALO.flat(b.x * U, 2, -b.y * U, b.R * U * .9, t * 3, 1.2 * k, .5 * k, .15 * k); }
  for (const s of V2.stars) { const x = s.x * U, y = s.y * U, c = [[1.4, .3, .35], [1.4, 1.4, 1.4], [.4, .6, 1.5]][s.c % 3]; STARG.flat(x, 22, -y, 110 * (s.big || 1), t * 9, c[0], c[1], c[2]); HALO.flat(x, 20, -y, 60 * (s.big || 1), t * 9, c[0] * .5, c[1] * .5, c[2] * .5); burst(PSY.trail, x, 20, -y, 2, c); LT(x, y, 30, 200, 0xffffff, 1.2); }
  if (K && K.arr.length) { RINGG.flat(px, 2.5, -py, 300, 0, .05, .08, .13); LT(px, py, 26, 300, 0xbfe0ff, .9); }
  for (const w of W.list) {
    if (w.id === 204) for (const s of w.arr) {
      const x = px + s.x * U, y = py + s.y * U, a = s.st === 3 ? s.spin * Math.PI / 180 : (s.st === 0 ? (s.a + 90) * Math.PI / 180 : (s.a - 90) * Math.PI / 180);
      MD.club.add(x, 30 + (s.st === 0 ? Math.sin(t * 3 + s.x) * 4 : 0), -y, a, 1);
      { SWOOSH.flat(x, 34, -y, 150, a + Math.PI * .5, .1, .28, .38); }
      if (P.evo && P.evo.has(204)) { HALO.flat(x, 3, -y, 90, t * 4, .5, .38, .08); burst(PSY.trail, x, 30, -y, 1, [1, .85, .3]); }
      if (s.hurt) { HALO.flat(x, 3, -y, 70, t * 6, .14, .2, .32); if (Math.random() < .5) burst(PSY.trail, x + rnd(-30, 30), 30, -y + rnd(-30, 30), 1, [.6, .8, 1]); }
    }
    if (w.id === 205) for (const g of w.arr) {
      const x = g.x * U, y = g.y * U, a = Math.atan2(g.dy, g.dx);
      const es = eagleScale(); MD.eagle.add(x, 78, -y, a, es, 0, 1, 1, 1, Math.sin(t * 14) * .45, Math.sin(t * 5 + g.x) * .25);
      burst(PSY.trail, x - g.dx * 30, 66, -(y - g.dy * 30), 2, [1, .85, .4]); SWOOSH.flat(x, 40, -y, 150 * es, a + Math.PI * .65, .2, .15, .05); HALO.flat(x, 2, -y, 60 * es, 0, .08, .06, .02);
      if (g.inside && g.inside.size > (g._n || 0)) { RINGS.push({ x, y, r0: 10, r1: 90 * es, life: .25, m: .25, col: [1.3, 1, .4] }); burst(PSY.spark, x, 30, -y, 14, [1, .9, .5]); G.trauma = Math.min(1, G.trauma + .05); } g._n = g.inside ? g.inside.size : 0;
      LT(x, y, 64, 260, 0xffe0a0, 1.2);
    }
  }
  // 閃電：從天而降的鋸齒光柱
  for (const z of LZ) {
    const x = z.x * U, y = z.y * U, k = z.t / .4, a = Math.max(0, 1 - k);
    if (!z.fx) { z.fx = 1; FXQ.push({ k: 'zap', x: z.x, y: z.y, r: z.r }); z.pts = []; let cx = x, cz = -y; for (let i = 0; i <= 9; i++) { z.pts.push([cx + rnd(-16, 16), 520 - i * 58, cz + rnd(-16, 16)]); } z.pts[9] = [x, 0, -y]; }
    for (let i = 0; i < 9; i++) { const A = z.pts[i], B = z.pts[i + 1]; _v.set(B[0] - A[0], B[1] - A[1], B[2] - A[2]); const L = _v.length(); _q.setFromUnitVectors(new THREE.Vector3(0, 1, 0), _v.normalize()); _m.compose(new THREE.Vector3((A[0] + B[0]) / 2, (A[1] + B[1]) / 2, (A[2] + B[2]) / 2), _q, new THREE.Vector3(11 * a + 2, L, 11 * a + 2)); BOLT.set(_m, 3 * a, 3 * a, 3.4 * a); if (i > 2 && i % 2) { _m.compose(new THREE.Vector3((A[0] + B[0]) / 2 + (i * 37 % 60 - 30), (A[1] + B[1]) / 2 - 20, (A[2] + B[2]) / 2 + (i * 53 % 60 - 30)), _q, new THREE.Vector3(4 * a, L * 1.6, 4 * a)); BOLT.set(_m, 1.2 * a, 1.5 * a, 2.6 * a); } _m.compose(new THREE.Vector3((A[0] + B[0]) / 2, (A[1] + B[1]) / 2, (A[2] + B[2]) / 2), _q, new THREE.Vector3(40 * a, L, 40 * a)); BOLT.set(_m, .25 * a, .35 * a, .7 * a); }
    HALO.flat(x, 2, -y, z.r * U * 2.6 * (.7 + .5 * k), 0, .7 * a, .8 * a, 1 * a);
    LT(x, y, 80, 520, 0xcfe0ff, 6 * a);
  }
  // 煙火光束
  for (const b of BM) {
    const x = b.x * U, y = b.y * U, c = hex3(b.col), L = 100 * U * Math.min(2, b.sx) + 20, a = Math.atan2(b.dy, b.dx);
    _q.setFromEuler(_e.set(0, a, 0)); _m.compose(_v.set(x - b.dx * L / 2, 26, -(y - b.dy * L / 2)), _q, new THREE.Vector3(L, 9, 9)); BEAMG.set(_m, 3, 3, 3);
    _m.compose(_v.set(x - b.dx * L / 2, 26, -(y - b.dy * L / 2)), _q, new THREE.Vector3(L * 1.25, 30, 30)); BEAMG.set(_m, c[0] * 1.8, c[1] * 1.8, c[2] * 1.8);
    burst(PSY.trail, x, 26, -y, 4, c); burst(PSY.fw, x, 26, -y, 2, c); STARG.flat(x, 30, -y, 90, t * 8, c[0], c[1], c[2]);
    LT(x, y, 30, 200, new THREE.Color(c[0], c[1], c[2]).getHex(), 1.2);
  }
  for (const f of FK) MD.eblade.add(f.x * U, 22, -f.y * U, f.a * Math.PI / 180, 1, .5);
  for (let i = RINGS.length - 1; i >= 0; i--) { const r = RINGS[i]; const k = 1 - r.life / r.m, e = 1 - (1 - k) * (1 - k), rr = lerp(r.r0, r.r1, e) * 2; RINGG.flat(r.x, 3, -r.y, rr, 0, r.col[0] * (1 - k) * 1.5, r.col[1] * (1 - k) * 1.5, r.col[2] * (1 - k) * 1.5); }
  for (let i = FWL.length - 1; i >= 0; i--) { const f = FWL[i]; LT(f.x, f.y, f.h, 900, new THREE.Color(f.col[0], f.col[1], f.col[2]).getHex(), 3 * f.t / .35); }
}
const DTM = { 1: 'gemB', 2: 'gemG', 3: 'gemR', 4: 'star', 5: 'magnet', 6: 'nuke', 7: 'turkey', 8: 'bladeDrop', 9: 'coin', 10: 'coin', 11: 'coin' };
const GEMC = { 1: [.25, .6, 1], 2: [.3, 1, .45], 3: [1, .3, .4] };
function drawPickups(t) {
  const vx = G.view[0] + 150, vy = G.view[1] + 220;
  for (const p of PK) {
    if (Math.abs(p.x - G.cam[0]) > vx || Math.abs(p.y - G.cam[1]) > vy) continue;
    const x = p.x * U, y = p.y * U, k = Math.min(1, p.t / .5), hop = p.act ? 0 : Math.sin(k * Math.PI) * 34;
    const m = MD[DTM[p.k]]; const sc = p.k === 3 ? 1.4 : p.k === 2 ? 1.1 : p.k === 1 ? .8 : p.k === 6 ? .9 : 1.1;
    if (p.ench) { const E = BFAM[p.ench.f], c = E.t, bob = Math.sin(t * 4 + p.x) * 5; MD['bf' + p.ench.f + p.ench.g].add(x, 26 + bob, -y, t * 2.5, .55, .25, 1, 1.5, 1, 0, 0, null); HALO.flat(x, 2, -y, 110, t * 2, c[0] * .45, c[1] * .45, c[2] * .45); RINGG.flat(x, 4, -y, 90, t * 3, c[0] * .8, c[1] * .8, c[2] * .8); STARG.flat(x, 40 + bob, -y, 40, t, c[0], c[1], c[2]); continue; } /* v2.38：附魔道具 */
    if (p.spd) { const bob = Math.sin(t * 4 + p.x) * 4; HALO.flat(x, 20 + bob, -y, 80, 0, .1, .5, .7); RINGG.flat(x, 22 + bob, -y, 64, t * 3, .3, 1.2, 1.8); STARG.flat(x, 24 + bob, -y, 44, t * 2, 1.6, 1.6, .5); continue; }
    if (p.tt) { const bob = Math.sin(t * 3 + p.x) * 5, c = BLADE_TIER[p.tt][1] || [1, 1, 1]; MD['blade' + p.tt].add(x, 26 + bob, -y, t * 2.2, .34, .15); HALO.flat(x, 22 + bob, -y, 150, 0, c[0] * .25, c[1] * .25, c[2] * .25); RINGG.flat(x, 24 + bob, -y, 112, t * 2, 1.1, .85, .25); RINGG.flat(x, 25 + bob, -y, 84, -t * 3, c[0] * .6, c[1] * .6, c[2] * .6); STARG.flat(x, 40 + bob, -y, 40, t * 4, 1.2, 1, .4); continue; }
    if (p.k === 8 && p.bub) { const B = EBLADE[p.eb] || EBLADE.thorn, bc = { rust: [1, .6, .3], bone: [1, 1, .85], thorn: [.8, .4, 1], ember: [1, .5, .15], ice: [.5, .9, 1], venom: [.5, 1, .35], obs: [.8, .4, 1] }[p.eb] || [.5, 1, .6], bob = Math.sin(t * 3 + p.x) * 4, R = 44 + Math.min(20, (p.bn || 1) * 3) + Math.sin(t * 5 + p.y) * 2;
      MD[B.m].add(x - 16, 18 + hop + bob, -y, t * 1.2 + p.x, .42, .1); HALO.flat(x, 24 + hop + bob, -y, R * 2.1, 0, bc[0] * .22, bc[1] * .22, bc[2] * .22); RINGG.flat(x, 26 + hop + bob, -y, R * 2, 0, bc[0] * .55 + .1, bc[1] * .55 + .1, bc[2] * .55 + .1); STARG.flat(x - R * .38, 30 + hop + bob, -y - R * .38, 12, .6, .7, .7, .7); continue; }
    if (p.k === 8) { const bq = p.bt || myBt(), c = BFAM[bq.f].t || [1.4, 1.5, 1.7]; MD[bq.f < 4 ? 'bf' + bq.f + bq.g : 'blade' + Math.min(6, bq.g)].add(x, 12 + hop + Math.sin(t * 4 + p.x) * 3, -y, t * 3 + p.x, .5, .2, 1, 1.5, 1, 0, 0, null); HALO.flat(x, 1.5, -y, 70, t * 2, c[0] * .35, c[1] * .35, c[2] * .35); STARG.flat(x, 30, -y, 26 + 10 * Math.sin(t * 6 + p.x), t, c[0] * .6, c[1] * .6, c[2] * .6); continue; }
    m.add(x, 6 + hop + Math.sin(t * 4 + p.x) * 2, -y, t * 2 + p.x, sc * (p.k === 11 ? 1.3 : p.k === 10 ? 1.15 : 1), p.k <= 3 ? .15 : 0);
    if (p.k <= 3) HALO.flat(x, 1.2, -y, 16 * sc, 0, ...GEMC[p.k].map(v => v * .5));
    else if (p.k === 5 || p.k === 6 || p.k === 7) { HALO.flat(x, 1.2, -y, 46, t, ...(p.k === 6 ? [1, .35, .25] : [1, .85, .4])); }
  }
  for (const b of BOXES) {
    const x = b.x * U, y = b.y * U, spin = b.t < .4 ? b.t / .4 * 4 * Math.PI : 0;
    const sc = (b.open ? 1.6 * (1 + .25 * Math.sin(b.ot * 20) * Math.max(0, 1 - b.ot)) : 1.6) * (b.lv === 3 ? 1.25 : b.lv === 2 ? 1.1 : 1);
    MD.chest.add(x, 0, -y, .3 + spin, sc, b.open ? Math.min(1, b.ot) * .6 : 0);
    if (b.t >= .4) { _m.compose(_v.set(x, 260, -y), _q.identity(), new THREE.Vector3(18, 520, 18)); PILLAR.set(_m, .06, .045, .015); HALO.flat(x, 1.5, -y, 110, t, .2, .15, .05); LT(x, y, 60, 360, 0xffc760, 1.6); }
  }
  for (const p of POTS) { const x = p.x * U, y = p.y * U; if (p.alive) MD.trash.add(x, 0, -y, .4, 1.15); }
}
function drawDebris() { if (!RW) return; for (const d of DEB) if (d.on) { const tr = d.b.translation(), r = d.b.rotation(); _q.set(r.x, r.y, r.z, r.w); _e.setFromQuaternion(_q, 'YXZ'); const s = d.s * Math.min(1, d.life * 2); CHUNK.add(tr.x, tr.y, tr.z, _e.y, s, 0, 1.3, .45, 1, _e.x, _e.z, d.col); } }
function drawNuke(t) {
  if (!NUKE) return; const n = NUKE, cx = G.cam[0] * U, cy = G.cam[1] * U;
  if (n.z) for (const z of n.z) { if (!z.fx && n.t >= z.at) { z.fx = 1; const x = cx + z.x * U * .55, y = cy + z.y * U * .42; firework(x, y, 150 + Math.random() * 80, pick(FWC), 150); RINGS.push({ x, y, r0: 20, r1: 260, life: .5, m: .5, col: [1, .8, .5] }); G.flash = [1, .9, .7, .25]; shock.position.set(x, 0, -y); shock.explode(); shockPush(x, -y, 400, 120); } }
  if (n.done && !n.fx2) { n.fx2 = 1; zoomPunch = .12; chromaK = 1; for (let i = 0; i < 4; i++) firework(cx + rnd(-200, 200), cy + rnd(-200, 200), 200, pick(FWC), 120); }
}

// ---------- 2D 疊層：傷害數字、血條、寶箱指示 ----------
const C2 = $('#fx2d').getContext('2d');
function bar(x, y, w, h, k, col) { C2.fillStyle = 'rgba(5,8,20,.85)'; C2.beginPath(); C2.roundRect(x - w / 2 - 1.5, y - 1.5, w + 3, h + 3, 3); C2.fill(); C2.fillStyle = col; C2.beginPath(); C2.roundRect(x - w / 2, y, Math.max(0, w * clamp(k, 0, 1)), h, 2); C2.fill(); }
let MMC = null, MMX = null, MMI = null, mmT = 0;
function miniMap(cw, ch) { const land = cw > ch, S = land ? Math.max(84, Math.min(112, Math.round(ch * .25))) : 96, x0 = 12 + SAFE.l, y0 = land ? 8 + SAFE.t : 110 + SAFE.t, N = 64, now = performance.now() / 1000;
  if (!MMC) { MMC = document.createElement('canvas'); MMC.width = MMC.height = N; MMX = MMC.getContext('2d'); MMI = MMX.createImageData(N, N); }
  if (now - mmT > .35) { mmT = now; const d = MMI.data, k = COVN / N; for (let j = 0; j < N; j++) for (let i = 0; i < N; i++) { const v = V2.cov[Math.floor(((N - 1 - j + N / 2) % N) * k) * COVN + Math.floor(((i + N / 2) % N) * k)], o = (j * N + i) * 4; d[o] = v ? 170 : 24; d[o + 1] = v ? 235 : 78; d[o + 2] = v ? 120 : 34; d[o + 3] = 240; } MMX.putImageData(MMI, 0, 0); }
  const c01 = v => Math.max(0, Math.min(1, v)), mp = (x, y) => [x0 + c01((x + COVS / 2) / COVS) * S, y0 + (1 - c01((y + COVS / 2) / COVS)) * S];
  C2.save(); C2.imageSmoothingEnabled = false; C2.fillStyle = '#0a0f1e'; C2.beginPath(); C2.roundRect(x0 - 4, y0 - 4, S + 8, S + 8, 8); C2.fill(); C2.drawImage(MMC, x0, y0, S, S);
  let n = 0; for (const e of EN) { if (!e.alive) continue; const big = e.boss || e.mini || e.elite || e.capt; if (!big && (n++ % 3)) continue; const [mx, my] = mp(e.x, e.y), s = e.boss ? 8 : e.mini ? 6 : e.elite || e.capt ? 4 : 2; C2.fillStyle = e.boss ? '#ff1030' : e.mini ? '#ff9a1a' : e.elite ? '#c78bff' : e.capt ? '#ff5ac0' : '#e05050'; C2.fillRect(mx - s / 2, my - s / 2, s, s); }
  C2.fillStyle = '#ff5af0'; for (const p of PK) if (p.ench) { const [mx, my] = mp(p.x, p.y); C2.fillRect(mx - 2, my - 2, 4, 4); }
  C2.fillStyle = '#ffe36a'; for (const p of PK) if (p.spd) { const [mx, my] = mp(p.x, p.y); C2.fillRect(mx - 1.5, my - 1.5, 3, 3); }
  for (const p of PK) if (p.k === 8) { const [mx, my] = mp(p.x, p.y); C2.fillStyle = p.tt ? '#ff9a1a' : '#6ff0ff'; const s = p.tt ? 5 : 3; C2.fillRect(mx - s / 2, my - s / 2, s, s); }
  if (V2.altar && !V2.boss) { const [mx, my] = mp(V2.altar.x, V2.altar.y), b = 5 + Math.sin(now * 8) * 2; C2.fillStyle = '#ffd24a'; C2.strokeStyle = '#ff2030'; C2.lineWidth = 2; C2.beginPath(); C2.moveTo(mx, my - b); C2.lineTo(mx + b, my); C2.lineTo(mx, my + b); C2.lineTo(mx - b, my); C2.closePath(); C2.fill(); C2.stroke(); }
  { const [mx, my] = mp(P.x, P.y); C2.fillStyle = '#ffffff'; C2.strokeStyle = '#1557ff'; C2.lineWidth = 2; C2.beginPath(); C2.arc(mx, my, 4, 0, 6.2832); C2.fill(); C2.stroke(); }
  C2.strokeStyle = 'rgba(255,255,255,.75)'; C2.lineWidth = 1.5; C2.strokeRect(x0, y0, S, S);
  C2.restore(); }
function GlowIM_ring(x, y, a, e, t) { const R = (e.koff2 + e.klen2 / 2) * U; STARG.flat(x + Math.cos(a) * R, 34, -(y + Math.sin(a) * R), 34, t * 3, .7, .15, .1); }
function draw2D() {
  const cw = innerWidth, ch = innerHeight, dpr = Math.min(devicePixelRatio || 1, 3), cv = C2.canvas;
  if (cv.width !== Math.round(cw * dpr) || cv.height !== Math.round(ch * dpr)) { cv.width = Math.round(cw * dpr); cv.height = Math.round(ch * dpr); }
  C2.setTransform(dpr, 0, 0, dpr, 0, 0); C2.clearRect(0, 0, cw, ch);
  if (!P || G.state === 'title') return;
  C2.textAlign = 'center'; C2.textBaseline = 'middle'; C2.lineJoin = 'round';
  for (const tx of TXT) {
    const k = tx.t / .8, [sx, sy] = projO(tx.x, tx.y, 34 + k * 34), pop = k < .12 ? 1 + (1 - k / .12) * .7 : 1, big = tx.v >= 100;
    C2.globalAlpha = k > .6 ? (1 - k) / .4 : 1; const v = tx.v >= 1e6 ? '∞' : String(tx.v);
    C2.font = `${Math.round((big ? 19 : 15) * pop)}px Anton, Impact, sans-serif`; C2.lineWidth = 4; C2.strokeStyle = 'rgba(5,6,20,.92)'; C2.strokeText(v, sx, sy); C2.fillStyle = tx.col === '#ffffff' && big ? '#ffe14d' : tx.col; C2.fillText(v, sx, sy);
  }
  C2.globalAlpha = 1;
  for (const e of EN) if (!e.boss && (e.elite || (e.D.drop[0] && e.D.drop[0].i === 1012))) { const [sx, sy] = projO(e.x, e.y, 80); if (sx < -50 || sx > cw + 50 || sy < -50 || sy > ch + 50) continue; bar(sx, sy, 56, 5, e.hp / e.maxhp, e.kn.length ? '#c78bff' : '#ff3b4e'); }
  const tag = (txt, sx, sy, col, sz) => { C2.font = `900 ${sz || 13}px "Noto Sans TC", sans-serif`; C2.lineWidth = 4; C2.strokeStyle = 'rgba(5,6,20,.92)'; C2.strokeText(txt, sx, sy); C2.fillStyle = col; C2.fillText(txt, sx, sy); };
  // 刀片數量：只顯示數字，純色底；增加變綠放大、減少變紅放大
  const badge = (o, n, sx, sy, bg, sz, lab) => { if (o._bn === undefined) { o._bn = n; o._bp = 0; o._bd = 0; } if (n !== o._bn) { o._bd = n - o._bn; o._bn = n; o._bp = 1; } const p = o._bp; o._bp = Math.max(0, p - .045);
    C2.save(); C2.translate(sx, sy); C2.scale(1 + p * .22, 1 + p * .22); C2.font = `900 ${sz}px "Noto Sans TC", sans-serif`; C2.textAlign = 'center'; C2.textBaseline = 'middle'; const txt = '' + n + (lab || ''), ic = sz * 1.05, w = C2.measureText(txt).width + sz * .9 + ic, h = sz * 1.4;
    C2.fillStyle = p > 0 ? (o._bd > 0 ? '#12a840' : '#e0182a') : bg; C2.beginPath(); C2.roundRect(-w / 2, -h / 2, w, h, h / 2); C2.fill(); C2.lineWidth = 2.5; C2.strokeStyle = '#ffffff'; C2.stroke(); C2.fillStyle = '#ffffff'; C2.fillText(txt, ic / 2, 1);
    { const ix = -w / 2 + sz * .38 + ic / 2, R = ic * .5; C2.beginPath(); C2.moveTo(ix - R * .75, R * .95); C2.quadraticCurveTo(ix + R * .55, R * .45, ix + R * .8, -R * 1.05); C2.quadraticCurveTo(ix - R * .05, R * .05, ix - R * .95, R * .6); C2.closePath(); C2.fillRect(ix - R * 1.05, R * .42, R * .62, R * .2); C2.fillStyle = '#ffffff'; C2.fill(); C2.lineWidth = 1; C2.strokeStyle = 'rgba(5,6,20,.55)'; C2.stroke(); }
    if (p > 0) { C2.globalAlpha = Math.min(1, p * 1.6); C2.lineWidth = 3; C2.strokeStyle = 'rgba(5,6,20,.9)'; const d = (o._bd > 0 ? '+' : '') + o._bd; C2.strokeText(d, w / 2 + sz, -(1 - p) * 16); C2.fillStyle = o._bd > 0 ? '#7dff7a' : '#ff9a9a'; C2.fillText(d, w / 2 + sz, -(1 - p) * 16); }
    C2.restore(); };
  for (const e of EN) { if (!e.alive || e._kn === undefined && !e.boss) continue; const tot = e.kn.length + (e.kres || 0); if (!tot && !e.elite) continue; const [sx, sy] = projO(e.x, e.y, e.boss ? 60 : 80); if (sx < -50 || sx > cw + 50 || sy < -50 || sy > ch + 50) continue;
    if (!tot) { tag('刀碎了！', sx, sy - 12, '#7dff7a', 12); continue; }
    badge(e, tot, sx, sy - (e.boss ? 150 : e.mini ? 70 : e.elite || e.capt ? 56 : 34), e.boss ? '#b00020' : e.mini ? '#d65a00' : e.elite ? '#7a2bd6' : e.capt ? '#c4007a' : e.rank === 2 ? '#a87400' : '#6b4a3a', e.boss ? 25 : e.mini ? 21 : e.capt ? 18 : e.elite ? 18 : e.rank === 2 ? 15 : 13);
    if (e.capt) tag('隊長', sx, sy - 52, '#ff8ad0', 11);
    if (e.ag === false) tag('守著 · 不追', sx, sy + 34, '#9fb6ff', 10);
    if (e.mini) tag(e.et.n, sx, sy - 88, '#ffb060', 12); }
  if (W.knife) { const [sx, sy] = projO(P.x, P.y, 0); if (V2.tempT > 0) tag(`限時 ${BLADE_TIER[V2.tempTier][0]} ${Math.ceil(V2.tempT)}s`, sx, sy - 122, '#ffe36a', 13); if (V2.ench && V2.ench.t > 0) tag(`${BFAM[V2.ench.f].n} ${'附魔'} ${Math.ceil(V2.ench.t)}s`, sx, sy - (V2.tempT > 0 ? 146 : 122), BFAM[V2.ench.f].c, 13); /* v2.38：附魔顯示在人物頭上，跟限時寶刀一樣 */ badge(P, bladeTotal(), sx, sy - 92, '#1557ff', 21); /* v2.38：人物頭上只顯示刀數，不顯示上限 */ }
  miniMap(cw, ch);
  if (V2.altar && !V2.boss) { const [sx, sy] = projO(V2.altar.x, V2.altar.y, 40), on = sx > 30 && sx < cw - 30 && sy > 110 && sy < ch - 40; if (on) tag(`第 ${stageNo()} 關首領 · 走進來開打`, sx, sy - 40, '#ff6a5a', 14); else { const a = Math.atan2(sy - ch / 2, sx - cw / 2), ex = clamp(sx, 44, cw - 44), ey = clamp(sy, 130, ch - 60); C2.save(); C2.translate(ex, ey); C2.rotate(a); C2.fillStyle = '#ff4a3a'; C2.shadowColor = '#ff4a3a'; C2.shadowBlur = 14; C2.beginPath(); C2.moveTo(24, 0); C2.lineTo(-12, -15); C2.lineTo(-12, 15); C2.fill(); C2.restore(); tag('首領', ex, ey + (ey < ch / 2 ? 26 : -22), '#ff6a5a', 13); } }
  if (V2.boss && V2.boss.alive) { const b = V2.boss, [sx, sy] = projO(b.x, b.y, 40); if (!(sx > 30 && sx < cw - 30 && sy > 110 && sy < ch - 40)) { const a = Math.atan2(sy - ch / 2, sx - cw / 2), ex = clamp(sx, 44, cw - 44), ey = clamp(sy, 130, ch - 60); C2.save(); C2.translate(ex, ey); C2.rotate(a); C2.fillStyle = '#ff2050'; C2.shadowColor = '#ff2050'; C2.shadowBlur = 14; C2.beginPath(); C2.moveTo(24, 0); C2.lineTo(-12, -14); C2.lineTo(-12, 14); C2.fill(); C2.restore(); tag(b.rest ? '首領 · 休息中' : '首領', ex - Math.cos(a) * 30, ey - Math.sin(a) * 30, '#ff6a8a', 12); } else if (b.rest) tag('休息中 · 走近再開打', sx, sy - 60, '#ffb060', 13); } /* v2.34：首領一直標在畫面邊上 */
  const [px, py] = projO(P.x, P.y, -6); bar(px, py + 12, 66, 6, P.hp / P.maxHp, P.hp / P.maxHp < .3 ? '#ff4a4a' : '#4dff7a');
  for (const b of BOXES) { const [sx, sy] = projO(b.x, b.y, 20); if (sx > 20 && sx < cw - 20 && sy > 80 && sy < ch - 20) continue; const a = Math.atan2(sy - ch / 2, sx - cw / 2), ex = clamp(sx, 30, cw - 30), ey = clamp(sy, 100, ch - 30); C2.save(); C2.translate(ex, ey); C2.rotate(a); C2.fillStyle = '#ffd24a'; C2.shadowColor = '#ffd24a'; C2.shadowBlur = 10; C2.beginPath(); C2.moveTo(16, 0); C2.lineTo(-9, -10); C2.lineTo(-9, 10); C2.fill(); C2.restore(); }
}

// ---------- 每幀 ----------
let shareCb = null; export function requestShot(cb) { shareCb = cb; }
const flashEl = $('#flash');
const clock = { t: 0 }, CLA = [0, 0];
export function renderFrame(t, dt) { if (ctxLost) return;
  clock.t = t; UNI.uTime.value = t;
  updateView();
  LQ.length = 0;
  drawWorld(t);
  if (P && G.state !== 'title') { drawPickups(t); drawEnemies(t); drawPlayer(t); drawWeapons(t); drawNuke(t); }
  drawDebris();
  for (const k in MD) MD[k].end(); CHUNK.end(); HALO.end(); RINGG.end(); SWOOSH.end(); STARG.end(); BEAMG.end(); BOLT.end(); PILLAR.end();
  for (let i = RINGS.length - 1; i >= 0; i--) { RINGS[i].life -= dt; if (RINGS[i].life <= 0) RINGS.splice(i, 1); }
  for (let i = FWL.length - 1; i >= 0; i--) { FWL[i].t -= dt; if (FWL[i].t <= 0) FWL.splice(i, 1); }
  if (mowDirty) { mowTex.needsUpdate = true; mowDirty = false; }
  // camera
  const tr = G.trauma * G.trauma, sx = (Math.sin(t * 61) + Math.sin(t * 37)) * .5 * tr * 7, sy = (Math.sin(t * 53 + 1) + Math.sin(t * 29)) * .5 * tr * 7;
  { const k = 1 - Math.exp(-3.2 * dt), mv = P && P.moving && G.state === 'play'; CLA[0] += ((mv ? Math.cos(P.face) * 44 : 0) - CLA[0]) * k; CLA[1] += ((mv ? Math.sin(P.face) * 44 : 0) - CLA[1]) * k; }
  const p = CAM.pitch * Math.PI / 180, d = CAMD * (1 - zoomPunch * .35), tx = G.cam[0] * U + sx + CLA[0], ty = G.cam[1] * U + sy + CLA[1];
  camera.fov = CAM.fov; camera.aspect = innerWidth / innerHeight; camera.near = d * .3; camera.far = d * 3; camera.updateProjectionMatrix();
  camera.position.set(tx, Math.sin(p) * d, -ty + Math.cos(p) * d); camera.lookAt(tx, 0, -ty);
  scene.fog.near = d * .9; scene.fog.far = d * 2.1;
  // sun shadow follows view
  const ext = Math.max(G.view[0], G.view[1]) * U * 1.1 + 120, sc = moon.shadow.camera;
  moon.position.set(tx - 420, 900, -ty + 320); moon.target.position.set(tx, 0, -ty - G.view[1] * U * .2);
  if (sc.right !== ext) { sc.left = -ext; sc.right = ext; sc.top = ext; sc.bottom = -ext; sc.near = 100; sc.far = 2600; sc.updateProjectionMatrix(); }
  // ground + grass follow
  ground.position.set(Math.round(tx / 64) * 64, 0, Math.round(-ty / 64) * 64);
  const half = GRASS.cols * GRASS.sp / 2; GRASS.u.uOrigin.value.set(Math.floor((tx - half) / GRASS.sp) * GRASS.sp, Math.floor((-ty - half * 1.15) / GRASS.sp) * GRASS.sp);
  // nearest lights
  LQ.sort((a, b) => ((a[0] - tx) ** 2 + (a[2] + ty) ** 2) * (1 / (a[4] + .1)) - ((b[0] - tx) ** 2 + (b[2] + ty) ** 2) * (1 / (b[4] + .1)));
  for (let i = 0; i < NPL; i++) { const l = PLS[i], q = LQ[i]; if (q) { l.position.set(q[0], q[1], q[2]); l.color.set(q[3]); l.intensity = q[4] * 260; l.distance = q[5]; } else l.intensity = 0; }
  // post
  const ck = chromaK * chromaK * .006 + (P && P.hp / P.maxHp < .3 && G.state === 'play' ? .0012 : 0); chroma.offset.set(ck, ck * .6);
  BR.update(Math.min(dt, .05));
  if (__TAP__ && document.documentElement.dataset.tier === 'lite') renderer.render(scene, camera); else composer.render(dt); /* TapTap 低畫質檔不跑後期特效 */
  if (G.flash[3] > 0) { flashEl.style.opacity = G.flash[3]; flashEl.style.background = `rgb(${G.flash[0] * 255 | 0},${G.flash[1] * 255 | 0},${G.flash[2] * 255 | 0})`; } else if (flashEl.style.opacity !== '0') flashEl.style.opacity = 0;
  if (shareCb) { const f = shareCb; shareCb = null; f(renderer.domElement); }
  draw2D();
}
// 解析度：高清 = 螢幕原生倍數（手機最高 3 倍，電腦最高 2 倍）；標準 = 2 倍；省電 = 1.25 倍。再乘上自動調整的階數
export function pixelRatio() { const d = devicePixelRatio || 1, q = STORE.q; return __TAP__ && document.documentElement.dataset.tier === 'lite' ? Math.min(1.5, window.__PR || Math.max(1, Math.min(d, q === 'eco' ? 1.25 : q === 'std' ? 2 : MOBILE ? 3 : 2) * RS[RSI])) : window.__PR || Math.max(1, Math.min(d, q === 'eco' ? 1.25 : q === 'std' ? 2 : MOBILE ? 3 : 2) * RS[RSI]); } /* TapTap 低畫質檔像素比最高 1.5 */
export function renderInfo() { return { w: renderer.domElement.width, h: renderer.domElement.height, pr: +pixelRatio().toFixed(2), dpr: devicePixelRatio || 1, step: RSI, lite: !!window.AUTOLITE }; }
let SAFE = { l: 0, r: 0, t: 0, b: 0 };
function readSafe() { try { let p = document.getElementById('safeProbe'); if (!p) { p = document.createElement('div'); p.id = 'safeProbe'; p.style.cssText = 'position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;pointer-events:none;padding:env(safe-area-inset-top) var(--sr,env(safe-area-inset-right)) env(safe-area-inset-bottom) var(--sl,env(safe-area-inset-left))'; document.body.appendChild(p); } const c = getComputedStyle(p); SAFE = { t: parseFloat(c.paddingTop) || 0, r: parseFloat(c.paddingRight) || 0, b: parseFloat(c.paddingBottom) || 0, l: parseFloat(c.paddingLeft) || 0 }; } catch (e) { } }
export function resize() { readSafe(); renderer.setPixelRatio(pixelRatio()); renderer.setSize(innerWidth, innerHeight, false); composer.setSize(innerWidth, innerHeight); camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix(); try { updateView(); } catch (e) { } }
export function warm() { renderer.compile(scene, camera); }
