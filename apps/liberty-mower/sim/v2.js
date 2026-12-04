// ================= v2：策劃書新增的規則（原版數值不動，全部用包裝函式加在外面） =================
const PART_N = ['車架', '引擎', '保險桿', '輪胎', '保溫杯架', '收音機', '幸運吊飾'], PART_S = ['最大生命', '傷害', '護甲', '移動速度', '回血', '經驗加成', '幸運'];
const QUAL_N = ['普通', '精良', '稀有', '傳奇'], QUAL_C = ['#9aa3b5', '#4fb04a', '#4f8dff', '#ffc83d'];
const CARD_PRICE = 5000, REV_MAX = 2, BOX_ELITE = .18, BOX_CAPT = .3;
const HORN_CD = 20, HORN_R = 650, RETREAT_T = [360, 750]; // 初值
const TIERS = [[20, '割得好！'], [35, '草莽英雄！'], [50, '寸草不留！'], [70, '全鎮最強！'], [95, '自由萬歲！'], [130, '這歸園藝部管！']]; // 3 秒內割掉幾株（初值）
const COVN = 128, COVS = 16384; // 一塊草坪 = 4×4 個街區 = 12288 原版單位（4608 畫面單位），四方循環
const STAR_COV = [.04, .08]; const STAGE_COV = .08, MINI_COV = .04; // 地圖很大，過關只要割掉其中一塊；介面顯示的是「離目標多遠」 // v2.2：星級改看通過幾關，覆蓋率只給金幣加成
const STAR_STAGE = [1, 3, 5], COV_COIN = 6; // 通過 1/3/5 關拿 1/2/3 星；覆蓋率每 1% 多 6 金幣 // 2 星、3 星的覆蓋率門檻（初值，照機器人數據定）
const V2 = { hs: 0, slow: 0, streak: 0, streakT: 0, tier: 0, maxStreak: 0, honks: 0, hornHit: 0, cov: new Uint8Array(COVN * COVN), covN: 0, seg: 0, mult: 1, home: false, hurtN: 0, noHurtT: 0, bestNoHurt: 0 };
// ---------- 局外：玩家等級 + 零件箱（原版煉丹） ----------
function meta() { if (!STORE.meta) { STORE.meta = { lv: 1, exp: 0, parts: [0, 0, 0, 0, 0, 0, 0], pq: [-1, -1, -1, -1, -1, -1, -1], opens: OMETA.startOpens, timer: 0, total: 0 }; } return STORE.meta; }
// v2.26：原版帳號表到 60 級血量是 90 倍、傷害 90 倍，關卡怪只長到 3~5 倍，機器人第 2 天就打不死。
// 改成：帳號每級 +2% 生命、+1.5% 傷害；零件按「同等級零件 / 同等級基礎值」換算成百分比，滿品質約 +25%（生命、傷害各自一格）。
function partPct(a, i, lv) { const ref = OMETA.lv[Math.max(1, lv)][2 + i] || 1; return Math.max(0, a / ref); }
function metaStats() { const m = meta(), lv = m.lv, a = m.parts, ph = partPct(a[0], 0, lv), pd = partPct(a[1], 1, lv);
  return { maxHp: Math.ceil(100 * (1 + .02 * (lv - 1)) * (1 + .2 * Math.min(1.5, ph))), damagePoint: Math.ceil(20 * (1 + .015 * (lv - 1)) * (1 + .2 * Math.min(1.5, pd))), armor: Math.round(2 * Math.min(1.5, partPct(a[2], 2, lv)) + .1 * (lv - 1)), moveSpeed: 400 + Math.round(30 * Math.min(1.5, partPct(a[3], 3, lv))), restoreLife: .5 * Math.min(1.5, partPct(a[4], 4, lv)), expBonus: 1 + .1 * Math.min(1.5, partPct(a[5], 5, lv)), lucky: 2 * Math.min(1.5, partPct(a[6], 6, lv)) }; }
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
const _newRun = newRun, _update = update, _enemyDeath = enemyDeath, _hurtPlayer = hurtPlayer, _nukeHit = nukeHit, _revive = revive;
nukeHit = function (e) { if (e.boss) { hitEnemy(e, e.maxhp * .12, 'fk', '#e5ff47'); return; } _nukeHit(e); };
revive = function () { _revive(); if (V2.team) for (const t of V2.team) if (t.dead) { t.dead = false; t.f = .5; } }; // 復活卡：場上英雄回滿，倒下的隊友也回來（半血）
newRun = function () {
  { const st = metaStats(), B = baseStats(); st.maxHp = Math.ceil(B.hp); st.damagePoint = Math.ceil(B.dmg); Object.assign(OPLAYER, st); } _newRun();
  V2.hero = hero(); V2.barbN = 0; V2.earlN = 0; V2.perk = 0; V2.perkN2 = 0; V2.giftT = 12; V2.blizT = 8; V2.ramT = 0; V2.deck = 1 + .04 * mowLv('deck');
  P.armor += mowLv('armor');
  // v2.16：隊伍。出戰英雄排第一，其餘已解鎖的英雄依序補到 TEAM_MAX 人；每人各有自己的血量和技能冷卻
  V2.baseHp = P.baseMaxHp; V2.baseDmg = P.dmg; V2.baseMove = P.baseMove; V2.armor0 = mowLv('armor'); V2.banked = 0; V2.kills0 = 0; V2.t0 = 0; V2.swapCd = 0; V2.swapN = 0; V2.downN = 0;
  V2.team = teamList().map(i => ({ i, H: HERO[i], f: 1, dead: false, skCd: [0, 0, 0], horn: 0 })); V2.cur = 0; applyHero(true); P.hp = P.maxHp;
  if (V2.team.some(t => t.H.id === 'barb')) selectSkill(204);
  V2.ramX = 0; V2.bombs = []; V2.later = []; V2.itCd = ITEM.map(() => 0); V2.itemsUsed = 0; V2.giftN = 0;
  seedBubbles(10); V2.bubT = 8; V2.foodT = 16; V2.tempT = 0; V2.tempTier = 0; V2.path = [0, 0, 0]; V2.pathPend = false; V2.spdT = 8; V2.slowIm = 0; V2.slowAcc = 0; V2.pull = null; V2.bossTimes = []; V2.bossAt = {}; V2.chapN = 0; V2.bossFix = 0; V2.miniFix = 0; V2.bossT0 = 0; V2.skCd = [0, 0, 0]; V2.forgeN = 0; V2.refillN = 0; V2.forgeAt = -1; V2.refillAt = -1; V2.hasteT = 0; V2.stormT = 0; V2.shieldT = 0; V2.bossKn = 0; V2.pools = []; V2.slowT = 0; V2.blinkCd = 0; V2.blinks = 0; V2.lx = P.x; V2.ly = P.y; V2.coin0 = 0; V2.bank = 3 * mowLv('rack') + (V2.team.some(t => t.H.id === 'santa') ? 6 : 0); V2.covAll = 0; V2.miniDone = false; V2.modT = 3; V2.miniKills = 0;
  Object.assign(V2, { hs: 0, slow: 0, streak: 0, streakT: 0, tier: 0, maxStreak: 0, honks: 0, hornHit: 0, covN: 0, seg: 0, mult: 1, home: false, hurtN: 0, noHurtT: 0, bestNoHurt: 0, rate: 0, callCd: 0, calls: [], maxTier: 0 }); V2.cov.fill(0);
  P.hornCd = 0; P.honkT = 0; { const b = STORE.boost || {}; P.hornMax = HORN_CD * (b.horn ? .6 : 1); P.extraRev = 0; if (b.blades && W.knife) for (let i = 0; i < 2; i++) W.knife.add(); V2.boosts = Object.keys(b).filter(k => b[k]); STORE.boost = {}; saveStore(); }
  V2.stageUp = 0; V2.pWear = 0; V2.bt = null; V2.ench = null; V2.btNo = {}; V2.btAsk = null; V2.qSp = V2.qK = V2.qE = 0; V2.altar = null; V2.altarT = 25; V2.clearT = 0; V2.fleeCd = 0; V2.flees = 0; V2.bossFrac = 0; V2.shots = []; V2.slams = []; V2.endT = 0; V2.bossSayN = 0; V2.paidRev = false; V2.revN = 0; V2.sosCd = 0; V2.sosN = 0; V2.boss = null; V2.bossI = 0; V2.warn = 0; V2.arena = null; V2.bossKills = 0; P.evo = new Set(); P.evoBox = new Set(); V2.picked = 0; V2.pickN = 0; V2.temper = 0; V2.burning = []; V2.stars = []; V2.starT = 1; V2.fires = []; V2.fireT = 0; V2.arcT = 0; V2.blocks = 0; V2.bladeKills = 0; V2.ultCd = 3; V2.ultN = 0; V2.ultT = 0; V2.waves = []; V2.rain = []; V2.breath = null; V2.gearA = 0; V2.gearN = 0; V2.evoT = 0; V2.ring = null; V2.chains = []; V2.eagleBig = false;
};
const _hitEnemy = hitEnemy;
hitEnemy = function (e, p, src, col) { V2.src = src; const H = V2.hero; if (H && e.boss && e.BD && (e.BD.ty || 0) === HVS[H.id]) p *= 1.3; if (H && P) { if (H.id === 'hank') p *= 1 + coverage() * 10 * (V2.perk >= 1 ? .04 : .02); else if (H.id === 'santa' && V2.perk >= 2 && e.stun > 0) p *= 1.5; } p *= 1 + .15 * (V2.seg || 0); if (src !== 201 && V2.path) p *= 1 + .3 * V2.path[1]; if (e.boss && e.BD.ty === 1) p *= src === 201 ? (V2.seg ? .6 : .9) : 1.5; if (e.boss) { e._lh = G.t; if (e.stoneT > 0) p *= .15; else if (e.BD.tr === 'royal' && summonAlive() > 0) p *= .6; else if (e.shx > 0) p *= .2; } if (e.boss || e.mini || e.elite) { /* v2.34：精英破防後也限每秒傷害（以前沒限，刀一掉就被秒） */ const cap = e.maxhp * (e.boss ? (V2.seg ? Math.max(.011, .02 - .0006 * V2.seg) : .035) : e.mini ? .06 : (V2.seg ? .09 : .14)), sec = Math.floor(G.t); if (e._ds !== sec) { e._ds = sec; e._dd = 0; } if (e._dd >= cap) p *= .1; e._dd += p; }
  // v2.21 刀盾：身上還有刀的怪不掉血，傷害先打在刀上，累積夠了就掉一片；刀打光才開始掉血（破防）
  { const kb = e.kn ? e.kn.length + (e.kres || 0) : 0; if (kb > 0 && e.alive) { if (!e.sh0 || e.sh0 < kb) e.sh0 = kb; const per = e.maxhp * SHIELD_K(e) / e.sh0; e.shd = Math.min(per, (e.shd || 0) + p); let n = 0; /* v2.27：一下最多砍掉 1 片刀；你的刀比牠少時不一定砍得掉（機率 = 你的刀 ÷ 牠的刀，最低 25%）。以前一下能砍掉 17 片 */ if (src === 'sk') { /* v2.31：技能是破盾主力，一下削 1 + 技能等級÷10 片，不看機率 */ const b = Math.min(kb, 1 + skBrk(skLv(V2.skCur || 0))); e.shd = 0; for (let q = 0; q < b; q++) { if (e.kres > 0) e.kres--; else e.kn.pop(); } n = b; } else if (e.shd >= per && kb > 0 && !(e.shdCd > G.t)) { e.shdCd = G.t + (e.boss || e.elite || e.mini ? .25 : 0); e.shd = 0; e.wear = (e.wear || 0) + wearOf(myBt().f, e.bel ? e.bel.f : 4); /* v2.38：打身體也是磨耐久，不看機率；磨到該階耐久就掉一片 */ if (e.wear >= eDur(e, EBLADE[e.kb] || EBLADE.rust)) { e.wear -= eDur(e, EBLADE[e.kb] || EBLADE.rust); if (e.kres > 0) e.kres--; else e.kn.pop(); n = 1; } }
    e.flash = Math.max(e.flash || 0, .6); if (!e.shSaid) { e.shSaid = 1; if ((e.boss || e.mini || e.elite || e.capt) && (V2.shSay = (V2.shSay || 0) + 1) <= 3) ftxt(e.x, e.y + 170, '刀盾：先把刀打光', '#7ee3ff'); }
    if (n) { V2.shN = (V2.shN || 0) + n; e.shAcc = (e.shAcc || 0) + n; if (e.kn.length + (e.kres || 0) === 0) { e.es = 1; e.shd = 0; ftxt(e.x, e.y + 190, '破防！', '#ffe36a'); FXQ.push({ k: 'aggro', x: e.x, y: e.y }); if (!e.boss) { if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, .8); } } else if ((e.boss || e.mini) && !(e.shT > G.t)) { e.shT = G.t + .6; ftxt(e.x, e.y + 150, '−' + e.shAcc + ' 刀', '#9fe8ff'); e.shAcc = 0; } }
    return; } }
  _hitEnemy(e, p, src, col); };
function SHIELD_K(e) { return e.boss ? .45 : e.elite ? .5 : e.mini || e.capt ? .4 : .5; } // 整組刀能擋掉的傷害 = 最大生命的這個比例
enemyDeath = function (e) { _enemyDeath(e); popBlades(e); if (e.q) { e.q = 0; V2.qK = (V2.qK || 0) + 1; } if (e.elite && !e.boss && !e.mini) V2.eNext = G.t + 10; /* v2.38：精英被打死後 10 秒內不補 */ if (e.trait === 'pois') pool(e.x, e.y, 110, 3); else if (e.trait === 'boom') V2.slams.push({ x: e.x, y: e.y, t: .7, t0: .7, r: 170, dmg: 6 + (V2.seg || 0) }); if (e.boss) bossDead(e); else if (stageDef().mod === 'gold' && Math.random() < .07) dropItem(e.x, e.y, DT.Coin1);
  if (V2.src === 201 && W.knife && W.knife._v2) { V2.bladeKills++; if (V2.bladeKills % KILLS_PER_PICK === 0) temperGain(W.knife); } // 刀片（含燃燒、齒輪、大招）打倒的雜草也算磨刀
  if (e.elite && Math.random() < .25) { dropItem(e.x, e.y, DT.Weapon); if (e.et) PK[PK.length - 1].el = e.et.el; } /* 精英倒下 25% 掉一把刀，種類跟著牠 */
  V2.fk = (V2.fk || 0) + 1; if (e.elite || e.mini) { V2.hs = Math.max(V2.hs, .09); V2.slow = .35; FXQ.push({ k: 'elitekill', x: e.x, y: e.y }); } if (e.capt) { dropItem(e.x, e.y, Math.random() < BOX_CAPT ? DT.Box1 : DT.Gem3); dropItem(e.x + 60, e.y, DT.Coin3); V2.hs = Math.max(V2.hs, .06); FXQ.push({ k: 'elitekill', x: e.x, y: e.y }); } if (e.mini) questAdd('mini', 1); if (e.boss) questAdd('boss', 1); if (e.mini) { V2.miniKills++; itemGift(); dropItem(e.x + 90, e.y, DT.Box2); for (let i = 0; i < 2; i++) dropItem(e.x + rnd(-120, 120), e.y + rnd(-120, 120), DT.Pellet); for (let i = 0; i < 4; i++) dropItem(e.x + rnd(-160, 160), e.y + rnd(-160, 160), DT.Coin3); if (W.knife) for (let i = 0; i < 4; i++) temperGain(W.knife); V2.loot = `小首領「${e.et.n}」掉寶：寶箱 · 零件箱 ×2 · 刀片泡泡 · 金幣 · 道具 ×1 · 磨刀 +4`; V2.lootN = (V2.lootN || 0) + 1; } };
