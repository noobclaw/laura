// ================= v2：策劃書新增的規則（原版數值不動，全部用包裝函式加在外面） =================
const PART_N = ['車架', '引擎', '保險桿', '輪胎', '保溫杯架', '收音機', '幸運吊飾'], PART_S = ['最大生命', '傷害', '護甲', '移動速度', '回血', '經驗加成', '幸運'];
const QUAL_N = ['普通', '精良', '稀有', '傳奇'], QUAL_C = ['#9aa3b5', '#4fb04a', '#4f8dff', '#ffc83d'];
const HORN_CD = 20, HORN_R = 650, RETREAT_T = [360, 750]; // 初值
const TIERS = [[20, '割得好！'], [35, '草莽英雄！'], [50, '寸草不留！'], [70, '全鎮最強！'], [95, '自由萬歲！'], [130, '這歸園藝部管！']]; // 3 秒內割掉幾株（初值）
const COVN = 128, COVS = 12288; // 一塊草坪 = 4×4 個街區 = 12288 原版單位（4608 畫面單位），四方循環
const STAR_COV = [.25, .5]; // 2 星、3 星的覆蓋率門檻（初值，照機器人數據定）
const V2 = { hs: 0, slow: 0, streak: 0, streakT: 0, tier: 0, maxStreak: 0, honks: 0, hornHit: 0, cov: new Uint8Array(COVN * COVN), covN: 0, seg: 0, mult: 1, home: false, hurtN: 0, noHurtT: 0, bestNoHurt: 0 };
// ---------- 局外：玩家等級 + 零件箱（原版煉丹） ----------
function meta() { if (!STORE.meta) { STORE.meta = { lv: 1, exp: 0, parts: [0, 0, 0, 0, 0, 0, 0], pq: [-1, -1, -1, -1, -1, -1, -1], opens: OMETA.startOpens, timer: 0, total: 0 }; } return STORE.meta; }
function metaStats() { const m = meta(), L = OMETA.lv[m.lv], a = m.parts; return { maxHp: Math.ceil(L[0] + a[0]), damagePoint: Math.ceil(L[1] + a[1]), armor: a[2], moveSpeed: 300 + a[3] + 100, restoreLife: .01 * a[4], expBonus: 1 + 1e-4 * a[5], lucky: .1 * a[6] }; }
function wpick(w) { let x = Math.floor(Math.random() * w.reduce((a, b) => a + b, 0)), n = 0; for (let i = 0; i < w.length; i++) { n += w[i]; if (x < n) return i; } return 0; }
function openPart() { // 照原版 getAlchemyPulletType / getAlchemyQuality / getPulletInfoValue
  const m = meta(); if (m.opens <= 0) return null;
  const type = wpick(OMETA.typeW); let q = wpick(OMETA.qualW); m.timer++; m.total++; m.opens--;
  if (q === 3) { if (m.timer <= 10) q = 2; } else if (m.timer >= 30) q = 3; if (q === 3) m.timer = 0;
  const c = [m.lv]; if (m.lv - 1 > 0) c.push(m.lv - 1); if (m.lv + 1 <= 99) c.push(m.lv + 1);
  const R = OMETA.qualR[q], val = Math.floor(OMETA.lv[pick(c)][2 + type] * (1 + r100(100 * R[0], 100 * R[1]) / 1e4));
  return { type, q, val, cur: m.parts[type] };
}
function equipPart(o) { const m = meta(); m.parts[o.type] = o.val; m.pq[o.type] = o.q; saveStore(); }
function scrapPart(o) { const m = meta(); let ups = 0; const xp = OMETA.expR[o.q].reduce((a, b) => a + b, 0); m.exp += xp; while (m.lv < 99 && m.exp >= OMETA.exp[m.lv]) { m.exp -= OMETA.exp[m.lv]; m.lv++; ups++; } saveStore(); return { xp, ups }; }
// ---------- 包裝原版函式 ----------
const _newRun = newRun, _update = update, _enemyDeath = enemyDeath, _hurtPlayer = hurtPlayer;
newRun = function () {
  Object.assign(OPLAYER, metaStats()); _newRun();
  Object.assign(V2, { hs: 0, slow: 0, streak: 0, streakT: 0, tier: 0, maxStreak: 0, honks: 0, hornHit: 0, covN: 0, seg: 0, mult: 1, home: false, hurtN: 0, noHurtT: 0, bestNoHurt: 0, rate: 0, callCd: 0, calls: [], maxTier: 0 }); V2.cov.fill(0);
  P.hornCd = 0; P.honkT = 0; P.evo = new Set(); P.evoBox = new Set(); V2.picked = 0; V2.pickN = 0; V2.temper = 0; V2.evoT = 0; V2.ring = null; V2.chains = []; V2.eagleBig = false;
};
enemyDeath = function (e) { _enemyDeath(e); V2.fk = (V2.fk || 0) + 1; if (e.elite) { V2.hs = Math.max(V2.hs, .09); V2.slow = .35; FXQ.push({ k: 'elitekill', x: e.x, y: e.y }); } };
hurtPlayer = function (d, ig) { const h = P.hp; _hurtPlayer(d, ig); if (P.hp < h) { V2.hs = Math.max(V2.hs, .04); V2.hurtN++; V2.noHurtT = 0; } };
update = function (dt) {
  if (G.state === 'retreat') return;
  if (V2.hs > 0) { V2.hs -= dt; return; }
  if (V2.slow > 0) { V2.slow -= dt; dt *= .35; }
  const was = G.state; V2.fk = 0;
  _update(dt);
  if (P && was === 'play') v2Tick(dt, V2.fk);
};
function v2Tick(dt, kills) {
  // 連割
  if (kills > 0) {
    V2.streak += kills; V2.streakT = 1; if (V2.streak > V2.maxStreak) V2.maxStreak = V2.streak;
    if (kills >= 8) { V2.hs = Math.max(V2.hs, .035); G.trauma = Math.min(1, G.trauma + .12); }
  } else if (V2.streakT > 0) { V2.streakT -= dt; if (V2.streakT <= 0) V2.streak = 0; }
  // 稱讚：看最近 3 秒割掉幾株，一級一級往上喊；慢下來就歸零重來
  let rate = 0; for (let i = MET.kills.length - 1; i >= 0 && MET.kills[i] > G.t - 3; i--) rate++; V2.rate = rate; V2.callCd -= dt;
  if (V2.tier < TIERS.length && rate >= TIERS[V2.tier][0] && V2.callCd <= 0) { FXQ.push({ k: 'streak', tier: V2.tier }); V2.calls.push([Math.round(G.t), V2.tier]); V2.tier++; V2.callCd = 5; V2.hs = Math.max(V2.hs, .05); if (V2.tier > V2.maxTier) V2.maxTier = V2.tier; }
  else if (V2.tier > 0 && rate < TIERS[0][0] * .5) V2.tier = 0;
  V2.noHurtT += dt; if (V2.noHurtT > V2.bestNoHurt) V2.bestNoHurt = V2.noHurtT;
  // 草坪覆蓋率
  const cs = COVS / COVN, rr = (W.knife ? 375 : 110) / cs, cx = P.x / cs, cy = P.y / cs;
  for (let j = Math.floor(cy - rr); j <= cy + rr; j++) for (let i = Math.floor(cx - rr); i <= cx + rr; i++) {
    if ((i + .5 - cx) ** 2 + (j + .5 - cy) ** 2 > rr * rr) continue; const k = (((j % COVN) + COVN) % COVN) * COVN + (((i % COVN) + COVN) % COVN); if (!V2.cov[k]) { V2.cov[k] = 1; V2.covN++; }
  }
  evoTick(dt);
  // 喇叭：被震開的敵人
  if (P.hornCd > 0) P.hornCd -= dt; if (P.honkT > 0) P.honkT -= dt;
  for (const e of EN) if (e.stun > 0) { e.stun -= dt; if (e.kT > 0) { e.x += e.kvx * dt; e.y += e.kvy * dt; e.kT -= dt; } if (e.stun <= 0) e.spd = e._spd; }
  // 撤離點
  if (G.state === 'play' && V2.seg < RETREAT_T.length && G.t >= RETREAT_T[V2.seg]) { G.state = 'retreat'; FXQ.push({ k: 'showretreat' }); }
}
function coverage() { return V2.covN / (COVN * COVN); }
function honk() {
  if (G.state !== 'play' || !P || P.hornCd > 0) return false;
  P.hornCd = HORN_CD; P.honkT = .35; V2.honks++; let n = 0;
  for (const e of EN) { if (!e.alive) continue; const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1; if (d > HORN_R) continue; n++; const k = .45 + .55 * (1 - d / HORN_R); e.kvx = dx / d * 1100 * k; e.kvy = dy / d * 1100 * k; e.kT = .26; if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = 1.5; e.flash = 1; e.sq = 1; }
  V2.hornHit += n; FXQ.push({ k: 'honk', n }); AU.S.honk(); return true;
}
function retreatChoose(home) { // 披薩外送員：回家或繼續割
  if (G.state !== 'retreat') return;
  if (home) { V2.home = true; G.won = false; G.state = 'result'; } else { V2.seg++; V2.mult += .5; G.state = 'play'; P.inv = Math.max(P.inv, 1.5); }
}
function v2Result() { // 星級、倍率、好笑統計
  const cov = coverage(), passed = V2.home || G.won, died = !passed;
  const star = !passed ? 0 : 1 + (cov >= STAR_COV[0] ? 1 : 0) + (cov >= STAR_COV[1] ? 1 : 0);
  const mult = G.won ? 1 + .5 * RETREAT_T.length : died && V2.seg > 0 ? V2.mult * .5 : V2.mult;
  const acres = cov * 3.7, fields = acres / 1.32; // 一塊草坪約 3.7 英畝；一個美式足球場（含達陣區）約 1.32 英畝
  const fun = [
    `今晚割了 ${acres.toFixed(2)} 英畝，約 ${fields.toFixed(2)} 個美式足球場。`,
    V2.honks ? `按了 ${V2.honks} 次喇叭，嚇到 ${V2.hornHit} 株雜草。鄰居已經搬走了。` : '整晚沒按喇叭。這歸園藝部管。',
    `最高稱讚：${V2.maxTier ? TIERS[V2.maxTier - 1][1] : '沒有，漢克很安靜'} 最長連割 ${V2.maxStreak} 株。HOA 罰單：${V2.hurtN > 20 ? '草太長，1 張' : '0 張。德爾加多女士很失望'}。`,
    `最久 ${Math.floor(V2.bestNoHurt)} 秒沒被碰到。${V2.bestNoHurt >= 60 ? '漢克說這叫專業。' : '漢克說他只是在暖身。'}`,
    `割掉 ${P.kills} 株外星雜草，夠堆滿 ${Math.max(1, Math.round(P.kills / 120))} 個垃圾桶。`,
  ];
  return { cov, star, mult, died, passed, fun };
}

