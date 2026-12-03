// ================= 原版玩法移植（單位：原版世界單位） =================
const G = { state: 'title', t: 0, view: [787, 1400], cam: [0, 0], flash: [0, 0, 0, 0], waves: [], ca: 0, trauma: 0, uid: 1 };
let P = null;
const EN = [], DY = [], PK = [], BOXES = [], POTS = [], FK = [], LZ = [], BM = [], TXT = [], FXQ = [];
let WAVEI = 0, GENS = [], LAST_TIME = 0, ENEMY_COUNT = 0, NUKE = null, MAGNET_T = 0, DROP_COUNT = 0;
const MET = { lvTimes: [], kills: [] };
// ---------- helpers ----------
function r100(a, b) { return a + Math.floor(Math.random() * (b - a + 1)); } // RandomUtils.getRandomInt 含兩端
function ftxt(x, y, v, col) { if (TXT.length >= 200) TXT.shift(); TXT.push({ x, y, v, col, t: 0 }); }
function camRect(m) { return { x0: G.cam[0] - G.view[0] - m, x1: G.cam[0] + G.view[0] + m, y0: G.cam[1] - G.view[1] - m, y1: G.cam[1] + G.view[1] + m }; }
function inRect(r, x, y) { return x >= r.x0 && x <= r.x1 && y >= r.y0 && y <= r.y1; }
function onScreenList() { const r = camRect(75); const o = []; for (const e of EN) if (inRect(r, e.x, e.y)) o.push(e); return o; }
// segment-point distance
function segDist(ax, ay, bx, by, px, py) { const dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy || 1; let t = ((px - ax) * dx + (py - ay) * dy) / l2; t = t < 0 ? 0 : t > 1 ? 1 : t; const qx = ax + dx * t - px, qy = ay + dy * t - py; return Math.sqrt(qx * qx + qy * qy); }
function segSeg(a, b, c, d) { // min distance between segments ab, cd
  const cross = (o, p, q) => (p[0] - o[0]) * (q[1] - o[1]) - (p[1] - o[1]) * (q[0] - o[0]);
  const d1 = cross(a, b, c), d2 = cross(a, b, d), d3 = cross(c, d, a), d4 = cross(c, d, b);
  if (((d1 > 0) !== (d2 > 0)) && ((d3 > 0) !== (d4 > 0))) return 0;
  return Math.min(segDist(a[0], a[1], b[0], b[1], c[0], c[1]), segDist(a[0], a[1], b[0], b[1], d[0], d[1]), segDist(c[0], c[1], d[0], d[1], a[0], a[1]), segDist(c[0], c[1], d[0], d[1], b[0], b[1]));
}
// ---------- spatial grid ----------
const GC = 160, GN = 64, GH = new Int32Array(GN * GN), GNX = new Int32Array(2048); let gox = 0, goy = 0;
function buildGrid() {
  GH.fill(-1); gox = P.x - GC * GN / 2; goy = P.y - GC * GN / 2;
  for (let i = 0; i < EN.length && i < 2048; i++) { const e = EN[i]; const cx = ((e.x - gox) / GC) | 0, cy = ((e.y - goy) / GC) | 0; if (cx < 0 || cy < 0 || cx >= GN || cy >= GN) { GNX[i] = -2; continue; } const c = cy * GN + cx; GNX[i] = GH[c]; GH[c] = i; }
}
function query(x, y, r, cb) {
  const x0 = Math.max(0, ((x - r - 100 - gox) / GC) | 0), x1 = Math.min(GN - 1, ((x + r + 100 - gox) / GC) | 0), y0 = Math.max(0, ((y - r - 100 - goy) / GC) | 0), y1 = Math.min(GN - 1, ((y + r + 100 - goy) / GC) | 0);
  for (let cy = y0; cy <= y1; cy++) for (let cx = x0; cx <= x1; cx++) { let i = GH[cy * GN + cx]; while (i >= 0) { const e = EN[i]; if (e && e.alive) { const dx = e.x - x, dy = e.y - y, rr = r + e.r; if (dx * dx + dy * dy < rr * rr) { if (cb(e, dx, dy) === false) return; } } i = GNX[i]; } }
}
// ---------- player / data ----------
function newRun() {
  P = { x: 0, y: 0, dx: 0, dy: 0, face: 0, moving: false, hp: OPLAYER.maxHp, baseMaxHp: OPLAYER.maxHp, maxHp: OPLAYER.maxHp, dmg: OPLAYER.damagePoint, baseMove: OPLAYER.moveSpeed, move: OPLAYER.moveSpeed, armor: OPLAYER.armor, cdBonus: 0, baseRestore: OPLAYER.restoreLife * .01, restore: 0, baseExp: OPLAYER.expBonus, expBonus: OPLAYER.expBonus, baseLucky: OPLAYER.lucky * .1, lucky: OPLAYER.lucky * .1, magnet: OG.magnetRange, magnetSq: OG.magnetRange * OG.magnetRange, inv: 0, revived: false, lv: 1, exp: 0, need: OEXP[1], kills: 0, coins: 0, pellets: 0, sk: new Map(), weps: [], pas: [], hitT: 0, lvUp: false, dmgBy: {} };
  W.knife = null; W.list = [];
  EN.length = DY.length = PK.length = BOXES.length = POTS.length = FK.length = LZ.length = BM.length = TXT.length = FXQ.length = 0;
  WAVEI = 0; GENS = []; ENEMY_COUNT = 0; NUKE = null; MAGNET_T = 0; DROP_COUNT = 0; G.t = 0; G.uid = 1; G.lastPot = 0; G.potMag = { mag: false, nuke: false, un: 0 };
  LAST_TIME = 0; for (const w of OWAVE) LAST_TIME = Math.max(LAST_TIME, w[0] + w[4]);
  MET.lvTimes = []; MET.kills = [];
  selectSkill(201); // Player.onInit → onSelectSkill(RotatingKnife)
}
function skillLv(id) { return P.sk.get(id) || 0; }
function selectSkill(id, cnt) {
  if (id >= 100) {
    let o = 1;
    if (P.sk.has(id)) { o = P.sk.get(id) + 1; P.sk.set(id, o); }
    else { P.sk.set(id, 1); if (id > 200) { P.weps.push(id); equipWeapon(id); } else P.pas.push(id); }
    if (id < 200) {
      const k = o - 1, p = OSK[id].p[k];
      switch (id) {
        case 101: P.move = P.baseMove * (1 + p); break;
        case 102: P.cdBonus = p; break;
        case 103: P.magnet = OG.magnetRange * (1 + p); P.magnetSq = P.magnet * P.magnet; break;
        case 104: P.expBonus = P.baseExp + p; break;
        case 105: P.lucky = P.baseLucky + p; break;
        case 106: { const n = P.maxHp; P.maxHp = P.baseMaxHp * (1 + p); P.hp = Math.min(P.maxHp, P.hp + P.maxHp - n); break; }
        case 107: P.restore = P.baseRestore + p; break;
      }
    }
    for (const w of W.list) w.reset();
  } else {
    if (id === DT.Pellet) P.pellets += cnt || 1;
    else if (id === DT.Chicken) eatChicken();
    else if (id >= DT.Coin1 && id <= DT.Coin3) P.coins += cnt || r100(50, 200);
  }
}
function eatChicken() { P.hp = Math.min(P.maxHp, P.hp + .5 * P.maxHp); FXQ.push({ k: 'heal' }); AU.S.level(); }
function hurtPlayer(d, ignoreArmor) {
  if (P.hp <= 0 || P.inv > 0 || G.state !== 'play') return;
  const o = ignoreArmor ? d : Math.ceil(d - P.armor);
  const v = o > 1 ? o : 1; P.hp = Math.max(0, P.hp - v); ftxt(P.x, P.y + 220, v, '#ff4a4a'); P.hitT = .4; AU.S.hurt(); FXQ.push({ k: 'hurt' });
  if (P.hp <= 0) gameFail();
}
function addExp(v) {
  P.exp += v * P.expBonus;
  if (P.exp >= P.need) playerLevelUp();
}
function playerLevelUp() {
  if (P.lvUp) return; P.lvUp = true; G.state = 'lvwait'; G.lvT = 1; FXQ.push({ k: 'lvup' }); AU.S.level(); MET.lvTimes.push(G.t);
}
function levelUpEnd() {
  P.lvUp = false; G.state = 'play'; W.knife && W.knife.resetAngles(); P.exp -= P.need; P.lv += 1; P.need = P.lv < OEXP.length ? OEXP[P.lv] : OEXP[OEXP.length - 1];
}
function canSelWeapons(ex) {
  const t = [];
  if (P.weps.length < 6) for (const id of OENABLED) if (id > 200 && id < 300 && !P.sk.has(id) && !ex.includes(id)) t.push(id);
  P.sk.forEach((lv, id) => { if (id > 200 && id < 300 && lv < 5 && !ex.includes(id)) t.push(id); });
  return t;
}
function canSelCommon(ex) {
  const t = [];
  if (P.pas.length < 6) for (const id of OENABLED) if (id > 100 && id < 200 && !P.sk.has(id) && !ex.includes(id)) t.push(id);
  P.sk.forEach((lv, id) => { if (id > 100 && id < 200 && lv < 5 && !ex.includes(id)) t.push(id); });
  return t;
}
function randSkill(ex) {
  const t = canSelWeapons(ex).concat(canSelCommon(ex));
  if (t.length < 1) { if (!ex.includes(DT.Chicken)) t.push(DT.Chicken); if (!ex.includes(DT.Coin3)) t.push(DT.Coin3); if (!ex.includes(DT.Pellet)) t.push(DT.Pellet); }
  return pick(t);
}
function randWeapon(ex) { const t = canSelWeapons(ex); return t.length < 1 ? randSkill(ex) : pick(t); }
function levelChoices() { const t = []; t.push(randWeapon(t)); t.push(randSkill(t)); t.push(randSkill(t)); return t.sort(() => Math.random() - .5); }
function boxReward(boxLv) {
  const n = boxLv === 3 ? 5 : boxLv === 2 ? 3 : 1, t = [], o = [];
  P.sk.forEach((lv, id) => { if (id > 100 && id < 200 && lv < 5) for (let k = lv; k < 5; k++) o.push(id); });
  P.sk.forEach((lv, id) => { if (id > 200 && id < 300 && lv < 5) for (let k = lv; k < 5; k++) t.push(id); });
  let a = [];
  if (t.length > 1) a.push({ id: t.splice(Math.floor(Math.random() * t.length), 1)[0], c: 1 });
  if (o.length > 1) a.push({ id: o.splice(Math.floor(Math.random() * o.length), 1)[0], c: 1 });
  const i = t.concat(o), r = 7 - a.length;
  if (i.length > r) for (let s = 0; s < r; s++) a.push({ id: i.splice(Math.floor(Math.random() * i.length), 1)[0], c: 1 });
  else for (let s = 0; s < i.length; s++) a.push({ id: i[s], c: 1 });
  a.push({ id: DT.Coin1, c: 5 }, { id: DT.Coin1, c: 10 }, { id: DT.Coin2, c: 50 }, { id: DT.Coin2, c: 100 }, { id: DT.Coin3, c: 150 }, { id: DT.Coin3, c: 200 }, { id: DT.Pellet, c: 1 }, { id: DT.Pellet, c: 3 }, { id: DT.Pellet, c: 5 });
  for (let s = a.length; s < 16; s++) a.push({ id: DT.Coin3, c: 100 });
  a = a.sort(() => Math.random() - .5).sort(() => Math.random() - .5).sort(() => Math.random() - .5);
  const idx = [];
  for (let s = 0; s < n; s++) { let u = r100(0, 15); while (idx.includes(u)) u = r100(0, 15); idx.push(u); }
  return { items: a, idx };
}
function gameFail() { G.state = 'dying'; G.dieT = 1; AU.S.hurt(); FXQ.push({ k: 'die' }); }
function revive() { G.state = 'play'; P.hp = Math.min(P.maxHp, P.hp + P.maxHp); P.inv = 3; }
// ---------- enemies ----------
function enemyRadius(D) { return D.prefab === 7 ? OCOL.enemyR7 : D.prefab === 106 ? OCOL.eliteR106 : OCOL.enemyR; }
function spawnPos() {
  const t = r100(0, 3), o = G.cam[0], n = G.cam[1], i = G.view[0], a = G.view[1];
  if (t === 0) return [o + r100(-i - 300, i + 300), n + a + r100(200, 500)];
  if (t === 1) return [o + r100(-i - 300, i + 300), n - a - r100(400, 700)];
  if (t === 2) return [o - i - r100(200, 500), n + r100(-a - 300, a + 300)];
  return [o + i + r100(200, 500), n + r100(-a - 300, a + 300)];
}
function spawnEnemy(D, lv) {
  if (ENEMY_COUNT >= OC.MaxEnemyCount) return;
  const p = spawnPos();
  const e = { uid: G.uid++, D, x: p[0], y: p[1], r: enemyRadius(D), maxhp: D.hp + lv * D.hpR, spd: D.spd, dmg: D.dmg, elite: D.elite, alive: true, atkT: 0, flash: 0, sq: 0, face: 0, t: Math.random() * 9, es: 0, kn: [], ka: 0, kin: new Set() };
  e.hp = e.maxhp;
  if (e.elite) { for (let i = 0; i < D.bullets; i++) e.kn.push({ a: i * 360 / D.bullets, uid: G.uid++, inP: false }); }
  ENEMY_COUNT++; EN.push(e);
}
function hitEnemy(e, power, src, col) {
  if (!e.alive || (e.elite && e.kn.length > 0)) return;
  const o = Math.ceil(power * r100(80, 120) / 100);
  e.hp -= o; P.dmgBy[src] = (P.dmgBy[src] || 0) + o; ftxt(e.x, e.y + e.r * 1.2, o, col || '#ffffff');
  if (e.hp <= 0) enemyDeath(e); else { e.flash = 1; e.sq = 1; }
  if (typeof HITFX === 'function') HITFX(e);
  AU.S.hit();
}
function nukeHit(e) {
  if (!e.alive) return; const v = OC.Num_NuclearBombPower; e.hp -= v; ftxt(e.x, e.y + e.r * 1.2, v, '#e5ff47'); if (e.hp <= 0) enemyDeath(e);
}
function enemyDeath(e) {
  e.alive = false; P.kills++; MET.kills.push(G.t);
  const l = Math.hypot(P.x - e.x, P.y - e.y) || 1; e.dvx = -(P.x - e.x) / l * OC.EnemyDieKnockbackDis / .8; e.dvy = -(P.y - e.y) / l * OC.EnemyDieKnockbackDis / .8; e.dt = 0; e.flash = 1;
  DY.push(e); AU.S.kill(P.kills % 7);
  enemyDrop(e.x, e.y, e.D.drop, e.elite);
}
function enemyDrop(x, y, drop, elite) {
  const n = [];
  if (elite && W.knife) { const k = r100(1, 3); for (let a = 0; a < k; a++) n.push(DT.Weapon); }
  for (const d of drop) {
    if (r100(0, 10000) + P.lucky < d.p && ODROPG[d.i]) {
      const g = ODROPG[d.i]; let tot = 0; for (const w of g) tot += w[1];
      let u = 0; const h = r100(0, tot); for (const w of g) { u += w[1]; if (h < u) { n.push(w[0]); break; } }
    }
  }
  if (n.length > 1) { const s = TAU / n.length; for (let a = 0; a < n.length; a++) dropItem(x + 120 * Math.cos(a * s), y + 120 * Math.sin(a * s), n[a]); }
  else for (const k of n) dropItem(x, y, k);
}
function dropItem(x, y, k) {
  if (k >= DT.Box1 && k <= DT.Box3) { BOXES.push({ x, y: y + 100, lv: k + 1 - DT.Box1, t: 0, open: false }); AU.S.chest(); return; }
  if (DROP_COUNT >= OC.MaxDropItemCount) return;
  DROP_COUNT++; PK.push({ k, x, y: y + 100, t: 0, act: false, tgt: false, sp: 0, opp: 0 });
}
function updEnemies(dt) {
  const scr = camRect(75);
  for (let i = EN.length - 1; i >= 0; i--) {
    const e = EN[i]; if (!e.alive) { EN.splice(i, 1); continue; }
    e.t += dt; if (e.flash > 0) e.flash -= dt * 10; if (e.sq > 0) e.sq -= dt * 10;
    let dx = P.x - e.x, dy = P.y - e.y; const o = dx * dx + dy * dy, l = Math.sqrt(o) || 1; dx /= l; dy /= l;
    e.face = Math.atan2(dy, dx);
    if (e.elite) {
      if (e.es === 0) { if (!(o < OC.EliteEnemyMoveToPlayerMinDis)) { e.x += dx * e.spd * dt; e.y += dy * e.spd * dt; } }
      else { e.x += dx * OC.EliteEnemyRageMoveSpeed * dt; e.y += dy * OC.EliteEnemyRageMoveSpeed * dt; e.es = 1; }
      e.ka += dt * e.D.rot;
    } else {
      if (o < OC.EnemyMoveToPlayerMinDis) { e.vx = 0; e.vy = 0; } else { e.vx = dx * e.spd; e.vy = dy * e.spd; }
      e.x += e.vx * dt; e.y += e.vy * dt;
    }
    e.vis = inRect(scr, e.x, e.y);
    // melee
    e.atkT -= dt;
    if (o < OC.EnemyMeleeAttackDis && e.atkT <= 0) { e.atkT = OC.EnemyContactDamageCoolDown; hurtPlayer(e.dmg, true); }
  }
  // agent separation (RVO 近似：普通怪互不重疊，精英不參與)
  buildGrid();
  for (const e of EN) {
    if (e.elite || !e.alive) continue;
    query(e.x, e.y, e.r, (q, dx, dy) => {
      if (q === e || q.elite) return; const d = Math.hypot(dx, dy) || .01, ov = e.r + q.r - d; if (ov <= 0) return;
      const ux = dx / d, uy = dy / d, m = ov * .5; e.x -= ux * m; e.y -= uy * m; q.x += ux * m; q.y += uy * m;
    });
  }
  // dying
  for (let i = DY.length - 1; i >= 0; i--) { const e = DY[i]; e.dt += dt; if (e.dt < .8) { e.x += e.dvx * dt; e.y += e.dvy * dt; } if (e.dt >= .8) { DY.splice(i, 1); ENEMY_COUNT--; if (G.t > LAST_TIME && ENEMY_COUNT === 0) gameWin(); } }
}
function autoReset(dt) {
  G.arT = (G.arT || 0) + dt; if (G.arT <= OC.AutoResetEnemyPosInterval) return; G.arT = 0;
  for (const e of EN) if ((e.x - P.x) ** 2 + (e.y - P.y) ** 2 > OC.AudoResetEnemyPosDisThreshold) { const p = spawnPos(); e.x = p[0]; e.y = p[1]; }
  for (const p of POTS) if ((p.x - P.x) ** 2 + (p.y - P.y) ** 2 >= OC.AudoResetPotPosDisThreshold) { const q = potPos(); p.x = q[0]; p.y = q[1]; }
}
function waveTick(dt) {
  if (NUKE) return;
  while (WAVEI < OWAVE.length && G.t > OWAVE[WAVEI][0]) {
    const w = OWAVE[WAVEI], iv = w[4] / (w[3] - 1 > 0 ? w[3] - 1 : 1), D = OEN[w[1]], lv = w[2];
    GENS.push({ timer: 0, last: -iv, iv, rep: w[3] - 1, D, lv }); WAVEI++;
  }
  for (let i = GENS.length - 1; i >= 0; i--) {
    const g = GENS[i]; g.timer += dt;
    while (g.timer > g.last + g.iv) { spawnEnemy(g.D, g.lv); g.last += g.iv; g.rep--; if (g.rep < 0) break; }
    if (g.rep < 0) GENS.splice(i, 1);
  }
}
function gameWin() { if (G.state === 'play' || G.state === 'lvwait') { G.state = 'result'; G.won = true; FXQ.push({ k: 'win' }); } }
// ---------- weapons ----------
const W = { knife: null, list: [] };
function wBase(id) { const o = { id, power: 0, cd: 5, count: 1, scale: 1 }; o.reset = function () { const e = (P.sk.get(id) || 1) - 1, t = OSK[id]; this.power = P.dmg * t.pr + t.p[e]; this.cd = t.cd[e] * (1 - P.cdBonus); this.count = t.c[e]; this.scale = t.s[e]; if (this.onReset) this.onReset(); }; return o; }
function equipWeapon(id) {
  const w = wBase(id);
  if (id === 201) Object.assign(w, KNIFE);
  if (id === 202) Object.assign(w, LIGHTNING);
  if (id === 203) Object.assign(w, BEAM);
  if (id === 204) Object.assign(w, SWORDS);
  if (id === 205) Object.assign(w, EAGLE);
  W.list.push(w); w.reset(); w.init && w.init();
}
const KNIFE = {
  init() { W.knife = this; this.arr = []; this.ang = 0; this.rt = 0; for (let i = 0; i < this.count; i++) this.arr.push(this.mk()); this.resetAngles(); },
  mk() { return { a: 0, power: this.power, uid: G.uid++, inside: new Set() }; },
  resetAngles() { const n = this.arr.length; if (n > 0) { const t = this.arr[0].a, o = 360 / n; for (let i = 0; i < n; i++) this.arr[i].a = -o * i + t; } },
  add() { const k = this.mk(); this.arr.push(k); this.resetAngles(); },
  pickUp() { if (this.arr.length >= OG.RotatingKnife_PlayerMaxKnifeCount) return; this.add(); FXQ.push({ k: 'pickblade' }); },
  remove(k) { const i = this.arr.indexOf(k); if (i >= 0) this.arr.splice(i, 1); if (this.arr.length > this.count) this.resetAngles(); },
  seg(k) { const a = k.a * Math.PI / 180; return [[P.x, P.y], [P.x + Math.cos(a) * OCOL.knife.len, P.y + Math.sin(a) * OCOL.knife.len]]; },
  tick(dt) {
    for (const k of this.arr) k.a -= dt * OG.RotatingKnife_base_rotateSpeed;
    if (this.arr.length < this.count) { this.rt += dt; if (this.rt > this.cd) { this.rt = 0; this.add(); } }
    // vs enemies: collision enter
    const L = OCOL.knife.len, hw = OCOL.knife.w / 2;
    const near = []; query(P.x, P.y, L, e => { near.push(e); });
    for (const k of this.arr) {
      const a = k.a * Math.PI / 180, cx = Math.cos(a), cy = Math.sin(a), now = new Set();
      for (const e of near) {
        if (!e.alive) continue;
        const rx = e.x - P.x, ry = e.y - P.y, along = rx * cx + ry * cy, perp = Math.abs(-rx * cy + ry * cx);
        if (along > -e.r && along < L + e.r && perp < e.r + hw) { now.add(e.uid); if (!k.inside.has(e.uid)) { hitEnemy(e, k.power, 201); } }
      }
      k.inside = now;
    }
  },
};
const LIGHTNING = {
  init() { this.st = 0; this.tm = 0; this.n = 0; },
  tick(dt) {
    if (this.st === 0) { this.tm += dt; if (this.tm >= this.cd) { this.st = 1; this.fire(); } }
    else if (this.st === 2) { this.tm += dt; if (this.tm >= OG.Lightning_FireInterval) this.fire(); }
  },
  fire() {
    this.st = 1; this.tm = 0; this.n++; this.st = 2; if (this.n >= this.count) { this.st = 0; this.n = 0; }
    const R = Math.sqrt(OG.Lightning_AttackDis), c = onScreenList().filter(e => (e.x - P.x) ** 2 + (e.y - P.y) ** 2 <= R * R);
    const tg = c.length ? pick(c) : null;
    const x = tg ? tg.x : r100(-400, 400), y = tg ? tg.y : r100(-700, 600);
    LZ.push({ x, y, t: 0, power: this.power, r: 120 * this.scale, hit: new Set(), scale: this.scale }); AU.S.zap();
  },
};
const BEAM_COL = ['#ff3b4e', '#ffffff', '#3d7bff', '#ffd24a', '#7dff7a', '#c78bff'];
let beamIdx = 0;
const BEAM = {
  init() { this.st = 0; this.tm = 0; this.n = 0; },
  tick(dt) {
    if (this.st === 0) { this.tm += dt; if (this.tm >= this.cd) { this.st = 1; this.fire(); } }
    else if (this.st === 2) { this.tm += dt; if (this.tm >= OG.SixPulseHolySword_FireInterval) this.fire(); }
  },
  fire() {
    this.st = 1; this.tm = 0; this.n++; this.st = 2; if (this.n >= this.count) { this.st = 0; this.n = 0; }
    const sl = onScreenList(); let o = sl.length ? pick(sl) : null; o = o ? [o.x, o.y] : [r100(-400, 400), r100(-700, 600)];
    let dx = o[0] - P.x, dy = o[1] - P.y; const l = Math.hypot(dx, dy) || 1; dx /= l; dy /= l;
    BM.push({ x: P.x, y: P.y + 60, dx, dy, t: 5, sx: 0, power: this.power, hit: new Set(), col: BEAM_COL[beamIdx++ % 6] }); AU.S.whistle();
  },
};
function easeBackInOut(k) { const s = 1.70158 * 1.525; if ((k *= 2) < 1) return .5 * (k * k * ((s + 1) * k - s)); return .5 * ((k -= 2) * k * ((s + 1) * k + s) + 2); }
const SWORDS = {
  init() { this.arr = []; this.onReset(); },
  onReset() { if (!this.arr) return; while (this.arr.length < this.count) { this.arr.push({ st: 0, last: -1, x: 0, y: 0, a: 0, hurt: false, att: 0, tw: null, power: this.power, inside: new Set(), spin: 0 }); for (const s of this.arr) { s.st = 0; s.last = -1; } } for (const s of this.arr) s.power = this.power; },
  home(s) { const H = 130, i = this.arr.indexOf(s), n = this.arr.length, t = -(90 + 180 * (i + 1) / (n + 1)), r = (t + 180) * Math.PI / 180; return { a: t, x: -H * Math.sin(r), y: H * Math.cos(r) + H }; },
  pickTarget() {
    const c = EN.filter(e => e.vis && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 <= 640000); if (!c.length) return null;
    const ang = e => { const l = Math.hypot(e.x, e.y) || 1; return Math.acos(clamp(e.x / l, -1, 1)); };
    const m = c.map(ang).reduce((a, b) => a + b, 0) / c.length;
    c.sort((a, b) => Math.abs(ang(a) - m) - Math.abs(ang(b) - m));
    return c[Math.floor(Math.random() * (c.length - 1))];
  },
  tick(dt) {
    for (const s of this.arr) {
      if (s.st !== s.last) { s.last = s.st; this['st' + s.st](s); }
      const tw = s.tw; if (tw) {
        tw.t += dt; const k = Math.min(1, tw.t / tw.d), e = tw.ease ? tw.ease(k) : k;
        s.x = tw.x0 + (tw.x1 - tw.x0) * e; s.y = tw.y0 + (tw.y1 - tw.y0) * e; if (tw.a1 !== undefined) s.a = tw.a0 + (tw.a1 - tw.a0) * e;
        if (k >= 1) { const f = tw.done; s.tw = null; f && f(); }
      }
      if (s.st === 0) { s.bob = (s.bob || 0) + dt; s.idleT -= dt; if (s.idleT <= 0) { s.idleT = 1; if (onScreenList().length) { const ra = Math.random() * TAU, rr = Math.max(100, 30 * this.arr.length); s.tw = { t: 0, d: .2, x0: s.x, y0: s.y, x1: Math.cos(ra) * rr, y1: Math.sin(ra) * rr, done: () => { s.att = 0; s.st = 3; } }; } } }
      if (s.st === 3) s.spin += dt * 360 / .2;
      // damage (collision enter while isHurt)
      if (s.hurt) {
        const wx = P.x + s.x, wy = P.y + s.y, now = new Set();
        if (s.st === 3) query(wx, wy, OCOL.sword.len / 2, e => { now.add(e.uid); if (!s.inside.has(e.uid)) hitEnemy(e, s.power, 204); });
        else { const a = s.a * Math.PI / 180, hx = Math.sin(a) * OCOL.sword.len / 2, hy = -Math.cos(a) * OCOL.sword.len / 2; query(wx, wy, OCOL.sword.len / 2, e => { if (segDist(wx - hx, wy - hy, wx + hx, wy + hy, e.x, e.y) < e.r + OCOL.sword.w / 2) { now.add(e.uid); if (!s.inside.has(e.uid)) hitEnemy(e, s.power, 204); } }); }
        s.inside = now;
      } else s.inside.clear();
    }
  },
  st0(s) { const h = this.home(s); s.hurt = false; s.spin = 0; s.idleT = 1; s.tw = { t: 0, d: .1, x0: s.x, y0: s.y, x1: h.x, y1: h.y, a0: s.a, a1: h.a }; },
  st1(s) {
    s.hurt = true; s.spin = 0; s.att++;
    const t = this.pickTarget();
    if (t) {
      const ox = t.x - P.x, oy = t.y - P.y, n = Math.hypot(ox, oy) / (500 * OG.SummonSword_bulletRotateSpeed / 30);
      const ix = ox - s.x, iy = oy - s.y; s.a = Math.atan2(iy, ix) * 180 / Math.PI + 90; const r = this.att <= 3 ? 3 : 2;
      AU.S.dash(); s.tw = { t: 0, d: Math.max(.02, n), x0: s.x, y0: s.y, x1: ox, y1: oy, ease: easeBackInOut, done: () => { s.st = r; } };
    } else s.st = 2;
  },
  st2(s) { const h = this.home(s); s.hurt = false; s.spin = 0; s.tw = { t: 0, d: .3, x0: s.x, y0: s.y, x1: h.x, y1: h.y, a0: s.a, a1: h.a, done: () => { s.st = 0; } }; },
  st3(s) { s.hurt = true; s.spin = 0; s.tw = { t: 0, d: .4, x0: s.x, y0: s.y, x1: s.x, y1: s.y, done: () => { s.st = 1; } }; },
};
const EAGLE = {
  init() { this.arr = []; this.fire(); },
  onReset() { if (!this.arr) return; for (let t = this.arr.length; t < this.count; t++) this.fire(); for (const e of this.arr) e.power = this.power; },
  fire() {
    if (this.arr.length >= this.count) return;
    const o = Math.random() * TAU, x = P.x + 1800 * Math.cos(o), y = P.y + 1800 * Math.sin(o);
    let dx = P.x - x, dy = P.y - y; const l = Math.hypot(dx, dy); dx /= l; dy /= l;
    const sl = onScreenList();
    this.arr.push({ x, y, dx, dy, tdx: dx, tdy: dy, tg: sl.length ? pick(sl) : null, rt: 0, power: this.power, inside: new Set(), trail: [] });
  },
  tick(dt) {
    for (const g of this.arr) {
      g.rt -= dt;
      if (g.tg && !g.tg.alive) g.tg = null;
      if (!g.tg) {
        if (g.rt < 0) {
          const sl = onScreenList(); let k = 0; g.tg = sl.length ? pick(sl) : null;
          while (g.tg && ++k <= 10 && g.tg.elite && g.tg.kn.length > 0) g.tg = sl.length ? pick(sl) : null;
          if (g.tg) { const dx = g.tg.x - g.x, dy = g.tg.y - g.y, l = Math.hypot(dx, dy) || 1; g.tdx = dx / l; g.tdy = dy / l; }
          else { let dx = P.x - g.x, dy = P.y - g.y; const l = Math.hypot(dx, dy) || 1; dx /= l; dy /= l; const r = r100(0, 3) * Math.PI / 180; g.tdx = dx * Math.cos(r) - dy * Math.sin(r); g.tdy = dx * Math.sin(r) + dy * Math.cos(r); }
          g.rt = .2;
        }
      } else { const dx = g.tg.x - g.x, dy = g.tg.y - g.y, l = Math.hypot(dx, dy) || 1; g.tdx = dx / l; g.tdy = dy / l; }
      const k = 1 - Math.pow(1 - .08, dt * 60);
      g.dx += (g.tdx - g.dx) * k; g.dy += (g.tdy - g.dy) * k; const l = Math.hypot(g.dx, g.dy) || 1; g.dx /= l; g.dy /= l;
      g.x += g.dx * dt * OG.Long_MoveSpeed; g.y += g.dy * dt * OG.Long_MoveSpeed;
      g.trail.unshift([g.x, g.y]); if (g.trail.length > 14) g.trail.pop();
      const now = new Set(); query(g.x, g.y, 80, e => { now.add(e.uid); if (!g.inside.has(e.uid)) hitEnemy(e, g.power, 205); }); g.inside = now;
    }
  },
};
// elite knives vs player blades / player body; flying knives
function updEliteKnives(dt) {
  const K = W.knife;
  for (const e of EN) {
    if (!e.elite || !e.alive || !e.kn.length) continue;
    const n = e.kn.length;
    for (let i = n - 1; i >= 0; i--) {
      const q = e.kn[i], a = (q.a + e.ka) * Math.PI / 180, cx = Math.cos(a), cy = Math.sin(a);
      const r0 = OCOL.eknife.off - OCOL.eknife.len / 2, r1 = OCOL.eknife.off + OCOL.eknife.len / 2;
      const A = [e.x + cx * r0, e.y + cy * r0], B = [e.x + cx * r1, e.y + cy * r1];
      // vs player blade (tag 1)
      let broke = false;
      if (K) for (const k of K.arr) { const s = K.seg(k); if (segSeg(s[0], s[1], A, B) < OCOL.knife.w / 2 + OCOL.eknife.w / 2) {
        AU.S.zap(); FXQ.push({ k: 'spark', x: (A[0] + B[0]) / 2, y: (A[1] + B[1]) / 2 });
        // FlyingKnife：從敵刀中點，沿 (精英-玩家) 方向飛出
        let dx = e.x - P.x, dy = e.y - P.y; const l = Math.hypot(dx, dy) || 1; FK.push({ x: (A[0] + B[0]) / 2, y: (A[1] + B[1]) / 2, dx: dx / l, dy: dy / l, t: 3, a: q.a + e.ka, power: e.dmg, inside: new Set() });
        e.kn.splice(i, 1); K.remove(k); broke = true;
        if (e.kn.length === 0) e.es = 1;
        break; } }
      if (broke) continue;
      // vs player body
      const inP = segDist(A[0], A[1], B[0], B[1], P.x, P.y) < 50 + OCOL.eknife.w / 2;
      if (inP && !q.inP) hurtPlayer(e.dmg, false); q.inP = inP;
    }
  }
  for (let i = FK.length - 1; i >= 0; i--) {
    const f = FK[i]; f.t -= dt; f.a += 1800 * dt; f.x += f.dx * 800 * dt; f.y += f.dy * 800 * dt;
    const now = new Set(); query(f.x, f.y, 60, e => { now.add(e.uid); if (!f.inside.has(e.uid)) hitEnemy(e, f.power, 'fk'); }); f.inside = now;
    if (f.t <= 0) FK.splice(i, 1);
  }
}
function updLightning(dt) {
  for (let i = LZ.length - 1; i >= 0; i--) { const z = LZ[i]; z.t += dt; if (z.t < .4) query(z.x, z.y, z.r, e => { if (!z.hit.has(e.uid)) { z.hit.add(e.uid); hitEnemy(e, z.power, 202); } }); else LZ.splice(i, 1); }
  for (let i = BM.length - 1; i >= 0; i--) {
    const b = BM[i], px = b.x, py = b.y; b.x += b.dx * 2000 * dt; b.y += b.dy * 2000 * dt; if (b.sx < 2) b.sx += 6 * dt; b.t -= dt;
    // collider box 100×38，在光束後方
    query((px + b.x) / 2, (py + b.y) / 2, 100 + Math.hypot(b.x - px, b.y - py), e => { if (b.hit.has(e.uid)) return; if (segDist(px - b.dx * 100, py - b.dy * 100, b.x, b.y, e.x, e.y) < e.r + OCOL.beam.w / 2) { b.hit.add(e.uid); hitEnemy(e, b.power, 203); } });
    if (b.t <= 0) BM.splice(i, 1);
  }
}
// any player bullet near a point? (for pots)
function bulletNear(x, y, r) {
  const K = W.knife; if (K) for (const k of K.arr) { const s = K.seg(k); if (segDist(s[0][0], s[0][1], s[1][0], s[1][1], x, y) < r + OCOL.knife.w / 2) return true; }
  for (const z of LZ) if (Math.hypot(z.x - x, z.y - y) < r + z.r) return true;
  for (const b of BM) if (segDist(b.x - b.dx * 100, b.y - b.dy * 100, b.x, b.y, x, y) < r + 19) return true;
  for (const f of FK) if (Math.hypot(f.x - x, f.y - y) < r + 60) return true;
  for (const w of W.list) { if (w.id === 204) for (const s of w.arr) if (Math.hypot(P.x + s.x - x, P.y + s.y - y) < r + 60) return true; if (w.id === 205) for (const g of w.arr) if (Math.hypot(g.x - x, g.y - y) < r + 80) return true; }
  return false;
}
// ---------- pots (垃圾桶) ----------
function potPos() {
  const t = r100(0, 3), o = G.cam[0], n = G.cam[1], i = G.view[0], a = G.view[1];
  if (t === 0) return [o + r100(-i - 100, i + 100), n + a + 50];
  if (t === 1) return [o + r100(-i - 100, i + 100), n - a - 50];
  if (t === 2) return [o - i - 50, n + r100(-a - 50, a + 50)];
  return [o + i + 50, n + r100(-a - 50, a + 50)];
}
function putPotOnScreen() { const t = G.view[0] - 100, o = r100(-t, t), n = (Math.random() > .5 ? 1 : -1) * r100(500, G.view[1] - 100); POTS.push({ x: o, y: n, alive: true, t: 0 }); }
function putPot() { if (POTS.length >= OG.Pot_CountLimit) return; const p = potPos(); POTS.push({ x: p[0], y: p[1], alive: true, t: 0 }); }
function potOpen(x, y) {
  const M = G.potMag;
  if (G.t >= 120 && G.t < 360) {
    if (!M.mag) { M.mag = true; M.un = 0; dropItem(x, y, DT.Magnet); return; }
    if (!M.nuke) { M.nuke = true; M.un = 0; dropItem(x, y, DT.Nuke); return; }
  }
  if (++M.un >= OG.Pot_DropMagnetOrNuclearBombMinimum) { dropItem(x, y, Math.random() > .5 ? DT.Magnet : DT.Nuke); M.un = 0; return; }
  const H = OG.Pot_DropItemHeight; let tot = 0; for (const h of H) tot += h; let n = 0, i = -1; const a = r100(0, tot);
  for (let o = 0; o < H.length; o++) { n += H[o]; if (a < n) { i = o; break; } }
  switch (i) {
    case 0: dropItem(x, y, DT.Coin1); break; case 1: dropItem(x, y, DT.Coin2); break; case 2: dropItem(x, y, DT.Coin3); break; case 3: dropItem(x, y, DT.Pellet); break;
    case 4: dropItem(x, y, W.knife ? DT.Weapon : DT.Coin1); break; case 5: W.knife ? enemyDrop(x, y, [], true) : dropItem(x, y, DT.Coin3); break;
    case 6: dropItem(x, y, DT.Chicken); break; case 7: dropItem(x, y, DT.Magnet); break; case 8: dropItem(x, y, DT.Nuke); break;
  }
}
function updPots(dt) {
  if (P.kills - G.lastPot >= OG.Pot_KillXXEnemyGenerate_KillCount) { G.lastPot += OG.Pot_KillXXEnemyGenerate_KillCount; if (r100(0, 100) <= OG.Pot_KillXXEnemyGenerate_Probability) putPot(); }
  for (let i = POTS.length - 1; i >= 0; i--) {
    const p = POTS[i]; p.t += dt;
    if (p.alive && bulletNear(p.x, p.y + OCOL.pot.oy, 45)) { p.alive = false; p.dt = 0; AU.S.boom(1); FXQ.push({ k: 'pot', x: p.x, y: p.y }); potOpen(p.x, p.y); }
    if (!p.alive) { p.dt += dt; if (p.dt > .4) POTS.splice(i, 1); }
  }
}
// ---------- pickups ----------
function updPickups(dt) {
  const fly = MAGNET_T > 0 ? OC.DropItemFlyingSpeed_Magnet : OC.DropItemFlyingSpeed;
  for (let i = PK.length - 1; i >= 0; i--) {
    const p = PK[i]; p.t += dt;
    if (!p.act) { if (p.t >= .5) p.act = true; else continue; }
    if (!p.tgt) { const inR = (P.x - p.x) ** 2 + (P.y - p.y) ** 2 <= P.magnetSq; if (inR || (MAGNET_T > 0 && p.k !== DT.Nuke && p.k !== DT.Magnet && (P.x - p.x) ** 2 + (P.y - p.y) ** 2 <= 1500 * 1500)) { /* v2.34：磁鐵只吸 1500 範圍內（約一個半畫面），不再全場 */ p.tgt = true; p.sp = fly; p.opp = MAGNET_T > 0 && !inR ? .045 : .12; if (MAGNET_T > 0) p.opp = .045; } }
    if (p.tgt) {
      p.opp -= dt; let dx = P.x - p.x, dy = P.y - p.y; const d2 = dx * dx + dy * dy, l = Math.sqrt(d2) || 1; dx /= l; dy /= l;
      if (p.opp >= 0) { p.x -= dx * p.sp * dt * 1.5; p.y -= dy * p.sp * dt * 1.5; }
      else if (d2 < OC.DropItemActionDisSqr) { collect(p); PK.splice(i, 1); DROP_COUNT--; continue; }
      else { p.x += dx * p.sp * dt; p.y += dy * p.sp * dt; }
    }
  }
  if (MAGNET_T > 0) { MAGNET_T -= dt; }
  for (let i = BOXES.length - 1; i >= 0; i--) { const b = BOXES[i]; b.t += dt; if (b.t >= .4 && !b.open && (P.x - b.x) ** 2 + (P.y - b.y) ** 2 < 1e4) { b.open = true; b.ot = 0; G.state = 'boxopen'; G.boxLv = b.lv; G.boxObj = b; AU.S.chest(); } }
}
function collect(p) {
  switch (p.k) {
    case DT.Gem1: AU.S.pickup(); addExp(10); break;
    case DT.Gem2: AU.S.pickup(); addExp(200); break;
    case DT.Gem3: AU.S.pickup(); addExp(1000); break;
    case DT.Pellet: AU.S.pickup(); P.pellets++; break;
    case DT.Magnet: AU.S.chest(); MAGNET_T = OC.MagnetItemDuration; FXQ.push({ k: 'magnet' }); break;
    case DT.Nuke: AU.S.pickup(); NUKE = { t: 0, x: P.x, y: P.y, done: false }; G.state = 'nuke'; AU.S.od(); break;
    case DT.Chicken: AU.S.pickup(); eatChicken(); break;
    case DT.Weapon: AU.S.pickup(); W.knife && W.knife.pickUp(); break;
    case DT.Coin1: AU.S.pickup(); P.coins += 5; break;
    case DT.Coin2: AU.S.pickup(); P.coins += 20; break;
    case DT.Coin3: AU.S.pickup(); P.coins += 50; break;
  }
}
// ---------- nuke (煙火核彈) ----------
function updNuke(dt) {
  const n = NUKE; n.t += dt;
  if (!n.z) { n.z = []; const e = 5, t = 2200 / (e - 1); const pos = []; for (let o = 0; o < e; o++) for (let k = 0; k < 3; k++) pos.push([500 * k - 500, 1100 - o * t]); for (let i = 0; i < 15; i++) { const j = Math.floor(Math.random() * pos.length); const q = pos.splice(j, 1)[0]; n.z.push({ x: q[0] + r100(-50, 50), y: q[1] + r100(-100, 100), at: .6 + i * .08 }); } }
  for (const z of n.z) if (!z.snd && n.t >= z.at + .2) { z.snd = true; AU.S.boom(2); G.trauma = Math.min(1, G.trauma + .25); G.flash = [1, .95, .6, .35]; }
  if (n.t >= .6 + 14 * .08 + .6 && !n.done) {
    n.done = true; G.flash = [1, 1, .8, .9];
    const r = { x0: G.cam[0] - G.view[0], x1: G.cam[0] + G.view[0], y0: G.cam[1] - G.view[1] - 100, y1: G.cam[1] + G.view[1] + 100 };
    for (let i = EN.length - 1; i >= 0; i--) if (inRect(r, EN[i].x, EN[i].y)) nukeHit(EN[i]);
  }
  if (n.done && n.t >= .6 + 14 * .08 + .6 + .2) { NUKE = null; G.state = 'play'; }
}
// ---------- main ----------
let INPUT = { x: 0, y: 0 };
function update(dt) {
  if (G.state === 'lvwait') { G.lvT -= dt; if (G.lvT <= 0) { G.state = 'level'; G.choices = levelChoices(); FXQ.push({ k: 'showlevel' }); } return; }
  if (G.state === 'boxopen') { G.boxObj.ot += dt; if (G.boxObj.ot >= 1.3 && !G.boxObj.ui) { G.boxObj.ui = true; G.state = 'box'; FXQ.push({ k: 'showbox' }); const i = BOXES.indexOf(G.boxObj); if (i >= 0) BOXES.splice(i, 1); } return; }
  if (G.state === 'nuke') { updNuke(dt); return; }
  if (G.state === 'dying') { G.dieT -= dt; if (G.dieT <= 0) { if (P.revived) { G.state = 'result'; G.won = false; FXQ.push({ k: 'lose' }); } else { P.revived = true; G.state = 'revive'; FXQ.push({ k: 'showrevive' }); } } return; }
  if (G.state !== 'play') return;
  G.t += dt;
  if (P.inv > 0) P.inv -= dt; if (P.hitT > 0) P.hitT -= dt;
  // move
  let ix = INPUT.x, iy = INPUT.y; const il = Math.hypot(ix, iy);
  P.moving = il > .05;
  if (P.moving) { ix /= il; iy /= il; P.x += ix * P.move * dt; P.y += iy * P.move * dt; let d = Math.atan2(iy, ix) - P.face; while (d > Math.PI) d -= TAU; while (d < -Math.PI) d += TAU; P.face += d * (1 - Math.exp(-14 * dt)); }
  P.hp = Math.min(P.maxHp, P.hp + .2 * P.restore * dt * P.maxHp + P.baseRestore * dt);
  G.cam[0] = P.x; G.cam[1] = P.y;
  waveTick(dt);
  buildGrid();
  for (const w of W.list) w.tick(dt);
  updEliteKnives(dt); updLightning(dt);
  updEnemies(dt);
  autoReset(dt);
  updPots(dt);
  updPickups(dt);
  for (let i = TXT.length - 1; i >= 0; i--) { TXT[i].t += dt; if (TXT[i].t > .8) TXT.splice(i, 1); }
}