hurtPlayer = function (d, ig) { const h = P.hp; _hurtPlayer(d, ig); if (P.hp < h) { V2.hs = Math.max(V2.hs, .04); V2.hurtN++; V2.noHurtT = 0; } };
update = function (dt) {
  if (G.state === 'retreat' || G.state === 'path') return;
  if (V2.hs > 0) { V2.hs -= dt; return; }
  if (V2.slow > 0) { V2.slow -= dt; dt *= .35; }
  const was = G.state; V2.fk = 0;
  _update(dt);
  if (P && !(isFinite(P.x) && isFinite(P.y))) { P.x = isFinite(V2.okX) ? V2.okX : 0; P.y = isFinite(V2.okY) ? V2.okY : 0; P.dx = P.dy = 0; } else if (P) { V2.okX = P.x; V2.okY = P.y; } /* 座標防呆：算壞了就回到上一個正常位置，不讓整個畫面消失 */
  if (P && was === 'play') v2Tick(dt, V2.fk);
  // v2.16：倒下後有復活卡、這局還沒用滿，才問要不要復活；否則直接結算
  if (P && was === 'dying' && (G.state === 'revive' || G.state === 'result') && !G.won && !V2.home) G.state = 'revive'; /* v2.38：倒下一律先停在這裡，可以復活或存檔離開，不會被強制結算 */
  // 快掛了：金幣夠買烤火雞時放慢一下提醒（每 25 秒最多一次）
  if (P && G.state === 'play') { V2.sosCd -= dt; if (P.hp / P.maxHp < .25 && P.coins >= MENU[0].price && V2.sosCd <= 0) { V2.sosCd = 25; V2.slow = Math.max(V2.slow, 1.4); V2.sosN = (V2.sosN || 0) + 1; } }
};
function v2Tick(dt, kills) { if (P && P.maxHp % 1) P.maxHp = Math.round(P.maxHp); if (P) OC.EliteEnemyRageMoveSpeed = Math.min(350, P.move * .8); /* 沒刀的精英追人也追不上你 */
  if (V2.swapCd > 0) V2.swapCd -= dt; if (V2.team) for (let j = 0; j < V2.team.length; j++) { const t = V2.team[j]; if (j === V2.cur || t.dead) continue; t.f = Math.min(1, t.f + .012 * dt); for (let i = 0; i < 3; i++) if (t.skCd[i] > 0) t.skCd[i] -= dt; if (t.horn > 0) t.horn -= dt; } // 板凳上的英雄每秒回 1.2% 生命
  for (let i = 0; i < V2.itCd.length; i++) if (V2.itCd[i] > 0) V2.itCd[i] = Math.max(0, V2.itCd[i] - dt);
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
  const cs = COVS / COVN, rr = (W.knife ? bladeReach() : 110) / cs, cx = P.x / cs, cy = P.y / cs;
  for (let j = Math.floor(cy - rr); j <= cy + rr; j++) for (let i = Math.floor(cx - rr); i <= cx + rr; i++) {
    if ((i + .5 - cx) ** 2 + (j + .5 - cy) ** 2 > rr * rr) continue; const k = (((j % COVN) + COVN) % COVN) * COVN + (((i % COVN) + COVN) % COVN); if (!V2.cov[k]) { V2.cov[k] = 1; V2.covN++; }
  }
  evoTick(dt); heroTick(dt);
  // 喇叭：被震開的敵人
  if (P.hornCd > 0) P.hornCd -= dt; if (P.honkT > 0) P.honkT -= dt;
  for (const e of EN) if (e.pois > 0 && e.alive) { e.pois -= dt; e.poisK = (e.poisK || 0) - dt; if (e.poisK <= 0) { e.poisK = .5; hitEnemy(e, e.poisP, 201, '#7dff6a'); } }
  for (const e of EN) if (e.stun > 0) { e.stun -= dt; if (e.kT > 0) { e.x += e.kvx * dt; e.y += e.kvy * dt; e.kT -= dt; } if (e.stun <= 0) e.spd = e._spd; }
  // 撤離點
  bossTick(dt);
  if (V2.clearT > 0) { V2.clearT -= dt; if (V2.clearT <= 0) { if (V2.seg % 4 === 0) { V2.chapN++; V2.chapCoin = 300 * V2.chapN; P.coins += V2.chapCoin; } else V2.chapCoin = 0; V2.pathPend = true; if (!window.NORENDER) G.state = 'path'; questSet('stage', V2.seg); V2.mult += .5; V2.skDisc = true; V2.stageBank = Math.floor(P.coins * V2.mult); V2.stageRaw = P.coins; STORE.coins = (STORE.coins || 0) + V2.stageBank; V2.banked = (V2.banked || 0) + V2.stageBank; P.coins = 0; V2.stageKills = P.kills - (V2.kills0 || 0); V2.kills0 = P.kills; V2.stageTime = G.t - (V2.t0 || 0); V2.t0 = G.t; V2.qSp = V2.qK = V2.qE = 0; saveStore(); V2.covAll += coverage(); V2.cov.fill(0); V2.covN = 0; V2.miniDone = false; seedBubbles(18); FXQ.push({ k: 'newlawn' }); V2.stageUp = (V2.stageUp || 0) + 1; } } // 過關後直接進下一關，不再問要不要回家
}
function coverage() { return V2.covN / (COVN * COVN); }
function honk() { V2.fxT = 1.5;
  if (G.state !== 'play' || !P || P.hornCd > 0) return false;
  V2.skCur = 0; P.hornCd = (P.hornMax || HORN_CD) * skCdK(0); P.honkT = .35; V2.honks++; let n = 0; const H = V2.hero, X = skX();
  if (H.id === 'santa' || H.id === 'earl') { const tt = (H.id === 'santa' ? 3 : 2.5) * X; for (const e of EN) if (e.alive && e.vis) { n++; if (H.id === 'santa') freeze(e, tt); else if (!e.boss) { if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, tt); } e.flash = 1; } FXQ.push({ k: 'honk', n, hero: H.id }); }
  else if (H.id === 'barb') { for (let i = -3; i <= 3; i++) { const a = P.face + i * .14; V2.stars.push({ x: P.x + Math.cos(a) * 100, y: P.y + Math.sin(a) * 100, dx: Math.cos(a) * 1.3, dy: Math.sin(a) * 1.3, t: 1.2, power: (P.dmg * 8 + 80) * (1 + .3 * (V2.seg || 0)) * X, hit: new Set(), c: 1, golf: 1 }); n++; } FXQ.push({ k: 'honk', n, hero: 'barb' }); }
  else { const R = H.id === 'baby' ? 900 * (V2.perk >= 2 ? 1.5 : 1) : HORN_R * 1.2, st = (H.id === 'baby' ? 3 : 2) * X;
    for (const e of EN) { if (!e.alive) continue; const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1; if (d > R) continue; n++; skillHit(e, H.id === 'baby' ? 8 : 6, H.id === 'baby' ? '#ff9ec4' : '#ffe36a'); if (!e.alive) continue; if (e.boss) { e.flash = 1; continue; } const k = .45 + .55 * (1 - d / R); e.kvx = dx / d * 1100 * k; e.kvy = dy / d * 1100 * k; e.kT = .26; if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = st; e.flash = 1; e.sq = 1; }
    FXQ.push({ k: 'honk', n, hero: H.id, R }); }
  stripArea(H.id === 'santa' || H.id === 'earl' ? 0 : 860, .2, .08); // 技能 1：範圍內帶刀的敵人掉 20% 的刀（首領 8%）
  V2.hornHit += n; AU.S.honk(); return true;
}
function retreatChoose(home) { // 披薩外送員：回家或繼續割
  if (G.state !== 'retreat') return;
  if (home) { G.state = 'saveexit'; } /* v2.38：回家＝存檔離開，不結算 */ else { V2.mult += .5; V2.altarT = 12; G.state = 'play'; P.inv = Math.max(P.inv, 1.5); }
}
function v2Result() { // 星級、倍率、好笑統計
  const cov = (V2.covAll || 0) + coverage(), passed = V2.home, died = !passed, covCoin = Math.round(cov * 100) * COV_COIN;
  const star = (V2.seg >= STAR_STAGE[0]) + (V2.seg >= STAR_STAGE[1]) + (V2.seg >= STAR_STAGE[2]);
  const mult = V2.mult; // 拿到的都算數，倒下不扣
  const acres = cov * 3.7, fields = acres / 1.32; // 一塊草坪約 3.7 英畝；一個美式足球場（含達陣區）約 1.32 英畝
  const fun = [
    `今晚割了 ${acres.toFixed(2)} 英畝，約 ${fields.toFixed(2)} 個美式足球場。`,
    V2.honks ? `按了 ${V2.honks} 次喇叭，嚇到 ${V2.hornHit} 株雜草。鄰居已經搬走了。` : '整晚沒按喇叭。這歸園藝部管。',
    `最高稱讚：${V2.maxTier ? TIERS[V2.maxTier - 1][1] : '沒有，漢克很安靜'} 最長連割 ${V2.maxStreak} 株。HOA 罰單：${V2.hurtN > 20 ? '草太長，1 張' : '0 張。德爾加多女士很失望'}。`,
    `最久 ${Math.floor(V2.bestNoHurt)} 秒沒被碰到。${V2.bestNoHurt >= 60 ? '漢克說這叫專業。' : '漢克說他只是在暖身。'}`,
    `割掉 ${P.kills} 株外星雜草，夠堆滿 ${Math.max(1, Math.round(P.kills / 120))} 個垃圾桶。`,
  ];
  return { cov, star, mult, died, passed, fun, covCoin, stage: V2.seg };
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
const BLADE_TIER = [ // [名字, 殘影色, HUD 色, 這一階新增的能力]（能力累加，數字是初值）
  ['鐵刃', null, '#aab4c4', ''],
  ['藍鋼刃', [.15, .5, 1.8], '#4a86ff', '武士刀：轉速 +25%'],
  ['紫晶刃', [1, .3, 1.8], '#b77bff', '水晶：命中 20% 機率碎裂爆炸'],
  ['烈焰刃', [2, .5, .05], '#ff7a1a', '火舌：在地上留下火焰，點燃雜草'],
  ['黃金刃', [1.9, 1.3, .1], '#ffd24a', '金斧：打倒的雜草 15% 噴金幣'],
  ['星條刃', [1.9, .2, .3], '#ff5468', '每 1.2 秒射出 3 顆星星彈'],
  ['鋸齒獵刃', [1.3, 1.4, 1.6], '#b8c4d6', '傷害 +8%，耐久更高'],
  ['彎月刃', [.6, 1, 2], '#8fb8ff', '傷害 +16%，耐久更高'],
  ['三叉戟刃', [.4, 1.6, 2], '#7ee3ff', '傷害 +24%，耐久更高'],
  ['龍牙刃', [2, .3, .2], '#ff4a3a', '傷害 +32%，耐久更高'],
  ['鳳羽刃', [2, .9, .2], '#ff9a2a', '傷害 +40%，耐久更高'],
  ['隕鐵巨刃', [2, .6, .1], '#ff6a1a', '傷害 +48%，耐久更高'],
  ['寒冥刃', [.4, 1.2, 2.2], '#7ec8ff', '傷害 +56%，耐久更高'],
  ['雷神錘刃', [1.9, 1.7, .3], '#ffe14d', '傷害 +64%，耐久更高'],
  ['毒蠍尾刃', [.5, 1.9, .4], '#7dff6a', '傷害 +72%，耐久更高'],
  ['星河刃', [1, .5, 2], '#b77bff', '傷害 +80%，耐久更高'],
  ['黑曜魔刃', [1.3, .4, 1.9], '#c78bff', '傷害 +88%，耐久更高'],
  ['黃金鷹刃', [1.9, 1.4, .2], '#ffd24a', '傷害 +96%，耐久更高'],
  ['天使聖刃', [1.6, 1.7, 2], '#fff3c0', '傷害 +104%，耐久更高'],
  ['自由之刃', [.9, 1.8, 2.3], '#ffffff', '激光劍：傷害 +112%，刀長 +25%，刀尖之間通電'],
];
const BT_MAX = 19; /* v2.38：20 種刀。前 10 種跟英雄等級（每 3 級換一種），後 10 種只能鍛造升階或花金幣 */
function tierDmgK(T) { return 1 + .08 * Math.max(0, T - 5); }
/* v2.38：刀的種類 = 5 系 × 4 級 = 20 種。火 克 冰、冰 克 雷、雷 克 毒、毒 克 鋼、鋼 克 火。
   克制方對砍時一下磨掉對方 2 點耐久（被克的一方只磨 1 點）。全身 24 片刀是同一種；撿到別系的刀會問要不要整組換。 */
const BFAM = [
  { n: '火系', c: '#ff7a2a', t: [2, .75, .2], g: ['火星刀', '烈焰刀', '熔岩刀', '煉獄刀'], d: '命中追加傷害，3 級起會爆炸' },
  { n: '冰系', c: '#7ee3ff', t: [.5, 1.5, 2.1], g: ['霜刃', '冰霜刀', '寒冰刀', '絕對零度'], d: '命中把敵人凍住' },
  { n: '雷系', c: '#ffe14d', t: [1.9, 1.7, .3], g: ['電光刀', '雷電刀', '雷霆刀', '天雷刀'], d: '命中跳電打附近的敵人' },
  { n: '毒系', c: '#7dff6a', t: [.5, 1.9, .4], g: ['毒刺刀', '毒液刀', '劇毒刀', '瘟疫刀'], d: '命中讓敵人中毒，持續扣血' },
  { n: '鋼系', c: '#c9d3e6', t: null, g: ['鋼刀', '荊棘刀', '重鋼刀', '金剛刀'], d: '命中把敵人彈開，刀更耐打' },
];
function btName(f, g) { return BFAM[f].g[g - 1]; }
function btBeats(a, b) { return (a + 1) % 5 === b; } // a 克 b
const STEEL = { f: 4, g: 1 };
/* v2.38：火冰雷毒改成「附魔」。撿到附魔道具，刀片 30 秒內帶該系的效果與克制；沒附魔時就是一般的鋼刀（刀階照升級） */
function myBt() { return V2.ench && V2.ench.t > 0 ? V2.ench : STEEL; }
function enchFam() { const B = V2.boss && V2.boss.BD; if (B && B.fam !== undefined && Math.random() < .7) return (B.fam + 4) % 5 === 4 ? Math.floor(Math.random() * 4) : (B.fam + 4) % 5; return Math.floor(Math.random() * 4); }
function dropEnch(x, y) { const n = PK.length; dropItem(x, y, DT.Coin1); if (PK.length > n) PK[PK.length - 1].ench = { f: enchFam(), g: stageGrade(V2.seg || 0) }; }
function enchTick(dt) { if (V2.ench && V2.ench.t > 0) { V2.ench.t -= dt; if (V2.ench.t <= 0) { V2.ench = null; ftxt(P.x, P.y + 240, '附魔結束', '#9fb6ff'); } } }
function stageGrade(s) { return Math.max(1, Math.min(4, 1 + Math.floor((s || 0) / 3))); }
function randBt() { const s = V2.seg || 0, g = Math.min(4, stageGrade(s) + (Math.random() < .15 ? 1 : 0)); return { f: Math.floor(Math.random() * 5), g }; }
// 每一階的強度：耐久（能擋幾次精英的刀才碎）、外圈齒輪數、機率大招 [名字, 說明, 每次命中的觸發機率]（初值）
const BLADE_X = [
  { dur: 1, gear: 0, ult: null },
  { dur: 2, gear: 2, ult: ['居合斬', '一圈刀光向外掃開', .05] },
  { dur: 2, gear: 3, ult: ['水晶雨', '九顆水晶從天上砸下來', .05] },
  { dur: 3, gear: 3, ult: ['噴火', '一道大火柱跟著刀轉一圈半', .06] },
  { dur: 3, gear: 4, ult: ['金幣爆發', '金色衝擊波，打倒的全部掉金幣', .05] },
  { dur: 4, gear: 5, ult: ['煙火齊射', '十六顆星星彈射向四面八方', .05] },
  { dur: 4, gear: 6, u: 1, k: 1.3, ult: ['鋸齒風暴', '一圈鋸齒刀光向外掃開', .05] },
  { dur: 5, gear: 6, u: 2, k: 1.4, ult: ['月光雨', '月光碎片從天上砸下來', .05] },
  { dur: 5, gear: 6, u: 3, k: 1.5, ult: ['海神之怒', '一道水柱跟著刀轉一圈半', .05] },
  { dur: 6, gear: 7, u: 4, k: 1.6, ult: ['龍息', '紅色衝擊波，打倒的全部掉金幣', .05] },
  { dur: 6, gear: 7, u: 5, k: 1.7, ult: ['鳳凰火雨', '火羽射向四面八方', .05] },
  { dur: 7, gear: 7, u: 1, k: 1.9, ult: ['隕石衝擊', '一圈熔岩衝擊波向外掃開', .05] },
  { dur: 7, gear: 8, u: 2, k: 2, ult: ['冥冰雨', '冰錐從天上砸下來', .05] },
  { dur: 8, gear: 8, u: 6, k: 1.3, ult: ['雷神之錘', '落雷劈向畫面上的雜草', .045] },
  { dur: 8, gear: 8, u: 3, k: 2.2, ult: ['毒霧旋風', '毒霧跟著刀轉一圈半', .05] },
  { dur: 9, gear: 9, u: 5, k: 2.3, ult: ['星河齊射', '星星彈射向四面八方', .05] },
  { dur: 9, gear: 9, u: 1, k: 2.5, ult: ['魔刃斬', '一圈黑紫刀光向外掃開', .05] },
  { dur: 10, gear: 10, u: 4, k: 2.6, ult: ['金鷹俯衝', '金色衝擊波，打倒的全部掉金幣', .05] },
  { dur: 10, gear: 10, u: 6, k: 1.6, ult: ['聖光審判', '聖光落雷劈向畫面上的雜草', .045] },
  { dur: 12, gear: 12, u: 6, k: 2, ult: ['自由審判', '六道落雷劈向畫面上的雜草', .04] },
];
const ULT_CD = 7, KILLS_PER_PICK = 150;
function bladeLen() { return OCOL.knife.len * Math.min(1.9, (V2.stormT > 0 ? 1.35 : 1) * (bladeTier() >= BT_MAX ? 1.25 : 1) * (V2.deck || 1)); }
function gearR() { return bladeLen() + 100; }
function bladeReach() { return 1.3 * (BLADE_X[bladeTier()].gear ? gearR() + 70 : bladeLen()); } // 割草半徑：有齒輪時算到齒輪外緣
function temperGain(K) { V2.pickN = (V2.pickN || 0) + 1; if (V2.temper < 10 && V2.pickN >= temperNeed()) { V2.pickN = 0; const t0 = bladeTier(); V2.temper++; for (const k of K.arr) k.power *= (1 + .1 * V2.temper) / (1 + .1 * (V2.temper - 1)); FXQ.push({ k: 'temper', lv: V2.temper, up: bladeTier() > t0 }); } }
// v2.20：過關後的刀片鍛造（這一局有效）。每鍛一次刀階進度 +1 格，價格越鍛越貴；也可以花金幣補刀
function forgeCost() { return Math.round(1500 * Math.pow(1.6, V2.forgeN || 0) / 50) * 50; }
function forgeOk() { return !!(W.knife && V2.temper < 10 && V2.forgeAt !== V2.seg); } /* 每關只能鍛 1 次、補 1 次刀，數值才不會失控 */
function refillOk() { return !!(W.knife && V2.refillAt !== V2.seg); }
function forge() { if (!forgeOk() || (STORE.coins || 0) < forgeCost()) return false; STORE.coins -= forgeCost(); V2.forgeN = (V2.forgeN || 0) + 1; V2.forgeAt = V2.seg; const t0 = bladeTier(); V2.temper++; for (const k of W.knife.arr) k.power *= (1 + .1 * V2.temper) / (1 + .1 * (V2.temper - 1)); FXQ.push({ k: 'temper', lv: V2.temper, up: bladeTier() > t0 }); saveStore(); return true; }
function refillCost() { return Math.round(800 * Math.pow(1.5, V2.refillN || 0) / 50) * 50; }
function refill() { if (!refillOk() || (STORE.coins || 0) < refillCost()) return false; STORE.coins -= refillCost(); V2.refillN = (V2.refillN || 0) + 1; V2.refillAt = V2.seg; V2.bank = Math.min(bladeCap() - VIS_BLADES, (V2.bank || 0) + 12); saveStore(); return true; }
function temperNeed() { return 12 * (V2.temper + 1); } // 第 n 級要撿 12n 把（初值）
function tierCap() { return Math.min(BLADE_TIER.length - 1, 1 + Math.floor((V2.seg || 0) / 3)); } // 刀的階級上限跟著關卡走：每 3 關開放一階
function tierOfLv(l) { return Math.min(BLADE_TIER.length - 1, Math.floor((l - 1) / 3)); } /* v2.38：刀階只跟英雄等級走：1～4 鐵刃、5～8 藍鋼刃 … 25 級起自由之刃。鍛造只加傷害 */
/* v2.38：前 4 階（鐵刃～烈焰刃）跟著英雄等級免費升；也可以花金幣提早升。黃金刃、星條刃、自由之刃只能用金幣買（金幣可以用內購換） */
const BT_FREE = 9, BT_PRICE = [0, 3000, 6000, 10000, 16000, 25000, 38000, 55000, 80000, 110000, 160000, 220000, 300000, 400000, 520000, 680000, 880000, 1150000, 1500000, 2000000];
function btOwned() { return Math.max(0, Math.min(BLADE_TIER.length - 1, STORE.btier || 0)); }
function permTier() { return Math.max(Math.min(BT_FREE, tierOfLv(heroLv())), btOwned()); }
/* v2.38：局內三選一選到「割草刀片」，每升 1 級刀階 +1（這一局有效，最多 +4），刀片上限也 +30 */
function runTierBonus() { return W.knife ? Math.max(0, Math.min(4, skillLv(201) - 1)) : 0; }
function baseTier() { return Math.min(BT_MAX, permTier() + runTierBonus()); }
function btBuyNext() { const t = baseTier() + 1; if (t >= BLADE_TIER.length || (STORE.coins || 0) < BT_PRICE[t]) return false; STORE.coins -= BT_PRICE[t]; STORE.btier = t; saveStore(); return true; } // v2.31：永久鍛造每 3 級起始刀階 +1；每 6 級刀階上限 +1
function bladeTier() { const b = baseTier(); return V2.tempT > 0 ? Math.max(b, V2.tempTier) : b; } // 撿到限時好刀時暫時高一兩階
function bladeSetup(K) {
  K._v2 = true; const mk0 = K.mk, pick0 = K.pickUp;
  K.mk = function () { const k = mk0.call(this); k.power *= (1 + .1 * V2.temper) * (1 + .05 * mowLv('edge')) * (1 + .06 * mowRaw('forge')); return k; };
  K.pickUp = function () { const gain = V2.nextGain || 1; V2.nextGain = 0; if ((V2.bank || 0) >= bladeCap() - VIS_BLADES) V2.capHit = 1; /* v2.38：局內不提示，結算時再提醒升級英雄 */ if (this.arr.length >= VIS_BLADES) { V2.bank = Math.min(bladeCap() - VIS_BLADES, (V2.bank || 0) + gain); V2.picked++; FXQ.push({ k: 'pickblade' }); temperGain(this); return; } V2.bank = Math.min(bladeCap() - VIS_BLADES, (V2.bank || 0) + gain - 1); const n = this.arr.length; pick0.call(this); V2.picked++; if (this.arr.length > n) { const k = this.arr[this.arr.length - 1]; V2.nextEl = 0;}
    temperGain(this); };
  const rm0 = K.remove; // 耐久：高階刀能擋好幾次精英的刀才碎；屬性刀多擋 1 次
  /* v2.38：對砍磨滿耐久時直接斷一片（不再經過舊的第二層耐久）：有備用就用備用頂上，刀圈不變；沒備用就少一片 */
K.breakOne = function (k) { if (V2.bank > 0) { V2.bank--; k.used = 0; k.flash = .3; FXQ.push({ k: 'block', a: k.a }); return; } rm0.call(this, k); };
K.remove = function (k) { const d = BLADE_X[bladeTier()].dur; k.used = (k.used || 0) + 1; if (k.used < d) { V2.blocks++; k.flash = .25; FXQ.push({ k: 'block', a: k.a }); return; } if (V2.bank > 0) { V2.bank--; k.used = 0; k.flash = .25; return; } rm0.call(this, k); };
  K.tick = function (dt) { // 同原版 KNIFE.tick，只在命中後加上屬性效果
    const T = bladeTier();
    for (const k of this.arr) k.a -= dt * (V2.stormT > 0 ? 2.5 : 1) * OG.RotatingKnife_base_rotateSpeed * (T >= 1 ? 1.25 : 1) * (V2.hero.id === 'baby' ? 1.4 : 1);
    if (this.arr.length < 6) { this.rt2 = (this.rt2 || 0) + dt; if (this.rt2 > 1) { this.rt2 = 0; this.add(); } }
    if (this.arr.length < this.count) { this.rt += dt; if (this.rt > this.cd) { this.rt = 0; this.add(); } }
    const L = bladeLen(), hw = OCOL.knife.w / 2, near = []; query(P.x, P.y, L, e => { near.push(e); });
    for (const k of this.arr) {
      const a = k.a * Math.PI / 180, cx = Math.cos(a), cy = Math.sin(a), now = new Set();
      for (const e of near) {
        if (!e.alive) continue;
        const rx = e.x - P.x, ry = e.y - P.y, along = rx * cx + ry * cy, perp = Math.abs(-rx * cy + ry * cx);
        if (along > -e.r && along < L + e.r && perp < e.r + hw) { now.add(e.uid); if (!k.inside.has(e.uid)) { const BT = myBt(); hitEnemy(e, k.power * bankMul() * tierDmgK(bladeTier()), 201, BT.f < 4 ? BFAM[BT.f].c : undefined);
          const open = !(e.elite && e.kn.length);
          if (open && V2.hero.id === 'santa' && e.alive && Math.random() < .25) freeze(e, .6);
          if (T >= 1 && V2.ultCd <= 0 && Math.random() < BLADE_X[T].ult[2]) castUlt(T, k.power);
          if (open && T >= 2 && Math.random() < .2) { FXQ.push({ k: 'shard', x: e.x, y: e.y }); for (const q of near) if (q.alive && q !== e && (q.x - e.x) ** 2 + (q.y - e.y) ** 2 < 190 * 190) hitEnemy(q, k.power * .4, 201, '#c78bff'); }
          if (open && T >= 3 && e.alive) { if (!e.burn) V2.burning.push(e); e.burn = 3; e.burnT = .35; e.burnP = k.power * .15; }
          if (open && T >= 4 && !e.alive && Math.random() < .15) { dropItem(e.x, e.y, DT.Coin1); FXQ.push({ k: 'goldkill', x: e.x, y: e.y }); }
          if (e.alive && !e.boss && !(e.elite && e.kn.length)) { const g = BT.g;
            if (BT.f === 0) { hitEnemy(e, k.power * (.15 + .15 * g), 201, '#ff7a2a'); if (g >= 3 && Math.random() < .08 * (g - 1)) { const x0 = e.x, y0 = e.y; FXQ.push({ k: 'eskill', x: x0, y: y0, c: [2, 1.1, .3] }); query(x0, y0, 150 + 20 * g, o => { if (o.alive && !o.boss) hitEnemy(o, k.power * .5, 201, '#ffb347'); }); } }
            else if (BT.f === 1) { if (Math.random() < .3 + .1 * g) { if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, .25 + .15 * g); e.frz = .25 + .15 * g; } }
            else if (BT.f === 2) { let n = 0; query(e.x, e.y, 360 + 40 * g, o => { if (n < g && o !== e && o.alive && !o.boss) { n++; hitEnemy(o, k.power * (.25 + .05 * g), 201, '#ffe14d'); FXQ.push({ k: 'spark', x: o.x, y: o.y }); } }); }
            else if (BT.f === 3) { e.pois = 1.5 + g; e.poisP = k.power * (.06 + .03 * g); }
            else { const d = Math.hypot(rx, ry) || 1, kv = 500 + 150 * g; if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, .2); e.kvx = rx / d * kv; e.kvy = ry / d * kv; e.kT = .2; }
          } } }
      }
      k.inside = now;
    }
  };
}
function evoTick(dt) {
  if (W.knife && !W.knife._v2) bladeSetup(W.knife);
  // 烈焰刃：燃燒
  for (let i = V2.burning.length - 1; i >= 0; i--) { const e = V2.burning[i]; if (!e.alive || e.burn <= 0) { e.burn = 0; V2.burning.splice(i, 1); continue; } e.burnT -= dt; if (e.burnT <= 0) { e.burnT = .35; e.burn--; hitEnemy(e, e.burnP, 201, '#ff8a3c'); } }
  // 烈焰刃：刀尖掃過的地方留下火焰，站在火裡的雜草會被點燃
  if (W.knife && bladeTier() >= 3 && W.knife.arr.length) { V2.fireT -= dt; if (V2.fireT <= 0) { V2.fireT = .18; const k = pick(W.knife.arr), a = k.a * Math.PI / 180, rr = 200 + Math.random() * 170; V2.fires.push({ x: P.x + Math.cos(a) * rr, y: P.y + Math.sin(a) * rr, t: 2.6, tk: 0, p: k.power * .15 }); if (V2.fires.length > 40) V2.fires.shift(); } }
  for (let i = V2.fires.length - 1; i >= 0; i--) { const f = V2.fires[i]; f.t -= dt; f.tk -= dt; if (f.tk <= 0) { f.tk = .5; query(f.x, f.y, 110, e => { if (e.alive && !e.boss && !(e.elite && e.kn.length) && (e.x - f.x) ** 2 + (e.y - f.y) ** 2 < (100 + e.r) ** 2) { if (!e.burn) V2.burning.push(e); e.burn = 3; e.burnT = .1; e.burnP = f.p; } }); } if (f.t <= 0) V2.fires.splice(i, 1); }
  // 外圈齒輪：繞著刀尖外側公轉，碰到就鋸（每隻雜草 0.3 秒最多被鋸一次），不會被精英的刀打掉
  { const K = W.knife, n = K && K.arr.length ? BLADE_X[bladeTier()].gear : 0; V2.gearA += dt * 110; V2.gearN = n; if (n) { const R = gearR(), pw = K.arr[0].power * .35; for (let i = 0; i < n; i++) { const a = (V2.gearA + i * 360 / n) * Math.PI / 180, gx = P.x + Math.cos(a) * R, gy = P.y + Math.sin(a) * R; query(gx, gy, 90, e => { if (e.alive && (e.gcd || 0) < G.t && (e.x - gx) ** 2 + (e.y - gy) ** 2 < (75 + e.r) ** 2) { e.gcd = G.t + .3; hitEnemy(e, pw, 201, '#dfe8f5'); } }); } } }
  // 機率大招
  V2.ultCd -= dt;
  for (let i = V2.waves.length - 1; i >= 0; i--) { const w = V2.waves[i]; w.r += 1500 * dt; query(P.x, P.y, w.r + 100, e => { if (!e.alive || w.hit.has(e.uid)) return; const d = Math.hypot(e.x - w.x, e.y - w.y); if (Math.abs(d - w.r) < 90 + e.r) { w.hit.add(e.uid); hitEnemy(e, w.p, 201, w.coin ? '#ffd24a' : '#bfe0ff'); if (w.coin && !e.alive) dropItem(e.x, e.y, DT.Coin1); } }); if (w.r > w.max) V2.waves.splice(i, 1); }
  for (let i = V2.rain.length - 1; i >= 0; i--) { const c = V2.rain[i]; c.t -= dt; if (c.t <= 0) { FXQ.push({ k: 'shard', x: c.x, y: c.y, big: 1 }); for (const e of EN) if (e.alive && (e.x - c.x) ** 2 + (e.y - c.y) ** 2 < (190 + e.r) ** 2) hitEnemy(e, c.p, 201, '#c78bff'); V2.rain.splice(i, 1); } }
  if (V2.breath) { const b = V2.breath; b.t -= dt; b.a -= dt * 340; b.tk -= dt; if (b.tk <= 0) { b.tk = .1; const ba = b.a * Math.PI / 180, bx = Math.cos(ba), by = Math.sin(ba);
      for (const e of EN) { if (!e.alive) continue; const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1; if (d > 860 + e.r) continue; if ((dx * bx + dy * by) / d < .78) continue; hitEnemy(e, b.p, 201, '#ff8a3c'); if (e.alive && !e.boss && !(e.elite && e.kn.length)) { if (!e.burn) V2.burning.push(e); e.burn = 3; e.burnT = .35; e.burnP = b.p * .5; } }
      const rr = 300 + Math.random() * 500; V2.fires.push({ x: P.x + bx * rr, y: P.y + by * rr, t: 2.2, tk: 0, p: b.p * .4 }); if (V2.fires.length > 60) V2.fires.shift(); }
    if (b.t <= 0) V2.breath = null; }
  // 自由之刃：相鄰刀尖之間通電，碰到電弧的雜草受傷
  if (W.knife && bladeTier() >= BT_MAX && W.knife.arr.length > 1) { V2.arcT -= dt; if (V2.arcT <= 0) { V2.arcT = .3; const A = W.knife.arr, R = bladeLen(); query(P.x, P.y, R + 60, e => { if (!e.alive) return; const d = Math.hypot(e.x - P.x, e.y - P.y); if (Math.abs(d - R) < 70 + e.r) hitEnemy(e, A[0].power * .35, 201, '#bfe9ff'); }); } }
  // 星條刃：星星彈
  if (W.knife && bladeTier() >= 5 && W.knife.arr.length) { V2.starT -= dt; if (V2.starT <= 0) { V2.starT = 1.2; for (let n = 0; n < 3; n++) { const k = pick(W.knife.arr), a = k.a * Math.PI / 180; V2.stars.push({ x: P.x + Math.cos(a) * 375, y: P.y + Math.sin(a) * 375, dx: Math.cos(a), dy: Math.sin(a), t: .9, power: k.power * .8, hit: new Set(), c: n }); } AU.S.whistle(); } }
  for (let i = V2.stars.length - 1; i >= 0; i--) { const s = V2.stars[i]; s.x += s.dx * (s.v || 1100) * dt; s.y += s.dy * (s.v || 1100) * dt; s.t -= dt; if (!s.fx) query(s.x, s.y, s.R ? s.R + 10 : 70, e => { if (e.alive && !s.hit.has(e.uid) && (e.x - s.x) ** 2 + (e.y - s.y) ** 2 < ((s.R || 60) + e.r) ** 2) { s.hit.add(e.uid); if (s.sk) { V2.skCur = s.cur; skillHit(e, s.sk, s.col); if (e.alive && s.frz) freeze(e, s.frz); if (e.alive && s.strip) stripBlades(e, (e.boss ? .4 : 1) * s.strip); } else hitEnemy(e, s.power, 201, '#ff5468'); } }); if (s.t <= 0) V2.stars.splice(i, 1); }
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

// ---------- v2.2：關卡制。每一關：在場上割草撿東西升級 → 走進首領祭壇開打 → 打不過可以撤退再來 → 打倒就過關 ----------
const BOSS = [ // sk：會用的招式，輪流放。數字是初值
  { n: '地精工頭', fam: 4, bk: 1.0, ty: 1, prefab: 6, tint: [1.5, .5, .4], hp: 14000, dmg: 12, spd: 170, sc: 2.6, mesh: 'b0', b: 'rust', sig: 'quake', tr: 'shock',  sk: ['charge', 'throw', 'mines'] },
  { n: '毒菇婆婆', fam: 3, bk: 1.1, ty: 2, prefab: 2, tint: [.7, 1.5, .6], hp: 20000, dmg: 12, spd: 150, sc: 2.6, mesh: 'b1', b: 'venom', sig: 'garden', tr: 'trail',  sk: ['seeds', 'venom', 'ring'] },
  { n: '荊棘將軍', fam: 4, bk: 1.15, ty: 0, prefab: 7, tint: [1.2, .5, 1.5], hp: 26000, dmg: 16, spd: 190, sc: 2.8, mesh: 'b2', b: 'thorn', sig: 'cage', tr: 'thorns',  sk: ['whirl', 'fan', 'dash'] },
  { n: '巨藤', fam: 3, bk: 0.95, ty: 1, prefab: 1, tint: [.5, 1.4, .4], hp: 32000, dmg: 16, spd: 150, sc: 2.4, mesh: 'b3', b: 'thorn', sig: 'root', tr: 'regen',  sk: ['slam', 'pull', 'summon'] },
  { n: '吐籽怪', fam: 0, bk: 0.85, ty: 2, prefab: 12, tint: [1.5, 1.2, .4], hp: 36000, dmg: 14, spd: 200, sc: 2.6, mesh: 'b4', b: 'ember', sig: 'gatling', tr: 'spit',  sk: ['spiral', 'ring2', 'beam'] },
  { n: '石像地精', fam: 1, bk: 1.05, ty: 1, prefab: 11, tint: [.8, .8, .9], hp: 44000, dmg: 20, spd: 160, sc: 2.8, mesh: 'b5', b: 'bone', sig: 'stone', tr: 'heavy',  sk: ['rain', 'frost', 'slam'] },
  { n: '蒲公英隊長', fam: 2, bk: 0.95, ty: 2, prefab: 2, tint: [1.7, 1.5, .5], hp: 50000, dmg: 20, spd: 210, sc: 2.6, mesh: 'b6', b: 'ice', sig: 'drift', tr: 'gust',  sk: ['tele', 'whirl', 'ring2'] },
  { n: '葛藤女皇', fam: 3, bk: 1.1, ty: 0, prefab: 5, tint: [1.3, .4, 1.6], hp: 64000, dmg: 24, spd: 200, sc: 2.8, mesh: 'b7', b: 'obs', sig: 'crown', tr: 'royal',  sk: ['charge', 'seeds', 'spiral', 'slam', 'whirl', 'rain', 'beam', 'pull', 'throw'] },
  // v2.38：第 9～20 關各一隻新首領（12 隻），每隻自己的模型、3 招、招牌技、特性。新模型 b8～b19 由美術補上；還沒到之前先用 alt 的模型換色頂著
  { n: '熔岩工頭', fam: 0, bk: 1.0, ty: 1, prefab: 6, tint: [2.1, .6, .25], hp: 14000, dmg: 12, spd: 175, sc: 2.7, mesh: 'b8', alt: 'b0', b: 'ember', sig: 'meteor', tr: 'burn', sk: ['slam', 'fan', 'rain'] },
  { n: '冰晶女巫', fam: 1, bk: 0.85, ty: 2, prefab: 2, tint: [.6, 1.3, 2.2], hp: 20000, dmg: 12, spd: 165, sc: 2.6, mesh: 'b9', alt: 'b1', b: 'ice', sig: 'blizzard', tr: 'chill', sk: ['frost', 'spiral', 'tele'] },
  { n: '鐵刺騎士', fam: 4, bk: 1.2, ty: 0, prefab: 7, tint: [.75, .8, .95], hp: 26000, dmg: 16, spd: 205, sc: 2.7, mesh: 'b10', alt: 'b2', b: 'obs', sig: 'wall', tr: 'regrow', sk: ['charge', 'dash', 'throw'] },
  { n: '食人花王', fam: 3, bk: 1.05, ty: 1, prefab: 1, tint: [1.9, .45, .8], hp: 32000, dmg: 16, spd: 150, sc: 2.6, mesh: 'b11', alt: 'b3', b: 'venom', sig: 'vortex', tr: 'leech', sk: ['pull', 'venom', 'seeds'] },
  { n: '雷電南瓜', fam: 2, bk: 0.92, ty: 2, prefab: 12, tint: [2, 1.6, .3], hp: 36000, dmg: 14, spd: 215, sc: 2.6, mesh: 'b12', alt: 'b4', b: 'ice', sig: 'nova', tr: 'static', sk: ['beam', 'ring', 'mines'] },
  { n: '巨石魔像', fam: 1, bk: 1.12, ty: 1, prefab: 11, tint: [.55, .5, .45], hp: 44000, dmg: 20, spd: 140, sc: 2.7, mesh: 'b13', alt: 'b5', b: 'bone', sig: 'quakering', tr: 'stomp', sk: ['slam', 'charge', 'summon'] },
  { n: '蜂后', fam: 2, bk: 0.82, ty: 2, prefab: 2, tint: [1.9, 1.5, .25], hp: 50000, dmg: 20, spd: 225, sc: 2.5, mesh: 'b14', alt: 'b6', b: 'venom', sig: 'swarm', tr: 'haste', sk: ['fan', 'dash', 'ring2'] },
  { n: '暗影女皇', fam: 1, bk: 0.85, ty: 0, prefab: 5, tint: [.5, .3, 1], hp: 64000, dmg: 24, spd: 210, sc: 2.7, mesh: 'b15', alt: 'b7', b: 'obs', sig: 'snipe', tr: 'blink', sk: ['tele', 'whirl', 'throw'] },
  { n: '機械割草魔', fam: 4, bk: 1.06, ty: 0, prefab: 6, tint: [.9, 1, 1.15], hp: 14000, dmg: 12, spd: 190, sc: 2.7, mesh: 'b16', alt: 'b0', b: 'obs', sig: 'rainbow', tr: 'volley', sk: ['whirl', 'spiral', 'mines'] },
  { n: '腐沼巨蛙', fam: 3, bk: 1.0, ty: 1, prefab: 12, tint: [.5, 1.4, .5], hp: 20000, dmg: 12, spd: 160, sc: 2.6, mesh: 'b17', alt: 'b4', b: 'venom', sig: 'bombs', tr: 'magnet', sk: ['pull', 'slam', 'venom'] },
  { n: '星條巨像', fam: 0, bk: 1.1, ty: 2, prefab: 11, tint: [1.9, .5, .55], hp: 26000, dmg: 16, spd: 185, sc: 2.8, mesh: 'b18', alt: 'b5', b: 'venom', sig: 'clone', tr: 'fury', sk: ['beam', 'rain', 'ring2'] },
  { n: '外星母艦', fam: 2, bk: 1.17, ty: 0, prefab: 5, tint: [.4, 1.8, 1.9], hp: 32000, dmg: 16, spd: 200, sc: 2.3, mesh: 'b19', alt: 'b7', b: 'obs', sig: 'mothership', tr: 'shieldx', sk: ['spiral', 'beam', 'summon', 'tele'] },
];
const ARENA_R = 1700, MAX_BLADES = 500, VIS_BLADES = 24; OG.RotatingKnife_PlayerMaxKnifeCount = VIS_BLADES;
/* v2.38：能帶幾片刀看英雄等級：60＋15×(等級−1)，1 級 60、10 級 195、20 級 345、30 級 500 */
function bladeCapOf(lv) { return Math.min(MAX_BLADES, 60 + 15 * (lv - 1)); }
/* v2.38：只有一個等級。局內從英雄等級開始往上升，結束後回到英雄等級 */
function curLv() { return heroLv(); }
/* v2.38：只有一個等級＝英雄等級，會一直留著。局內撿經驗也會升英雄等級；每升 1 級所需經驗 6000＋2500×(等級−1)。
   不能超過「最佳關卡」允許的等級（3＋1.5×關卡數，最多 30），不會一下子升得比關卡快；經驗書不受這個限制。
   三選一（強化）照舊按局內經驗跳，跟等級分開。 */
function hxNeed(l) { return 6000 + 2500 * (l - 1); }
function heroLvCap() { return Math.min(30, 3 + Math.floor(1.5 * ((STORE.best || 0) + 1))); }
function heroXp(id) { return ((STORE.hx || {})[id || (V2.hero || hero()).id]) || 0; }
function heroGainXp(v) { if (!V2.hero || !P || window.NORENDER) return; const id = V2.hero.id, k = 'h_' + id, hx = STORE.hx || (STORE.hx = {}); let raw = mowRaw(k); if (raw >= 29) return; hx[id] = (hx[id] || 0) + v; let up = 0;
  while (raw < 29 && raw + 1 < heroLvCap() && hx[id] >= hxNeed(raw + 1)) { hx[id] -= hxNeed(raw + 1); raw++; up++; } if (raw + 1 >= heroLvCap()) hx[id] = Math.min(hx[id], hxNeed(raw + 1) - 1);
  if (up) { const c0 = bladeCap(), t0 = baseTier(); STORE.mow = Object.assign({}, STORE.mow || {}, { [k]: raw }); rebase(); V2.hlvQ = (V2.hlvQ || 0) + up; V2.hlvCap = [V2.hlvCap ? V2.hlvCap[0] : c0, bladeCap()]; if (baseTier() > t0) { V2.hlvTier = baseTier(); FXQ.push({ k: 'tierup', t: baseTier() }); } FXQ.push({ k: 'perk' }); saveStore(); if (G.state === 'play') G.state = 'herolv'; } }
/* 英雄升級：暫停，讓你挑一個英雄技能 +1 級（免費），同時告訴你刀片上限加了多少 */
function heroLvPick(slot) { if (G.state !== 'herolv') return false; const H = V2.hero, k = skKey(slot, H), l = mowRaw(k); if (l < SK_MAX) STORE.mow = Object.assign({}, STORE.mow || {}, { [k]: l + 1 }); V2.hlvQ = Math.max(0, (V2.hlvQ || 1) - 1); if (!V2.hlvQ) { V2.hlvCap = null; V2.hlvTier = 0; G.state = 'play'; } else G.state = 'herolv2'; saveStore(); return true; }
const _addExp0 = addExp; addExp = function (v) { _addExp0(v); heroGainXp(v * (P.expBonus || 1)); };
function bladeCap() { return Math.min(MAX_BLADES, bladeCapOf(curLv()) + 30 * runTierBonus()); } /* v2.38：局內每升 1 級上限也 +15，跟英雄等級一樣 */
function bladeFull() { return !!W.knife && bladeTotal() >= bladeCap(); }
function bladeTotal() { return W.knife ? Math.min(bladeCap(), W.knife.arr.length + (V2.bank || 0)) : 0; }
function bankMul() { return 1 + (V2.bank || 0) * .004; }
const SKN = { callel: '召喚精英', charge: '蠻牛衝撞', seeds: '毒種子連噴', ring: '環形彈幕', ring2: '雙重彈幕', slam: '泰山壓頂', fan: '扇形散彈', spiral: '螺旋彈幕', rain: '落石雨', whirl: '刀輪旋風', beam: '橫掃光束', pull: '黑洞牽引', throw: '飛刀齊射' };
// v2.34 每個首領有自己的招牌技（sig，每 3 招放一次、二階段開場必放）和被動特性（tr，一直生效）
const SIGN = { quake: '地裂衝擊', garden: '毒菇花園', cage: '荊棘牢籠', root: '藤蔓纏繞', gatling: '機關槍連發', stone: '石化', drift: '隨風飄散', crown: '女皇號令', meteor: '隕石雨', blizzard: '暴風雪', wall: '鐵刺城牆', vortex: '吞噬漩渦', nova: '雷暴新星', quakering: '環形震波', swarm: '蜂群出巢', snipe: '暗影狙擊', rainbow: '七彩刀幕', bombs: '泥沼炸彈', clone: '分身突擊', mothership: '母艦轟炸' };
const TRN = { shock: '震地：每 7 秒震出一圈彈', trail: '毒菇小徑：走過的地方留下毒池', thorns: '荊棘反刺：每 6 秒射出會偷刀的刺', regen: '再生：3 秒沒被打就回血', spit: '連珠籽：每 5 秒朝你吐 3 顆籽', heavy: '石身：不會被暈、不會被擊退', gust: '強風：每 8 秒把你吹開', royal: '女皇護體：場上有精英時減傷 40%', burn: '灼熱：靠近牠每秒被燙傷', chill: '寒氣：靠近牠會被減速', regrow: '鐵刺再生：每 4 秒長回 1 片刀', leech: '吸血：咬到你會回血', static: '靜電：每 6 秒放一圈電彈', stomp: '重踏：每 5 秒原地震一下', haste: '越打越快：血越少跑越快', blink: '影遁：每 8 秒閃到你附近', volley: '齊射：每 6 秒兩圈彈幕', magnet: '吸力：一直把你往牠身邊拉', fury: '狂怒：60% 血就暴怒', shieldx: '能量護盾：每 12 秒擋傷害 3 秒' };
function bossSig(e, sig) { const dx = P.x - e.x, dy = P.y - e.y, d = Math.hypot(dx, dy) || 1, ux = dx / d, uy = dy / d, dm = e.dmg;
  if (sig === 'crown') { const o = ['quake', 'garden', 'cage', 'root', 'gatling', 'stone', 'drift']; sig = o[(e.crN = (e.crN || 0) + 1) % o.length]; V2.bossSay = '女皇號令：' + SIGN[sig]; }
  if (sig === 'quake') { for (let i = 0; i < 8; i++) { const r = 200 + i * 190; V2.slams.push({ x: e.x + ux * r, y: e.y + uy * r, t: .55 + i * .16, t0: .55 + i * .16, r: 170, dmg: dm * 1.2 }); } }
  else if (sig === 'garden') { pool(P.x, P.y, 190, 7); for (let i = 0; i < 6; i++) { const a = i / 6 * TAU; pool(P.x + Math.cos(a) * 340, P.y + Math.sin(a) * 340, 170, 7); } }
  else if (sig === 'cage') { const gap = Math.floor(Math.random() * 12); for (let i = 0; i < 12; i++) { if (i === gap) continue; const a = i / 12 * TAU; V2.slams.push({ x: P.x + Math.cos(a) * 430, y: P.y + Math.sin(a) * 430, t: 1.1, t0: 1.1, r: 140, dmg: dm * 1.2 }); } V2.slams.push({ x: P.x, y: P.y, t: 2, t0: 2, r: 300, dmg: dm * 1.6 }); }
  else if (sig === 'root') { const a0 = Math.atan2(dy, dx); for (let i = -1; i <= 1; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .12) * 560, dy: Math.sin(a0 + i * .12) * 560, t: 3.5, dmg: Math.ceil(dm * .6), slow: 1 }); V2.slams.push({ x: P.x + ux * 120, y: P.y + uy * 120, t: 1.6, t0: 1.6, r: 300, dmg: dm * 1.5 }); }
  else if (sig === 'gatling') { e.gat = 26; e.gatT = 0; }
  else if (sig === 'stone') { e.stoneT = 3.5; e.spinT = 3.5; e._bs = e._bs || e.spd; e.spd = 0; e.btint = [.55, .55, .62]; }
  else if (sig === 'drift') { e.drift = 3; e.driftT = 0; }
  else if (sig === 'meteor') { for (let i = 0; i < 10; i++) { const a = Math.random() * TAU, r = i < 2 ? 0 : 150 + Math.random() * 520; V2.slams.push({ x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r, t: .8 + i * .2, t0: .8 + i * .2, r: 200, dmg: dm * 1.3 }); } }
  else if (sig === 'blizzard') { e.bliz = 3; e.blizT = 0; }
  else if (sig === 'wall') { const px = -uy, py = ux, gap = Math.floor(Math.random() * 9) - 4; for (let i = -6; i <= 6; i++) { if (Math.abs(i - gap) <= 1) continue; V2.slams.push({ x: P.x + ux * 220 + px * i * 150, y: P.y + uy * 220 + py * i * 150, t: 1, t0: 1, r: 120, dmg: dm * 1.3 }); } }
  else if (sig === 'vortex') { V2.pull = { t: 2.4 }; e.r2 = 2.5; }
  else if (sig === 'nova') { e.nova = 3; e.novaT = 0; }
  else if (sig === 'quakering') { for (let k = 0; k < 3; k++) for (let i = 0; i < 10 + 4 * k; i++) { const a = i / (10 + 4 * k) * TAU, r = 260 + k * 260; V2.slams.push({ x: e.x + Math.cos(a) * r, y: e.y + Math.sin(a) * r, t: .6 + k * .45, t0: .6 + k * .45, r: 130, dmg: dm * 1.2 }); } }
  else if (sig === 'swarm') { const n = Math.max(0, Math.min(14, normCap(V2.seg || 0) - ENEMY_COUNT)); for (let i = 0; i < n; i++) { const a = i / Math.max(1, n) * TAU; mkEnemy(OEN[9], clampB(P.x + Math.cos(a) * 620), clampB(P.y + Math.sin(a) * 620), Math.floor(G.t / 60)); } }
  else if (sig === 'snipe') { e.snipe = 4; e.snipeT = 0; }
  else if (sig === 'rainbow') { e.rbw = 6; e.rbwT = 0; e.rbwA = Math.atan2(dy, dx); }
  else if (sig === 'bombs') { for (let i = 0; i < 6; i++) { const r = 120 + i * 140; V2.slams.push({ x: P.x + ux * (r - 400), y: P.y + uy * (r - 400), t: 1 + i * .18, t0: 1 + i * .18, r: 170, dmg: dm * 1.2 }); pool(P.x + ux * (r - 400), P.y + uy * (r - 400), 120, 3); } }
  else if (sig === 'clone') { bossCallElite(e, 2); e.dashN = 3; e.dashT = 0; }
  else if (sig === 'mothership') { for (let i = 0; i < 16; i++) { const a = Math.random() * TAU, r = Math.random() * 700; V2.slams.push({ x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r, t: .7 + i * .12, t0: .7 + i * .12, r: 150, dmg: dm }); } shotRing(e.x, e.y, 20, 520, dm, 0); }
  FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