// ---------- v2：武器進化（武器滿 5 級 + 指定被動 → 下一個禮盒必出，每局最多 2 把） ----------
OENABLED.push(105, 106); // 原版有資料但沒啟用的兩個被動：幸運餅乾、冰桶
const EVO = {
  201: { pas: 101, n: '零轉彎風暴', d: '多一圈反向旋轉的內圈刀片' },
  202: { pas: 102, n: '全鎮大停電', d: '閃電在雜草之間連跳 4 次' },
  203: { pas: 104, n: '壓軸大秀', d: '光束打中後炸開一朵煙火' },
  204: { pas: 103, n: '一桿進洞', d: '球桿 +3 支、傷害 +60%，拾取範圍大增' },
  205: { pas: 107, n: '吃飽的老鷹', d: '老鷹變兩倍大，傷害加倍' },
};
const EVO_MAX = 2;
function evoPartner(id) { if (EVO[id]) return EVO[id].pas; for (const k in EVO) if (EVO[k].pas === id) return +k; return 0; }
function evoReady() { if (!P || P.evo.size >= EVO_MAX) return 0; for (const id of P.weps) if (EVO[id] && !P.evo.has(id) && skillLv(id) >= 5 && P.sk.has(EVO[id].pas)) return id; return 0; }
const _boxReward = boxReward;
boxReward = function (lv) { const r = _boxReward(lv); r.evo = evoReady(); return r; };
function wrapReset(w, fn) { const r0 = w.reset; w.reset = function () { r0.call(this); fn(this); if (this.onReset) this.onReset(); }; w.reset(); }
function evolve(id) {
  if (!EVO[id] || P.evo.has(id)) return; P.evo.add(id); const w = W.list.find(x => x.id === id);
  if (id === 201) { V2.ring = { arr: [], L: 235 }; for (let i = 0; i < 6; i++) V2.ring.arr.push({ a: i * 60, inside: new Set() }); }
  if (id === 202 && w) { const f0 = w.fire; w.fire = function () { f0.call(this); const z = LZ[LZ.length - 1]; if (!z) return; let cx = z.x, cy = z.y; const used = new Set(), pts = [[cx, cy]];
    for (let j = 0; j < 4; j++) { let best = null, bd = 650 * 650; for (const e of EN) { if (!e.alive || used.has(e.uid)) continue; const d = (e.x - cx) ** 2 + (e.y - cy) ** 2; if (d < bd && d > 90 * 90) { bd = d; best = e; } } if (!best) break; used.add(best.uid); cx = best.x; cy = best.y; pts.push([cx, cy]); LZ.push({ x: cx, y: cy, t: 0, power: this.power, r: 120 * this.scale, hit: new Set(), scale: this.scale }); }
    if (pts.length > 1) V2.chains.push({ pts, t: .28 }); FXQ.push({ k: 'blackout' }); }; }
  if (id === 204 && w) { wrapReset(w, o => { o.power *= 1.6; o.count += 3; }); P.magnet *= 1.8; P.magnetSq = P.magnet * P.magnet; }
  if (id === 205 && w) { V2.eagleBig = true; wrapReset(w, o => { o.power *= 2; }); }
  V2.hs = Math.max(V2.hs, .12); V2.slow = .7; FXQ.push({ k: 'evolve', id }); V2.evoN = (V2.evoN || 0) + 1;
}
// ---------- v2：刀片分種類、會升級 ----------
// 外觀階級 = 割草刀片等級 + 淬鍊；撿到的戰利品刀帶屬性；每撿夠數量，全部刀片淬鍊一級（傷害 +10%，最高 10 級）
const BLADE_TIER = [['鐵刃', [1, 1, 1]], ['藍鋼刃', [.55, .8, 1.5]], ['紫晶刃', [1.15, .6, 1.6]], ['烈焰刃', [1.7, .75, .3]], ['黃金刃', [1.8, 1.45, .35]], ['星條刃', [1.9, .5, .6]], ['自由之刃', [1.9, 1.9, 2.2]]];
const BLADE_EL = [null, ['火焰刀', '#ff8a3c', [2, .8, .2], '命中追加 50% 傷害'], ['冰霜刀', '#7ee3ff', [.5, 1.5, 2], '命中凍住 0.6 秒'], ['荊棘刀', '#c78bff', [1.3, .5, 1.9], '命中把敵人彈開']];
function temperNeed() { return 5 * (V2.temper + 1); } // 第 n 級要撿 5n 把（初值）
function bladeTier() { return Math.min(BLADE_TIER.length - 1, Math.max(0, skillLv(201) - 1) + Math.floor(V2.temper / 3)); }
function bladeSetup(K) {
  K._v2 = true; const mk0 = K.mk, pick0 = K.pickUp;
  K.mk = function () { const k = mk0.call(this); k.power *= 1 + .1 * V2.temper; k.el = 0; return k; };
  K.pickUp = function () { const n = this.arr.length; pick0.call(this); V2.picked++; if (this.arr.length > n) { const k = this.arr[this.arr.length - 1]; k.el = 1 + Math.floor(Math.random() * 3); ftxt(P.x, P.y + 260, '+' + BLADE_EL[k.el][0], BLADE_EL[k.el][1]); }
    V2.pickN = (V2.pickN || 0) + 1; if (V2.temper < 10 && V2.pickN >= temperNeed()) { V2.pickN = 0; const t0 = bladeTier(); V2.temper++; for (const k of this.arr) k.power *= (1 + .1 * V2.temper) / (1 + .1 * (V2.temper - 1)); FXQ.push({ k: 'temper', lv: V2.temper, up: bladeTier() > t0 }); } };
  K.tick = function (dt) { // 同原版 KNIFE.tick，只在命中後加上屬性效果
    for (const k of this.arr) k.a -= dt * OG.RotatingKnife_base_rotateSpeed;
    if (this.arr.length < this.count) { this.rt += dt; if (this.rt > this.cd) { this.rt = 0; this.add(); } }
    const L = OCOL.knife.len, hw = OCOL.knife.w / 2, near = []; query(P.x, P.y, L, e => { near.push(e); });
    for (const k of this.arr) {
      const a = k.a * Math.PI / 180, cx = Math.cos(a), cy = Math.sin(a), now = new Set();
      for (const e of near) {
        if (!e.alive) continue;
        const rx = e.x - P.x, ry = e.y - P.y, along = rx * cx + ry * cy, perp = Math.abs(-rx * cy + ry * cx);
        if (along > -e.r && along < L + e.r && perp < e.r + hw) { now.add(e.uid); if (!k.inside.has(e.uid)) { hitEnemy(e, k.power, 201, k.el ? BLADE_EL[k.el][1] : undefined);
          if (k.el && e.alive && !(e.elite && e.kn.length)) {
            if (k.el === 1) hitEnemy(e, k.power * .5, 201, '#ff8a3c');
            else if (k.el === 2) { if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, .6); e.frz = .6; }
            else { const d = Math.hypot(rx, ry) || 1; if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, .22); e.kvx = rx / d * 900; e.kvy = ry / d * 900; e.kT = .2; }
          } } }
      }
      k.inside = now;
    }
  };
}
function evoTick(dt) {
  if (W.knife && !W.knife._v2) bladeSetup(W.knife);
  V2.evoT -= dt; if (V2.evoT <= 0) { V2.evoT = 1; const id = evoReady(); if (id && !P.evoBox.has(id) && G.state === 'play') { P.evoBox.add(id); const a = Math.random() * TAU; dropItem(P.x + Math.cos(a) * 320, P.y + Math.sin(a) * 320, DT.Box3); FXQ.push({ k: 'evobox' }); } }
  for (let i = V2.chains.length - 1; i >= 0; i--) { V2.chains[i].t -= dt; if (V2.chains[i].t <= 0) V2.chains.splice(i, 1); }
  if (V2.ring && W.knife) { // 內圈刀：和外圈反向，命中規則同原版刀片（進入時打一次）
    const R = V2.ring, L = R.L, hw = OCOL.knife.w / 2, near = []; query(P.x, P.y, L, e => { near.push(e); });
    for (const k of R.arr) { k.a += dt * 330; const a = k.a * Math.PI / 180, cx = Math.cos(a), cy = Math.sin(a), now = new Set();
      for (const e of near) { if (!e.alive) continue; const rx = e.x - P.x, ry = e.y - P.y, al = rx * cx + ry * cy, pp = Math.abs(-rx * cy + ry * cx); if (al > -e.r && al < L + e.r && pp < e.r + hw) { now.add(e.uid); if (!k.inside.has(e.uid)) hitEnemy(e, W.knife.power, 201, '#ffd24a'); } }
      k.inside = now; }
  }
  if (P.evo.has(203)) for (const b of BM) if (b.hit.size > (b.hn || 0)) { b.hn = b.hit.size; if ((b.bt || 0) <= G.t) { b.bt = G.t + .4; const r = 270; FXQ.push({ k: 'fwboom', x: b.x, y: b.y, col: b.col }); for (const e of EN) if (e.alive && (e.x - b.x) ** 2 + (e.y - b.y) ** 2 < (r + e.r) ** 2) hitEnemy(e, b.power, 203, '#ffd24a'); } }
}
