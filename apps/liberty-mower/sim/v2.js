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
  P.hornCd = 0; P.honkT = 0;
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