function bossTrait(e, dt) { if (V2.gust) { V2.gust.t -= dt; P.x = clampB(P.x + V2.gust.dx * 520 * dt); P.y = clampB(P.y + V2.gust.dy * 520 * dt); if (V2.gust.t <= 0) V2.gust = null; } const tr = e.BD.tr, dx = P.x - e.x, dy = P.y - e.y, d = Math.hypot(dx, dy) || 1; e.trT = (e.trT || 0) - dt;
  if (e.gat > 0) { e.gatT -= dt; if (e.gatT <= 0) { e.gatT = .085; e.gat--; const a = Math.atan2(dy, dx) + (Math.random() - .5) * .16; V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a) * 760, dy: Math.sin(a) * 760, t: 3, dmg: Math.ceil(e.dmg * .55) }); } }
  if (e.drift > 0) { e.driftT -= dt; if (e.driftT <= 0) { e.driftT = .75; e.drift--; const a = Math.random() * TAU, r = 520 + Math.random() * 220; FXQ.push({ k: 'blink', x: e.x, y: e.y }); e.x = clampB(P.x + Math.cos(a) * r); e.y = clampB(P.y + Math.sin(a) * r); FXQ.push({ k: 'blink', x: e.x, y: e.y }); shotRing(e.x, e.y, 12, 480, e.dmg, Math.random()); } }
  if (e.stoneT > 0) { e.stoneT -= dt; e.stun = 0; if (e.stoneT <= 0) { e.spd = e._bs; e.btint = null; shotRing(e.x, e.y, 24, 560, e.dmg, 0); V2.slams.push({ x: e.x, y: e.y, t: .25, t0: .25, r: 400, dmg: e.dmg * 1.4 }); ftxt(e.x, e.y + 300, '碎裂！', '#ffb060'); } }
  if (e.bliz > 0) { e.blizT -= dt; if (e.blizT <= 0) { e.blizT = .5; e.bliz -= .5; for (let i = 0; i < 10; i++) { const a = i / 10 * TAU + e.bliz; V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a) * 480, dy: Math.sin(a) * 480, t: 3, dmg: Math.ceil(e.dmg * .5), slow: 1 }); } } }
  if (e.nova > 0) { e.novaT -= dt; if (e.novaT <= 0) { e.novaT = .45; e.nova--; shotRing(e.x, e.y, 18, 560, e.dmg, e.nova * .17); FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); } }
  if (e.snipe > 0) { e.snipeT -= dt; if (e.snipeT <= 0) { e.snipeT = .7; e.snipe--; V2.slams.push({ x: P.x, y: P.y, t: .65, t0: .65, r: 110, dmg: e.dmg * 1.8 }); } }
  if (e.rbw > 0) { e.rbwT -= dt; if (e.rbwT <= 0) { e.rbwT = .3; e.rbw--; const a0 = e.rbwA + (e.rbw % 2 ? .12 : -.12); for (let i = -4; i <= 4; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .16) * 620, dy: Math.sin(a0 + i * .16) * 620, t: 3, dmg: Math.ceil(e.dmg * .6) }); } }
  if (e.dashN > 0) { e.dashT -= dt; if (e.dashT <= 0) { e.dashT = .9; e.dashN--; eSkill(e, 'dash'); } }
  if (tr === 'burn' && d < 330 && !(P.inv > 0)) { e.burnK = (e.burnK || 0) - dt; if (e.burnK <= 0) { e.burnK = 1; hurtPlayer(Math.ceil(e.dmg * .25), true); } }
  if (tr === 'chill' && d < 520 && !(V2.slowIm > 0)) V2.slowT = Math.max(V2.slowT, .3);
  if (tr === 'magnet' && d > 260 && d < 1300 && !e.rest) { P.x -= dx / d * 120 * dt; P.y -= dy / d * 120 * dt; }
  if (tr === 'haste') e.spd = (e._rs || e.BD.spd) * (1 + .8 * (1 - e.hp / e.maxhp)) * (e.rage ? 1.3 : 1) * (e.ch ? 0 : 1) || e.spd;
  if (tr === 'fury' && !e.rage && e.hp < e.maxhp * .6) { e.rage = 1; e.spd *= 1.3; V2.bossSay = '暴怒！動作變快'; V2.bossSayN = (V2.bossSayN || 0) + 1; }
  if (tr === 'shieldx') { e.shxT = (e.shxT || 12) - dt; if (e.shxT <= 0) { e.shxT = 12; e.shx = 3; ftxt(e.x, e.y + 300, '能量護盾', '#7ee3ff'); } if (e.shx > 0) { e.shx -= dt; e.btint = e.shx > 0 ? [.6, 1.8, 2.2] : null; } }
  if (e.trT > 0) { if (tr === 'regen' && G.t - (e._lh || 0) > 3 && e.hp < e.maxhp) e.hp = Math.min(e.maxhp, e.hp + e.maxhp * .004 * dt); if (tr === 'heavy') { e.stun = 0; e.kT = 0; e.kvx = e.kvy = 0; } if (tr === 'royal') e.btint = e.stoneT > 0 ? e.btint : summonAlive() > 0 ? [1.7, 1.35, .45] : null; return; }
  if (tr === 'shock') { e.trT = 7; shotRing(e.x, e.y, 10, 380, Math.ceil(e.dmg * .7), Math.random()); FXQ.push({ k: 'bossland', x: e.x, y: e.y }); }
  else if (tr === 'trail') { e.trT = 2.4; if (V2.pools.length < 9) pool(e.x, e.y, 150, 5); }
  else if (tr === 'thorns') { e.trT = 6; for (let i = 0; i < 8; i++) { const a = i / 8 * TAU + Math.random(); V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a) * 460, dy: Math.sin(a) * 460, t: 3.5, dmg: Math.ceil(e.dmg * .6), bl: 1 }); } }
  else if (tr === 'regen') { e.trT = 1; if (G.t - (e._lh || 0) > 3 && e.hp < e.maxhp * .98) ftxt(e.x, e.y + 260, '再生', '#7dff8a'); }
  else if (tr === 'spit') { e.trT = 5; const a0 = Math.atan2(dy, dx); for (let i = -1; i <= 1; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .1) * 700, dy: Math.sin(a0 + i * .1) * 700, t: 3, dmg: Math.ceil(e.dmg * .6) }); }
  else if (tr === 'heavy') e.trT = .2;
  else if (tr === 'regrow') { e.trT = 4; if (e.kn.length + (e.kres || 0) < (e._kn || 0)) { e.kres = (e.kres || 0) + 1; ftxt(e.x, e.y + 260, '刀片再生', '#c9d3e6'); } }
  else if (tr === 'static') { e.trT = 6; shotRing(e.x, e.y, 14, 520, Math.ceil(e.dmg * .6), Math.random()); FXQ.push({ k: 'spark', x: e.x, y: e.y }); }
  else if (tr === 'stomp') { e.trT = 5; V2.slams.push({ x: e.x, y: e.y, t: .5, t0: .5, r: 380, dmg: e.dmg * 1.1 }); }
  else if (tr === 'blink') { e.trT = 8; if (!e.rest && d > 500) { const a = Math.random() * TAU; FXQ.push({ k: 'blink', x: e.x, y: e.y }); e.x = clampB(P.x + Math.cos(a) * 420); e.y = clampB(P.y + Math.sin(a) * 420); FXQ.push({ k: 'blink', x: e.x, y: e.y }); } }
  else if (tr === 'volley') { e.trT = 6; shotRing(e.x, e.y, 16, 500, Math.ceil(e.dmg * .6), 0); e.r2 = .4; }
  else if (tr === 'burn' || tr === 'chill' || tr === 'magnet' || tr === 'haste' || tr === 'fury' || tr === 'shieldx' || tr === 'leech') e.trT = 1;
  else if (tr === 'gust') { e.trT = 8; if (d < 900 && !(P.inv > 0)) { V2.gust = { t: .55, dx: dx / d, dy: dy / d }; ftxt(P.x, P.y + 220, '強風！', '#bfe8ff'); } }
  else if (tr === 'royal') e.trT = .3;
 }
// 精英依種類帶不同的刀和招式；關卡越後面刀越多
/* v2.38：精英每關換一種（技能、顏色、刀），第 1 關跟以前一樣 */
const ETYPE2 = [{ n: '扇彈刃', b: 'rust', el: 1, c: [2, 1.3, .3], skill: 'fan' }, { n: '疾衝刃', b: 'bone', el: 2, c: [1.9, 1.9, 1.9], skill: 'dash' }, { n: '地雷刃', b: 'obs', el: 1, c: [1.1, .5, 1.8], skill: 'mines' }, { n: '幻影刃', b: 'ice', el: 2, c: [.4, 1.8, 2], skill: 'tele' }];
function eliteType(pf, s) { const L = [ETYPE[101], ETYPE[103], ETYPE[105], ETYPE[106], ...ETYPE2], i = Math.max(0, [101, 103, 105, 106].indexOf(pf)); return L[(i + s * 3) % L.length]; }
const ETYPE = { 101: { n: '紫晶刃', b: 'thorn', el: 3, c: [1.3, .5, 1.9], skill: 'spin' }, 103: { n: '烈焰刃', b: 'ember', el: 1, c: [2.1, .7, .15], skill: 'ring' }, 105: { n: '黃金刃', b: 'ice', el: 2, c: [.5, 1.5, 2.1], skill: 'frost' }, 106: { n: '毒藤刃', b: 'ember', el: 3, c: [.6, 1.9, .35], skill: 'venom' } };
// 敵人的刀：六種材質，和主角的七階刀都不同。q = 品質：要對砍 q 次才會少一片
const EBLADE = { rust: { n: '鐵刃', m: 'blade0', q: 1 }, bone: { n: '藍鋼刃', m: 'blade1', q: 2 }, thorn: { n: '紫晶刃', m: 'blade2', q: 2 }, ember: { n: '烈焰刃', m: 'blade3', q: 3 }, ice: { n: '黃金刃', m: 'blade4', q: 3 }, venom: { n: '星條刃', m: 'blade5', q: 4 }, saw: { n: '鋸齒獵刃', m: 'blade6', q: 4 }, moon: { n: '彎月刃', m: 'blade7', q: 5 }, trident: { n: '三叉戟刃', m: 'blade8', q: 5 }, fang: { n: '龍牙刃', m: 'blade9', q: 6 }, phoenix: { n: '鳳羽刃', m: 'blade10', q: 6 }, meteor: { n: '隕鐵巨刃', m: 'blade11', q: 7 }, frostx: { n: '寒冥刃', m: 'blade12', q: 7 }, thor: { n: '雷神錘刃', m: 'blade13', q: 8 }, scorp: { n: '毒蠍尾刃', m: 'blade14', q: 8 }, galaxy: { n: '星河刃', m: 'blade15', q: 9 }, obsx: { n: '黑曜魔刃', m: 'blade16', q: 9 }, eagle: { n: '黃金鷹刃', m: 'blade17', q: 10 }, angel: { n: '天使聖刃', m: 'blade18', q: 10 }, obs: { n: '自由之刃', m: 'blade19', q: 12 } }; // v2.38：20 種刀，敵人和你用同一張耐久表 // v2.7：敵人用和主角同一套七階刀，階級越高的怪拿越好的刀
// v2.16：精英的掉落重寫。原版每隻精英必掉 1~3 把刀＋一個寶箱，寶箱太常跳出來、刀也給太多
const _enemyDrop = enemyDrop;
enemyDrop = function (x, y, drop, elite) { if (!elite) return _enemyDrop(x, y, drop, false); if (Math.random() < BOX_ELITE) dropItem(x, y, Math.random() < .25 ? DT.Box2 : DT.Box1); else { dropItem(x, y, DT.Coin3); dropItem(x + 70, y, DT.Gem3); } };
gameWin = function () { }; // 不再是「撐到時間到」就贏，改成一關一關打首領
const _spawnEnemy = spawnEnemy;
const BOSS_HPK = 4.5, ELITE_HPK = 1.5; // v2.26 調參：首領、精英血量基準
function runBoxes() { const s = V2.seg || 0; return 1 + 2 * s + 3 * Math.floor(s / 4); } // 每局 1 箱 + 每過一關 2 箱 + 每過一章 3 箱（結算時再乘獎勵倍率）
// v2.28：你也有刀盾 —— 被敵人的刀掃到身體先掉 1 片刀；掉刀在車旁跳紅字（以前從備用刀補上，畫面上看不出來）
function loseMyBlade(n, already) { if (n) { if (bladeTotal() <= 0) return; if (V2.bank > 0) V2.bank--; else if (W.knife && W.knife.arr.length) W.knife.remove(W.knife.arr[W.knife.arr.length - 1]); } V2.myLost = (V2.myLost || 0) + (n || already || 0); if (!(V2.myLostT > G.t)) { V2.myLostT = G.t + .5; if (V2.myLost) ftxt(P.x, P.y + 150, '−' + V2.myLost + ' 刀', '#ff5a5a'); V2.myLost = 0; } }
/* v2.38：數值審計 —— 精英 < 小首領 < 首領。
   精英的刀數跟你現在能帶的刀片上限走（上限的 50%～80%），刀階和你一樣；小首領刀數至少是你上限的 1.1 倍、刀階 +0～1；首領刀數至少是小首領的 1.25 倍、刀階 +1。耐久加成：精英 +1、小首領 +2、首領 +3 */
/* v2.38：首領的刀至少是這一關的最低刀型（每 2 關升一種：第 1～2 關鐵刃 … 第 19～20 關龍牙刃），跟正常升級的你差不多 */
function bossMinTier(s) { return Math.min(9, Math.floor((s || 0) / 2)); }
/* v2.38：精英刀數看你身上「現在」的刀數：三分之一是對等精英（你的 90%～110%），其餘是你的 30%～60%；最少 6 片，不超過你的上限 */
/* v2.38：刀數公式（B＝你身上現在的刀數，t＝關卡進度 0～1：第 1 關 0、第 20 關起 1）
   對等精英（三分之一）B×(0.8＋0.2t)；弱精英 B×0.3～0.6；小首領 B×(1.0＋0.2t)；首領 B×(1.2＋0.3t)；最少 10、最多 720 */
function stageT(s) { return Math.min(1, Math.max(0, (s || 0) / 19)); }
function myB() { return Math.max(10, bladeTotal()); }
/* v2.38：保底：首領、小首領、對等精英的 B 至少是這一關的保底刀數 30＋15×(關卡−1)；弱精英不保底 */
function floorB(s) { return 30 + 15 * Math.max(0, s || 0); }
function strongB(s) { return Math.max(myB(), floorB(s)); }
function bladeClamp(n) { return Math.max(10, Math.min(720, Math.round(n))); }
function eliteBladesFor() { const t = stageT(V2.seg); return Math.random() < 1 / 3 ? bladeClamp(strongB(V2.seg) * (.8 + .2 * t)) : bladeClamp(myB() * (.3 + Math.random() * .3)); }
function miniHp(s) { return Math.round(3000 * Math.pow(Math.max(1, ((P && P.dmg) || 20) / 20), .6) * (1 + .2 * s)); }
function miniDmg(s) { return 6 + s; }
function eliteBlades(s) { return Math.min(480, Math.round((s ? 12 + 22 * s : 12) * (1 + Math.random() * .3))); } // v2.26：精英刀數按關卡固定（第 2 關約 50~68、第 5 關約 150~200），比同關「正常成長」的你多 0~35%
// v2.29：每關怪物定額（殺到 35% 出小首領、70% 出首領祭壇）與同時在場上限（手機跑得動）
function foeLvOf(e) { const s = V2.seg || 0, b = 1 + 2 * s; return Math.max(1, b + (e.boss ? (chapEnd(s) ? 4 : 2) : e.mini ? 1 : 0) + (e.lvAdj || 0)); } // 怪物等級：精英 = 2×關卡−1，小首領 +1，首領 +2，章末首領 +4
function heroLv() { return 1 + mowRaw('h_' + (V2.hero || hero()).id); }
function tierK(e) { const d = BKEY.indexOf(e.kb) - bladeTier(); return d > 0 ? Math.max(.3, 1 - .22 * d) : 1; } // v2.37：牠的刀比你高階，你削牠刀的機率下降（每高 1 階 −22%，最低 30%）
function gapK(e) { const g = foeLvOf(e) - heroLv(); return g > 0 ? Math.max(.35, 1 - .06 * g) : 1; } // 怪物比你高等：你的刀削牠的機率下降
function gapHurt(e) { const g = e ? foeLvOf(e) - heroLv() : 0; return g > 0 ? 1 + .05 * g : 1; } // 怪物比你高等：你受到的傷害增加
function normQuota(s) { return 360 + 120 * s; }
function bossGate() { return (V2.seg ? 150 : 120) - (G.t - (V2.t0 || 0)); } // 首領最早出現時間（秒）
function eliteQuota(s) { return Math.min(12, 5 + s); } // v2.34：首領出來前的精英多一點（原 3+關卡，最多 8）
function normCap(s) { return Math.round(Math.min(140, 60 + 8 * s) * (window.AUTOLITE ? .7 : 1)); }
function killPct() { return Math.min(1, (V2.qK || 0) / (normQuota(V2.seg || 0) + eliteQuota(V2.seg || 0))); }
function summonCap() { return chapEnd(V2.seg || 0) ? 3 : 2; }
function summonAlive() { let n = 0; for (const o of EN) if (o.alive && o.summ) n++; return n; }
function bossCallElite(e, n) { const ids = [13, 14, 15, 16, 17]; n = Math.min(n, summonCap() - summonAlive()); V2.forceElite = true; let got = 0; for (let i = 0; i < n; i++) { const k = EN.length; spawnEnemy(OEN[pick(ids)], 0); if (EN.length > k) { const m = EN[EN.length - 1]; m.summ = 1; m.lvAdj = 1; m.maxhp = m.hp = Math.round(m.maxhp * 1.3); m.dmg = Math.round(m.dmg * 1.15); m.kres = Math.round((m.kn.length + (m.kres || 0)) * 1.3) - m.kn.length; m._kn = m.kn.length + m.kres; const a = Math.random() * TAU; m.x = clampB(e.x + Math.cos(a) * (e.r + 260)); m.y = clampB(e.y + Math.sin(a) * (e.r + 260)); got++; } } V2.forceElite = false; if (got) { V2.bossSay = '首領召喚精英！'; V2.bossSayN = (V2.bossSayN || 0) + 1; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); } }
function eliteCap(s) { return 2 * ((s < 2 ? 2 : s < 5 ? 3 : s < 10 ? 3 : 4) + (stageDef().mod === 'elite' ? 1 : 0)); } /* v2.38：同時在場的精英上限 ×2（一關總數不限） */ // v2.22：同時存在的精英數量上限，按關卡慢慢加（1、1、2、2、2、3…），精英少而強
/* v2.38：場上怪的組成。小怪（快、脆）/ 普通怪 / 高級怪（血厚）按比例補，精英另外由 eliteCap 控制。補怪時挑「離目標比例差最多」的那一類 */
const MIX = { s: [1, 7, 9, 12], n: [0, 3, 5], h: [11, 6, 10] } /* 18～22 是一定掉寶盒的「寶盒怪」，不放進補怪池，只照原時間表出 */, MIXC = {}; for (const k in MIX) for (const i of MIX[k]) MIXC[i] = k;
function mixShare(s) { const h = Math.min(.28, .12 + .02 * s); return { s: .45 - h / 2, n: .55 - h / 2, h }; }
function mixCount() { const c = { s: 0, n: 0, h: 0, t: 0 }; for (const o of EN) if (o.alive && !o.elite && o.D && MIXC[o.D.id]) { c[MIXC[o.D.id]]++; c.t++; } return c; }
function mixOver(D) { const k = MIXC[D.id]; if (!k) return false; const c = mixCount(); return c.t >= 12 && c[k] / c.t > mixShare(V2.seg || 0)[k] + .08; } // 時間表刷的怪，那一類已經超出比例 8% 以上就不刷，空位留給補怪
function mixPick() { const s = V2.seg || 0, w = mixShare(s), c = { s: 0, n: 0, h: 0 }; let t = 0; const cls = {}; for (const k in MIX) for (const i of MIX[k]) cls[i] = k; for (const o of EN) if (o.alive && !o.elite && o.D && cls[o.D.id] !== undefined) { c[cls[o.D.id]]++; t++; } let best = 's', gap = -1e9; for (const k in w) { const g = w[k] - (t ? c[k] / t : 0); if (g > gap) { gap = g; best = k; } } const pool = best === 'h' ? MIX.h.slice(0, Math.min(MIX.h.length, 2 + Math.floor(s / 2))) : MIX[best]; return pick(pool); }
/* v2.38：每一關怪換模型和顏色（同一種怪換成另一個模型＋該關的色調）。只換外觀，血量、刀、掉落照舊。第 1 關不變 */
const SKM = ['weed', 'puff', 'gnome', 'brute', 'thorn', 'spitter'], SKPAL = [[1, 1, 1], [1.35, .8, .6], [.7, 1, 1.4], [1.3, 1.2, .6], [1.2, .7, 1.3], [.7, 1.35, .8], [1.4, .6, .6], [.85, .85, 1.25]];
/* v2.38：每一章一套新雜兵：第 1 章原本的、第 2 章冰雪、第 3 章沙漠、第 4 章機械、第 5 章外星。同一章裡同一種怪長相固定，各關再換一點色調 */
function stageSkin(pf, s) { const o = OSKIN[pf] || OSKIN[1], ch = Math.floor(s / 4) % 5, p = SKPAL[s % 4]; if (!ch) { const t = o[1] || [1, 1, 1]; return [o[0], [t[0] * p[0], t[1] * p[1], t[2] * p[2]], o[2]]; } const q = [1 + (p[0] - 1) * .3, 1 + (p[1] - 1) * .3, 1 + (p[2] - 1) * .3]; return ['c' + ch + '_' + o[0], q, o[2]]; }
function eliteAlive() { let n = 0; for (const o of EN) if (o.alive && o.elite) n++; return n; }
spawnEnemy = function (D, lv) { const s0 = V2.seg || 0, forced = V2.forceElite; if (!forced) { if (V2.boss || V2.altar) { if (D.elite || ENEMY_COUNT >= normCap(s0) * .75) return; } else if (D.elite) { if (G.t < (V2.eNext || 0) || Math.random() < .5 || eliteAlive() >= eliteCap(s0)) return; } else { if (ENEMY_COUNT - eliteAlive() >= normCap(s0) || (!V2.dirSp && mixOver(D))) return; /* v2.38：不再按刷怪總數停刷，場上一直補到上限，直到首領出現 */ } } const n = EN.length; _spawnEnemy(D, lv); if (EN.length <= n) return; const e = EN[EN.length - 1], s = V2.seg || 0; if (s) e.sk = stageSkin(D.prefab, s); if (!forced && !V2.boss && !V2.altar) { e.q = 1; if (D.elite) V2.qE = (V2.qE || 0) + 1; else V2.qSp = (V2.qSp || 0) + 1; }
  if (s) { e.maxhp = Math.round(e.maxhp * (1 + .22 * s + .012 * s * s)); e.hp = e.maxhp; e.dmg = Math.round(e.dmg * (1 + .15 * s)) + s; }
  if (!e.elite && P) e.spd = Math.min(e.spd, P.move * .8); // 普通雜草一定跑不過你
  if (!s) e.dmg = Math.max(1, Math.ceil(e.dmg * .75)); e.x = clampB(e.x); e.y = clampB(e.y); const md = stageDef().mod; if (md === 'fast') e.spd *= 1.25;
  if (!e.elite) { const sk = (OSKIN[D.prefab] || OSKIN[1])[0]; e.cls = sk === 'weed' || sk === 'puff' ? 0 : 1; // 0 雜草（沒刀） 1 普通（可能帶刀）
    let armed = 0; for (const o of EN) if (o.alive && o.rank) armed++;
    if (e.cls === 1 && armed < 10) { const am = md === 'armed' ? 1.6 : 1, x = Math.random(); // 普通怪再分三階：小兵 / 老兵 / 隊長
      if (s >= 1 && x < Math.min(.02, (.006 + .001 * s) * am)) { e.rank = 3; e.capt = true; e.maxhp = e.hp = Math.round(e.maxhp * 6); e.r *= 1.5; e.dmg += 2; e.et = { n: '隊長', c: [1.9, 1.5, .4], sk: [['fan'], ['venom'], ['dash'], ['frost'], ['ring'], ['mines'], ['summon'], ['tele']][s % 8] }; e.skT = 4; e.skI = 0; giveBlades(e, 10, Math.max(8 + 4 * s, Math.round(bladeTotal() * (.4 + Math.random() * .3)) - 10), BKEY[Math.min(BT_MAX, permTier())], e.r + 90, 100); }
      else if (x < Math.min(.05, (.02 + .003 * s) * am)) { e.rank = 2; e.maxhp = e.hp = Math.round(e.maxhp * 2.5); e.r *= 1.2; e.dmg += 1; giveBlades(e, 8, Math.max(2 + 3 * s, rivalN(.2, .4) - 8), BKEY[Math.min(BT_MAX, permTier())], e.r + 66, 90); }
      else if (x < Math.min(.10, (.05 + .005 * s) * am)) { e.rank = 1; giveBlades(e, (s ? 5 : 3) + Math.floor(Math.random() * 4), s, BKEY[Math.min(BT_MAX, permTier())], e.r + 62, 80); } } } // 小兵的刀品質最低，用數量補
  if (!e.elite && !e.rank && s >= 1) { const x = Math.random(); if (x < .04) e.trait = 'pois'; else if (x < .08) e.trait = 'boom'; else if (x < .13) { e.trait = 'fast'; e.spd *= 1.7; e.maxhp = e.hp = Math.ceil(e.maxhp * .6); } }
  if (e.elite) { e.et = eliteType(D.prefab, s); { const o = OSKIN[D.prefab] || OSKIN[1]; e.sk = ['el' + (Math.floor(s / 4) % 5), null, o[2] || .7]; } /* v2.38：精英每章一個專屬模型 */ if (!V2.forceElite) { const a = Math.random() * TAU, d = 1300 + Math.random() * 2600; e.x = clampB(P.x + Math.cos(a) * d); e.y = clampB(P.y + Math.sin(a) * d); } /* v2.38：一般精英隨機出在地圖各處（離你 1300～3900），不貼著你刷；首領召喚的照舊出在首領身邊 */ e.kb = BKEY[Math.min(BT_MAX, permTier())]; /* v2.38：精英的刀階跟你（不含局內加成）一樣 */ { const k = ELITE_HPK * (1 + .3 * s + .04 * s * s); /* v2.26：精英血量按關卡加快成長，後面不再越打越快 */ e.maxhp = e.hp = Math.min(Math.round(e.maxhp * k), Math.round(miniHp(s) * .45)); e.dmg = Math.min(Math.round(e.dmg * 1.4 * (s >= 3 ? 1 + .06 * (s - 2) : 1)), Math.max(3, Math.round(miniDmg(s) * .8))); e.r *= 1.15; } /* v2.38：精英的血量和傷害一定比小首領低 */ /* v2.20：精英從第 1 關就加強：血 ×1.4、傷害 ×1.25、刀更多更長、半血暴怒 */ /* 第 4 關起精英再加血加傷害，刀數追到你的 85%~130% */ { const tot = eliteBladesFor(); giveBlades(e, s ? 10 : 6, Math.max(3 * s, tot - (s ? 10 : 6)), e.kb, OCOL.eknife.off * 1.2, OCOL.eknife.len * 1.55); } const ex = 0; for (let i = 0; i < ex; i++) e.kn.push({ a: 0, uid: G.uid++, inP: false }); e.kn.forEach((q, i) => { q.a = i * 360 / e.kn.length; }); e.skT = 2.5 + Math.random() * 2; e._kn = e.kn.length + e.kres; } };
function mkEnemy(D, x, y, lv) { const e = { uid: G.uid++, D, x, y, r: enemyRadius(D), maxhp: D.hp + lv * D.hpR, spd: D.spd, dmg: D.dmg, elite: D.elite, alive: true, atkT: 0, flash: 0, sq: 0, face: 0, t: Math.random() * 9, es: 0, kn: [], ka: 0, kin: new Set() }; e.hp = e.maxhp; ENEMY_COUNT++; EN.push(e); return e; }
function shotRing(x, y, n, spd, dmg, off) { for (let i = 0; i < n; i++) { const a = i / n * TAU + (off || 0); V2.shots.push({ x, y, dx: Math.cos(a) * spd, dy: Math.sin(a) * spd, t: 4, dmg }); } }
function stageNo() { return V2.seg + 1; }
function bossOf(n) { return BOSS[(n - 1) % BOSS.length]; }
function bossName(n) { const l = Math.floor((n - 1) / BOSS.length); return (chapEnd(n - 1) ? '章末·' : '') + (l ? ['狂暴', '不死', '傳說'][Math.min(2, l - 1)] + '·' : '') + bossOf(n).n; }
function bossTick(dt) {
  const st = stageNo();
  // 祭壇：這一關開始一陣子後出現，走進去才開打
  if (!V2.altar && !V2.boss && V2.clearT <= 0 && killPct() >= .7 && bossGate() <= 0) { let ax = 0, ay = 0; for (let i = 0; i < 30; i++) { ax = clampB(P.x + rnd(-3200, 3200)); ay = clampB(P.y + rnd(-3200, 3200)); ax = Math.max(-HB + 900, Math.min(HB - 900, ax)); ay = Math.max(-HB + 900, Math.min(HB - 900, ay)); if ((ax - P.x) ** 2 + (ay - P.y) ** 2 > 2300 * 2300) break; } V2.altar = { x: ax, y: ay }; FXQ.push({ k: 'altar' }); }
  if (!V2.miniDone && !V2.boss && V2.clearT <= 0 && killPct() >= .35) { V2.miniDone = true; miniSpawn(); }
  stageMod(dt); moveTick(dt); eagleCap();
  if (V2.fleeCd > 0) V2.fleeCd -= dt;
  if (V2.altar && !V2.boss && V2.warn <= 0 && V2.fleeCd <= 0 && (P.x - V2.altar.x) ** 2 + (P.y - V2.altar.y) ** 2 < 950 * 950) { V2.warn = 2.5; FXQ.push({ k: 'bosswarn', n: bossName(st) }); }
  if (V2.warn > 0) { V2.warn -= dt; if (V2.warn <= 0) bossSpawn(bossOf(st)); }
  // 有刀的敵人：刀變少時有機率掉一把給玩家；精英和小首領會放招
  for (const e of EN) { if (!e.alive) continue;
    if (e._kn !== undefined) { const tot = e.kn.length + (e.kres || 0); if (tot < e._kn) { e._kn = tot; if (Math.random() < (e.elite || e.mini ? .015 : 0)) { dropItem(e.x, e.y, DT.Weapon); if (e.et && e.et.el) PK[PK.length - 1].el = e.et.el; } } }
    if (!e.elite && !e.mini && !e.capt) continue; if (!e.et) continue;
    if (e.elite && e.spinT > 0) { e.spinT -= dt; e.ka += dt * 420; }
    if (e.elite && !e.rage && e.hp < e.maxhp * .5) { e.rage = 1; if (e.bspd) e.bspd *= 1.3; e.skT = Math.min(e.skT || 0, .6); ftxt(e.x, e.y + 190, '暴怒！', '#ff5a5a'); FXQ.push({ k: 'aggro', x: e.x, y: e.y }); }
    if (!e.vis || e.ag === false) continue; const sk = e.mini || e.capt ? e.et.sk[(e.skI || 0) % e.et.sk.length] : e.et.skill; if (!sk) continue;
    e.skT -= dt; if (e.skT > 0) continue; e.skT = e.mini ? 3.6 : e.capt ? 4.5 : Math.max(2, 3.5 - .15 * (V2.seg || 0)) * (e.rage ? .7 : 1) + Math.random(); e.skI = (e.skI || 0) + 1; eSkill(e, sk); }
  // 敵人的子彈
  for (let i = V2.shots.length - 1; i >= 0; i--) { const s = V2.shots[i]; s.x += s.dx * dt; s.y += s.dy * dt; s.t -= dt; if ((s.x - P.x) ** 2 + (s.y - P.y) ** 2 < 75 * 75) { if (s.slow && !(P.inv > 0) && !(V2.slowIm > 0)) V2.slowT = 1.8; if (s.bl && !(P.inv > 0)) { if (V2.bank >= 3) V2.bank -= 3; else if (W.knife && W.knife.arr.length) W.knife.remove(W.knife.arr[0]); } hurtPlayer(s.dmg, true); V2.shots.splice(i, 1); continue; } if (s.t <= 0) V2.shots.splice(i, 1); }
  // 跳砸的落點
  for (let i = V2.slams.length - 1; i >= 0; i--) { const s = V2.slams[i]; s.t -= dt; if (s.t <= 0) { if ((s.x - P.x) ** 2 + (s.y - P.y) ** 2 < (s.r + 40) ** 2) hurtPlayer(s.dmg, true); if (s.e && s.e.alive) { s.e.x = s.x; s.e.y = s.y; s.e.spd = s.e._bs; s.e.ch = 0; } FXQ.push({ k: 'bossland', x: s.x, y: s.y }); V2.slams.splice(i, 1); } }
  // v2.38：控制「場上同時在場的怪數」而不是刷怪總數。目標數 = 本關上限 × (開場 70% → 首領前 100%)，首領/祭壇階段 75%；低於目標就每 0.5 秒補一批
  { V2.fillT = (V2.fillT || 0) - dt; const cap = normCap(V2.seg || 0), mob = ENEMY_COUNT - eliteAlive(), gate = V2.seg ? 150 : 120, prog = Math.min(1, Math.max(0, (G.t - (V2.t0 || 0)) / gate)), want = Math.round(cap * ((V2.boss || V2.altar) ? .75 : .7 + .3 * prog)); V2.want = want; if (V2.fillT <= 0 && mob < want) { V2.fillT = .5; const lv = Math.floor(G.t / 60) + 2 * (V2.seg || 0), n = Math.min(Math.ceil(cap * .1), want - mob); V2.dirSp = 1; for (let k = 0; k < n; k++) spawnEnemy(OEN[mixPick()], lv); V2.dirSp = 0; } }
  // 時間表跑完之後：一直有雜草冒出來，關卡越後面越多
  if (G.t > LAST_TIME - 20) { V2.endT -= dt; if (V2.endT <= 0) { V2.endT = 1; const ids = [0, 1, 3, 5, 7, 9, 11, 12]; for (let i = 0; i < 3 + V2.seg; i++) spawnEnemy(OEN[pick(ids)], 18 + V2.seg * 4); if (Math.random() < .09) spawnEnemy(OEN[pick([13, 14, 15, 16, 17])], 0); } }
  const e = V2.boss; if (!e) return; const A = V2.arena;
  e.x = clampB(e.x); e.y = clampB(e.y); { const far = (P.x - e.x) ** 2 + (P.y - e.y) ** 2 > 1700 * 1700; V2.awayT = far && !e.rest ? (V2.awayT || 0) + dt : 0; if (V2.awayT > 1.5) { V2.awayT = 0; bossRest(e, 0); } }
  /* v2.34：首領出現後不再消失。你跑遠或按撤退，牠只是走回祭壇中央休息，一直在地圖上；你走近就再開打 */
  if (e.rest) { const hx = A.x - e.x, hy = A.y - e.y, hd = Math.hypot(hx, hy); if (hd > 30) { const st = Math.min(hd, 420 * dt); e.x += hx / hd * st; e.y += hy / hd * st; } e.spd = 0; e.spinT = 0; if ((P.x - e.x) ** 2 + (P.y - e.y) ** 2 < 750 * 750 && V2.fleeCd <= 0) { e.rest = 0; e.spd = e._rs || e.BD.spd; e.skT = 1.2; V2.bossSay = '首領再次開打！'; V2.bossSayN = (V2.bossSayN || 0) + 1; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); } return; }
  A.up = Math.min(1, A.up + dt * 2.5);
  const dx = P.x - e.x, dy = P.y - e.y, d = Math.hypot(dx, dy) || 1;
  if (d < e.r + 70 && e.batk <= 0) { e.batk = .5; hurtPlayer(Math.ceil(e.dmg * (e.elite || e.boss || e.mini ? gapHurt(e) : 1)), true); if (e.BD.tr === 'leech' && !(P.inv > 0)) { e.hp = Math.min(e.maxhp, e.hp + e.maxhp * .03); ftxt(e.x, e.y + 260, '吸血', '#ff4a6a'); } } e.batk -= dt;
  if (e.ch === 1) { e.chT -= dt; if (e.chT <= 0) { e.ch = 2; e.chT = .7; } }
  else if (e.ch === 2) { e.x += e.cdx * 1500 * dt; e.y += e.cdy * 1500 * dt; e.chT -= dt; if (e.chT <= 0) { e.ch = 0; e.spd = e._bs; FXQ.push({ k: 'bossland', x: e.x, y: e.y }); } }
  if (!e.rage && e.hp < e.maxhp * .35) { e.rage = 1; e.spd *= 1.3; if (e._bs) e._bs *= 1.3; V2.bossSay = '暴怒！動作變快'; V2.bossSayN = (V2.bossSayN || 0) + 1; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
  if (!e.sum1 && e.hp < e.maxhp * .7) { e.sum1 = 1; bossCallElite(e, chapEnd(V2.seg || 0) ? 2 : 1); } if (!e.sum2 && e.hp < e.maxhp * .35) { e.sum2 = 1; bossCallElite(e, chapEnd(V2.seg || 0) ? 2 : 1); }
  bossTrait(e, dt); if (!e.ph2 && e.hp < e.maxhp * .6) { e.ph2 = 1; e.sigNext = 1; e.skT = Math.min(e.skT, .6); V2.bossSay = '第二階段：外圈刀加速'; V2.bossSayN = (V2.bossSayN || 0) + 1; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
  if (e.beamT > 0) { e.beamT -= dt; if (e.beamT < 3) { e.beamA += dt * 1.15; V2.beamHit = (V2.beamHit || 0) - dt; if (V2.beamHit <= 0 && !(P.inv > 0) && segDist(e.x, e.y, e.x + Math.cos(e.beamA) * 1500, e.y + Math.sin(e.beamA) * 1500, P.x, P.y) < 75) { hurtPlayer(Math.ceil(e.dmg * (e.elite || e.boss || e.mini ? gapHurt(e) : 1)), true); V2.beamHit = .45; } } }
  if (e.spir > 0) { e.spT -= dt; if (e.spT <= 0) { e.spT = .13; e.spir--; e.spA += .37; for (let i = 0; i < 3; i++) { const a = e.spA + i * TAU / 3; V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a) * 470, dy: Math.sin(a) * 470, t: 4, dmg: e.dmg }); } } }
  if (e.r2 > 0) { e.r2 -= dt; if (e.r2 <= 0) shotRing(e.x, e.y, 16, 520, e.dmg, .2); }
  // 輪流放招
  if (e.ch === 0) { e.skT -= dt; if (e.skT <= 0 && !(e.stun > 0)) { const si = e.skI++, sk = e.sigNext || (si % 5 !== 4 && si % 3 === 1) ? 'sig' : si % 5 === 4 && summonAlive() < summonCap() ? 'callel' : e.BD.sk[si % e.BD.sk.length]; e.sigNext = 0; e.skT = Math.max(1.8, 4.2 - V2.seg * .12) * (e.rage ? .7 : 1) * (e.BD.ty === 2 ? .6 : 1) * (V2.seg ? 1 : 1.5); const nm = sk === 'sig' ? '★' + SIGN[e.BD.sig] : SKN[sk]; V2.bossSay = nm; V2.bossSayN = (V2.bossSayN || 0) + 1; ftxt(e.x, e.y + 300, nm + '！', sk === 'sig' ? '#ff6ad5' : '#ffb060');
      if (sk === 'sig') bossSig(e, e.BD.sig);
      else if (sk === 'callel') bossCallElite(e, 1);
      else if (sk === 'charge') { e.ch = 1; e.chT = .8; e.cdx = dx / d; e.cdy = dy / d; e._bs = e.spd; e.spd = 0; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
      else if (sk === 'seeds') { const n = Math.max(0, Math.min(8 + Math.min(8, V2.seg), normCap(V2.seg || 0) - ENEMY_COUNT)), D = OEN[0], lv = Math.floor(G.t / 60); for (let i = 0; i < n; i++) { const a = i / n * TAU; mkEnemy(D, e.x + Math.cos(a) * (e.r + 90), e.y + Math.sin(a) * (e.r + 90), lv); } FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); }
      else if (sk === 'ring') { shotRing(e.x, e.y, 16, 520, e.dmg, 0); FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); }
      else if (sk === 'fan') { const a0 = Math.atan2(dy, dx); for (let i = -3; i <= 3; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .17) * 640, dy: Math.sin(a0 + i * .17) * 640, t: 3.5, dmg: e.dmg }); FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); }
      else if (sk === 'spiral') { e.spir = 14; e.spT = 0; e.spA = Math.random() * TAU; FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); }
      else if (sk === 'rain') { for (let i = 0; i < 6; i++) { const a = Math.random() * TAU, r = i ? 120 + Math.random() * 420 : 0; V2.slams.push({ x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r, t: .9 + i * .22, t0: .9 + i * .22, r: 210, dmg: e.dmg }); } FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
      else if (sk === 'beam') { e.beamT = 3.7; e.beamA = Math.atan2(dy, dx) - 1.3; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
      else if (sk === 'pull') { V2.pull = { t: 2.2 }; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
      else if (sk === 'throw') { const a0 = Math.atan2(dy, dx); for (let i = -4; i <= 4; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .13) * 720, dy: Math.sin(a0 + i * .13) * 720, t: 3.5, dmg: e.dmg, bl: 1 }); FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); }
      else if (sk === 'whirl') { e.spinT = 3; FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
      else if (sk === 'ring2') { shotRing(e.x, e.y, 16, 520, e.dmg, 0); e.r2 = .45; FXQ.push({ k: 'bossseed', x: e.x, y: e.y }); }
      else if (sk === 'slam') { e.ch = 3; e._bs = e.spd; e.spd = 0; V2.slams.push({ x: P.x, y: P.y, t: 1.1, t0: 1.1, r: 340, dmg: e.dmg * 1.5, e }); FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); }
      else if (ESKN[sk]) eSkill(e, sk); /* v2.38：首領也能用地雷、毒液、冰彈、衝刺、瞬移、召喚 */ } }
}
const ESKN = { ring: '彈幕', dash: '衝刺', spin: '刀輪', fan: '扇形彈', venom: '毒液', frost: '冰彈', tele: '瞬移', mines: '地雷', summon: '召喚' };
function eSkill(e, sk) { const sd = Math.ceil((e.dmg + 2) * (V2.seg ? .8 : .5)); ftxt(e.x, e.y + 190, ESKN[sk] + '！', '#ffb060'); const c = e.et ? e.et.c : [2, .5, .4], dx = P.x - e.x, dy = P.y - e.y, d = Math.hypot(dx, dy) || 1; FXQ.push({ k: 'eskill', x: e.x, y: e.y, c });
  if (sk === 'ring') shotRing(e.x, e.y, e.mini ? 12 : 8, 420, sd, Math.random());
  else if (sk === 'dash') { e.kvx = dx / d * 1500; e.kvy = dy / d * 1500; e.kT = .32; if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = .34; }
  else if (sk === 'spin') e.spinT = 2.2;
  else if (sk === 'fan') { const a0 = Math.atan2(dy, dx); for (let i = -2; i <= 2; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .2) * 600, dy: Math.sin(a0 + i * .2) * 600, t: 3.5, dmg: sd }); }
  else if (sk === 'venom') pool(P.x, P.y, 210, 6);
  else if (sk === 'frost') { const a0 = Math.atan2(dy, dx); for (let i = -2; i <= 2; i++) V2.shots.push({ x: e.x, y: e.y, dx: Math.cos(a0 + i * .22) * 520, dy: Math.sin(a0 + i * .22) * 520, t: 3.5, dmg: Math.ceil(sd * .6), slow: 1 }); }
  else if (sk === 'tele') { if (d > 520 && d < 1100) { const st = Math.min(380, d - 480); FXQ.push({ k: 'blink', x: e.x, y: e.y }); e.x += dx / d * st; e.y += dy / d * st; FXQ.push({ k: 'blink', x: e.x, y: e.y }); e.skT = (e.skT || 0) + 3; } } /* v2.22：瞬移改成朝你跳一小段（最多 380），不會直接貼臉；離得夠遠就不跳，跑得掉 */
  else if (sk === 'mines') { for (let i = 0; i < 3; i++) { const a = Math.random() * TAU, r = 80 + Math.random() * 300; V2.slams.push({ x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r, t: 1 + i * .25, t0: 1 + i * .25, r: 190, dmg: e.dmg + 3 }); } }
  else if (sk === 'summon') { for (let i = 0; i < 6; i++) { const a = i / 6 * TAU; mkEnemy(OEN[0], e.x + Math.cos(a) * (e.r + 80), e.y + Math.sin(a) * (e.r + 80), Math.floor(G.t / 60)); } }
}
// 小首領：割到 25% 出現，帶一圈刀，打倒掉寶箱和刀
const MINI = [
  { n: '修枝剪哥', prefab: 6, c: [1.7, 1, .35], b: 'rust', sk: ['dash', 'fan'] },
  { n: '骨鋸屠夫', prefab: 9, c: [1.5, 1.4, 1.2], b: 'bone', sk: ['spin', 'ring'] },
  { n: '火把地精', prefab: 11, c: [2, .8, .25], b: 'ember', sk: ['ring', 'dash'] },
  { n: '冰棒怪', prefab: 13, c: [.6, 1.3, 2], b: 'ice', sk: ['fan', 'spin'] },
  { n: '毒牙藤', prefab: 7, c: [.6, 1.8, .4], b: 'venom', sk: ['summon', 'ring'] },
  { n: '黑曜守衛', prefab: 5, c: [.9, .5, 1.6], b: 'obs', sk: ['dash', 'spin', 'fan'] },
  { n: '毒液噴壺', prefab: 12, c: [.5, 1.9, .5], b: 'venom', sk: ['venom', 'fan'] },
  { n: '霜凍雪球', prefab: 2, c: [1.2, 1.6, 2.2], b: 'ice', sk: ['frost', 'spin'] },
  { n: '瞬移稻草人', prefab: 3, c: [1.8, 1.5, .6], b: 'bone', sk: ['tele', 'ring'] },
  { n: '地雷鼴鼠', prefab: 10, c: [1.3, .9, .6], b: 'rust', sk: ['mines', 'dash'] },
  { n: '熔岩烤爐', prefab: 9, c: [2.2, .6, .2], b: 'ember', sk: ['ring', 'mines', 'fan'] },
  { n: '孢子母體', prefab: 4, c: [1.5, .6, 1.8], b: 'thorn', sk: ['summon', 'venom', 'tele'] },
];
function miniOf() { return MINI[(V2.seg || 0) % MINI.length]; }
const BKEY = ['rust', 'bone', 'thorn', 'ember', 'ice', 'venom', 'saw', 'moon', 'trident', 'fang', 'phoenix', 'meteor', 'frostx', 'thor', 'scorp', 'galaxy', 'obsx', 'eagle', 'angel', 'obs'];
function rivalN() { return 0; } /* v2.11 起不用：敵人刀數每關固定 */
function chapEnd(s) { return s % 4 === 3; } // 每章第 4 關是章末首領
function bossTotal(s) { const base = bladeClamp(strongB(s) * (1.2 + .3 * stageT(s))); return s === (V2.seg || 0) && V2.bossFix ? Math.max(base, V2.bossFix) : base; }
function miniTotal(s) { const base = bladeClamp(strongB(s) * (1 + .2 * stageT(s))); return s === (V2.seg || 0) && V2.miniFix ? Math.max(base, V2.miniFix) : base; }
function chapterNo() { return Math.floor(((V2.seg || 0) % STAGE.length) / 4) + 1; }
/* v2.38：怪的刀也分種類。每關、每一類怪（小兵/老兵/隊長/精英/小首領）配不同刀型，被牠的刀掃到會吃到對應效果 */
function enemyEl(e) { /* 以你目前的刀為準：普通怪 5 成同系、3 成被你克、2 成克你；精英和小首領 5 成克你；首領一定克你。等級跟著關卡走，精英和首領高 1 級 */
  const pf = myBt().f, s = V2.seg || 0, r = Math.random(), strong = e.boss || e.elite || e.mini, c = (pf + 4) % 5, w = (pf + 1) % 5;
  if (e.boss && e.BD && e.BD.fam !== undefined) return { f: e.BD.fam, g: Math.min(4, stageGrade(s) + 1) }; /* v2.38：首領固定自己的系別 */
  const f = e.boss ? c : strong ? (r < .5 ? c : r < .8 ? pf : w) : (r < .5 ? pf : r < .8 ? w : c); return { f, g: Math.min(4, stageGrade(s) + (strong && s >= 2 ? 1 : 0)) }; }
function enemyElHit(e) { const B = e.bel; if (!B || P.inv > 0) return 1; const g = B.g;
  if (B.f === 1 && !(V2.slowIm > 0)) V2.slowT = Math.max(V2.slowT, .4 + .15 * g);
  else if (B.f === 4) { const dx = P.x - e.x, dy = P.y - e.y, d = Math.hypot(dx, dy) || 1; P.x = clampB(P.x + dx / d * (80 + 30 * g)); P.y = clampB(P.y + dy / d * (80 + 30 * g)); }
  else if (B.f === 3) pool(P.x, P.y, 120 + 15 * g, 1 + .5 * g);
  return B.f === 0 ? 1.2 + .1 * g : B.f === 2 ? 1.1 + .08 * g : 1; }
function eDur(e, B) { return B.q + (e.boss ? 2 : e.mini ? 1 : 0); } /* v2.38：普通怪和精英的刀耐久跟你一樣；小首領 +1、首領 +2 */ /* v2.38：怪的刀比同階的你多 1～3 點耐久，不會一碰就掉 */
function wearOf(a, b) { return btBeats(a, b) ? 2 : 1; } // a 的刀碰 b 的刀，一下磨掉 b 幾點耐久
function giveBlades(e, n, res, kb, off, len) { const tot0 = n + res; n = Math.min(24, tot0); res = Math.max(0, tot0 - n); /* v2.31：轉的刀片數 = 顯示的刀數（超過 24 片才放備用），以前 10 片只轉 5 片 */ e.kn.length = 0; for (let i = 0; i < n; i++) e.kn.push({ a: i * 360 / n, uid: G.uid++, inP: false }); e.kres = res; e.kb = kb; e.koff = off; e.klen = len; e.bel = enemyEl(e); e._kn = n + res; e._kn0 = n + res; }
function miniSpawn() { const M = miniOf(), s = V2.seg || 0, a = Math.random() * TAU, k = Math.pow(Math.max(1, P.dmg / 20), .6) * (1 + .2 * s);
  const D = { id: 901, prefab: M.prefab, spd: 215, hp: Math.round(3000 * k), hpR: 0, dmg: 6 + s, elite: false, drop: [], bullets: 0, rot: 180, cd: 3 };
  const e = mkEnemy(D, clampB(P.x + Math.cos(a) * 900), clampB(P.y + Math.sin(a) * 900), 0); Object.assign(e, { mini: true, r: 95, et: M, skT: 3, skI: 0 }); giveBlades(e, s ? 10 : 6, miniTotal(s) - (s ? 10 : 6), BKEY[Math.min(BT_MAX, permTier())], 205, 115); FXQ.push({ k: 'bosstele', x: e.x, y: e.y }); V2.miniN = (V2.miniN || 0) + 1; }
function bossSpawn(B) {
  for (const q of EN) if (q.alive && !q.elite && q.vis) { q.alive = false; q.dvx = q.dvy = 0; q.dt = 0; q.flash = 1; DY.push(q); }
  const A = V2.altar; V2.arena = { x: A.x, y: A.y, up: 0 }; V2.altar = null;
  const loop = Math.floor(V2.seg / 8), /* v2.38：首領變 20 隻，血量曲線照舊按 8 關一輪算 */ sg = V2.seg, k = BOSS_HPK * (1 + 1.5 * loop) * (1 + .35 * sg + .03 * sg * sg) * (chapEnd(sg) ? 1.3 : 1); // v2.26：首領血量只看關卡，不再跟著你的傷害和刀數長（以前你升級牠也升級）
  const D = { id: 900, prefab: B.prefab, spd: B.spd, hp: Math.round(B.hp * k), hpR: 0, dmg: Math.round(B.dmg * (sg ? 1 + .15 * sg : .6)) + loop * 8, elite: false, drop: [], bullets: 0, rot: 180, cd: 3 };
  const e = mkEnemy(D, A.x, A.y, 0);
  Object.assign(e, { boss: true, BD: B, r: 150, vs: B.sc, bmesh: B.mesh, btint: null, ch: 0, chT: 0, skT: 2, skI: 0, r2: 0, batk: 0, b0: 0 });
  if (V2.bossFrac) { e.hp = Math.round(e.maxhp * V2.bossFrac); }
  const tot0b = V2.bossKn || bossTotal(sg); { const tot = tot0b; giveBlades(e, 12, Math.max(0, tot - 28), BKEY[Math.min(BT_MAX, Math.max(permTier() + 1, bossMinTier(sg)))], e.r + 150, 250); /* v2.38：首領的刀階只比你高 0～1 階 */ e.kn.length = 12; e.kn.forEach((q, i) => { q.a = i * 30; }); if (sg) for (let i = 0; i < 16; i++) e.kn.push({ a: i * 22.5, uid: G.uid++, inP: false, ring: 1 }); /* 第 1 關首領只有內圈刀 */ e.kres = Math.max(0, tot - e.kn.length); e.koff2 = e.r + 460; e.klen2 = 340; } e.kbm = sg < 2 ? 'blade3' : sg < 6 ? 'blade5' : 'blade6'; e._kn = undefined; e.loop = loop; e.vs *= chapEnd(sg) ? 1.5 : 1.25; if (!V2.bossAt[sg]) V2.bossAt[sg] = [bladeTotal(), tot0b]; { const ty = B.ty || 0; if (chapEnd(sg)) e.maxhp = Math.round(e.maxhp * 1.5); if (ty === 0) { e.maxhp = Math.round(e.maxhp * .75); } else if (ty === 1) e.maxhp = Math.round(e.maxhp * 1.35); else e.maxhp = Math.round(e.maxhp * .9); e.hp = V2.bossFrac ? Math.round(e.maxhp * V2.bossFrac) : e.maxhp; V2.bossSay = `${BTY[ty].n}：${BTY[ty].d}`; V2.bossSayN = (V2.bossSayN || 0) + 1; } if (!V2.bossT0) V2.bossT0 = G.t;
  V2.boss = e; FXQ.push({ k: 'bossin', x: e.x, y: e.y }); V2.bossSay = '★' + SIGN[B.sig] + ' · ' + TRN[B.tr]; V2.bossSayN = (V2.bossSayN || 0) + 1;
}
function bossRest(e, heal) { if (!e || e.rest) return false; e.rest = 1; e._rs = e.ch || e.stoneT > 0 ? (e._bs || e.BD.spd) : e.spd; e.ch = 0; e.gat = 0; e.drift = 0; if (e.stoneT > 0) { e.stoneT = 0; e.btint = null; } if (heal) e.hp = Math.min(e.maxhp, e.hp + e.maxhp * .05); V2.pull = null; V2.gust = null; V2.shots.length = 0; V2.slams.length = 0; return true; }
function bossFlee() { // 打不過：撤退。v2.34 起首領不消失：回祭壇中央休息、回一點血，一直顯示在地圖上
  const e = V2.boss; if (!e || G.state !== 'play' || e.rest) return false;
  bossRest(e, 1); V2.fleeCd = 8; V2.flees = (V2.flees || 0) + 1; P.inv = Math.max(P.inv, 1.5); FXQ.push({ k: 'flee' }); return true;
}

function bossDead(e) {
  V2.boss = null; V2.arena = null; V2.bossFrac = 0; V2.bossKn = 0; V2.bossKills++; V2.bossTimes.push(Math.round(G.t - V2.bossT0)); V2.bossT0 = 0; V2.pull = null; V2.seg++; V2.shots.length = 0; V2.slams.length = 0; V2.hs = Math.max(V2.hs, .16); V2.slow = 1.1; V2.clearT = 3.2;
  for (let i = 0; i < 14; i++) { const a = Math.random() * TAU, r = 60 + Math.random() * 260; dropItem(e.x + Math.cos(a) * r, e.y + Math.sin(a) * r, i < 4 ? DT.Coin3 : i < 9 ? DT.Coin2 : DT.Gem3); }
  for (let i = 0; i < 5; i++) dropItem(e.x + rnd(-200, 200), e.y + rnd(-200, 200), DT.Pellet); dropItem(e.x, e.y + 140, DT.Box3); dropItem(e.x - 60, e.y, DT.Weapon); if (W.knife) for (let i = 0; i < 8; i++) temperGain(W.knife);
  itemGift(); itemGift(); STORE.xbooks = xbookN() + 1; V2.xbookGot = (V2.xbookGot || 0) + 1; if (V2.seg > (STORE.best || 0)) { if (shouldAskReview(V2.seg)) V2.revAsk = true; STORE.xbooks = xbookN() + 2; STORE.books = bookN() + 1; V2.bookGot = (V2.bookGot || 0) + 1; V2.bookWhy = `第一次打過第 ${V2.seg} 關`; } STORE.best = Math.max(STORE.best || 0, V2.seg); if (chapEnd(V2.seg - 1)) { STORE.cards = Math.min(9, cardN() + 1); V2.cardGot = (V2.cardGot || 0) + 1; STORE.books = bookN() + 1; V2.bookGot = (V2.bookGot || 0) + 1; V2.bookWhy = '章末首領的獎勵'; } saveStore();
  V2.loot = `首領「${e.BD.n}」掉寶：大寶箱 · 零件箱 ×5 · 刀片泡泡 · 金幣 · 道具 ×2 · 磨刀 +8`; V2.lootN = (V2.lootN || 0) + 1;
  FXQ.push({ k: 'bossdead', x: e.x, y: e.y, n: e.BD.n });
}
// ---------- v2：商店（金幣的用途；價格是初值） ----------
const PAINT = [['經典紅', null, 0], ['警車藍', [.45, .7, 1.9], 8000], ['高爾夫綠', [.5, 1.6, .6], 8000], ['校車黃', [1.9, 1.6, .4], 8000], ['葡萄紫', [1.4, .6, 1.9], 8000], ['午夜黑', [.35, .35, .42], 15000]];
const SHOP = [
  { id: 'blades', n: '多帶 2 片刀', d: '下一局開場就多 2 片刀', price: 1500, boost: 'blades' },
  { id: 'horn', n: '改裝喇叭', d: '下一局技能 1 冷卻縮短 40%', price: 2000, boost: 'horn' },
  { id: 'card', n: '復活卡（每天限買 1 張）', get d() { return `全隊倒下時用 1 張原地復活（持有 ${cardN()} 張）`; }, price: CARD_PRICE, can() { return STORE.cardDay !== today(); }, buy() { STORE.cards = cardN() + 1; STORE.cardDay = today(); } },
];
function shopBuy(it) { if ((STORE.coins || 0) < it.price || (it.can && !it.can())) return false; if (it.boost) { STORE.boost = STORE.boost || {}; if (STORE.boost[it.boost]) return false; STORE.boost[it.boost] = 1; } else it.buy(); STORE.coins -= it.price; saveStore(); return true; }
// v2.31 車型（外觀，不影響數值）：經典割草機以外都要買
const CARS = [{ id: 'mower', n: '經典割草機', d: '每個英雄自己的原裝車', price: 0 }, { id: 'police', n: '警車', d: '黑白車身、紅藍警燈', price: 12000 }, { id: 'golf', n: '高爾夫球車', d: '白車頂棚、後面插球桿袋', price: 12000 }, { id: 'bus', n: '校車', d: '黃色車身、停車牌', price: 20000 }, { id: 'ice', n: '冰淇淋車', d: '粉紅車身、車頂大甜筒', price: 20000 }, { id: 'fire', n: '消防車', d: '紅車、雲梯、水箱', price: 30000 }, { id: 'monster', n: '怪獸卡車', d: '超大輪胎、火焰彩繪', price: 40000 }];
function carId() { const c = STORE.car || 'mower'; return CARS.some(x => x.id === c) && (c === 'mower' || (STORE.cars || []).includes(c)) ? c : 'mower'; }
function carBuy(id) { const C0 = CARS.find(x => x.id === id); if (!C0) return false; STORE.cars = STORE.cars || []; if (id === 'mower' || STORE.cars.includes(id)) { STORE.car = id; saveStore(); return true; } if ((STORE.coins || 0) < C0.price) return false; STORE.coins -= C0.price; STORE.cars.push(id); STORE.car = id; saveStore(); return true; }
function paintBuy(i) { STORE.paints = STORE.paints || [0]; if (STORE.paints.includes(i)) { STORE.paint = i; saveStore(); return true; } if ((STORE.coins || 0) < PAINT[i][2]) return false; STORE.coins -= PAINT[i][2]; STORE.paints.push(i); STORE.paint = i; saveStore(); return true; }

const _collect = collect;
collect = function (p) { if (p.ench) { V2.ench = { f: p.ench.f, g: p.ench.g, t: 30 }; V2.enchN = (V2.enchN || 0) + 1; ftxt(P.x, P.y + 260, BFAM[p.ench.f].n + ' ' + '附魔' + ' 30s', BFAM[p.ench.f].c); FXQ.push({ k: 'tierup', t: bladeTier() }); AU.S.streak(3); return; } if (p.tt) { V2.tempTier = Math.min(BT_MAX, Math.max(p.tt, baseTier() + 1)); /* v2.38：限時好刀一定比你現在的刀高至少 1 種 */ V2.tempT = 22; V2.tempN = (V2.tempN || 0) + 1; FXQ.push({ k: 'tierup', t: p.tt }); } if (p.k === DT.Weapon) questAdd('bub', 1); if (p.spd) { V2.hasteT = Math.max(V2.hasteT, 6); FXQ.push({ k: 'blink', x: P.x, y: P.y }); ftxt(P.x, P.y + 220, '加速！', '#7ee3ff'); AU.S.streak(2); return; } if (p.k === DT.Weapon) { V2.nextGain = p.bn || 0; btOffer(p.bt); } _collect(p); };
/* 撿到刀片泡泡：比你現在的刀高級就自動換上，不問 */
function btOffer(bt) { } /* v2.38：撿到的刀片泡泡、怪爆的刀只加刀數，不改刀的種類（種類只靠升級；限時泡泡另外處理） */
function btPick(yes) { const bt = V2.btAsk; V2.btAsk = null; if (G.state === 'btpick') G.state = 'play'; if (!bt) return; if (yes) { V2.bt = { f: bt.f, g: bt.g }; V2.btN = (V2.btN || 0) + 1; FXQ.push({ k: 'tierup', t: bladeTier() }); } else (V2.btNo || (V2.btNo = {}))[bt.f] = G.t + 30; }
// ---------- v2：外送菜單（局內用這一局撿到的金幣買；價格是初值） ----------
const MENU = [
  { n: '烤火雞', d: '回復 50% 生命（放進背包）', price: 150, ic: 'turkey', bag: 'turkey', buy() { eatChicken(); } },
  { n: '磁鐵', d: '把附近一大圈的寶石吸過來（放進背包）', price: 100, ic: 'magnet', bag: 'mag', buy() { dropItem(P.x, P.y, DT.Magnet); } },
  { n: '兩片刀', d: '多 2 片刀（放進背包）', price: 200, ic: 'disc', bag: 'b2', buy() { if (W.knife) { W.knife.pickUp(); W.knife.pickUp(); } } },
  { n: '煙火彈', d: '清掉畫面上的雜草（放進背包）', price: 450, ic: 'bomb', bag: 'bomb', buy() { dropItem(P.x, P.y, DT.Nuke); } },
  { n: '限時神刀', d: '刀片升兩階，持續 30 秒（放進背包）', price: 220, ic: 'disc', bag: 'tier', buy() { V2.tempTier = Math.min(BT_MAX, baseTier() + 2); V2.tempT = 30; V2.tempN = (V2.tempN || 0) + 1; FXQ.push({ k: 'tierup', t: V2.tempTier }); } },
  { n: '十片刀', d: '多 10 片刀（放進背包）', price: 300, ic: 'disc', bag: 'b10', buy() { V2.bank = Math.min(bladeCap() - VIS_BLADES, V2.bank + 10); } },
  { n: '護盾', d: '8 秒內不會受傷（放進背包）', price: 150, ic: 'shield', bag: 'shd', buy() { V2.shieldT = 8; } },
  { n: '加速', d: '15 秒內移動加快 60%（放進背包）', price: 80, ic: 'magnet', bag: 'haste', buy() { V2.hasteT = 15; } },
];
// ---------- v2.16：物品格（平時在商店用金幣買，帶進局內點格子用；價格和冷卻是初值） ----------
const ITEM = [
  { k: 'leg', n: '雞腿', d: '回復 40% 生命', price: 600, cd: 8, ic: 'leg', use() { P.hp = Math.min(P.maxHp, P.hp + Math.ceil(P.maxHp * .4)); FXQ.push({ k: 'heal' }); ftxt(P.x, P.y + 200, '+40%', '#7dff7a'); } },
  { k: 'mag', n: '磁鐵', d: '把附近一大圈的寶石吸過來', price: 400, cd: 15, ic: 'magnet', use() { dropItem(P.x, P.y, DT.Magnet); } },
  { k: 'shd', n: '護盾', d: '8 秒內不會受傷', price: 800, cd: 25, ic: 'shield', use() { V2.shieldT = Math.max(V2.shieldT || 0, 8); V2.fxT = Math.max(V2.fxT || 0, 1); } },
  { k: 'bomb', n: '煙火彈', d: '清掉畫面上的雜草', price: 1400, cd: 30, ic: 'bomb', use() { dropItem(P.x, P.y, DT.Nuke); } },
  { k: 'turkey', n: '烤火雞', d: '回復 50% 生命', bagOnly: 1, cd: 8, ic: 'turkey', use() { eatChicken(); } },
  { k: 'b2', n: '兩片刀', d: '多 2 片刀', bagOnly: 1, cd: 1, ic: 'disc', use() { if (W.knife) { W.knife.pickUp(); W.knife.pickUp(); } } },
  { k: 'b10', n: '十片刀', d: '多 10 片刀', bagOnly: 1, cd: 1, ic: 'disc', use() { V2.bank = Math.min(bladeCap() - VIS_BLADES, (V2.bank || 0) + 10); } },
  { k: 'tier', n: '限時神刀', d: '刀片升兩階，持續 30 秒', bagOnly: 1, cd: 30, ic: 'disc', use() { V2.tempTier = Math.min(BT_MAX, baseTier() + 2); V2.tempT = 30; V2.tempN = (V2.tempN || 0) + 1; FXQ.push({ k: 'tierup', t: V2.tempTier }); } },
  { k: 'haste', n: '加速', d: '15 秒內移動加快 60%', bagOnly: 1, cd: 15, ic: 'magnet', use() { V2.hasteT = 15; } },
], ITEM_MAX = 9, QUICK = 4; // 前 4 個放在物品欄，其餘只在背包
function bagN(k) { return inv()[k] || 0; }
function today() { const d = new Date(); return d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0'); }
function teamJoin(id) { const i = HERO.findIndex(h => h.id === id); if (i < 0 || !V2.team || V2.team.length >= TEAM_MAX || V2.team.some(t => t.H.id === id)) return false; V2.team.push({ i, H: HERO[i], f: 1, dead: false, skCd: [0, 0, 0], horn: 0 }); return true; }
// v2.32 引導評論：只在成就時刻（第一次打過第 3 關以後的新關卡），距上次至少 30 天，最多 3 次；直接叫系統評分，不先問滿意度、不給獎勵
function shouldAskReview(seg, now) { now = now || Date.now(); if (seg < 3) return false; if ((STORE.revN || 0) >= 3) return false; if (STORE.revAt && now - STORE.revAt < 30 * 864e5) return false; STORE.revAt = now; STORE.revN = (STORE.revN || 0) + 1; return true; }
function bookN() { return STORE.books || 0; } // 技能書：1 本直接把任何一個技能升 1 級
function give(R) { if (R.books) STORE.books = bookN() + R.books; if (R.xbooks) STORE.xbooks = xbookN() + R.xbooks; if (R.coins) STORE.coins = (STORE.coins || 0) + R.coins; if (R.cards) STORE.cards = cardN() + R.cards; if (R.items) { const b = inv(); for (const k in R.items) b[k] = (b[k] || 0) + R.items[k]; } if (R.heroes) { STORE.own = STORE.own || []; for (const id of R.heroes) if (!STORE.own.includes(id)) STORE.own.push(id); } }
function rewardText(R) { const a = []; if (R.xbooks) a.push('經驗書 ×' + R.xbooks); if (R.heroes) a.push('英雄 ' + R.heroes.map(id => HERO.find(h => h.id === id).n).join('、')); if (R.cards) a.push('復活卡 ×' + R.cards); if (R.books) a.push('技能書 ×' + R.books); if (R.items) for (const k in R.items) a.push(ITEM.find(i => i.k === k).n + ' ×' + R.items[k]); if (R.coins) a.push(`${R.coins.toLocaleString('en-US')} 金幣`); return a.join('、'); }
// 每日簽到：7 天一輪，漏一天不重置；只認比上次更晚的日期，往回調時鐘不會多領。一週共 6,000 金幣、幾個道具、1 張復活卡
const DAILY = [{ coins: 1000 }, { items: { leg: 2 } }, { coins: 2000 }, { items: { shd: 1, mag: 1 } }, { coins: 3000 }, { items: { bomb: 1, leg: 2 } }, { cards: 1 }];
function dailyState() { const d = STORE.daily || (STORE.daily = { n: 0, last: '' }); return { i: d.n % 7, can: today() > d.last, n: d.n }; }
function dailyClaim() { const s = dailyState(); if (!s.can) return null; const R = DAILY[s.i]; give(R); STORE.daily.n++; STORE.daily.last = today(); saveStore(); return R; }
// 內購商品（App Store Connect 上的商品 ID）。到帳只由 App 殼通知「這筆交易已付款」觸發；同一筆交易只發一次
const PID = 'com.laura.spinmower.';
const PROD = { [PID + 'hero.baby']: { n: '寶寶', heroes: ['baby'] }, [PID + 'hero.earl']: { n: '厄爾爺爺', heroes: ['earl'] }, [PID + 'hero.santa']: { n: '聖誕老人', heroes: ['santa'] }, [PID + 'hero.all']: { n: '英雄全包', heroes: ['baby', 'earl', 'santa'] },
  [PID + 'xbooks5']: { n: '經驗書 ×5', xbooks: 5 }, [PID + 'xbooks20']: { n: '經驗書 ×20', xbooks: 20 },
  [PID + 'books3']: { n: '技能書 ×3', books: 3 }, [PID + 'books10']: { n: '技能書 ×10', books: 10 }, [PID + 'revive5']: { n: '復活卡 ×5', cards: 5 }, [PID + 'revive20']: { n: '復活卡 ×20', cards: 20 }, [PID + 'coins1']: { n: '金幣 ×8,000', coins: 8000 }, [PID + 'coins2']: { n: '金幣 ×45,000', coins: 45000 }, [PID + 'coins3']: { n: '金幣 ×120,000', coins: 120000 }, /* v2.37：金幣包（單價：8.1k / 9.0k / 12.0k 每美元，大包更划算；新手包仍最划算且限購一次） */ [PID + 'starter']: { n: '新手包', cards: 5, items: { leg: 3, mag: 3, shd: 3, bomb: 3 }, coins: 30000, once: 'starter' } };
function iapGrant(pid, tid) { const R = PROD[pid]; if (!R || !tid) return false; STORE.tx = STORE.tx || []; if (STORE.tx.includes(tid)) return true; if (!(R.once && STORE[R.once])) give(R); if (R.once) STORE[R.once] = 1; STORE.tx.push(tid); if (STORE.tx.length > 300) STORE.tx.shift(); saveStore(); return true; }
function inv() { return STORE.inv || (STORE.inv = { leg: 2, mag: 1 }); } // 第一次玩送 2 隻雞腿、1 個磁鐵
function itemN(i) { return inv()[ITEM[i].k] || 0; }
function itemBuy(i) { const it = ITEM[i], b = inv(); if ((b[it.k] || 0) >= ITEM_MAX || (STORE.coins || 0) < it.price) return false; STORE.coins -= it.price; b[it.k] = (b[it.k] || 0) + 1; saveStore(); return true; }
function itemUse(i) { const it = ITEM[i], b = inv(); if (G.state !== 'play' || !P || P.hp <= 0 || !(b[it.k] > 0) || V2.itCd[i] > 0) return false; if ((it.k === 'leg' || it.k === 'turkey') && P.hp >= P.maxHp) return false; b[it.k]--; V2.itCd[i] = it.cd; it.use(); V2.itemsUsed = (V2.itemsUsed || 0) + 1; saveStore(); return true; }
function itemGift() { const c = ITEM.map((it, i) => i).filter(i => !ITEM[i].bagOnly && itemN(i) < ITEM_MAX); if (!c.length) return; const i = c[Math.floor(Math.random() * c.length)], b = inv(); b[ITEM[i].k] = (b[ITEM[i].k] || 0) + 1; V2.giftI = i; V2.giftN = (V2.giftN || 0) + 1; saveStore(); }
function menuBuy(i, now) { const it = MENU[i]; if (!P || P.coins < it.price) return false; if (it.bag && !now && bagN(it.bag) >= ITEM_MAX) return false; P.coins -= it.price; if (it.bag && !now) { inv()[it.bag] = bagN(it.bag) + 1; saveStore(); } else it.buy(); V2.bought = (V2.bought || 0) + 1; return true; }
// 升級指南要用的資料
function guideData() {
  const T = bladeTier(), lv = skillLv(201), nextBy = T >= BLADE_TIER.length - 1 ? '' : lv < 5 ? `升級時選「割草刀片」（現在 ${lv} 級）` + (V2.temper < 10 ? `，或再撿 ${Math.max(0, temperNeed() * (3 - V2.temper % 3) - V2.pickN)} 把掉落的刀` : '') : V2.temper < 10 ? `和精英對砍，撿 ${temperNeed() - V2.pickN} 把掉落的刀淬鍊` : '';
  const X = BLADE_X[T], NX = BLADE_X[T + 1];
  return { T, name: BLADE_TIER[T][0], dur: X.dur, gear: X.gear, ult: X.ult, nx: NX, next: BLADE_TIER[T + 1] || null, nextBy: (nextBy ? nextBy + '；' : '') + '過關後也可以花金幣鍛造' + (tierCap() <= T ? `（這一關最高到 ${tierCap() + 1} 階，每 3 關開放一階）` : ''), kills: V2.bladeKills % KILLS_PER_PICK, has: BLADE_TIER.slice(1, T + 1).map(b => b[3]),
    evo: Object.keys(EVO).map(id => { id = +id; const E = EVO[id]; return { w: OSK[id].n, p: OSK[E.pas].n, n: E.n, d: E.d, lv: skillLv(id), hasW: P.sk.has(id), hasP: P.sk.has(E.pas), done: P.evo.has(id) }; }) };
}

function castUlt(T, power) { const UX = BLADE_X[T] || {}, u = UX.u || T; power *= UX.k || 1; /* v2.38：第 7 種起的大招沿用前 6 種的型，威力更大 */ V2.fxT = Math.max(V2.fxT || 0, 1.2);
  V2.ultCd = ULT_CD; V2.ultN++; V2.ultT = T; FXQ.push({ k: 'ult', T }); V2.hs = Math.max(V2.hs, .07);
  if (u === 1) V2.waves.push({ x: P.x, y: P.y, r: 60, max: 760, p: power * 1.6, hit: new Set(), c: 1 });
  if (u === 2) { const sl = onScreenList(); for (let i = 0; i < 9; i++) { const e = sl.length ? pick(sl) : null, a = Math.random() * TAU, r = 150 + Math.random() * 420; V2.rain.push({ x: e ? e.x + rnd(-60, 60) : P.x + Math.cos(a) * r, y: e ? e.y + rnd(-60, 60) : P.y + Math.sin(a) * r, t: .3 + i * .09, t0: .3 + i * .09, p: power * 1.4 }); } }
  if (u === 3) V2.breath = { t: 1.6, a: (W.knife.arr[0] ? W.knife.arr[0].a : 0), tk: 0, p: power * .45 };
  if (u === 4) V2.waves.push({ x: P.x, y: P.y, r: 60, max: 620, p: power * 2.2, hit: new Set(), c: 4, coin: true });
  if (u === 5) for (let i = 0; i < 16; i++) { const a = i / 16 * TAU; V2.stars.push({ x: P.x + Math.cos(a) * 120, y: P.y + Math.sin(a) * 120, dx: Math.cos(a), dy: Math.sin(a), t: 1.1, power: power * 1.2, hit: new Set(), c: i }); }
  if (u === 6) { const sl = onScreenList().sort(() => Math.random() - .5).slice(0, 6); for (const e of sl) LZ.push({ x: e.x, y: e.y, t: 0, power: power * 2.2, r: 190, hit: new Set(), scale: 1.6 }); AU.S.zap(); }
}

// v2.16：復活要用復活卡（局外持有，商店用金幣買；每局最多用 REV_MAX 張）。新玩家送 3 張，章末首領掉 1 張
function cardN() { if (typeof STORE.cards !== 'number') STORE.cards = 3; return STORE.cards; }
function reviveLeft() { return Math.max(0, REV_MAX - (V2.revN || 0)); }
function heroDownSwap(j) { const T = V2.team; if (G.state === 'herodown') G.state = 'play'; V2.downN++; V2.downName = T[V2.cur].H.n; V2.hs = Math.max(V2.hs, .12); swapHero(j, true); }
function heroDownNext() { return V2.team && V2.team[V2.downJ] ? V2.team[V2.downJ].H.n : ''; }
/* v2.38：已經換人之後，也能在局內商店用復活卡把倒下的隊友救回來（半血） */
function teamDead() { return (V2.team || []).filter((t, j) => t.dead && j !== V2.cur); }
function reviveTeammate() { const D = teamDead(); if (!D.length || cardN() <= 0 || reviveLeft() <= 0) return false; STORE.cards--; V2.revN++; saveStore(); for (const t of D) { t.dead = false; t.f = .5; } return true; }
function reviveAccept() { if (G.state === 'herodown') { if (cardN() <= 0 || reviveLeft() <= 0) return false; STORE.cards--; V2.revN++; saveStore(); G.state = 'play'; P.hp = P.maxHp; P.inv = 3; return true; } if (G.state !== 'revive' || cardN() <= 0 || reviveLeft() <= 0) return false; STORE.cards--; V2.revN++; saveStore(); revive(); return true; }
function reviveDecline() { G.state = 'result'; G.won = false; }

// ---------- v2：英雄（各有被動、喇叭技、局內 5/10/15 級解鎖的專屬路線）和割草機升級。數字是初值 ----------
const HERO = [ // v2.16：漢克、芭布是初始英雄；其餘用金幣解鎖，或打到指定關數免費解鎖（stage）。順序就是選單順序
  { id: 'hank', n: '漢克老爸', mesh: 'm_dad', sc: 1.5, price: 0, tag: '初始', d: '紅帽老爸、紅色割草機。草坪割得越多，打得越痛（每 10% 傷害 +2%）', horn: '別碰我的草坪：震開、震暈周圍 2 秒，敵人掉 20% 的刀', perks: [[5, '強迫症：覆蓋率加成加倍'], [10, '備用刀：多 2 片刀'], [15, '大嗓門：喇叭冷卻減半']] },
  { id: 'barb', n: '芭布', mesh: 'm_barb', sc: 1.5, price: 0, tag: '初始', d: '粉色遮陽帽、白頂高爾夫球車。開場就帶飛天球桿；撿到的金幣 +30%', horn: '開球！：往前打出七顆穿透的高爾夫球，周圍敵人掉 20% 的刀', perks: [[5, '加購球桿：飛天球桿升 2 級'], [10, '折價券：金幣加成變 +60%'], [15, '揮桿教練：喇叭冷卻減半']] },
  { id: 'baby', n: '寶寶', mesh: 'm_baby', sc: 1.6, price: 60000, stage: 4, tag: '進階', d: '大頭、奶嘴、三輪學步車。跑得快 25%、刀片轉速 +40%、每秒回 1% 生命；但生命少 30%。技能自帶護盾和無敵', horn: '大哭：超大範圍震暈 3 秒並重傷，敵人掉 20% 的刀', perks: [[5, '學步車：直接輾過碰到的雜草'], [10, '哭更大聲：範圍 +50%'], [15, '大奶瓶：回血加倍']] },
  { id: 'earl', n: '厄爾爺爺', mesh: 'm_earl', sc: 1.45, price: 150000, stage: 8, tag: '進階', d: '草帽、白鬍子、綠色老拖拉機。生命 +40%、直接輾過雜草；但慢 10%', horn: '汽笛：全畫面的敵人停住 2.5 秒、掉 20% 的刀', perks: [[5, '鐵牛：護甲 +5'], [10, '排氣管噴火：開過的地方留下火焰'], [15, '老當益壯：每秒回 2% 生命']] },
  { id: 'santa', n: '聖誕老人', mesh: 'm_santa', sc: 1.5, price: 400000, stage: 0, tag: '傳說', d: '聖誕帽、禮物袋、鹿角車。每 20 秒丟一份禮物；刀片命中 25% 機率結冰；傷害 +15%、開場多 6 片刀', horn: 'Ho Ho Ho：全畫面結冰 3 秒，敵人掉 20% 的刀', perks: [[5, '加班：禮物改成每 10 秒一份'], [10, '碎冰：結冰的雜草多受 50% 傷害'], [15, '暴風雪：每 8 秒自動結冰周圍']] },
];
const MOW = [{ k: 'armor', n: '保險桿（防禦）', d: '每次受到的傷害 −2' }, { k: 'blink', n: '閃現', d: '距離 +80、冷卻 −0.4 秒' }, { k: 'edge', n: '磨刀石（刀片）', d: '刀片傷害 +10%' }, { k: 'rack', n: '刀架（刀片）', d: '開場多帶 6 片刀' }, { k: 'eng', n: '引擎', d: '傷害 +8%' }, { k: 'deck', n: '刀盤', d: '刀長和割草範圍 +8%' }, { k: 'tank', n: '車架', d: '生命 +12%' }], MOW_MAX = 10;
// ---------- v2.16：英雄數值、隊伍、局內換人 ----------
const TEAM_MAX = 3, SWAP_CD = 6;
const HSTAT = { hank: [1, 1, 1], barb: [1, 1, 1], baby: [.7, 1, 1.25], earl: [1.4, 1, .9], santa: [1, 1.15, 1] }; // 生命、傷害、移速倍率
const HVS = { hank: 2, barb: 0, baby: 2, earl: 1, santa: 0 }; // 剋制哪一型首領（BTY 的索引）：對牠傷害 +30%
function heroK(H) { const hl = mowLv('h_' + H.id), k = HSTAT[H.id] || [1, 1, 1]; return [k[0] * (1 + .05 * hl), k[1] * (1 + .04 * hl), k[2]]; } // v2.31：英雄 1~30 級，每級生命 +5%、傷害 +4%、技能 +4%
function baseStats() { const st = metaStats(); return { hp: st.maxHp * (1 + .06 * mowLv('tank')), dmg: st.damagePoint * (1 + .04 * mowLv('eng')), spd: st.moveSpeed, armor: st.armor + mowLv('armor') }; }
// v2.22 戰力：把英雄等級、裝備（零件）、割草機升級、技能等級折成一個數字，和每一關的「推薦戰力」比，讓玩家知道該去升級什麼
function heroPower(i) { const H = HERO[i], S = heroStats(i); let sk = 0; for (let k = 0; k < 4; k++) sk += skLv(k, H); return Math.round(S.hp + S.dmg * 10 + S.armor * 15 + sk * 15 + mowRaw('forge') * 40 + mowRaw('edge') * 40 + mowRaw('rack') * 25 + mowRaw('deck') * 25 + mowRaw('blink') * 15); }
function stagePower(s) { return Math.round((700 + 150 * s + 8 * s * s) / 10) * 10; } // v2.26：用機器人實測校準 —— 戰力到這個數，大約一半的局能打過這一關 // 跟怪物血量曲線同一條式子，開 0.75 次方（局內成長會補一部分）
function myPower() { return heroPower(HERO.indexOf(typeof G !== 'undefined' && G.state !== 'title' && V2.hero ? V2.hero : hero())); }
function heroStats(i, dl, dk) { const k0 = STORE.mow || {}, H = HERO[i]; let r; if (dk) { const o = k0[dk] || 0; STORE.mow = Object.assign({}, k0, { [dk]: o + dl }); } const B = baseStats(), k = heroK(H); r = { hp: Math.ceil(Math.ceil(B.hp) * k[0]), dmg: Math.ceil(Math.ceil(B.dmg) * k[1]), spd: Math.round(B.spd * k[2]), armor: B.armor }; STORE.mow = k0; return r; } // dk、dl：假設某項升級多 dl 級時的數值（給「升級前 → 升級後」用）
// 過關畫面裡升級之後，把新的數值套回這一局（生命上限變多時，多出來的直接補上）
function rebase() { if (!P || !V2.team) return; const B = baseStats(), h0 = P.maxHp; V2.baseHp = Math.ceil(B.hp); V2.baseDmg = Math.ceil(B.dmg); P.armor += mowLv('armor') - (V2.armor0 || 0); V2.armor0 = mowLv('armor'); V2.deck = 1 + .04 * mowLv('deck'); applyHero(); if (P.maxHp > h0) P.hp = Math.min(P.maxHp, P.hp + (P.maxHp - h0)); }
function teamList() { const cur = HERO.indexOf(hero()), t = [cur]; for (let i = 0; i < HERO.length && t.length < TEAM_MAX; i++) if (i !== cur && heroOpen(i)) t.push(i); return t; }
function applyHero(init) { const T = V2.team[V2.cur], k = heroK(T.H), r = init ? 1 : P.maxHp / P.baseMaxHp, mr = init ? 1 : P.move / P.baseMove; V2.hero = T.H;
  P.baseMaxHp = Math.ceil(V2.baseHp * k[0]); P.maxHp = Math.ceil(P.baseMaxHp * r); P.baseMove = V2.baseMove * k[2]; P.move = P.baseMove * mr; P.dmg = Math.ceil(V2.baseDmg * k[1]); for (const w of W.list) w.reset(); }
function swapHero(j, forced) { const T = V2.team; if (!T || !T[j] || j === V2.cur || T[j].dead || !P) return false; if (!forced && (G.state !== 'play' || V2.swapCd > 0)) return false;
  const a = T[V2.cur]; a.f = forced ? 0 : Math.max(.01, P.hp / P.maxHp); a.dead = !!forced; a.skCd = V2.skCd; a.horn = P.hornCd;
  V2.cur = j; const b = T[j]; runSwap(a, b); applyHero(); reapplyPassives(); P.hp = Math.max(1, Math.round(b.f * P.maxHp)); V2.skCd = b.skCd; P.hornCd = b.horn; V2.swapCd = SWAP_CD; P.inv = Math.max(P.inv || 0, forced ? 2.5 : .8); V2.swapN++; V2.fxT = Math.max(V2.fxT || 0, 1.2);
  FXQ.push({ k: 'blink', x: P.x, y: P.y }); FXQ.push({ k: 'perk' }); ftxt(P.x, P.y + 230, b.H.n + ' 上場！', '#ffe36a'); return true; }
// v2.31：隊伍裡每個英雄有自己的局內等級、經驗、升級選到的武器和被動；刀片（201）全隊共用
function runSnap() { return { lv: P.lv, exp: P.exp, need: P.need, sk: new Map(P.sk), weps: P.weps.slice(), pas: P.pas.slice() }; }
function runFresh(H) { const m = new Map([[201, P.sk.get(201) || 1]]), w = [201]; if (H.id === 'barb') { m.set(204, 1); w.push(204); } return { lv: 1, exp: 0, need: OEXP[1] || OEXP[OEXP.length - 1], sk: m, weps: w, pas: [] }; }
function runSwap(a, b) { a.run = runSnap(); const R = b.run || runFresh(b.H), kl = P.sk.get(201) || 1; P.lv = R.lv; P.exp = R.exp; P.need = R.need; P.sk = new Map(R.sk); P.sk.set(201, kl); P.weps = R.weps.slice(); P.pas = R.pas.slice(); if (!P.weps.includes(201)) P.weps.unshift(201);
  W.list = W.list.filter(w => w.id === 201); for (const id of P.weps) if (id !== 201) equipWeapon(id); }
function reapplyPassives() { P.move = P.baseMove; P.cdBonus = 0; P.magnet = OG.magnetRange; P.magnetSq = P.magnet * P.magnet; P.expBonus = P.baseExp; P.lucky = P.baseLucky; P.maxHp = P.baseMaxHp; P.restore = P.baseRestore;
  P.sk.forEach((lv, id) => { if (id < 101 || id > 107) return; const p = OSK[id].p[lv - 1]; switch (id) { case 101: P.move = P.baseMove * (1 + p); break; case 102: P.cdBonus = p; break; case 103: P.magnet = OG.magnetRange * (1 + p); P.magnetSq = P.magnet * P.magnet; break; case 104: P.expBonus = P.baseExp + p; break; case 105: P.lucky = P.baseLucky + p; break; case 106: P.maxHp = P.baseMaxHp * (1 + p); break; case 107: P.restore = P.baseRestore + p; break; } });
  for (const w of W.list) w.reset(); }
function swapNext() { const T = V2.team; if (!T) return false; for (let d = 1; d < T.length; d++) { const j = (V2.cur + d) % T.length; if (!T[j].dead) return swapHero(j); } return false; }
const _gameFail = gameFail;
gameFail = function () { const T = V2.team; if (T && P && G.state === 'play') for (let d = 1; d < T.length; d++) { const j = (V2.cur + d) % T.length; if (!T[j].dead) { if ((cardN() > 0 || (window.IAPOK && window.IAPOK(PID + 'revive5'))) && reviveLeft() > 0 && !window.NORENDER) { V2.downJ = j; G.state = 'herodown'; return; } /* v2.38：英雄倒下先問要不要用復活卡，不要就換人 */ heroDownSwap(j); return; } } _gameFail(); }; // 場上英雄倒下：還有隊友就自動換人，全倒才算輸
// v2.17：技能傷害不再只是「傷害 × 幾倍」（到後面像刮痧）：會跟關卡成長，對精英按最大生命的比例；並且會直接砍掉敵人的刀
// v2.18：每個技能可以單獨升級（0 = 喇叭技能，1、2 = 第二、三顆）。每級效果 +10%、冷卻 −5%，最高 5 級
const SK_MAX = 29; // v2.31：技能 1~30 級（存檔 0~29）。每 5 級一個突破，要技能書
function skKey(i, H) { return 'k' + i + '_' + (H || V2.hero).id; }
function skLv(i, H) { return mowRaw(skKey(i, H)); }
/* v2.38：技能升級要明顯影響戰局。每級效果 +12%（以前 8%），每 5 級突破再 +20%、冷卻再 −4%、每下多砍 1 片刀。30 級效果約 5.7 倍（以前 3.3 倍） */
function skBrk(l) { return Math.floor((l + 1) / 5); }
function skXOf(l) { return 1 + .12 * l + .2 * skBrk(l); }
function skX() { return skXOf(skLv(V2.skCur || 0)); } /* 目前正在放的那個技能的等級加成 */
function skCdK(i, H) { const l = skLv(i, H); return Math.max(.45, 1 - .015 * l - .04 * skBrk(l)); }
function skCdOf(i, H) { H = H || V2.hero; const base = i === 0 ? ((P && G.state !== 'title' && H === V2.hero && P.hornMax) || HORN_CD) : HSK[H.id].sk[i - 1].cd * heroCdK(H); return base * skCdK(i, H); }
function skillK() { return (1 + .04 * mowRaw('h_' + V2.hero.id)) * skX(); } // 英雄每升 1 級，技能效果 +3%；技能自己每級再 +10%
function skillHit(e, mul, col) { mul *= skillK(); const base = P.dmg * mul * (1 + .3 * (V2.seg || 0)), pct = e.boss ? .02 : e.mini ? .06 : e.elite || e.capt ? .12 : e.rank ? .5 : 1; /* v2.20：技能多了一個，對首領和精英的比例傷害下調 */ hitEnemy(e, Math.max(base, e.maxhp * pct * mul / 6), 'sk', col || '#ffe36a'); }
function stripBlades(e, frac) { const tot = e.kn.length + (e.kres || 0); if (!tot || !e.alive) return 0; let n = Math.min(Math.max(1, Math.round(tot * frac)), tot - (e.boss ? 6 : 0)); if (n <= 0) return 0; let k = n; const r = Math.min(k, e.kres || 0); e.kres = (e.kres || 0) - r; k -= r; if (k > 0) e.kn.splice(0, Math.min(k, e.kn.length)); V2.stripN = (V2.stripN || 0) + n; e.flash = 1; return n; }
function stripArea(R, frac, bossFrac) { let cut = 0; for (const e of EN) { if (!e.alive || !(e.kn.length || e.kres)) continue; if (R > 0 ? (e.x - P.x) ** 2 + (e.y - P.y) ** 2 > R * R : !e.vis) continue; cut += stripBlades(e, (e.boss ? bossFrac : frac) * skillK()); } if (cut) ftxt(P.x, P.y + 280, `砍掉 ${cut} 片刀`, '#7ee3ff'); V2.lastCut = cut; return cut; }
function heroOpen(i) { const H = HERO[i]; return !!H && (!H.price || !!window.__ALLHERO || (STORE.own || []).includes(H.id) || (H.stage > 0 && (STORE.best || 0) >= H.stage)); }
function hero() { const i = HERO.findIndex(h => h.id === STORE.heroId); return i >= 0 && heroOpen(i) ? HERO[i] : HERO[0]; }
function heroBuy(i) { const H = HERO[i]; if (!H) return false; if (!heroOpen(i)) { if ((STORE.coins || 0) < H.price) return false; STORE.coins -= H.price; STORE.own = STORE.own || []; STORE.own.push(H.id); } STORE.heroId = H.id; saveStore(); return true; }
// v2.17：局外升級收斂。割草機 7 項從 10 級改成 5 級、每級效果是以前的 2 倍；英雄技能等級併進英雄等級（3/5/7/10 級有里程碑）
const MOW_KEYS = ['armor', 'blink', 'edge', 'rack', 'eng', 'deck', 'tank'];
function mowRaw(k) { return (STORE.mow || {})[k] || 0; } // 存檔裡的級數
function mowLv(k) { const r = mowRaw(k); return MOW_KEYS.includes(k) ? r * 2 : r; } // 算效果用的級數
function mowMax(k) { return k.startsWith('h_') ? 29 : /^k\d_/.test(k) ? SK_MAX : k === 'forge' ? 18 : 5; } /* 技能 k0_/k1_/k2_ 也是 5 級 */
function mowCost(k) { const r = mowRaw(k); return k.startsWith('h_') ? 0 : /^k\d_/.test(k) ? Math.round(500 * Math.pow(1.17, r) * (skHalf() ? .5 : 1) / 50) * 50 : k === 'forge' ? Math.round(1500 * Math.pow(1.28, r) / 50) * 50 : 1000 * Math.pow(4, r); }
function xbookN() { return STORE.xbooks || 0; } // 經驗書：英雄升級要用
function xbookNeed(k) { return k.startsWith('h_') ? 1 + Math.floor(mowRaw(k) / 5) : 0; } // 英雄每級要 1 本，每 5 級多 1 本
function bookNeed(k) { if (!/^k\d_/.test(k)) return 0; const t = mowRaw(k) + 1; return (t + 1) % 5 === 0 ? (t + 1) / 5 : 0; } // 技能升到 Lv5、10…30（突破）要 1、2…6 本技能書
function upNeed(k) { return { coins: mowCost(k), books: bookNeed(k), xbooks: xbookNeed(k) }; }
function upOk(k) { const n = upNeed(k); return mowRaw(k) < mowMax(k) && (STORE.coins || 0) >= n.coins && bookN() >= n.books && xbookN() >= n.xbooks; }
function skHalf() { return typeof G !== 'undefined' && G.state === 'path' && !!V2.skDisc; } // 過關獎勵：技能訓練的第一次升級半價
function skBuy(k) { return mowBuy(k); } // 英雄 500 起每級 ×2（滿級共 51 萬）；割草機 1000 起每級 ×4（滿級共 34 萬）
const HERO_MS = { 3: '技能冷卻 −10%', 5: '生命再 +10%', 7: '技能冷卻再 −10%', 10: '傷害再 +15%、技能冷卻再 −10%' };
function heroCdK(H) { const l = mowRaw('h_' + H.id); return 1 - (l >= 4 ? .05 : 0) - (l >= 9 ? .05 : 0) - (l >= 19 ? .05 : 0) - (l >= 29 ? .05 : 0); }
(function migrateEco() { if (STORE.eco === 2) return; const m = STORE.mow || {}; let back = 0; for (const k in m) { if (MOW_KEYS.includes(k)) m[k] = Math.min(5, Math.ceil(m[k] / 2)); else if (k.startsWith('s_')) { for (let i = 0; i < m[k]; i++) back += Math.round(200 * Math.pow(1.5, i) / 10) * 10; delete m[k]; } } if (back) STORE.coins = (STORE.coins || 0) + back; STORE.eco = 2; try { saveStore(); } catch (e) { } })(); // 舊存檔：割草機級數折半（效果不變），技能等級退還金幣
function mowBuy(k) { if (!upOk(k)) return false; const n = upNeed(k); STORE.coins -= n.coins; STORE.books = bookN() - n.books; STORE.xbooks = xbookN() - n.xbooks; if (/^k\d_/.test(k) && skHalf()) V2.skDisc = false; STORE.mow = STORE.mow || {}; STORE.mow[k] = mowRaw(k) + 1; saveStore(); return true; }
function perkN() { return P ? (P.lv >= 5) + (P.lv >= 10) + (P.lv >= 15) : 0; }
function freeze(e, t) { if (!e.alive) return; if (e.boss) t = Math.min(t, .5); if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, t); e.frz = Math.max(e.frz || 0, t); }
function heroTick(dt) {
  const H = V2.hero, n = perkN();
  if (n > V2.perk) { V2.perk = n; FXQ.push({ k: 'perk' }); V2.perkTxt = H.perks[n - 1][1]; V2.perkN2 = (V2.perkN2 || 0) + 1; if (H.id === 'hank' && n === 2 && W.knife) { W.knife.add(); W.knife.add(); } if (H.id === 'hank' && n === 3) P.hornMax *= .5; }
  if (H.id === 'santa') {
    V2.giftT -= dt; if (V2.giftT <= 0) { V2.giftT = n >= 1 ? 10 : 20; const r = Math.random(), a = Math.random() * TAU; dropItem(P.x + Math.cos(a) * 260, P.y + Math.sin(a) * 260, r < .1 ? DT.Chicken : r < .2 ? DT.Magnet : r < .6 ? DT.Gem3 : DT.Coin2); FXQ.push({ k: 'gift' }); }
    if (n >= 3) { V2.blizT -= dt; if (V2.blizT <= 0) { V2.blizT = 8; for (const e of EN) if ((e.x - P.x) ** 2 + (e.y - P.y) ** 2 < 520 * 520) freeze(e, 1.2); FXQ.push({ k: 'blizzard' }); } }
  }
  if (H.id === 'barb') { if (n !== V2.barbN) { if (n >= 1 && !(V2.barbN >= 1)) { if (skillLv(204) < 5) selectSkill(204); if (skillLv(204) < 5) selectSkill(204); } if (n >= 3 && !(V2.barbN >= 3)) P.hornMax *= .5; V2.barbN = n; } if (P.coins > V2.coin0) P.coins += Math.round((P.coins - V2.coin0) * (n >= 2 ? .6 : .3)); V2.coin0 = P.coins; }
  if (H.id === 'earl') {
    if (n !== V2.earlN) { if (n >= 1 && !(V2.earlN >= 1)) P.armor += 5; V2.earlN = n; }
    if (n >= 3) P.hp = Math.min(P.maxHp, P.hp + P.maxHp * .02 * dt);
    V2.ramT -= dt; if (V2.ramT <= 0) { V2.ramT = .3; query(P.x, P.y, 160, e => { if (e.alive && !e.elite && !e.boss && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < (120 + e.r) ** 2) hitEnemy(e, P.dmg * 2.5, 'fk', '#7dff7a'); }); if (n >= 2 && P.moving) { V2.fires.push({ x: P.x - Math.cos(P.face) * 120, y: P.y - Math.sin(P.face) * 120, t: 2.4, tk: 0, p: P.dmg }); if (V2.fires.length > 60) V2.fires.shift(); } }
  }
  if (H.id === 'baby') {
    P.hp = Math.min(P.maxHp, P.hp + P.maxHp * .01 * (n >= 3 ? 2 : 1) * dt);
    if (n >= 1) { V2.ramT -= dt; if (V2.ramT <= 0) { V2.ramT = .3; query(P.x, P.y, 150, e => { if (e.alive && !e.elite && !e.boss && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < (110 + e.r) ** 2) hitEnemy(e, P.dmg * 2, 'fk', '#ff9ec4'); }); } }
  }
}

// ---------- v2.3：場景主題，每過一關換一個（地面、草、燈光、霧、路邊物件的顏色） ----------
const THEME = [
  { n: '楓樹街的國慶夜', g: [1, 1, 1], ga: [0, 0, 0], m: [1, 1, 1], ma: [0, 0, 0], c: [1, 1, 1], tuft: [1, 1, 1], sky: 0x7f92e8, gnd: 0x14240c, sun: 0xaebcff, sunI: 1.35, fog: 0x0a1022, bg: 0x060914, bush: null, lamp: 0xffb26b },
  { n: '鄉村高爾夫球場的清晨', g: [1.5, 1.9, 1], ga: [.02, .05, .01], m: [1.3, 1.7, .9], ma: [.03, .08, .02], c: [2.6, 2.3, 1.4], tuft: [1.3, 1.6, .9], sky: 0xffc890, gnd: 0x2a3a14, sun: 0xffe0b0, sunI: 1.9, fog: 0x3a3040, bg: 0x241c2c, bush: [1.1, 1.5, .8], lamp: 0xfff0c0 },
  { n: '秋天的玉米田', g: [2.6, 1.7, .5], ga: [.05, .03, 0], m: [2.2, 1.5, .5], ma: [.08, .05, .01], c: [1.5, 1.1, .7], tuft: [3, 2, .6], sky: 0xff9a55, gnd: 0x3a2408, sun: 0xffb070, sunI: 1.7, fog: 0x2e1808, bg: 0x1e0f06, bush: [2, 1.2, .35], lamp: 0xff9040 },
  { n: '下雪的聖誕夜', g: [.4, .4, .5], ga: [.4, .44, .54], m: [.5, .5, .6], ma: [.2, .26, .4], c: [1.6, 1.7, 2], tuft: [3.2, 2.2, 4.2], sky: 0xbfd8ff, gnd: 0x405070, sun: 0xe4eeff, sunI: 1.7, fog: 0x1c2840, bg: 0x101a2e, bush: [1.6, 1.9, 2.4], lamp: 0xbfe0ff },
  { n: '隕石坑：外星母巢', g: [1.3, .45, 1.9], ga: [.03, 0, .06], m: [.5, 1.9, 1.3], ma: [0, .05, .04], c: [.9, .5, 1.4], tuft: [1.6, .5, 2.6], sky: 0xb070ff, gnd: 0x1a0a30, sun: 0xd8a8ff, sunI: 1.5, fog: 0x1a0a2e, bg: 0x0d0519, bush: [1.4, .5, 1.9], lamp: 0xc070ff },
];
// v2.16：每一關換一張地圖。同一章 4 關共用場景主題，但每關的光線、步道格局、擺設位置和種類都不一樣
const LOOK = [ // 色調（乘在主題上）、亮度、步道格子大小（幾塊地）、步道寬、擺設密度
  { n: '', tint: [1, 1, 1], lum: 1, blk: 2, walk: 27, dens: 1 },
  { n: '黃昏', tint: [1.28, 1, .76], lum: 1.08, blk: 1, walk: 19, dens: 1.5 },
  { n: '深夜', tint: [.74, .9, 1.25], lum: .94, blk: 3, walk: 36, dens: .7 },
  { n: '紅月', tint: [1.32, .78, .84], lum: .94, blk: 4, walk: 48, dens: 1.2 },
];
const BIOME = [ // 每章擺設的比例：籬笆機率、灌木、粉花、旗桿、信箱、黃花
  { fence: .55, bush: .5, pink: .12, flag: .1, mail: .1, yel: .04 },
  { fence: .12, bush: .28, pink: .05, flag: .38, mail: 0, yel: .1 },
  { fence: .75, bush: .18, pink: 0, flag: .03, mail: .05, yel: .55 },
  { fence: .3, bush: .6, pink: 0, flag: .05, mail: .12, yel: 0 },
  { fence: 0, bush: .45, pink: .42, flag: 0, mail: 0, yel: .08 },
];
function mixHex(h, t, lum) { const f = (c, k) => Math.max(0, Math.min(255, Math.round(c * k * lum))); return (f((h >> 16) & 255, t[0]) << 16) | (f((h >> 8) & 255, t[1]) << 8) | f(h & 255, t[2]); }
const THEMES = [];
function theme() { const i = (V2.seg || 0) % STAGE.length; if (!THEMES[i]) { const ch = i % THEME.length, B = THEME[ch], L = LOOK[Math.floor(i / THEME.length) % 4], /* 第 1~5 關依序是五種場景，第 6 關起同樣五種換一種光線 */ m = (a, k) => a.map((x, j) => x * L.tint[j] * (k || 1));
  THEMES[i] = Object.assign({}, B, { g: m(B.g, L.lum), m: m(B.m, L.lum), c: m(B.c, L.lum), tuft: m(B.tuft, L.lum), sky: mixHex(B.sky, L.tint, L.lum), gnd: mixHex(B.gnd, L.tint, L.lum), sun: mixHex(B.sun, L.tint, 1), sunI: B.sunI * L.lum, fog: mixHex(B.fog, L.tint, L.lum), bg: mixHex(B.bg, L.tint, L.lum), bush: B.bush ? m(B.bush) : (i % 4 ? m([1, 1, 1]) : null), look: L, biome: BIOME[ch], base: B, seed: Math.imul(i + 1, 0x9e3779b1) | 0 }); } return THEMES[i]; }

// ---------- v2.4：對砍（所有帶刀的敵人）。取代原版只處理精英的版本 ----------
updEliteKnives = function (dt) {
  const K = W.knife, L = bladeLen();
  for (const e of EN) {
    if (!e.alive || !e.kn.length) continue;
    if (!e.elite) { if (e.spinT > 0) e.spinT -= dt; e.ka += dt * (e.spinT > 0 ? 520 : e.boss ? (e.ph2 ? 210 : 120) : 190); }
    const B = EBLADE[e.kb] || EBLADE.thorn, off = (e.koff || OCOL.eknife.off) * (e.spinT > 0 && !e.elite ? 1.6 : 1), len = e.klen || OCOL.eknife.len, r0 = off - len / 2, r1 = off + len / 2;
    if ((e.x - P.x) ** 2 + (e.y - P.y) ** 2 > ((e.koff2 ? e.koff2 + e.klen2 / 2 : r1) + L + 140) ** 2) continue;
    e.kcd = (e.kcd || 0) - dt;
    for (let i = e.kn.length - 1; i >= 0; i--) {
      const q = e.kn[i], a = (q.ring ? q.a - e.ka * .7 : q.a + e.ka) * Math.PI / 180, cx = Math.cos(a), cy = Math.sin(a), R0 = q.ring ? e.koff2 - e.klen2 / 2 : r0, R1 = q.ring ? e.koff2 + e.klen2 / 2 : r1, A = [e.x + cx * R0, e.y + cy * R0], Bp = [e.x + cx * R1, e.y + cy * R1];
      let gone = false;
      if (K && e.kcd <= 0) for (const k of K.arr) { const s = K.seg(k); if (segSeg(s[0], s[1], A, Bp) < OCOL.knife.w / 2 + OCOL.eknife.w / 2) {
        e.kcd = .2; AU.S.zap(); FXQ.push({ k: 'spark', x: (A[0] + Bp[0]) / 2, y: (A[1] + Bp[1]) / 2 }); V2.clash = (V2.clash || 0) + 1;
        /* v2.38：對砍不看機率，看耐久。每碰一下，兩邊的刀各掉 1 點耐久，耐久歸零就斷（鐵刃 1、藍鋼/紫晶 2、烈焰/黃金 3、星條 4、自由之刃 5） */
        const eLose = true, pLose = true;
        const ef = e.bel ? e.bel.f : 4, mf = myBt().f; if (eLose) e.wear = (e.wear || 0) + wearOf(mf, ef); /* v2.38：磨損集中，不分散：每隻怪一個磨損計數，磨滿一片的耐久就斷一片；你也一樣 */
        if (e.wear >= eDur(e, B)) { e.wear -= eDur(e, B); let dx = e.x - P.x, dy = e.y - P.y; const l = Math.hypot(dx, dy) || 1; if (FK.length < 40) FK.push({ x: (A[0] + Bp[0]) / 2, y: (A[1] + Bp[1]) / 2, dx: dx / l, dy: dy / l, t: 3, a: q.a + e.ka, power: e.dmg, inside: new Set() });
          if (e.kres > 0) e.kres--; else { e.kn.splice(i, 1); gone = true; if (e.kn.length === 0) e.es = 1; } }
        if (pLose) V2.pWear = (V2.pWear || 0) + wearOf(ef, mf); /* v2.38：你的刀也有耐久，跟敵人同一張表（鐵刃 1 下 … 自由之刃 5 下） */
        const pDur = (EBLADE[BKEY[bladeTier()]] || EBLADE.rust).q + (V2.path[0] || 0) + (myBt().f === 4 && myBt().g >= 3 ? 1 : 0); if (pLose && V2.pWear >= pDur) { V2.pWear -= pDur; const b0 = bladeTotal(); K.breakOne(k); if (bladeTotal() < b0) loseMyBlade(0, b0 - bladeTotal()); } else { k.flash = .2; } break; } }
      if (gone) continue;
      const inP = segDist(A[0], A[1], Bp[0], Bp[1], P.x, P.y) < 50 + OCOL.eknife.w / 2;
      if (inP && !q.inP && !(e.bcd > 0)) { const ek = enemyElHit(e); if (!(P.inv > 0)) loseMyBlade(1); hurtPlayer(Math.max(1, Math.ceil(ek * gapHurt(e) * e.dmg * (e.boss ? .7 : V2.seg ? .8 : .5) * (bladeTotal() >= e.kn.length + (e.kres || 0) ? .35 : 1))), false); e.bcd = e.boss || e.mini ? .7 : .9; } // 你的刀比牠多：被掃到只受 35% 傷害 q.inP = inP;
    }
  }
  for (const e of EN) if (e.bcd > 0) e.bcd -= dt;
  for (let i = FK.length - 1; i >= 0; i--) { const f = FK[i]; f.t -= dt; f.a += 1800 * dt; f.x += f.dx * 800 * dt; f.y += f.dy * 800 * dt; const now = new Set(); query(f.x, f.y, 60, e => { now.add(e.uid); if (!f.inside.has(e.uid)) hitEnemy(e, f.power, 'fk'); }); f.inside = now; if (f.t <= 0) FK.splice(i, 1); }
};
// ---------- v2.4：二十關。五個場景各四關，每關一句劇情、一個特殊規則 ----------
const MODN = { blades: '刀片雨：天上會掉刀', elite: '精英夜：精英特別多', swarm: '蟲害：雜草數量加倍', fast: '打了雞血：雜草跑得快', meteor: '流星雨：小心落石', gold: '發薪日：打倒雜草會噴金幣', armed: '全副武裝：帶刀的雜草變多' };
const STAGE = [
  { n: '自家前院', s: '國慶煙火才放到一半，草坪上的雜草站起來了。漢克發動割草機：「別碰我的草坪。」' },
  { n: '鄰居的後院', s: '隔壁老王的地精全都在動。他說是你家雜草傳染的。', mod: 'gold' },
  { n: '社區烤肉會', s: '熱狗還在烤架上，雜草已經開始排隊拿盤子。', mod: 'swarm' },
  { n: '街尾的圓環', s: '管委會來信：三天內處理完，不然罰款。', mod: 'armed' },
  { n: '第一洞發球台', s: '雜草一路長到高爾夫球場。會員費很貴，他們很生氣。' },
  { n: '沙坑', s: '沙坑裡的東西不是沙。', mod: 'meteor' },
  { n: '水池邊', s: '球童全跑了，只剩一台割草機敢進場。', mod: 'blades' },
  { n: '第十八洞果嶺', s: '場主說：割乾淨，終身會員送你。', mod: 'elite' },
  { n: '玉米田入口', s: '稻草人換了位置。沒有人動過它。' },
  { n: '穀倉後面', s: '厄爾爺爺說，他的拖拉機昨晚自己開走了。', mod: 'fast' },
  { n: '南瓜田', s: '今年的南瓜特別大，而且有牙齒。', mod: 'swarm' },
  { n: '麥田怪圈', s: '田中央壓出一個圈，圈的正中間有東西在發光。', mod: 'meteor' },
  { n: '聖誕市集', s: '下雪了，雜草卻沒有枯。聖誕老人的雪橇卡在草裡。' },
  { n: '結冰的池塘', s: '冰面下面有東西在長。', mod: 'armed' },
  { n: '禮物工廠', s: '小精靈罷工了，生產線上全是種子。', mod: 'blades' },
  { n: '北極點', s: '最後一份禮物上寫著：給葛藤女皇。', mod: 'elite' },
  { n: '隕石坑邊緣', s: '原來種子是從天上掉下來的。坑還在冒煙。' },
  { n: '孢子森林', s: '這裡的草會發光，而且會回頭看你。', mod: 'fast' },
  { n: '母巢外牆', s: '牆是活的。割下去，它會叫。', mod: 'armed' },
  { n: '母巢核心', s: '最後一塊草坪。割完這塊，全鎮就能回去放煙火了。', mod: 'elite' },
];
{ const o = STAGE.slice(); for (let i = 0; i < o.length; i++) STAGE[i] = o[(i % 5) * 4 + Math.floor(i / 5)]; } // 重排：關卡故事原本每章 4 關同一個場景，現在每關換場景，故事跟著場景輪
function stageDef() { return STAGE[(V2.seg || 0) % STAGE.length]; }
function stageTitle() { const L = theme().look; return `第 ${stageNo()} 關 · ${stageDef().n}${L.n ? '（' + L.n + '）' : ''}`; }
function stageMod(dt) { const md = stageDef().mod; if (!md || V2.boss) return; V2.modT -= dt; if (V2.modT > 0) return;
  if (md === 'blades') { V2.modT = 7; dropItem(P.x + rnd(-380, 380), P.y + rnd(-380, 380), DT.Weapon); }
  else if (md === 'elite') { V2.modT = 13; spawnEnemy(OEN[pick([13, 14, 15, 16, 17])], 0); }
  else if (md === 'swarm') { V2.modT = 1; for (let i = 0; i < 4; i++) spawnEnemy(OEN[pick([0, 1, 3])], Math.floor(G.t / 60)); }
  else if (md === 'meteor') { V2.modT = 2.6; const a = Math.random() * TAU, r = Math.random() * 380; V2.slams.push({ x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r, t: 1.1, t0: 1.1, r: 220, dmg: 8 + (V2.seg || 0) }); }
  else V2.modT = 5; }

// ---------- v2.4：刀片泡泡。帶刀的敵人倒下，剩下的刀有機率變成泡泡留在地上；每關開場地圖上也會先放一些 ----------
/* v2.38：場上物資控制。每秒數一次你身邊（2600 內）的物資，少了就在你附近 500～1400 補一個；
   全圖每類有上限，超過就把離你最遠的收掉，所以不會沒有、也不會越積越多。 */
const SUP = [
  { k: 'bub', near: 10, max: 22, is: p => p.bub, add(x, y) { const bt = baseTier(); if (Math.random() < .14 && bt < BT_MAX) { const tt = Math.min(BT_MAX, bt + 1 + (Math.random() < .3)); dropBubble(x, y, BKEY[tt], 1); const q = PK[PK.length - 1]; if (q && q.bub) q.tt = tt; } else dropBubble(x, y, BKEY[Math.min(BT_MAX, bt)], 1 + (Math.random() < .2) + (Math.random() < .04) * 2); } },
  { k: 'spd', near: 4, max: 8, is: p => p.spd, add(x, y) { const n = PK.length; dropItem(x, y, DT.Coin1); if (PK.length > n) PK[PK.length - 1].spd = 1; } },
  { k: 'ench', near: 1, max: 3, is: p => p.ench, add(x, y) { dropEnch(x, y); } },
  { k: 'food', near: 1, max: 3, is: p => p.k === DT.Chicken, add(x, y) { dropItem(x, y, DT.Chicken); } },
  { k: 'gem', near: 0, max: 260, is: p => p.k >= DT.Gem1 && p.k <= DT.Gem3 },
  { k: 'coin', near: 0, max: 80, is: p => !p.spd && !p.ench && p.k >= DT.Coin1 && p.k <= DT.Coin3 },
];
function supplyTick(dt) { V2.supT = (V2.supT || 0) - dt; if (V2.supT > 0) return; V2.supT = 1; const R2 = 2600 * 2600;
  for (const c of SUP) { let near = 0, all = 0; const list = []; for (let i = 0; i < PK.length; i++) { const p = PK[i]; if (!c.is(p)) continue; all++; const d = (p.x - P.x) ** 2 + (p.y - P.y) ** 2; if (d < R2) near++; if (!p.tgt) list.push([d, p]); }
    if (all > c.max) { list.sort((a, b) => b[0] - a[0]); const kill = new Set(list.slice(0, all - c.max).map(v => v[1])); for (let i = PK.length - 1; i >= 0; i--) if (kill.has(PK[i])) { PK.splice(i, 1); DROP_COUNT--; } all = c.max; }
    let want = c.near + (c.k === 'food' && P.hp < P.maxHp * .5 ? 1 : 0) + (c.k === 'ench' && V2.boss ? 1 : 0); if (c.add && near < want) { const a = Math.random() * TAU, r = 500 + Math.random() * 900, x = clampB(P.x + Math.cos(a) * r), y = clampB(P.y + Math.sin(a) * r); if (all < c.max) c.add(x, y - 100); else { let f = null, fd = R2; for (const v of list) if (v[0] > fd) { fd = v[0]; f = v[1]; } if (f) { f.x = x; f.y = y; } } } } } // 滿了就把最遠那個搬到你附近
/* v2.38：地圖上沒開的寶盒最多 4 個，多的改掉一枚金幣 */
const _dropItem = dropItem; dropItem = function (x, y, k) { if (k >= DT.Box1 && k <= DT.Box3) { let n = 0; for (const b of BOXES) if (!b.open) n++; if (n >= 4) k = DT.Coin2; } return _dropItem(x, y, k); };
function dropBubble(x, y, eb, bn, bt) { const n = PK.length; if (DROP_COUNT >= OC.MaxDropItemCount) { for (let i = 0; i < PK.length; i++) if (!PK[i].bub && !PK[i].tgt) { PK.splice(i, 1); DROP_COUNT--; break; } } /* v2.38：地上掉落物滿了也一定生得出刀片，擠掉最舊的一顆 */ dropItem(x, y, DT.Weapon); if (PK.length > n) { const p = PK[PK.length - 1]; p.eb = eb; p.bn = bn; p.bub = 1; p.bt = null; /* v2.38：泡泡長得跟你現在的刀一樣，撿到只加刀數 */ } }
function popBlades(e) { if (e.elite && !e.boss && !e.mini && e._kn0) { /* v2.34：帶刀的精英倒下也爆刀：開場刀數的 15%，分 4 顆泡泡 */ const s = V2.seg || 0, keep = Math.max(3, Math.min(Math.round(e._kn0 * .15), 6 + 2 * s)), nb = 4, each = Math.max(1, Math.round(keep / nb)); for (let i = 0; i < nb; i++) { const a = i / nb * TAU + Math.random() * .6, r = e.r + 60 + Math.random() * 140; dropBubble(e.x + Math.cos(a) * r, e.y + Math.sin(a) * r - 100, e.kb, each, e.bel); } return; } const tot = e.kn.length + (e.kres || 0); if (!tot || e.elite) return; if (!e.boss && !e.mini && !e.capt && Math.random() > (e.rank === 2 ? .55 : .4)) return; // 普通怪不一定爆（v2.38：20%→40%，強怪 35%→55%）
  const s = V2.seg || 0, keep = Math.max(1, Math.min(Math.round(tot * .5), e.boss ? 16 + 4 * s : e.mini ? 8 + 3 * s : e.capt ? 5 + 2 * s : 2 + Math.floor(s / 2))), nb = Math.min(e.boss ? 10 : e.mini ? 6 : e.capt ? 4 : 2, keep), each = Math.max(1, Math.round(keep / nb));
  for (let i = 0; i < nb; i++) { const a = i / nb * TAU + Math.random() * .6, r = e.r + 60 + Math.random() * (e.boss ? 320 : 120); dropBubble(e.x + Math.cos(a) * r, e.y + Math.sin(a) * r - 100, e.kb, each); }
  FXQ.push({ k: 'eskill', x: e.x, y: e.y, c: [.6, 1.8, .9] }); }
function seedBubbles(n) { const s = V2.seg || 0; for (let i = 0; i < n; i++) { const nr = i < n * .6, a = Math.random() * TAU, d = 1100 + Math.random() * 2400; /* 離你至少 1100，不會一出生腳邊就是一堆 */ dropBubble(nr ? clampB(P.x + Math.cos(a) * d) : rnd(-HB, HB), (nr ? clampB(P.y + Math.sin(a) * d) : rnd(-HB, HB)) - 100, BKEY[Math.min(BT_MAX, baseTier())], 1 + (Math.random() < .4)); } for (let i = 0; i < 6; i++) dropSpeed(); }
function dropSpeed(near) { const n = PK.length; dropItem(near ? clampB(P.x + rnd(-2400, 2400)) : rnd(-HB, HB), (near ? clampB(P.y + rnd(-2400, 2400)) : rnd(-HB, HB)) - 100, DT.Coin1); if (PK.length > n) PK[PK.length - 1].spd = 1; }

// ---------- v2.5：身法。閃現、減速、強怪不會一直追 ----------
const BLINK_CD = 5, BLINK_D = 760, SLOW_K = .35, HB = COVS / 2 - 40; // HB：地圖邊界（以出生點為中心的正方形）
const clampB = v => Math.max(-HB, Math.min(HB, v));
function blink() { if (G.state !== 'play' || !P || V2.blinkCd > 0) return false; FXQ.push({ k: 'blink', x: P.x, y: P.y }); { const bd = BLINK_D + 40 * mowLv('blink') + 90 * V2.path[2]; P.x = clampB(P.x + Math.cos(P.face) * bd); P.y = clampB(P.y + Math.sin(P.face) * bd); } V2.lx = P.x; V2.ly = P.y; P.inv = Math.max(P.inv, .5); V2.slowT = 0; V2.blinkCd = Math.max(1.5, (BLINK_CD - .2 * mowLv('blink') - .6 * V2.path[2]) * (V2.hero.id === 'baby' ? .7 : 1)); V2.blinks++; FXQ.push({ k: 'blink', x: P.x, y: P.y }); return true; }
function pool(x, y, r, t) { V2.pools.push({ x, y, r, t, t0: t, tk: 0 }); if (V2.pools.length > 10) V2.pools.shift(); FXQ.push({ k: 'eskill', x, y, c: [.5, 1.8, .3] }); }
function moveTick(dt) {
  if (V2.blinkCd > 0) V2.blinkCd -= dt; if (V2.fxT > 0) V2.fxT -= dt;
  // 毒液池：站在裡面變慢、持續扣血
  for (let i = V2.pools.length - 1; i >= 0; i--) { const p = V2.pools[i]; p.t -= dt; if (p.t <= 0) { V2.pools.splice(i, 1); continue; } if (p.t0 - p.t > .6 && (P.x - p.x) ** 2 + (P.y - p.y) ** 2 < p.r * p.r) { if (!(V2.slowIm > 0)) V2.slowT = Math.max(V2.slowT, .25); p.tk -= dt; if (p.tk <= 0) { p.tk = .6; hurtPlayer(1 + Math.floor((V2.seg || 0) / 3), true); } } }
  if (V2.slowIm > 0) V2.slowIm -= dt;
  if (V2.slowT > 0) { V2.slowAcc += dt; if (V2.slowAcc > 3) { V2.slowT = 0; V2.slowAcc = 0; V2.slowIm = 3; } } else V2.slowAcc = 0; // 連續被減速 3 秒後免疫 3 秒
  if (V2.pull && V2.boss) { V2.pull.t -= dt; const b = V2.boss, dx = b.x - P.x, dy = b.y - P.y, d = Math.hypot(dx, dy) || 1; if (d > 260) { P.x += dx / d * 330 * dt; P.y += dy / d * 330 * dt; } if (V2.pull.t <= 0) { V2.slams.push({ x: b.x, y: b.y, t: .8, t0: .8, r: 420, dmg: b.dmg * 1.5 }); V2.pull = null; } }
  // 地圖上定時刷刀片泡泡和加速道具：刀主要靠撿
  supplyTick(dt); enchTick(dt); if (V2.hlvQ > 0 && G.state === 'play') G.state = 'herolv';
  if (V2.tempT > 0) { V2.tempT -= dt; if (V2.tempT <= 0) ftxt(P.x, P.y + 220, '限時刀片結束', '#9fb6ff'); }
  if (V2.slowT > 0) { V2.slowT -= dt; P.x -= (P.x - V2.lx) * SLOW_K; P.y -= (P.y - V2.ly) * SLOW_K; }
  else if (V2.hasteT > 0) { P.x += (P.x - V2.lx) * .6; P.y += (P.y - V2.ly) * .6; }
  else if (V2.path[2]) { P.x += (P.x - V2.lx) * .1 * V2.path[2]; P.y += (P.y - V2.ly) * .1 * V2.path[2]; }
  if (V2.hasteT > 0) { V2.hasteT -= dt; V2.hrT = (V2.hrT || 0) - dt; if (V2.hrT <= 0) { V2.hrT = .25; query(P.x, P.y, 180, e => { if (e.alive && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < (130 + e.r) ** 2) hitEnemy(e, P.dmg * 3, 'fk', '#ffd24a'); }); } }
  if (V2.stormT > 0) V2.stormT -= dt; if (V2.shieldT > 0) { V2.shieldT -= dt; P.inv = Math.max(P.inv, .1); }
  if (V2.ramX > 0) { V2.ramX -= dt; V2.ramXT = (V2.ramXT || 0) - dt; if (V2.ramXT <= 0) { V2.ramXT = .25; V2.skCur = V2.ramSk || 0; if (P.moving) { V2.fires.push({ x: P.x - Math.cos(P.face) * 130, y: P.y - Math.sin(P.face) * 130, t: 2.2, tk: 0, p: P.dmg * 1.5 * (1 + .3 * (V2.seg || 0)) * skillK() }); if (V2.fires.length > 70) V2.fires.shift(); } FXQ.push({ k: 'eskill', x: P.x, y: P.y, c: [1.6, .9, .3] }); query(P.x, P.y, 210, e => { if (e.alive && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < (150 + e.r) ** 2) { if (!e.boss) skillHit(e, 4); stripBlades(e, (e.boss ? .02 : .1) * skX()); } }); /* 衝撞：撞到的敵人受傷、掉刀 */ } }
  for (let i = 0; i < 3; i++) if (V2.skCd[i] > 0) V2.skCd[i] -= dt; skTick(dt);
  P.x = clampB(P.x); P.y = clampB(P.y); V2.lx = P.x; V2.ly = P.y;
  // 精英、隊長、小首領守地盤：你靠近或打牠才追，跑遠了就放棄
  for (const e of EN) { if (!e.alive || !(e.elite || e.capt || e.mini)) continue;
    if (e.bspd === undefined) { e.bspd = e.spd; e.ag = false; e.agT = 0; e.hp0 = e.hp; }
    const d2 = (e.x - P.x) ** 2 + (e.y - P.y) ** 2, AG = e.mini ? 720 : 620, LE = e.mini ? 1500 : 1250;
    if (e.hp < e.hp0) { e.hp0 = e.hp; e.agT = 4; if (!e.ag) { e.ag = true; FXQ.push({ k: 'aggro', x: e.x, y: e.y }); } }
    if (e.agT > 0) e.agT -= dt;
    if (!e.ag && d2 < AG * AG) { e.ag = true; e.agT = 2; FXQ.push({ k: 'aggro', x: e.x, y: e.y }); }
    else if (e.ag && e.agT <= 0 && d2 > LE * LE) { e.ag = false; ftxt(e.x, e.y + 160, '追丟了', '#9fb6ff'); }
    if (!(e.stun > 0)) e.spd = e.ag ? Math.min(e.bspd, P.move * .85) : 0; }
}

// ---------- v2.6：英雄主動技能（右下角三顆 + 閃現）。技能 1 是原本的喇叭 ----------
// v2.19：每個英雄 3 個小技能 + 1 個大招（閃現是通用技能）。sk[0] 小技能 2、sk[1] 大招、sk[2] 小技能 3；小技能 1 是喇叭 honk()
function skGrow(k) { const l = skLv(V2.skCur || 0); return 1 + k * Math.min(10, 2 * Math.floor((l + 1) / 5) + ((l + 1) % 5) * .2); } /* 技能等級越高，範圍和特效越大 */
function skFx(R, col, o) { FXQ.push(Object.assign({ k: 'skfx', x: P.x, y: P.y, R: R * skGrow(.08), c: col }, o || {})); }
function skShot(a, o) { V2.stars.push(Object.assign({ x: P.x + Math.cos(a) * 90, y: P.y + Math.sin(a) * 90, dx: Math.cos(a), dy: Math.sin(a), t: 1, hit: new Set(), c: 1, cur: V2.skCur, col: '#ffe36a' }, o)); const q = V2.stars[V2.stars.length - 1]; q.big = (q.big || 1) * skGrow(.05); }
function skBomb(x, y, R, mul, col, t, o) { V2.bombs.push(Object.assign({ x, y, R: R * skGrow(.06), mul, col, t, cur: V2.skCur }, o || {})); FXQ.push({ k: 'eskill', x, y, c: [1.4, 1.2, .4] }); }
function skLater(t, f) { V2.later.push({ t, f, cur: V2.skCur }); }
function skTick(dt) {
  for (let i = V2.later.length - 1; i >= 0; i--) { const L = V2.later[i]; L.t -= dt; if (L.t <= 0) { V2.later.splice(i, 1); V2.skCur = L.cur; L.f(); } }
  for (let i = V2.bombs.length - 1; i >= 0; i--) { const b = V2.bombs[i]; b.t -= dt; if (b.t > 0) continue; V2.bombs.splice(i, 1); V2.skCur = b.cur; FXQ.push({ k: 'fwboom', x: b.x, y: b.y, col: b.col });
    for (const e of EN) { if (!e.alive || (e.x - b.x) ** 2 + (e.y - b.y) ** 2 > (b.R + e.r) ** 2) continue; if (b.hit) { if (b.hit.has(e.uid)) continue; b.hit.add(e.uid); } skillHit(e, b.mul, b.col); if (!e.alive) continue; if (b.stun && !e.boss) { if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, b.stun); } if (b.strip) stripBlades(e, (e.boss ? .4 : 1) * b.strip * skX()); e.flash = 1; } }
}
function skTarget(R) { let best = null, bv = -1; for (const e of EN) { if (!e.alive || (e.x - P.x) ** 2 + (e.y - P.y) ** 2 > R * R) continue; const v = (e.boss ? 1e9 : e.mini ? 1e8 : e.elite ? 1e7 : e.capt ? 1e6 : 0) + e.maxhp; if (v > bv) { bv = v; best = e; } } return best; }
function skNear(n, R) { return EN.filter(e => e.alive && (e.x - P.x) ** 2 + (e.y - P.y) ** 2 < R * R).sort((a, b) => ((a.x - P.x) ** 2 + (a.y - P.y) ** 2) - ((b.x - P.x) ** 2 + (b.y - P.y) ** 2)).slice(0, n); }
const HSK = {
  hank: { s1: '震暈', sk: [
    { n: '油門', d: '6 秒加速 60%，車尾拖出火焰；撞到的敵人受傷、每下掉 10% 的刀', cd: 14, f() { V2.hasteT = V2.ramX = 6 * skX(); skFx(360, [1.6, .5, .2], { punch: .07 }); } },
    { n: '國慶煙火', d: '全畫面核彈，再炸 10 發煙火；3 秒護盾；看得到的敵人掉 30% 的刀（首領 12%）', cd: 45, f() { dropItem(P.x, P.y - 100, DT.Nuke); V2.shieldT = Math.max(V2.shieldT, 3 * skX()); stripArea(0, .3, .12); const C = ['#ff5468', '#ffffff', '#4f8dff']; const H = new Set(); for (let i = 0; i < 10; i++) skBomb(P.x + rnd(-900, 900), P.y + rnd(-520, 520), 300, 4, C[i % 3], .3 + i * .14, { hit: H }); } },
    { n: '迴旋飛刀', d: '向四周射出兩圈共 24 把飛刀：穿透敵人，每圈砍掉 3% 的刀', cd: 12, f() { const shot = off => { const H = new Set(); for (let i = 0; i < 12; i++) skShot((i + off) / 12 * TAU, { sk: 4, strip: .03 * skX(), hit: H, t: .85, big: 1.25, c: i % 2 ? 1 : 0, col: '#ff5468' }); FXQ.push({ k: 'skfx', x: P.x, y: P.y, R: 260, c: [1.5, 1.5, 1.6] }); }; shot(0); skLater(.3, () => shot(.5)); } }] },
  barb: { s1: '開球！', sk: [
    { n: '刀風暴', d: '7 秒內刀片轉速 2.5 倍、變長 35%，馬上補 8 片刀', cd: 20, f() { V2.stormT = 7 * skX(); V2.bank = Math.min(bladeCap() - VIS_BLADES, (V2.bank || 0) + Math.round(8 * skX())); skFx(420, [1.5, .5, 1.5], { punch: .07 }); } },
    { n: '滿天球雨', d: '三波共 42 顆高爾夫球向四周炸開，吸來全場掉落物、噴 10 枚金幣、補 20 片刀', cd: 38, f() { const wave = off => { const H = new Set(); for (let i = 0; i < 14; i++) skShot((i + off) / 14 * TAU, { sk: 6, hit: H, t: 1.2, big: 1.5, c: 1, golf: 1, col: '#ffffff' }); FXQ.push({ k: 'skfx', x: P.x, y: P.y, R: 520, c: [1.6, 1.6, 1.6], fw: 3 }); }; wave(0); skLater(.3, () => wave(.33)); skLater(.6, () => wave(.66)); dropItem(P.x, P.y - 100, DT.Magnet); for (let i = 0, N = Math.round(10 * skX()); i < N; i++) dropItem(P.x + Math.cos(i * .63) * 220, P.y + Math.sin(i * .63) * 220 - 100, DT.Coin3); V2.bank = Math.min(bladeCap() - VIS_BLADES, (V2.bank || 0) + Math.round(20 * skX())); } },
    { n: '一桿進洞', d: '朝最強的敵人打出一顆巨型高爾夫球：重傷、暈 2 秒、砍掉 10% 的刀（首領 4%）', cd: 16, f() { const e = skTarget(1500), tx = e ? e.x : P.x + Math.cos(P.face) * 600, ty = e ? e.y : P.y + Math.sin(P.face) * 600, d = Math.hypot(tx - P.x, ty - P.y) || 1, t = Math.max(.15, d / 1700); skShot(Math.atan2(ty - P.y, tx - P.x), { fx: 1, t, v: 1700, big: 2.4, c: 1, golf: 1 }); skBomb(tx, ty, 260, 10, '#ffffff', t, { stun: 2 * skX(), strip: .1 }); skFx(200, [1.6, 1.6, 1.6]); } }] },
  baby: { s1: '大哭', sk: [
    { n: '喝奶', d: '回復 50% 生命，再給 3 秒護盾', cd: 22, f() { const k = Math.min(1, .5 * skX()); P.hp = Math.min(P.maxHp, P.hp + P.maxHp * k); V2.shieldT = Math.max(V2.shieldT, 3 * skX()); ftxt(P.x, P.y + 200, '+' + Math.round(k * 100) + '%', '#7dff7a'); FXQ.push({ k: 'heal' }); skFx(300, [.5, 1.6, .7]); } },
    { n: '學步車暴衝', d: '5 秒無敵並加速，身後拖出火焰；撞到的敵人受傷、每下掉 10% 的刀', cd: 36, f() { const t = 5 * skX(); V2.hasteT = V2.ramX = t; V2.shieldT = Math.max(V2.shieldT, t); } },
    { n: '奶瓶轟炸', d: '朝最近的 6 個敵人各丟一個奶瓶炸彈：範圍爆炸、暈 1 秒', cd: 13, f() { const T = skNear(6, 1100), C = ['#ff9ec4', '#7ee3ff', '#ffe36a'], H = new Set(); for (let i = 0; i < 6; i++) { const e = T[i], a = i / 6 * TAU, x = e ? e.x : P.x + Math.cos(a) * 380, y = e ? e.y : P.y + Math.sin(a) * 380, t = .3 + i * .1; skShot(Math.atan2(y - P.y, x - P.x), { fx: 1, t, v: Math.hypot(x - P.x, y - P.y) / t, c: 2, big: .9 }); skBomb(x, y, 240, 5, C[i % 3], t, { stun: 1 * skX(), hit: H }); } skFx(220, [1.6, .8, 1.2]); } }] },
  earl: { s1: '汽笛', sk: [
    { n: '噴火', d: '在四周點起三圈火，燒 6 秒，傷害跟著關卡變強', cd: 15, f() { for (let i = 0; i < 36; i++) { const g = i < 8 ? 0 : i < 20 ? 1 : 2, n = [8, 12, 16][g], a = (i - [0, 8, 20][g]) / n * TAU, r = [220, 420, 640][g]; V2.fires.push({ x: P.x + Math.cos(a) * r, y: P.y + Math.sin(a) * r, t: 6, tk: 0, p: P.dmg * 2.5 * (1 + .3 * (V2.seg || 0)) * skillK() }); } skFx(640, [1.8, .6, .1], { punch: .07 }); } },
    { n: '鐵牛衝鋒', d: '6 秒無敵、刀變長，身後拖出火焰；撞到的敵人受傷、每下掉 10% 的刀', cd: 44, f() { const t = 6 * skX(); V2.shieldT = Math.max(V2.shieldT, t); V2.stormT = V2.ramX = t; } },
    { n: '獵槍', d: '朝前方扇形開一槍：重傷、擊退、砍掉 10% 的刀（首領 4%）', cd: 11, f() { const R = 780, hw = .55; let n = 0; for (const e of EN) { if (!e.alive) continue; const dx = e.x - P.x, dy = e.y - P.y, d = Math.hypot(dx, dy) || 1; if (d > R + e.r) continue; let da = Math.atan2(dy, dx) - P.face; da = Math.atan2(Math.sin(da), Math.cos(da)); if (Math.abs(da) > hw && d > 160) continue; n++; skillHit(e, 7, '#ffb14a'); if (!e.alive) continue; stripBlades(e, (e.boss ? .04 : .1) * skX()); e.flash = 1; if (!e.boss) { e.kvx = dx / d * 1300; e.kvy = dy / d * 1300; e.kT = .28; if (!(e.stun > 0)) e._spd = e.spd; e.spd = 0; e.stun = Math.max(e.stun || 0, .6); } } for (let i = -4; i <= 4; i++) skShot(P.face + i * .13, { fx: 1, t: .45, v: 1700, c: 0, big: .8 }); FXQ.push({ k: 'skfx', x: P.x + Math.cos(P.face) * 160, y: P.y + Math.sin(P.face) * 160, R: 300, c: [1.8, 1.2, .4], punch: .09, shake: .6 }); } }] },
  santa: { s1: '結冰', sk: [
    { n: '禮物', d: '丟出 6 顆刀片泡泡（共 30 片刀）、一隻烤火雞和一個道具', cd: 26, f() { for (let i = 0, N = Math.round(6 * skX()); i < N; i++) dropBubble(P.x + rnd(-280, 280), P.y + rnd(-280, 280) - 100, 'ice', 5); dropItem(P.x + 80, P.y - 100, DT.Chicken); itemGift(); FXQ.push({ k: 'gift' }); skFx(320, [1.6, .4, .4]); } },
    { n: '暴風雪', d: '畫面內全部結冰 5 秒並受重傷；敵人掉 30% 的刀（首領 12%）', cd: 48, f() { for (const e of EN) if (e.alive && e.vis) { freeze(e, 5 * skX()); skillHit(e, 10, '#9fe8ff'); } FXQ.push({ k: 'honk', n: 9, hero: 'santa' }); FXQ.push({ k: 'blizzard' }); stripArea(0, .3, .12); } },
    { n: '雪球連發', d: '朝前方扇形丟出 9 顆大雪球：穿透、命中結冰 2 秒', cd: 12, f() { const H = new Set(); for (let i = -4; i <= 4; i++) skShot(P.face + i * .15, { sk: 5, hit: H, frz: 2 * skX(), t: 1, big: 1.5, R: 80, c: 2, col: '#9fe8ff' }); skFx(240, [.7, 1.2, 1.8]); } }] },
};
const SK_ORDER = [0, 1, 3, 2]; // 顯示順序：小技能 1、2、3、大招（存檔鍵 k0、k1、k3、k2）
function skInfo(H, slot) { const K = HSK[H.id]; return slot === 0 ? { n: K.s1, d: H.horn, ult: false } : { n: K.sk[slot - 1].n, d: K.sk[slot - 1].d, ult: slot === 2 }; }
function heroSkill(i) { if (G.state !== 'play' || !P || V2.skCd[i] > 0) return false; V2.fxT = 2.5; const S = HSK[V2.hero.id].sk[i]; V2.skCur = i + 1; V2.skCd[i] = S.cd * heroCdK(V2.hero) * skCdK(i + 1); const r0 = V2.ramX; S.f(); if (V2.ramX > r0) V2.ramSk = i + 1; if (i === 1) { FXQ.push({ k: 'evolve' }); V2.slow = Math.max(V2.slow || 0, .45); V2.fxT = Math.max(V2.fxT, 4); } V2.skUse = (V2.skUse || 0) + 1; FXQ.push({ k: 'blink', x: P.x, y: P.y }); ftxt(P.x, P.y + 230, S.n + '！', '#ffe36a'); return true; }

// ---------- v2.9：首領三種類型 × 三條升級路線（每過一關選一條，互相剋制） ----------
const BTY = [{ n: '刀陣型', d: '刀特別多、血少。走「利刃」路線硬碰最划算' }, { n: '重甲型', d: '刀只打得出六成傷害，技能和火焰打 150%。走「火力」路線' }, { n: '彈幕型', d: '放招特別快。走「身法」路線靠閃現和速度躲' }];
const PATH = [
  { n: '利刃', d: '刀片 +15；你的刀耐久 +1', f() { V2.bank = Math.min(bladeCap() - VIS_BLADES, V2.bank + 15); } },
  { n: '火力', d: '技能、火焰、齒輪等非刀片傷害 +30%；英雄技能冷卻立刻轉好', f() { V2.skCd = [0, 0, 0]; P.hornCd = 0; } },
  { n: '身法', d: '移動 +10%；閃現冷卻 −0.6 秒、距離 +90；回 20% 生命', f() { P.hp = Math.min(P.maxHp, P.hp + P.maxHp * .2); } },
];
function pathPick(i) { V2.path[i]++; PATH[i].f(); V2.pathPend = false; if (G.state === 'path') G.state = 'play'; runSave(); }
// v2.17：每過一關自動存檔（存在本關開頭的狀態）。關掉 App 或按「存檔離開」之後，首頁可以「繼續上一局」。倒下又沒復活，存檔就作廢
function runSave() { if (!P || !V2.team || window.NORENDER) return; const T = V2.team; STORE.run = {  v: 1, id: V2.saveId || (V2.saveId = Date.now()), when: Date.now(), at: today(), hero: T[0].H.id, team: T.map((t, j) => ({ id: t.H.id, f: j === V2.cur ? P.hp / P.maxHp : t.f, dead: t.dead })), cur: V2.cur, lv: P.lv, exp: P.exp, sk: [...P.sk], weps: P.weps.slice(), pas: P.pas.slice(), evo: [...P.evo], coins: P.coins, pellets: P.pellets, kills: P.kills, t: G.t, seg: V2.seg, mult: V2.mult, bank: V2.bank, blades: W.knife ? W.knife.arr.length : 0, temper: V2.temper, pickN: V2.pickN || 0, path: V2.path.slice(), revN: V2.revN, covAll: V2.covAll || 0, chapN: V2.chapN, bossKills: V2.bossKills, miniKills: V2.miniKills, bossFix: V2.bossFix, miniFix: V2.miniFix, bladeKills: V2.bladeKills, stageUp: V2.stageUp, banked: V2.banked || 0, kills0: V2.kills0 || 0, t0: V2.t0 || 0 }; saveUpsert(STORE.run); saveStore(); }
/* v2.38：多個存檔（最多 5 個）。離開時存檔，不結算；首頁可以選一個存檔繼續、刪掉，或開新的一局。這一局真的結束（倒下）才刪掉它的存檔 */
const SAVE_MAX = 5;
function saveList() { const L = Array.isArray(STORE.saves) ? STORE.saves : (STORE.saves = []); if (STORE.run && !L.some(x => x.id === STORE.run.id)) { STORE.run.id = STORE.run.id || 1; L.push(STORE.run); } return L.sort((a, b) => (b.when || 0) - (a.when || 0)); }
function saveUpsert(R) { const L = saveList().filter(x => x.id !== R.id); L.unshift(R); STORE.saves = L.slice(0, SAVE_MAX); }
function saveDelete(id) { STORE.saves = saveList().filter(x => x.id !== id); if (STORE.run && STORE.run.id === id) delete STORE.run; saveStore(); }
function saveUse(id) { const R = saveList().find(x => x.id === id); if (!R) return false; STORE.run = R; V2.saveId = R.id; return true; }
function runClear() { if (STORE.run) { const id = STORE.run.id; delete STORE.run; if (id) STORE.saves = saveList().filter(x => x.id !== id); saveStore(); } }
/* v2.38：存檔離開時把這一局撿到的金幣（乘上倍率）存進錢包，存檔裡的局內金幣歸零，不會重複拿 */
function bankRunCoins() { if (!P || !(P.coins > 0)) return 0; const c = Math.floor(P.coins * (V2.mult || 1)); STORE.coins = (STORE.coins || 0) + c; P.coins = 0; V2.bankedNow = c; return c; }
function saveExit() { if (!P) return; bankRunCoins(); if (V2.team) for (const t of V2.team) { t.dead = false; t.f = Math.max(t.f || 0, .6); } P.hp = Math.max(P.hp, P.maxHp * .6); try { runSave(); } catch (e) { } }
function runDetach() { if (STORE.run) { delete STORE.run; saveStore(); } V2.saveId = Date.now(); } // 開新的一局：舊存檔留著
function runLoad() { const S = STORE.run; if (!S || S.v !== 1 || !P) return false; V2.saveId = S.id || V2.saveId; // 先 newRun()，再把存檔的成長套回去；敵人和地圖照第 N 關重新生成
  for (const id of S.weps.concat(S.pas)) { const e = S.sk.find(x => x[0] === id); if (e) while ((P.sk.get(id) || 0) < e[1]) selectSkill(id); }
  P.lv = S.lv; P.exp = S.exp; P.need = P.lv < OEXP.length ? OEXP[P.lv] : OEXP[OEXP.length - 1]; P.coins = S.coins; P.pellets = S.pellets; P.kills = S.kills || 0;
  for (const id of S.evo) evolve(id);
  G.t = S.t; while (WAVEI < OWAVE.length && OWAVE[WAVEI][0] + OWAVE[WAVEI][4] < G.t) WAVEI++;
  Object.assign(V2, { seg: S.seg, mult: S.mult, bank: S.bank, temper: S.temper, pickN: S.pickN, path: S.path.slice(), revN: S.revN, covAll: S.covAll, chapN: S.chapN, bossKills: S.bossKills, miniKills: S.miniKills, bossFix: S.bossFix, miniFix: S.miniFix, bladeKills: S.bladeKills, stageUp: S.stageUp, banked: S.banked || 0, kills0: S.kills0 || 0, t0: S.t0 || 0 });
  if (W.knife) { while (W.knife.arr.length < S.blades) W.knife.add(); while (W.knife.arr.length > S.blades && W.knife.arr.length > 1) W.knife.remove(W.knife.arr[0]); }
  for (const s of S.team) { const t = V2.team.find(x => x.H.id === s.id); if (t) { t.f = s.f; t.dead = s.dead; } }
  const ci = Math.max(0, V2.team.findIndex(x => x.H.id === (S.team[S.cur] || {}).id)); V2.cur = V2.team[ci].dead ? V2.team.findIndex(x => !x.dead) : ci; if (V2.cur < 0) V2.cur = 0; applyHero(); P.hp = Math.max(1, Math.round(V2.team[V2.cur].f * P.maxHp));
  PK.length = 0; seedBubbles(10); return true; }
// ---------- v2.9：任務（跨局累計，領完升一級，目標和獎勵都變大） ----------
const QUEST = [{ k: 'mini', n: '打倒小首領', base: 2, step: 2, coin: 1500 }, { k: 'boss', n: '打倒首領', base: 1, step: 1, coin: 2500 }, { k: 'bub', n: '撿刀片泡泡', base: 30, step: 30, coin: 1200 }, { k: 'stage', n: '單局通過關數', base: 2, step: 1, coin: 3000 }];
function qs(k) { STORE.q = STORE.q || {}; return STORE.q[k] || (STORE.q[k] = { lv: 0, n: 0 }); }
function questNeed(Q) { return Q.base + Q.step * qs(Q.k).lv; }
function questCoin(Q) { return Math.round(Q.coin * (1 + .5 * qs(Q.k).lv)); }
function questAdd(k, n) { qs(k).n += n; if (k !== 'bub') saveStore(); }
function questSet(k, n) { const q = qs(k); if (n > q.n) { q.n = n; saveStore(); } }
function questClaim(k) { const Q = QUEST.find(q => q.k === k), q = qs(k); if (q.n < questNeed(Q)) return 0; const c = questCoin(Q); STORE.coins = (STORE.coins || 0) + c; q.n = k === 'stage' ? 0 : q.n - questNeed(Q); q.lv++; saveStore(); return c; }

ftxt = function (x, y, val, col) { const cap = STORE.fx === 'lite' || window.AUTOLITE ? 20 : 36; /* 畫面上的飄字上限，太多會眼花 */ while (TXT.length >= cap) TXT.shift(); TXT.push({ x, y, v: val, col, t: 0 }); };

// ---------- v2.13：白頭鷹最多 3 隻。3 級以後不再加數量，改成變大、變痛 ----------
const EAGLE_MAX = 3;
OSK[205].d = ['召喚一隻小白頭鷹保護自己', '白頭鷹 2 隻，長大一點', '白頭鷹 3 隻（上限），再長大', '白頭鷹長成大鳥，傷害大幅提升', '白頭鷹完全長大，傷害再提升'];
function eagleCap() { const w = W.list && W.list.find(o => o.id === 205); if (!w || !w.arr) return; const want = w.count || 1, n = Math.min(EAGLE_MAX, want); if (w.arr.length > n) w.arr.length = n; if (w.count > n) w.count = n; const lv = skillLv(205), orig = OSK[205].c[Math.max(0, lv - 1)] || 1, k = orig / Math.min(EAGLE_MAX, orig); for (const g of w.arr) g.power = w.power * k; }
function eagleScale() { const lv = Math.max(1, skillLv(205)); return (.85 + .15 * lv) * (V2.eagleBig ? 1.3 : 1); } // 1 級 1.0 … 5 級 1.6；進化後 ×1.3
