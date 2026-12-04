// 收纳日子 — Douyin / WeChat mini-game entry (bundled to game.js by minigame/build.mjs).
//
// A canvas port of examples/play.js. Game rules, progress, rewards and stage data are the shared modules in src/
// (unchanged); this file only replaces the DOM screens with canvas drawing: home, level map, round, result, album,
// achievements, events, daily check-in, settings and dialogs. The rewarded-video rules are the TapTap edition's
// (src/ad-rewards.js): every video is opt-in, one video gives one small reward, daily caps apply. There is no shop:
// Douyin does not allow one reward to cost several videos, so the TapTap "video packs" are left out.
import './shims.js';
import * as host from './platform.js';
import { MINIGAME_CONFIG } from './config.js';
import { createUI } from './ui/app.js';
import { createBoard } from './ui/board.js';
import { COLORS, clamp, ease, roundRect, vertical, plate, STYLES, text, wrap, paragraph, glyph, atlasIcon, picture, font } from './ui/kit.js';
import { createStageLoader } from './data.js';
import { t, merit } from './strings.js';
import { createAudio } from './audio.js';
import { Playthrough } from '../src/playthrough.js';
import { restoreSavedGame } from '../src/save-recovery.js';
import { CAMPAIGN_EDITION, toolUnlock } from '../src/campaign.js';
import { DAILY_REWARDS } from '../src/shop.js';
import { AD_TOOL_KINDS } from '../src/ad-rewards.js';
import { requestLabel, requestPictures, requestExamples } from '../src/requests.js';
import { meritCatalog } from '../src/collections.js';
import { newArt } from '../src/art.js';
import { neighborNoteKey, streakProfile, VICTORY_PARTICLES } from '../src/feedback-profile.js';
import { loadFailureKey } from '../src/load-failure.js';

const LOCALE = 'zh-CN';
const SAVE_KEY = 'sorting-playthrough-v1';
const ASSETS = 'assets/';
const MAIN_IMAGES = { home: 'img/home-world.webp', icons: 'img/ui-icons.webp' };
const TOOLS = ['sweep', 'return', 'scan', 'rub'];

// ---------------------------------------------------------------- screen and services
const info = host.systemInfo();
let W = info.width, H = info.height;
const dpr = info.dpr;
const canvas = host.screen();
canvas.width = Math.round(W * dpr);
canvas.height = Math.round(H * dpr);
const g = canvas.getContext('2d');
const ui = createUI({ g, width: W, height: H });
const store = host.createStorage();
const setting = key => store.getItem(key);
const flag = key => setting(key) === '1';
const setFlag = key => { try { store.setItem(key, '1'); } catch {} };
const motion = () => setting('sorting-motion') !== 'off';
const flashAllowed = () => setting('sorting-flash') !== 'off';
let hidden = false;
const audio = createAudio({ setting, visible: () => !hidden });
const ads = host.createRewardedVideo();
const sidebar = host.createSidebar();
let sidebarSupported = false;
const haptic = () => { if (setting('sorting-haptics') === 'on' && motion()) host.vibrate(); };

// The capsule (··· / close) covers the top-right corner; top-row controls stay left of it and the first row is
// aligned with it.
const capsule = host.menuButton();
const SAFE_TOP = Math.max(info.safeTop, 20);
const TOP = capsule ? capsule.top : SAFE_TOP + 6;
const RIGHT = capsule ? capsule.left - 8 : W - 12;
const BOTTOM = H - info.safeBottom;

// ---------------------------------------------------------------- images
const images = new Map(), pending = new Map();
let redrawSoon = true;
const imageFile = path => (MINIGAME_CONFIG.images === 'png' ? path.replace(/\.webp$/, '.png') : path);
const assetPath = path => imageFile(path.startsWith('img/') ? path : ASSETS + path);
function loadImage(path) {
  if (images.has(path)) return Promise.resolve(images.get(path));
  if (!pending.has(path)) pending.set(path, host.loadImage(assetPath(path)).then(image => { images.set(path, image); pending.delete(path); redrawSoon = true; return image; }, error => { pending.delete(path); throw error; }));
  return pending.get(path);
}
// For drawing: the picture if it is ready, else start loading it and draw nothing this frame.
const img = path => { if (!path) return null; const image = images.get(path); if (!image) loadImage(path).catch(() => {}); return image ?? null; };

// ---------------------------------------------------------------- state
let game = null, view = 'loading', uiBusy = false, eraseMode = false, board = null, builtAttempt = null;
let loadProgress = 0, loadError = null, cachedRaw = null;
let collectionStreak = 0, lastCollectionAt = 0, dailyOffered = false, firstPickShownAt = 0;
const dialogs = [];
const slots = new Map(); // feedback targets from the last frame: 'bay-0', 'tray-3' → rect
const pops = new Map(); // key → start time of a little bounce
const loadStage = createStageLoader(name => host.readBinary(`${ASSETS}data/${name}`));
const stageAssets = new Map();

const clockText = value => {
  const seconds = Math.max(0, Math.ceil(value));
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;
};
const remainingTime = end => {
  const seconds = Math.max(0, Math.ceil((end - Date.now()) / 1000));
  return seconds < 3600 ? clockText(seconds) : `${Math.floor(seconds / 3600)}:${String(Math.floor(seconds / 60) % 60).padStart(2, '0')}:${String(seconds % 60).padStart(2, '0')}`;
};
const toast = message => ui.toast(message);
// Snapshots for drawing, taken once per frame (inspect() copies the whole record).
let frameSnap = null, frameRound = null;
const snap = () => (frameSnap ??= game.inspect());
const roundState = () => (frameRound ??= game.round.inspect());

// ---------------------------------------------------------------- dialogs
// actions: [label, callback, style]. Tapping an action closes the dialog first, then runs the callback.
function dialog(title, message, actions = [], options = {}) {
  dialogs.push({ title, message, actions, ...options });
}
const closeDialog = () => { const d = dialogs.pop(); d?.onClose?.(); };
const closeAll = () => { while (dialogs.length) closeDialog(); };
const topDialog = () => dialogs[dialogs.length - 1];

// Runs one game action at a time; a failure shows the save error and keeps the previous committed state.
async function task(operation) {
  if (uiBusy) return;
  uiBusy = true;
  try {
    await operation();
  } catch (error) {
    console.error('Action failed', error);
    dialog(t('saveFailed'), t('saveError'));
  } finally {
    uiBusy = false;
    if (view === 'game' && game && !game.inspect().player.attempt && game.inspect().result) view = 'result';
  }
}

// ---------------------------------------------------------------- rounds
async function prepare(number, restart = false) {
  const active = game.inspect().player.attempt;
  const payload = !restart && active?.number === number ? game.payload : await loadStage(number);
  if (stageAssets.get(number)?.payload === payload) return;
  const paths = new Set([...Object.values(payload.scene.sprites), payload.scene.background, ...(payload.scene.decorations ?? []).map(x => x.path)]);
  let done = 0;
  const pictures = new Map(await Promise.all([...paths].map(path => loadImage(path).then(image => { loadingRound = ++done / paths.size; return [path, image]; }))));
  stageAssets.set(number, { payload, pictures });
}
let loadingRound = null;

function openRound(number, restart = false) {
  task(async () => {
    loadingRound = 0;
    try { await prepare(number, restart); } finally { loadingRound = null; }
    const status = await game.start(number, { restart });
    if (status === 'energy') {
      const power = game.powerStatus();
      return dialog(t('energy', { n: power.amount, max: power.capacity }), t('noEnergy'), energyVideoActions(number, restart));
    }
    if (status === 'locked') return toast(t('locked', { n: number }));
    disposeBoard();
    eraseMode = false;
    view = 'game';
    audio.scene('game');
  });
}

function disposeBoard() {
  board?.dispose();
  board = null;
  builtAttempt = null;
  collectionStreak = 0;
  lastCollectionAt = 0;
  ui.clearEffects();
}

function ensureBoard() {
  const run = snap().player.attempt;
  if (!run) return null;
  if (board && builtAttempt === run.attemptId) return board;
  disposeBoard();
  const assets = stageAssets.get(run.number);
  if (!assets || assets.payload !== game.payload) {
    prepare(run.number).catch(error => { console.error(error); toast(t('loadFailureTitle')); });
    return null;
  }
  board = createBoard({ payload: game.payload, pictures: assets.pictures, currentRound: () => game.round, offscreen: host.offscreen, dpr, motion });
  builtAttempt = run.attemptId;
  return board;
}

function goHome() {
  task(async () => {
    await game.save();
    disposeBoard();
    view = 'home';
    audio.scene('home');
  });
}

function restartDialog() {
  dialog(t('retry'), t('confirmRestart'), [[t('retry'), () => openRound(game.number, true), 'primary']]);
}

function pauseDialog() {
  const power = game.powerStatus(), stars = Object.values(game.inspect().player.ratings).reduce((sum, n) => sum + n, 0);
  dialog(t('paused'), `${t('energy', { n: power.amount, max: power.capacity })} · ${t('totalStars', { n: stars })}`, [
    [t('resume'), () => {}, 'primary'],
    [t('back'), goHome],
    [t('retry'), restartDialog],
    [t('settings'), openSettings],
  ]);
}

function pick(point) {
  if (uiBusy || dialogs.length || !game.round || !board) return;
  const state = game.round.inspect();
  if (state.phase !== 'live' && !eraseMode) return;
  const { point: world, radius } = board.pick(point);
  task(async () => {
    if (eraseMode) {
      const id = game.round.locateErase(world);
      if (id === null) return;
      await applyTool('rub', id);
      eraseMode = false;
    } else showSignals(await game.move({ kind: 'pointer', point: world, radius, preference: 'careful' }));
    if (game.round?.inspect().phase === 'done') await new Promise(resolve => setTimeout(resolve, motion() ? 430 : 0));
  });
}

function showSignals(signals = []) {
  if (signals.some(s => ['selectionBlocked', 'trayStored', 'selectionReversed', 'trayReturned', 'tokenErased'].includes(s.kind))) collectionStreak = 0;
  if (signals.some(s => s.kind === 'boardDelivered') && game.number === 1) setFlag('sorting-first-pick-done');
  if (signals.some(s => s.kind === 'boardDelivered')) {
    const now = Date.now();
    collectionStreak = now - lastCollectionAt < 5000 ? collectionStreak + 1 : 1;
    lastCollectionAt = now;
    if ([3, 5, 8].includes(collectionStreak)) praise(t(`streakPraise${collectionStreak}`, { n: collectionStreak }), collectionStreak);
  }
  if (signals.some(s => s.kind === 'trayStored') && game.round?.inspect().phase === 'live') {
    const free = game.round.inspect().tray.filter(cell => cell.available && cell.tokenId === null).length;
    if (!flag('sorting-tray-known')) { setFlag('sorting-tray-known'); toast(t('trayIntro')); }
    else if (free === 1) toast(t('trayLast'));
  }
  if (signals.some(s => s.kind === 'selectionBlocked')) {
    shakeBoard = Date.now();
    toast(t('blocked'));
    audio.sound('blocked');
  }
  for (const signal of signals) {
    if (!['boardDelivered', 'trayStored', 'trayDelivered'].includes(signal.kind)) continue;
    const token = game.payload.stage.specimens[signal.tokenId];
    const key = signal.kind === 'trayStored' ? `tray-${signal.cell}` : `bay-${signal.bay}`;
    let from = board?.project(signal.tokenId);
    if (signal.kind === 'trayDelivered') {
      const cell = slots.get(`tray-${signal.cell}`);
      if (cell) from = { x: cell.x + cell.w / 2, y: cell.y + cell.h / 2, width: cell.w, height: cell.h, size: cell.w, rotation: 0 };
    }
    fly(game.payload.scene.sprites[token.form], from, key, signal.kind === 'boardDelivered');
    board?.burst(signal.tokenId, signals.some(item => item.kind === 'bayCompleted'));
    const material = /glass|bottle|metal|key|can|coin|tool/i.test(requestLabel(token.group, 'en')) ? 'metal' : 'soft';
    audio.sound('pickup', material);
    haptic();
  }
  if (signals.some(s => s.kind === 'bayCompleted')) {
    audio.sound('box');
    for (const item of signals.filter(s => s.kind === 'bayCompleted')) setTimeout(() => finishBox(`bay-${item.bay}`), 520);
  }
  for (const signal of signals) {
    if (signal.kind === 'tokenErased') board?.burst(signal.tokenId, true);
    if (['scanHighlighted', 'scanFocused', 'trayReturned', 'selectionReversed', 'tokenErased'].includes(signal.kind)) audio.sound('tool');
  }
}

async function applyTool(kind, id) {
  const response = await game.use(kind, id);
  if (response.status === 'empty') toolVideoDialog(kind, id);
  else if (response.status === 'locked') toast(t('locked', { n: toolUnlock(kind, game.inspect().roundEdition ?? 'classic') }));
  else if (response.status === 'unavailable') toast(t('unavailable'));
  else {
    showSignals(response.signals);
    if (kind === 'scan') {
      const marked = game.round?.inspect().scanTokens.length ?? 0;
      toast(marked ? t('scanShown', { n: marked }) : t('introScan'));
    }
  }
}

function tapTool(kind) {
  const state = game.round?.inspect();
  if (!state) return;
  const unlock = toolUnlock(kind, game.inspect().roundEdition ?? 'classic');
  if (game.number < unlock) return toast(t('locked', { n: unlock }));
  if (state.phase === 'done') return;
  if (kind === 'sweep' && game.wallet(kind) > 0 && state.phase === 'live' && !flag('sorting-sweep-known')) {
    return dialog(t('sweep'), t('sweepConfirm'), [[t('useNow'), () => { setFlag('sorting-sweep-known'); task(() => applyTool(kind)); }, 'primary']]);
  }
  if (kind === 'rub' && game.wallet(kind) > 0 && state.phase === 'live') {
    eraseMode = !eraseMode;
    if (eraseMode) toast(t('selectedErase'));
    return;
  }
  task(() => applyTool(kind));
}

// ---------------------------------------------------------------- rewarded video
const videoTitle = kind => t(kind === 'bay' ? 'request' : kind === 'tray' ? 'tray' : kind);
async function watchVideo(placement, kind, after) {
  let granted = false;
  await task(async () => {
    audio.pause();
    const outcome = await ads.watch();
    audio.resume();
    if (outcome === 'rewarded') {
      const result = await game.adReward(placement, kind, crypto.randomUUID());
      if (result === 'granted') { granted = true; toast(t('adGranted')); }
      else if (result === 'limit') toast(t('adNone'));
    } else if (outcome === 'closed') toast(t('adClosed'));
    else if (outcome === 'unavailable') toast(t('adUnavailable'));
  });
  if (granted && after) after();
}
function energyVideoActions(number, restart) {
  if (!ads.available()) return [];
  const left = game.adStatus('energy').left;
  if (left < 1) return [];
  return [[t('adEnergy', { n: left }), () => watchVideo('energy', null, () => openRound(number, restart)), 'video']];
}
function toolVideoDialog(kind, id) {
  if (!ads.available() || !AD_TOOL_KINDS.includes(kind)) return dialog(videoTitle(kind), t('noCredit'));
  const left = game.adStatus('tool').left;
  if (left < 1) return dialog(videoTitle(kind), t('adNone'));
  dialog(videoTitle(kind), t('adToolInfo', { n: left }), [[t('adWatch'), () => watchVideo('tool', kind, () => task(() => applyTool(kind, id))), 'video']]);
}

// ---------------------------------------------------------------- Douyin sidebar revisit
function openSidebar() {
  const left = game.adStatus('sidebar').left;
  const fromSidebar = sidebar.fromSidebar();
  const actions = fromSidebar && left > 0
    ? [[t('sidebarClaim'), claimSidebar, 'primary']]
    : left > 0 ? [[t('sidebarGo'), () => sidebar.open(), 'primary']] : [];
  dialog(t('sidebarTitle'), `${t('sidebarInfo')}\n${left > 0 ? t('sidebarSteps') : t('sidebarDone')}`, actions, { icon: 'gift' });
}
function claimSidebar() {
  task(async () => {
    const result = await game.adReward('sidebar', null, crypto.randomUUID());
    if (result === 'granted') { audio.sound('box'); toast(t('sidebarGot')); }
    else toast(t('sidebarDone'));
  });
}

// ---------------------------------------------------------------- daily check-in, settings, map, requests
const rewardText = reward => Object.entries(reward).map(([kind, n]) => `${t(kind === 'stamina' ? 'powerName' : `${kind}Short`)} × ${n}`).join(' · ');
function openDaily() {
  dialog(t('dailyTitle'), t('dailyInfo'), [], { kind: 'daily', body: dailyBody });
}
function claimDaily() {
  task(async () => {
    const got = await game.claimDaily();
    closeAll();
    if (got) {
      audio.sound('box');
      pops.set('daily', Date.now());
      toast(t('dailyGot', { reward: rewardText(got.reward) }));
    }
  });
}

function openSettings() {
  dialog(t('settings'), t('local'), [], { kind: 'settings', body: settingsBody });
}
let versionTaps = 0;

function openMap() {
  const player = game.inspect().player;
  ui.setScroll('map', Math.max(0, (player.frontier - 1) * 80 - 120));
  dialog(t('stages'), t('progress', { n: Object.keys(player.ratings).length }), [], { kind: 'map', body: mapBody, tall: true });
}

function showRequest(group) {
  dialog(requestLabel(group, LOCALE), t('requestContents'), [], { body: requestBody(group) });
}

function shareGame(number) {
  host.share(number ? t('shareText', { n: number }) : t('shareTitle'));
}

// ---------------------------------------------------------------- effects
let shakeBoard = 0;
function fly(sprite, from, key, correct) {
  const image = img(sprite);
  const target = () => slots.get(key);
  if (!from || !image || !target() || !motion()) { arrival(key, correct); return; }
  const start = { ...from };
  ui.effect({
    duration: 575,
    draw(c, t) {
      const to = target();
      if (!to) return;
      const tx = to.x + to.w / 2, ty = to.y + to.h / 2, dx = tx - start.x, dy = ty - start.y;
      const landing = Math.min(1, Math.max(20, Math.min(to.w, to.h) * 0.55) / Math.max(start.width, start.height));
      let x, y, s, r, a = 1;
      if (t < 0.17) { const k = ease.out(t / 0.17); x = 0; y = -14 * k; s = 1 + 0.12 * k; r = start.rotation; }
      else if (t < 0.5) { const k = ease.inOut((t - 0.17) / 0.33); x = dx * 0.42 * k; y = -14 + (Math.min(-32, dy * 0.48 - 28) + 14) * k; s = 1.12 - 0.06 * k; r = start.rotation * (1 - 0.65 * k); }
      else if (t < 0.89) { const k = ease.in((t - 0.5) / 0.39); const my = Math.min(-32, dy * 0.48 - 28); x = dx * 0.42 + dx * 0.58 * k; y = my + (dy - my) * k; s = 1.06 + (landing - 1.06) * k; r = start.rotation * 0.35 * (1 - k); }
      else { const k = (t - 0.89) / 0.11; x = dx; y = dy + 2 * k; s = landing * (1 - 0.1 * k); r = 0; a = 1 - k; }
      c.globalAlpha = a;
      c.translate(start.x + x, start.y + y);
      c.rotate(r * Math.PI / 180);
      c.scale(s, s);
      c.drawImage(image, -start.width / 2, -start.height / 2, start.width, start.height);
    },
    done: () => arrival(key, correct),
  });
}
function arrival(key, correct) {
  pops.set(key, Date.now());
  const rect = slots.get(key);
  if (!rect || !motion()) return;
  ui.effect({ duration: 330, draw(c, t) {
    const r = slots.get(key) ?? rect, size = Math.min(r.w, r.h) * 0.85 * (0.65 + 0.6 * ease.out(t));
    c.globalAlpha = 0.6 * (1 - t);
    c.strokeStyle = '#fff6b0'; c.lineWidth = 4;
    c.beginPath(); c.arc(r.x + r.w / 2, r.y + r.h / 2, size / 2, 0, Math.PI * 2); c.stroke();
  } });
  if (correct) ui.effect({ duration: 520, draw(c, t) {
    const r = slots.get(key) ?? rect;
    const s = t < 0.25 ? 0.55 + 0.58 * ease.out(t / 0.25) : 1;
    const lift = t > 0.65 ? -9 * (t - 0.65) / 0.35 : 0;
    c.globalAlpha = t < 0.25 ? t / 0.25 : t > 0.65 ? 1 - (t - 0.65) / 0.35 : 1;
    const x = Math.min(W - 20, r.x + r.w - 8), y = Math.max(20, r.y + 10) + lift;
    c.beginPath(); c.arc(x, y, 11 * s, 0, Math.PI * 2); c.fillStyle = '#3da444'; c.fill();
    glyph(c, 'check', x, y, 16 * s, '#ffffff', { width: 3.5 });
  } });
}
function finishBox(key) {
  arrival(key, false);
  const rect = slots.get(key);
  if (!rect || !motion()) return;
  const cx = rect.x + rect.w / 2, cy = rect.y + rect.h / 2;
  const bits = Array.from({ length: 10 }, (_, i) => ({ a: i / 10 * Math.PI * 2 + Math.random() * 0.3, d: 30 + Math.random() * 24, c: ['#ffd45a', '#8ad66a', '#ffffff', '#f49b7a'][i % 4] }));
  ui.effect({ duration: 600, draw(c, t) {
    c.globalAlpha = 1 - t;
    for (const b of bits) {
      const k = ease.out(t);
      c.fillStyle = b.c;
      c.beginPath(); c.arc(cx + Math.cos(b.a) * b.d * k, cy + Math.sin(b.a) * b.d * k + 20 * t * t, 3.5 * (1 - t * 0.5), 0, Math.PI * 2); c.fill();
    }
  } });
}
function praise(message, count) {
  if (!board) return;
  const profile = streakProfile(count);
  audio.sound('combo', 'soft', profile.pitch);
  if (!motion()) return toast(message);
  const r = board.rect;
  ui.effect({ duration: 1100, draw(c, t) {
    const s = t < 0.2 ? 0.6 + (profile.scale - 0.6) * ease.back(t / 0.2) : profile.scale;
    c.globalAlpha = t > 0.75 ? 1 - (t - 0.75) / 0.25 : 1;
    c.translate(r.x + r.w / 2, r.y + r.h * 0.32 - 18 * t);
    c.scale(s, s);
    text(c, message, 0, 0, { size: profile.fontSize + 4, weight: 900, color: '#fffbe0', stroke: '#c0762c', strokeWidth: 6, shadow: '#6a3b1660', shadowY: 4 });
  } });
}
function celebrate() {
  if (!motion()) return;
  const colors = ['#ffd45a', '#8ad66a', '#6ab9e8', '#f49b7a', '#fff6cf', '#e889b6'];
  const pieces = Array.from({ length: VICTORY_PARTICLES }, (_, i) => ({ x: Math.random() * W, vx: (Math.random() - 0.5) * 60, delay: Math.random() * 500, spin: Math.random() * 6, c: colors[i % colors.length], w: 6 + Math.random() * 5 }));
  ui.effect({ duration: 2600, draw(c, t, now) {
    const flash = flashAllowed();
    for (const p of pieces) {
      const k = Math.max(0, t * 2600 - p.delay) / 2100;
      if (k <= 0 || k >= 1) continue;
      c.save();
      c.globalAlpha = flash ? 1 - k * k : 0.7 * (1 - k);
      c.translate(p.x + p.vx * k, -20 + (H * 0.8) * k);
      c.rotate(p.spin * k * 6);
      c.fillStyle = p.c;
      c.fillRect(-p.w / 2, -p.w * 0.8, p.w, p.w * 1.6);
      c.restore();
    }
  } });
}

// ---------------------------------------------------------------- drawing helpers
function button(id, r, label, style, onTap, { disabled = false, size = 16, icon = null, sub = null, video = false } = {}) {
  const s = STYLES[disabled ? 'disabled' : style] ?? STYLES.secondary;
  const pressed = !disabled && ui.pressed(id);
  const lift = plate(g, r.x, r.y, r.w, r.h, { radius: Math.min(16, r.h / 2.6), top: s.top, bottom: s.bottom, edge: s.edge, border: s.border, depth: 4, pressed });
  const cy = r.y + lift + r.h / 2;
  let cx = r.x + r.w / 2;
  if (video) {
    // Douyin asks for the platform's video mark on rewarded-video buttons.
    const vw = 26, vh = 18;
    g.font = font(size, 850);
    const width = Math.min(r.w - 60, g.measureText(label).width);
    const vx = cx - (width + vw + 8) / 2;
    roundRect(g, vx, cy - vh / 2, vw, vh, 5); g.fillStyle = '#fffbe8'; g.fill();
    g.beginPath(); g.moveTo(vx + 10, cy - 5); g.lineTo(vx + 18, cy); g.lineTo(vx + 10, cy + 5); g.closePath(); g.fillStyle = s.edge; g.fill();
    cx = vx + vw + 8 + width / 2;
  }
  if (icon) glyph(g, icon, r.x + 26, cy, 22, s.color);
  text(g, label, cx + (icon ? 12 : 0), sub ? cy - 8 : cy, { size, weight: 850, color: s.color, maxWidth: r.w - (icon ? 56 : 24), shadow: s.textShadow, shadowY: 2 });
  if (sub) text(g, sub, cx, cy + 14, { size: 12, weight: 800, color: s.color, maxWidth: r.w - 24 });
  if (!disabled) ui.hit(r, () => { audio.gesture(); onTap(); }, id);
  else ui.hit(r, () => {}, id);
}

function roundButton(id, x, y, size, name, onTap, { atlas = false } = {}) {
  const pressed = ui.pressed(id);
  const s = STYLES.round;
  const lift = pressed ? 2 : 0;
  g.beginPath(); g.arc(x, y + 3, size / 2, 0, Math.PI * 2); g.fillStyle = s.edge; g.fill();
  g.beginPath(); g.arc(x, y + lift, size / 2, 0, Math.PI * 2); g.fillStyle = vertical(g, y - size / 2, y + size / 2, [[0, s.top], [1, s.bottom]]); g.fill();
  g.lineWidth = 2; g.strokeStyle = s.border; g.stroke();
  if (atlas) atlasIcon(g, img(MAIN_IMAGES.icons), name, x, y + lift, size * 0.9);
  else glyph(g, name, x, y + lift, size * 0.5, s.color, { width: 2.6 });
  ui.hit({ x: x - size / 2 - 4, y: y - size / 2 - 4, w: size + 8, h: size + 8 }, () => { audio.gesture(); onTap(); }, id);
}

function pill(x, y, w, glyphName, value, glyphColor) {
  plate(g, x, y, w, 36, { radius: 18, top: '#fffdf1', bottom: '#fff0ce', edge: '#b89050', depth: 3, border: '#fff6d6' });
  glyph(g, glyphName, x + 4, y + 17, 30, glyphColor, { shadow: glyphName === 'heart' ? '#a94d30' : '#b77c2c', shadowY: 2 });
  text(g, value, x + w / 2 + 10, y + 18, { size: 19, weight: 900, color: '#72522a', maxWidth: w - 30 });
}

function popScale(key, now) {
  const start = pops.get(key);
  if (!start) return 1;
  const k = (now - start) / 280;
  if (k >= 1) { pops.delete(key); return 1; }
  return k < 0.3 ? 1 - 0.06 * (k / 0.3) : k < 0.65 ? 0.94 + 0.13 * ((k - 0.3) / 0.35) : 1.07 - 0.07 * ((k - 0.65) / 0.35);
}

function backdrop(alpha = 1) {
  const home = img(MAIN_IMAGES.home);
  if (home) picture(g, home, 0, 0, W, H);
  else { g.fillStyle = '#6ab9a0'; g.fillRect(0, 0, W, H); }
  if (alpha < 1) { g.fillStyle = `rgba(255,247,218,${1 - alpha})`; g.fillRect(0, 0, W, H); }
}

// ---------------------------------------------------------------- loading screen
function drawLoading(now) {
  g.fillStyle = vertical(g, 0, H, [[0, '#6ab9a0'], [1, '#2f6f5d']]);
  g.fillRect(0, 0, W, H);
  drawLogo(W / 2, H * 0.36, Math.min(1, W / 390));
  const w = Math.min(W * 0.72, 300), x = (W - w) / 2, y = H * 0.6;
  roundRect(g, x, y, w, 14, 7); g.fillStyle = '#ffffff33'; g.fill(); g.lineWidth = 2; g.strokeStyle = '#fff3cc'; g.stroke();
  const p = clamp(loadProgress, 0, 1);
  if (p > 0) { roundRect(g, x + 2, y + 2, Math.max(10, (w - 4) * p), 10, 5); g.fillStyle = vertical(g, y, y + 14, [[0, '#ffe08a'], [1, '#f2b84b']]); g.fill(); }
  if (loadError) {
    paragraph(g, loadError, x - 10, y + 30, w + 20, { size: 14, color: '#fff8df' });
    button('retry-load', { x: W / 2 - 80, y: y + 90, w: 160, h: 48 }, t('tapRetry'), 'secondary', () => { loadError = null; boot(); });
  } else text(g, t('loading', { n: Math.floor(p * 100) }), W / 2, y + 34, { size: 14, color: '#fff8df' });
  t('healthAdvice').split('\n').forEach((line, i) => text(g, line, W / 2, BOTTOM - 46 + i * 20, { size: 11, weight: 500, color: '#e6f3ea', maxWidth: W - 24 }));
}

function drawLogo(cx, cy, scale = 1) {
  g.save();
  g.translate(cx, cy);
  g.rotate(-5 * Math.PI / 180);
  g.scale(scale, scale);
  const line = (value, y, size, color) => {
    text(g, value, 0, y + 6, { size, weight: 900, color: '#805232' });
    text(g, value, 0, y, { size, weight: 900, color, stroke: '#a56b32', strokeWidth: 9 });
    text(g, value, 0, y, { size, weight: 900, color });
  };
  line('收纳', -34, 64, '#fff6cf');
  line('日子', 40, 72, '#ffcd5c');
  g.restore();
}

// ---------------------------------------------------------------- home
function drawHome(now) {
  backdrop();
  const player = snap().player, power = game.powerStatus();
  const stars = Object.values(player.ratings).reduce((sum, n) => sum + n, 0);
  // Top row: energy and stars, settings left of the capsule.
  pill(30, TOP, 92, 'heart', `${power.amount}/${power.capacity}`, COLORS.red);
  pill(142, TOP, 86, 'star', String(stars), '#f7c44c');
  roundButton('settings', RIGHT - 21, TOP + 18, 40, 'gear', openSettings);
  if (power.refillIn !== null && power.amount < power.capacity) text(g, t('refill', { time: clockText(power.refillIn) }), 76, TOP + 48, { size: 10, color: '#fffef0', shadow: '#487b78', shadowY: 1 });
  const navTop = BOTTOM - 78;
  const area = navTop - TOP - 40;
  // Logo and town.
  const logoY = TOP + 40 + area * 0.16;
  drawLogo(W / 2, logoY, Math.min(1, W / 390));
  text(g, t('townName'), W / 2, logoY + 88, { size: 13, weight: 800, color: '#fffef0', shadow: '#487b78', shadowY: 2 });
  // Scene shortcuts.
  const icons = img(MAIN_IMAGES.icons);
  const shortcut = (id, x, y, name, label, badge, onTap) => {
    const s = ui.pressed(id) ? 0.94 : 1;
    g.save(); g.translate(x, y); g.scale(s, s);
    atlasIcon(g, icons, name, 0, 0, 68);
    text(g, label, 0, 36, { size: 12, weight: 900, color: '#fff9dc', shadow: '#5c512f', shadowY: 2 });
    if (badge) {
      g.font = font(10, 800);
      const bw = Math.min(95, g.measureText(badge).width + 16);
      roundRect(g, -bw / 2, 46, bw, 18, 9); g.fillStyle = '#a46033'; g.fill(); g.lineWidth = 1; g.strokeStyle = '#e7be72'; g.stroke();
      text(g, badge, 0, 55, { size: 10, weight: 800, color: '#fff8dc', maxWidth: bw - 8 });
    }
    g.restore();
    ui.hit({ x: x - 44, y: y - 40, w: 88, h: 108 }, () => { audio.gesture(); onTap(); }, id);
  };
  const rowY = TOP + 40 + area * 0.36;
  shortcut('album', 52, rowY, 'album', t('album'), player.frontier < 5 ? t('locked', { n: 5 }) : `${game.albumStatus().count}/48`, () => setView('album'));
  shortcut('events', W - 52, rowY, 'events', t('events'), player.frontier < 12 ? t('locked', { n: 12 }) : t('raceReady'), () => setView('events'));
  // Daily check-in card.
  const daily = game.daily();
  const dy = rowY + 86, ds = popScale('daily', now);
  g.save(); g.translate(64, dy + 42); g.scale(ds * (ui.pressed('daily') ? 0.95 : 1), ds * (ui.pressed('daily') ? 0.95 : 1));
  plate(g, -44, -42, 88, 84, { radius: 18, top: '#fffdf4', bottom: '#f4e6c2', edge: '#c9a66c', depth: 3, border: '#ffffff' });
  atlasIcon(g, icons, 'events', 0, -10, 46);
  text(g, t('dailyTitle'), 0, 26, { size: 12, weight: 800, color: '#6f5434', maxWidth: 80 });
  if (daily.claimable) { g.beginPath(); g.arc(34, -32, 7, 0, Math.PI * 2); g.fillStyle = '#e9604a'; g.fill(); g.lineWidth = 2; g.strokeStyle = '#fff'; g.stroke(); }
  g.restore();
  ui.hit({ x: 20, y: dy, w: 88, h: 84 }, () => { audio.gesture(); openDaily(); }, 'daily');
  // Level map.
  const my = dy + 104;
  g.save(); g.translate(64, my + 38); const ms = ui.pressed('map') ? 0.95 : 1; g.scale(ms, ms);
  plate(g, -40, -38, 80, 76, { radius: 17, top: '#6ab9a0', bottom: '#3c8b75', edge: '#3f6751', depth: 4, border: '#f7dda7' });
  glyph(g, 'map', 0, -9, 32, '#fff9dc', { width: 2.4 });
  text(g, t('stages'), 0, 22, { size: 12, weight: 900, color: '#fff9dc', maxWidth: 74 });
  g.restore();
  ui.hit({ x: 24, y: my, w: 80, h: 76 }, () => { audio.gesture(); openMap(); }, 'map');
  // Douyin sidebar reward.
  if (sidebarSupported) {
    const sy = dy + 42;
    g.save(); g.translate(W - 58, sy); const ss = ui.pressed('sidebar') ? 0.95 : 1; g.scale(ss, ss);
    plate(g, -38, -38, 76, 76, { radius: 18, top: '#ffe9a6', bottom: '#f3c25c', edge: '#b98a3a', depth: 3, border: '#fff6d6' });
    glyph(g, 'gift', 0, -8, 32, '#9b5a22', { width: 2.2 });
    text(g, t('sidebarTitle'), 0, 22, { size: 11, weight: 900, color: '#7a4a1c', maxWidth: 70 });
    if (game.adStatus('sidebar').left > 0) { g.beginPath(); g.arc(30, -30, 7, 0, Math.PI * 2); g.fillStyle = '#e9604a'; g.fill(); }
    g.restore();
    ui.hit({ x: W - 96, y: sy - 38, w: 76, h: 76 }, () => { audio.gesture(); openSidebar(); }, 'sidebar');
  }
  // Play button.
  const number = player.attempt?.number ?? player.cursor;
  const pw = Math.min(W * 0.67, 300), ph = 78, px = (W - pw) / 2, py = navTop - ph - 46;
  const breathe = motion() ? 1 + 0.015 * Math.sin(now / 420) : 1;
  g.save(); g.translate(W / 2, py + ph / 2); g.scale(breathe, breathe); g.translate(-W / 2, -py - ph / 2);
  const lift = plate(g, px, py, pw, ph, { radius: 26, top: STYLES.primary.top, edge: '#2b7b3f', depth: 6, border: '#ffffda', borderWidth: 3, pressed: ui.pressed('play') });
  glyph(g, 'play', px + 40, py + lift + ph / 2, 30, '#fffde8', { shadow: '#37883a', shadowY: 3 });
  text(g, t(player.attempt ? 'continue' : 'startGame'), W / 2 + 14, py + lift + 30, { size: 25, weight: 900, color: '#fffde8', shadow: '#357f33', maxWidth: pw - 100 });
  text(g, t('level', { n: number }), W / 2 + 14, py + lift + 57, { size: 13, weight: 800, color: '#eeffd3' });
  g.restore();
  ui.hit({ x: px, y: py, w: pw, h: ph + 6 }, () => { audio.gesture(); openRound(number); }, 'play');
  text(g, t('progress', { n: Object.keys(player.ratings).length }), W / 2, navTop - 18, { size: 12, weight: 800, color: '#fff5d2', shadow: '#3e522d', shadowY: 2 });
  drawMotes(now);
  drawNav('home');
  // Offer today's check-in once per launch, after the first level so it never covers the tutorial.
  if (!dailyOffered && player.frontier >= 2 && daily.claimable && !dialogs.length && !uiBusy) {
    dailyOffered = true;
    setTimeout(() => { if (view === 'home' && !dialogs.length && !uiBusy) openDaily(); }, 700);
  }
}

const motes = Array.from({ length: 7 }, (_, i) => ({ x: [0.2, 0.72, 0.4, 0.86, 0.3, 0.6, 0.12][i], y: [0.5, 0.66, 0.23, 0.4, 0.35, 0.55, 0.62][i], phase: i * 1.3 }));
function drawMotes(now) {
  if (!motion()) return;
  for (const m of motes) {
    const k = (Math.sin(now / 1100 + m.phase) + 1) / 2;
    const x = m.x * W + 20 * k, y = m.y * H - 38 * k;
    g.save();
    g.globalAlpha = 0.2 + 0.7 * k;
    const glow = g.createRadialGradient(x, y, 0, x, y, 9);
    glow.addColorStop(0, '#ffffcf'); glow.addColorStop(1, '#ffe7a200');
    g.fillStyle = glow;
    g.beginPath(); g.arc(x, y, 9, 0, Math.PI * 2); g.fill();
    g.restore();
  }
}

const NAV = ['home', 'album', 'merits', 'events'];
function setView(next) {
  task(async () => {
    if (snap().player.attempt && view === 'game') await game.save();
    disposeBoard();
    eraseMode = false;
    view = next;
    ui.setScroll('screen', 0);
    audio.scene(next);
  });
}
function drawNav(current) {
  const h = 78 + (H - BOTTOM), y = BOTTOM - 78;
  g.fillStyle = vertical(g, y, H, [[0, '#fff1cd'], [1, '#e7c794']]);
  g.fillRect(0, y, W, h);
  g.fillStyle = '#b48c50'; g.fillRect(0, y - 3, W, 3);
  g.fillStyle = '#fff6db'; g.fillRect(0, y, W, 4);
  const icons = img(MAIN_IMAGES.icons), w = (W - 10) / NAV.length;
  NAV.forEach((name, i) => {
    const x = 5 + i * w, active = name === current || (name === 'home' && ['game', 'result'].includes(current));
    if (active) plate(g, x + 4, y + 7, w - 8, 66, { radius: 15, top: '#ffe8a6', bottom: '#f8d285', edge: '#b68b42', depth: 3, border: '#fff3c7', shadow: null });
    const s = ui.pressed(`nav-${name}`) ? 0.92 : 1;
    atlasIcon(g, icons, name, x + w / 2, y + 30, 46 * s);
    text(g, t(name), x + w / 2, y + 60, { size: 11, weight: 800, color: '#84613c' });
    ui.hit({ x, y, w, h }, () => { audio.gesture(); if (!active || name !== current) setView(name); }, `nav-${name}`);
  });
}

// ---------------------------------------------------------------- round
const BAY_H = 58;
function drawGame(now) {
  g.fillStyle = vertical(g, 0, H, [[0, '#fff7da'], [1, '#f4e9cb']]);
  g.fillRect(0, 0, W, H);
  if (!game.round) return;
  const run = snap().player.attempt;
  const state = roundState(), number = game.number;
  // Header: level badge and request bays, left of the capsule.
  const hy = TOP - 4;
  plate(g, 8, hy, 46, BAY_H - 4, { radius: 14, top: '#fffdf4', bottom: '#f0e1bc', edge: '#c9a66c', depth: 3, border: '#ffffff' });
  text(g, t('stageLabel'), 31, hy + 14, { size: 10, weight: 800, color: '#8a6a40' });
  text(g, String(number), 31, hy + 35, { size: 22, weight: 900, color: '#6f4c26', maxWidth: 40 });
  const bays = state.bays.slice(0, game.round.visibleBays);
  const bx = 62, bw = (RIGHT - bx - 6 * (bays.length - 1)) / Math.max(1, bays.length);
  bays.forEach((bay, i) => drawBay(bay, i, bx + i * (bw + 6), hy, bw, BAY_H - 4, number, now));
  // Board panel.
  const toolsH = 62, trayH = 50;
  const by = hy + BAY_H + 8, bottomPad = Math.max(8, H - BOTTOM);
  const bh = H - bottomPad - toolsH - 8 - trayH - 8 - by;
  const panel = { x: 8, y: by, w: W - 16, h: bh };
  const shake = motion() && now - shakeBoard < 300 ? Math.sin((now - shakeBoard) / 20) * 5 * (1 - (now - shakeBoard) / 300) : 0;
  roundRect(g, panel.x + shake, panel.y + 3, panel.w, panel.h, 20); g.fillStyle = '#a67b41'; g.fill();
  roundRect(g, panel.x + shake, panel.y, panel.w, panel.h, 20); g.fillStyle = '#c79550'; g.fill();
  const inner = { x: panel.x + 3 + shake, y: panel.y + 3, w: panel.w - 6, h: panel.h - 6 };
  const b = ensureBoard();
  g.save();
  roundRect(g, inner.x, inner.y, inner.w, inner.h, 17);
  g.clip();
  g.fillStyle = '#d9b676'; g.fillRect(inner.x, inner.y, inner.w, inner.h);
  if (b) { b.setRect(inner); b.draw(g, now, state); }
  else text(g, `${t('loadingRound')} ${Math.round((loadingRound ?? 0) * 100)}%`, inner.x + inner.w / 2, inner.y + inner.h / 2, { size: 14, color: '#8a6a40' });
  // Sunlit vignette.
  const vignette = g.createRadialGradient(inner.x + inner.w / 2, inner.y + inner.h / 2, Math.min(inner.w, inner.h) * 0.45, inner.x + inner.w / 2, inner.y + inner.h / 2, Math.max(inner.w, inner.h) * 0.75);
  vignette.addColorStop(0, '#6b401b00'); vignette.addColorStop(1, '#6b401b30');
  g.fillStyle = vignette; g.fillRect(inner.x, inner.y, inner.w, inner.h);
  g.restore();
  if (b) ui.drag(inner, { onTap: p => pick(p), onDrag: (dx, dy) => b.panBy(dx, dy) });
  // Status chips, pause, zoom.
  const chip = (label, x, w) => { roundRect(g, x - w / 2, inner.y + 8, w, 24, 12); g.fillStyle = '#fff8e5e6'; g.fill(); text(g, label, x, inner.y + 20, { size: 13, weight: 850, color: '#7d5a33' }); };
  chip(t('objects', { n: state.board.length }), W / 2 - 38, 104);
  chip(clockText(state.seconds), W / 2 + 56, 64);
  roundButton('pause', inner.x + 26, inner.y + 26, 38, 'pause', pauseDialog);
  const zoomed = b?.zoomed();
  const zx = inner.x + inner.w - 28, zy = inner.y + 28;
  g.beginPath(); g.arc(zx, zy + 3, 22, 0, Math.PI * 2); g.fillStyle = '#ab844b'; g.fill();
  g.beginPath(); g.arc(zx, zy, 22, 0, Math.PI * 2); g.fillStyle = zoomed ? '#a9dca6' : '#fff2c7'; g.fill(); g.lineWidth = 2; g.strokeStyle = '#fff6cd'; g.stroke();
  atlasIcon(g, img(MAIN_IMAGES.icons), 'scan', zx, zy, 38);
  ui.hit({ x: zx - 26, y: zy - 26, w: 52, h: 52 }, () => {
    if (!b) return;
    const scale = b.toggleZoom();
    if (scale > 1) toast(t('dragToLook'));
  }, 'zoom');
  // First-level hints.
  if (number <= 2 && state.board.length >= game.payload.stage.specimens.length - 2 && state.phase === 'live') {
    const tip = t('firstGoal');
    g.font = font(14, 800);
    const tw = g.measureText(tip).width + 36;
    roundRect(g, W / 2 - tw / 2, inner.y + inner.h - 54, tw, 36, 18); g.fillStyle = '#fffbefe8'; g.fill();
    text(g, tip, W / 2, inner.y + inner.h - 36, { size: 14, weight: 800, color: '#6f5434' });
  }
  if (b && number === 1 && !flag('sorting-first-pick-done') && state.phase === 'live' && !dialogs.length) drawFirstPickGuide(b, state, now);
  if (eraseMode) {
    roundRect(g, inner.x + 8, inner.y + inner.h - 40, inner.w - 16, 30, 15); g.fillStyle = '#d3839ce6'; g.fill();
    text(g, t('selectedErase'), W / 2, inner.y + inner.h - 25, { size: 13, color: '#fff' });
  }
  // Tray.
  const ty = by + bh + 8;
  plate(g, 8, ty, W - 16, trayH, { radius: 15, top: '#c99350', bottom: '#e3b66f', edge: '#a4733b', depth: 3, border: '#f7d79c' });
  const free = state.tray.filter(c => c.available && c.tokenId === null).length;
  const n = state.tray.length, gap = 5, cw = Math.min(48, (W - 16 - 14 - gap * (n - 1)) / n), total = cw * n + gap * (n - 1);
  state.tray.forEach((cell, i) => {
    const cx = (W - total) / 2 + i * (cw + gap), cy = ty + 7, ch = trayH - 14;
    const key = `tray-${i}`;
    slots.set(key, { x: cx, y: cy, w: cw, h: ch });
    const s = popScale(key, now);
    g.save(); g.translate(cx + cw / 2, cy + ch / 2); g.scale(s, s); g.translate(-cx - cw / 2, -cy - ch / 2);
    roundRect(g, cx, cy, cw, ch, 8);
    if (!cell.available) {
      g.fillStyle = '#c6a16c'; g.fill(); g.lineWidth = 1; g.strokeStyle = '#ac8753'; g.stroke();
      glyph(g, 'plus', cx + cw / 2, cy + ch / 2, 22, '#956e43', { width: 3 });
      ui.hit({ x: cx, y: cy, w: cw, h: ch }, () => task(() => applyTool('tray')), key);
    } else {
      g.fillStyle = vertical(g, cy, cy + ch, [[0, '#b78a51'], [1, '#e8be7d']]); g.fill();
      g.lineWidth = 1; g.strokeStyle = free === 0 ? '#d9534a' : free === 1 && state.phase === 'live' ? '#f0a33a' : '#af7e40'; g.stroke();
      if (cell.tokenId !== null) {
        const sprite = img(game.payload.scene.sprites[game.payload.stage.specimens[cell.tokenId].form]);
        if (sprite) picture(g, sprite, cx + 2, cy + 1, cw - 4, ch - 2, { mode: 'contain' });
      }
    }
    g.restore();
  });
  // Tools.
  const tyy = ty + trayH + 8, tw = (W - 16 - 8 * 3) / 4;
  const colors = { sweep: ['#8ad1bd', '#53a68b', '#467b63'], return: ['#86c1df', '#5894ba', '#3f7397'], scan: ['#e8bf67', '#ce973f', '#a47638'], rub: ['#e7a4ae', '#d3839c', '#a15e7b'] };
  const icons = img(MAIN_IMAGES.icons);
  TOOLS.forEach((kind, i) => {
    const x = 8 + i * (tw + 8), id = `tool-${kind}`;
    const unlock = toolUnlock(kind, snap().roundEdition ?? 'classic'), locked = number < unlock;
    const [top, bottom, edge] = colors[kind];
    const selected = eraseMode && kind === 'rub';
    g.save();
    if (locked) g.globalAlpha = 0.75;
    const lift = plate(g, x, tyy, tw, toolsH - 6, { radius: 16, top, bottom, edge, depth: 4, border: selected ? '#fff9aa' : '#fff1c3', borderWidth: selected ? 3 : 2, pressed: ui.pressed(id) });
    atlasIcon(g, icons, kind, x + tw / 2, tyy + lift + 21, 38, locked ? 0.6 : 1);
    text(g, t(`${kind}Short`), x + tw / 2, tyy + lift + 45, { size: 12, weight: 850, color: '#fffbe5', shadow: edge, shadowY: 1, maxWidth: tw - 6 });
    // Count badge.
    const cx = x + tw - 6, cy = tyy + 2;
    g.beginPath(); g.arc(cx, cy, 11, 0, Math.PI * 2); g.fillStyle = '#fff5d0'; g.fill(); g.lineWidth = 2; g.strokeStyle = '#b48742'; g.stroke();
    if (locked) glyph(g, 'lock', cx, cy, 13, '#956a32', { width: 2.8 });
    else text(g, String(game.wallet(kind)), cx, cy + 1, { size: 12, weight: 900, color: '#956a32' });
    g.restore();
    ui.hit({ x, y: tyy - 6, w: tw, h: toolsH }, () => { audio.gesture(); tapTool(kind); }, id);
  });
  // Lost card.
  if (state.phase === 'lost') drawLost(inner, number);
}

function drawBay(bay, index, x, y, w, h, number, now) {
  const key = `bay-${index}`, id = `bay-${index}`;
  slots.set(key, { x, y, w, h });
  const s = popScale(key, now) * (ui.pressed(id) ? 0.96 : 1);
  g.save(); g.translate(x + w / 2, y + h / 2); g.scale(s, s); g.translate(-x - w / 2, -y - h / 2);
  if (!bay.available) {
    plate(g, x, y, w, h, { radius: 13, top: '#e9d3a9', bottom: '#cfaf7b', edge: '#b08a55', depth: 3, border: '#f6e6c4' });
    glyph(g, 'lock', x + w / 2, y + h / 2 - 8, 20, '#aa8453', { width: 2.6 });
    text(g, t('request'), x + w / 2, y + h - 12, { size: 10, weight: 800, color: '#9a7546', maxWidth: w - 8 });
    g.restore();
    ui.hit({ x, y, w, h }, () => {
      const n = toolUnlock('bay', snap().roundEdition);
      dialog(t('request'), number < n ? t('locked', { n }) : t(ads.available() ? 'requestHelpVideo' : 'requestHelp'), number < n ? [] : [[t('useNow'), () => task(() => applyTool('bay')), 'primary']]);
    }, id);
    return;
  }
  plate(g, x, y, w, h, { radius: 13, top: [[0, '#ffe6a2'], [0.65, '#efc374'], [1, '#d99744']], edge: '#a77236', depth: 4, border: '#fff0b7' });
  if (bay.group === -1) {
    glyph(g, 'check', x + w / 2, y + h / 2, 28, '#87501f', { width: 3.5 });
    g.restore();
    return;
  }
  // Fill level.
  const fill = bay.filled / bay.required;
  if (fill > 0) {
    g.save(); roundRect(g, x + 2, y + 2, w - 4, h - 4, 11); g.clip();
    g.fillStyle = '#8ad66a55'; g.fillRect(x, y + h - (h - 4) * fill - 2, w, h);
    g.restore();
  }
  const pictures = requestExamples(requestPictures(game.payload, bay.group));
  const pw = Math.min(30, (w * 0.62) / Math.max(1, pictures.length) + 8);
  pictures.forEach((path, i) => {
    const image = img(path);
    const px = x + 6 + i * (pw - 8);
    if (image) picture(g, image, px, y + 4, pw, 28, { mode: 'contain' });
  });
  text(g, `${bay.filled}/${bay.required}`, x + w - 6, y + 18, { size: 15, weight: 900, color: '#87501f', align: 'right' });
  text(g, requestLabel(bay.group, LOCALE), x + w / 2, y + h - 12, { size: 11, weight: 850, color: '#6f3f15', maxWidth: w - 8 });
  g.restore();
  ui.hit({ x, y, w, h }, () => showRequest(bay.group), id);
}

function drawFirstPickGuide(b, state, now) {
  if (!firstPickShownAt) firstPickShownAt = now;
  if (now - firstPickShownAt < 250) return;
  const id = [...state.board].reverse().find(tokenId => !game.round.isObstructed(tokenId) && state.bays.some(bay => bay.available && bay.group === game.round.tokenInfo(tokenId).group && bay.filled < bay.required));
  const p = id === undefined ? null : b.project(id);
  if (!p) return;
  const bob = motion() ? Math.sin(now / 260) * 6 : 0;
  g.save();
  g.translate(p.x + 6, p.y + 8 + bob);
  glyph(g, 'hand', 22, 26, 52, '#fff7e9', { outline: '#526d60', outlineWidth: 3 });
  g.restore();
}

function drawLost(inner, number) {
  const x = inner.x + inner.w * 0.07, w = inner.w * 0.86;
  const edition = snap().roundEdition ?? 'classic';
  const actions = [];
  if (number >= toolUnlock('return', edition)) actions.push([t('rescueReturn', { n: game.wallet('return') }), () => task(() => applyTool('return')), 'teal']);
  if (roundState().tray.some(cell => !cell.available) && snap().player.frontier >= 5) actions.push([t('rescueTray', { n: game.wallet('tray') }), () => task(() => applyTool('tray')), 'teal']);
  actions.push([t('retry'), restartDialog, 'secondary'], [t('back'), goHome, 'secondary']);
  const helpLines = wrap(g, t('trayFullHelp'), w - 40, 12);
  const noteLines = wrap(g, t('neighborRetry'), w - 40, 12);
  const h = 70 + (helpLines.length + noteLines.length) * 19 + 14 + actions.length * 54;
  const y = inner.y + Math.max(10, (inner.h - h) / 2);
  g.fillStyle = '#183e3833'; g.fillRect(inner.x, inner.y, inner.w, inner.h);
  plate(g, x, y, w, h, { radius: 25, top: '#fff9e8', bottom: '#fff1d6', edge: '#e5b45f', depth: 5, border: '#e5b45f', borderWidth: 4 });
  text(g, t('lost'), x + w / 2, y + 36, { size: 24, weight: 900, color: '#6f4c26' });
  let cy = y + 62;
  cy += paragraph(g, t('trayFullHelp'), x + 20, cy, w - 40, { size: 12 });
  cy += paragraph(g, t('neighborRetry'), x + 20, cy, w - 40, { size: 12, color: '#a0754a' });
  cy += 10;
  actions.forEach(([label, onTap, style], i) => { button(`lost-${i}`, { x: x + 20, y: cy, w: w - 40, h: 44 }, label, style, onTap, { size: 15 }); cy += 54; });
}

// ---------------------------------------------------------------- result
function photo(serial, x, y, w, h) {
  const rooms = ['laundry', 'garage', 'kitchen', 'porch', 'studio', 'playroom', 'market', 'garden'];
  const room = rooms[Math.floor((serial - 1) / 6)], moment = (serial - 1) % 6;
  const background = img(newArt.rooms[room].path);
  g.save();
  roundRect(g, x, y, w, h, 3); g.clip();
  g.fillStyle = '#e8dac1'; g.fillRect(x, y, w, h);
  if (background) {
    // background-size 300% 200%, position (25+moment*10)% 30%
    const bw = w * 3, bh = h * 2;
    g.drawImage(background, x - (bw - w) * (0.25 + moment * 0.1), y - (bh - h) * 0.3, bw, bh);
  }
  const stories = { laundry: ['Tops', 'Towels', 'School Bags', 'Hats', 'Shoes', 'Gloves'], garage: ['Tools', 'Sports Gear', 'Tape Measures', 'Flashlights', 'Car Keys', 'Buckets'], kitchen: ['Fruit', 'Cups', 'Bread', 'Seasonings', 'Cooking Pots', 'Cookies'], porch: ['Storage Baskets', 'Cushions', 'Books', 'Cups', 'Scarves', 'Umbrellas'], studio: ['PC Accessories', 'Notebooks', 'Desk Lamps', 'Pens', 'Cameras', 'Folders'], playroom: ['Plush Toys', 'Toy Vehicles', 'Blocks', 'Puzzle Cubes', 'Game Pieces', 'Dolls'], market: ['Paper Bags', 'Boxes', 'Fruit', 'Gift Boxes', 'Tote Bags', 'Wallets'], garden: ['Potted Plants', 'Empty Flower Pots', 'Flower Baskets', 'garden watering cans', 'garden hand trowels', 'Pumpkins'] };
  for (let i = 0; i < 3; i++) {
    const art = Object.values(newArt.items).find(item => item.category === stories[room][(moment + i) % 6]);
    const image = art && img(art.path);
    if (!image) continue;
    const size = h * 0.42;
    picture(g, image, x + w * (0.16 + i * 0.29) - size * 0.1, y + h - h * (0.08 + (i % 2) * 0.09) - size, size, size, { mode: 'contain' });
  }
  g.restore();
}

let resultShownFor = null;
function drawResult(now) {
  backdrop();
  const result = snap().result;
  if (!result) { view = 'home'; return; }
  const resultKey = `${result.number}:${result.seconds}:${result.stars}:${result.photo ?? ''}`;
  if (resultShownFor !== resultKey) {
    resultShownFor = resultKey;
    resultShownAt = now;
    audio.sound('win');
    haptic();
    celebrate();
  }
  const x = W * 0.06, w = W * 0.88;
  const rows = [];
  const area = { x, y: TOP + 44, w, h: BOTTOM - 78 - TOP - 54 };
  // Card content, measured first so it can scroll on small screens.
  const actions = [];
  if (result.number < 160) actions.push([t('next'), () => openRound(result.next), 'primary']);
  actions.push([t('retry'), () => openRound(result.number, true), 'secondary'], [t('back'), () => task(async () => { view = 'home'; audio.scene('home'); }), 'secondary']);
  actions.push([t('share'), () => shareGame(result.number), 'secondary']);
  const gifts = [result.gift && t('stageGift', { tool: t(`${result.gift}Short`) }), result.albumGift && t('albumGift', { tool: t(`${result.albumGift}Short`) })].filter(Boolean);
  const height = 36 + 30 + 110 + 26 + 22 + (result.photo ? 110 : 0) + (result.number < 160 ? 0 : 50) + gifts.length * 40 + 36 + 86 + actions.length * 56 + 20;
  ui.scroll('result', area, height + 16, offset => {
    let y = area.y - offset + 4;
    plate(g, x, y, w, height, { radius: 32, top: '#fff9e4', bottom: '#f7e2b6', edge: '#ae783b', depth: 8, border: '#fce7a1', borderWidth: 4 });
    y += 30;
    text(g, t('level', { n: result.number }), W / 2, y, { size: 16, weight: 800, color: '#a5814e' }); y += 32;
    text(g, t('done'), W / 2, y, { size: 25, weight: 900, color: '#a46a28', maxWidth: w - 30 }); y += 20;
    for (let i = 0; i < 3; i++) {
      const big = i === 1, size = big ? 90 : 74, sx = W / 2 + (i - 1) * 84, sy = y + (big ? 40 : 58);
      const k = motion() ? clamp((now - (resultShownAt ?? now) - i * 220) / 360, 0, 1) : 1;
      const earned = i < result.stars;
      const scale = earned ? ease.back(k) : 1;
      if (scale <= 0) continue;
      glyph(g, 'star', sx, sy, size * scale, earned ? '#f7c44c' : '#d9c7a0', { shadow: earned ? '#b17b30' : null, shadowY: 5 });
    }
    y += 110;
    text(g, t('resultTime', { time: clockText(result.seconds) }), W / 2, y, { size: 15, weight: 800, color: '#6f5434' }); y += 24;
    text(g, t('best', { time: clockText(result.best) }), W / 2, y, { size: 12, weight: 700, color: COLORS.muted }); y += 20;
    if (result.photo) {
      const pw = 120, ph = 84;
      g.save(); g.translate(W / 2, y + ph / 2 + 6); g.rotate(-0.035);
      roundRect(g, -pw / 2 - 6, -ph / 2 - 6, pw + 12, ph + 26, 5); g.fillStyle = '#fffaf0'; g.fill(); g.strokeStyle = '#e3cc9f'; g.lineWidth = 1; g.stroke();
      g.restore();
      g.save(); g.translate(W / 2, y + ph / 2 + 6); g.rotate(-0.035); g.translate(-W / 2, -(y + ph / 2 + 6));
      photo(result.photo, W / 2 - pw / 2, y + 6, pw, ph);
      text(g, t('newPhoto', { n: result.photo }), W / 2, y + ph + 20, { size: 11, weight: 800, color: '#9c805a' });
      g.restore();
      y += 110;
    }
    if (result.number >= 160) { y += paragraph(g, t('allDone'), x + 20, y, w - 40, { size: 13 }) + 10; }
    for (const gift of gifts) {
      roundRect(g, x + 24, y, w - 48, 32, 16); g.fillStyle = '#e9f5d9'; g.fill(); g.strokeStyle = '#b9d79a'; g.lineWidth = 1.5; g.stroke();
      glyph(g, 'gift', x + 44, y + 16, 18, '#5a8a3c', { width: 2 });
      text(g, gift, W / 2 + 10, y + 16, { size: 13, weight: 800, color: '#4f7a37', maxWidth: w - 100 });
      y += 40;
    }
    text(g, t('victoryPraise'), W / 2, y + 12, { size: 14, weight: 800, color: '#8a6a40', maxWidth: w - 30 }); y += 36;
    roundRect(g, x + 20, y, w - 40, 74, 12); g.fillStyle = '#fffdf6'; g.fill(); g.strokeStyle = '#ecd7aa'; g.lineWidth = 1; g.stroke();
    text(g, t('neighborFrom'), W / 2, y + 16, { size: 11, weight: 800, color: '#b0915e' });
    paragraph(g, t(neighborNoteKey(result.number)), x + 32, y + 28, w - 64, { size: 12, color: '#7a5d3a', lineHeight: 1.45 });
    y += 86;
    actions.forEach(([label, onTap, style], i) => { button(`result-${i}`, { x: x + 22, y, w: w - 44, h: 46 }, label, style, onTap, { size: 16 }); y += 56; });
  });
  drawNav('result');
}
let resultShownAt = null;

// ---------------------------------------------------------------- album, merits, events
function screenFrame(titleKey, introKey) {
  backdrop();
  const top = TOP + 44, bottom = BOTTOM - 78;
  roundRect(g, 0, top, W, bottom - top + 20, 25);
  g.fillStyle = '#fff6dfef'; g.fill();
  text(g, t(titleKey), W / 2, TOP + 18, { size: 22, weight: 900, color: '#fffef0', shadow: '#487b78', shadowY: 2, maxWidth: RIGHT - 40 });
  return { x: 16, y: top + 8, w: W - 32, h: bottom - top - 8, intro: t(introKey) };
}

function drawAlbum() {
  const area = screenFrame('album', 'albumInfo');
  const player = snap().player, album = game.albumStatus();
  const cw = (area.w - 20) / 3, ch = cw / 1.45 + 30;
  const pageH = 34 + 2 * (ch + 10);
  const introLines = wrap(g, area.intro, area.w, 13).length;
  const height = introLines * 21 + 12 + (player.frontier < 5 ? 52 : 0) + 52 + 8 * pageH;
  ui.scroll('screen', area, height, offset => {
    let y = area.y - offset;
    y += paragraph(g, area.intro, area.x, y, area.w, { size: 13 }) + 12;
    if (player.frontier < 5) { banner(t('locked', { n: 5 }), area.x, y, area.w); y += 52; }
    banner(t('albumProgress', { n: album.count, points: album.points }), area.x, y, area.w); y += 52;
    for (let page = 0; page < 8; page++) {
      text(g, t('page', { n: page + 1 }), W / 2, y + 16, { size: 17, weight: 850, color: '#785a3f' });
      y += 34;
      for (let index = 0; index < 6; index++) {
        const serial = page * 6 + index + 1, collected = album.pages.find(entry => entry.serial === serial);
        const px = area.x + (index % 3) * (cw + 10), py = y + Math.floor(index / 3) * (ch + 10);
        g.save(); g.translate(px + cw / 2, py + ch / 2); g.rotate(index % 2 ? 0.035 : -0.035); g.translate(-px - cw / 2, -py - ch / 2);
        roundRect(g, px, py + 3, cw, ch, 5); g.fillStyle = '#c4a67a'; g.fill();
        roundRect(g, px, py, cw, ch, 5); g.fillStyle = collected ? '#fffaf0' : '#f2e7d1'; g.fill(); g.strokeStyle = '#e3cc9f'; g.lineWidth = 1; g.stroke();
        if (collected) photo(serial, px + 6, py + 6, cw - 12, cw / 1.45 - 6);
        else { roundRect(g, px + 6, py + 6, cw - 12, cw / 1.45 - 6, 3); g.fillStyle = '#e8dac1'; g.fill(); glyph(g, 'lock', px + cw / 2, py + 6 + (cw / 1.45 - 6) / 2, 24, '#c2ac83', { width: 2.4 }); }
        text(g, t(collected && !collected.read ? 'newPhoto' : 'photo', { n: serial }), px + cw / 2, py + ch - 13, { size: 10, weight: 800, color: '#9c805a', maxWidth: cw - 8 });
        g.restore();
        if (collected) ui.hit({ x: px, y: py, w: cw, h: ch }, () => task(async () => {
          await game.readPhoto(serial);
          dialog(t('photo', { n: serial }), '', [], { body: { height: w => w / 1.45, draw: (x, y, w) => photo(serial, x, y, w, w / 1.45) } });
        }), `photo-${serial}`);
      }
      y += 2 * (ch + 10);
    }
  });
  drawNav('album');
}

function banner(label, x, y, w) {
  roundRect(g, x, y, w, 40, 14); g.fillStyle = '#e7d2a5'; g.fill();
  text(g, label, x + w / 2, y + 20, { size: 13, weight: 800, color: '#8d6b3e', maxWidth: w - 20 });
}

function drawMerits() {
  const area = screenFrame('merits', 'achievementInfo');
  const facts = game.facts(), list = meritCatalog();
  const introH = wrap(g, area.intro, area.w, 13).length * 21 + 12;
  ui.scroll('screen', area, introH + list.length * 84, offset => {
    let y = area.y - offset;
    y += paragraph(g, area.intro, area.x, y, area.w, { size: 13 }) + 12;
    const icons = img(MAIN_IMAGES.icons);
    for (const { key, metric, target } of list) {
      const value = Math.min(target, Number(facts[metric] ?? 0)), complete = value >= target;
      plate(g, area.x, y, area.w, 72, { radius: 18, top: '#fffdf1', bottom: '#f5e7c8', edge: '#cbb084', depth: 3, border: '#ead5a6' });
      atlasIcon(g, icons, 'merits', area.x + 38, y + 36, 50, complete ? 1 : 0.45);
      text(g, merit(key), area.x + 74, y + 20, { size: 14, weight: 850, color: COLORS.ink, align: 'left', maxWidth: area.w - 90 });
      text(g, complete ? `✓ ${t('earned')}` : `${value}/${target}`, area.x + 74, y + 40, { size: 11, weight: 700, color: '#9d855d', align: 'left' });
      roundRect(g, area.x + 74, y + 52, area.w - 92, 7, 4); g.fillStyle = '#eadcbc'; g.fill();
      if (value > 0) { roundRect(g, area.x + 74, y + 52, Math.max(7, (area.w - 92) * value / target), 7, 4); g.fillStyle = '#7bb591'; g.fill(); }
      y += 84;
    }
  });
  drawNav('merits');
}

let eventsStatus = null, eventsLoading = false;
function drawEvents() {
  const area = screenFrame('events', 'eventInfo');
  if (!eventsStatus && !eventsLoading) {
    eventsLoading = true;
    game.eventsStatus().then(status => { eventsStatus = status; }).catch(() => {}).finally(() => { eventsLoading = false; });
  }
  const status = eventsStatus;
  const introH = wrap(g, area.intro, area.w, 13).length * 21 + 12;
  if (!status) { drawNav('events'); return; }
  const blocks = [];
  if (status.locked) blocks.push(card => cardBlock(card, [t('locked', { n: 12 })], t('raceInfo'), []));
  else {
    const sprint = status.sprint;
    blocks.push(card => cardBlock(card, [t('sprint'), t('starts', { n: status.starts })], t('raceInfo'), [
      ...(sprint ? [['line', `${sprint.score}/30 · ${t('ends', { time: remainingTime(sprint.end) })}`], ['table', sprint.table]] : []),
      ...(sprint?.final ? [['button', t(sprint.claimed ? 'claimed' : 'claim'), () => claimEvent('sprint'), sprint.claimed]] : []),
      ...(status.canEnter ? [['button', t('enterRace'), () => task(async () => { await game.enterSprint(); eventsStatus = null; }), false]] : []),
    ]));
    const season = status.season;
    blocks.push(card => cardBlock(card, [t('season')], t('leagueInfo'), [
      ['line', t('leagueStats', { tier: season.tier + 1, score: season.weeklyScore, rank: season.position })],
      ['line', t('ends', { time: remainingTime(season.end) })],
      ...season.milestones.map((m, i) => ['button', `${t('milestone', { n: m.threshold, power: m.power })} · ${t(m.claimed ? 'claimed' : 'claim')}`, () => claimEvent('checkpoint', i), !m.reached || m.claimed]),
      ['table', season.table],
    ]));
    if (status.pending) blocks.push(card => cardBlock(card, [t('lastSeason', { rank: status.pending.position })], '', [['button', t('claim'), () => claimEvent('season', status.pending.begin), false]]));
  }
  const heights = blocks.map(block => block({ measure: true, x: area.x, y: 0, w: area.w }));
  ui.scroll('screen', area, introH + heights.reduce((a, b) => a + b + 14, 0), offset => {
    let y = area.y - offset;
    y += paragraph(g, area.intro, area.x, y, area.w, { size: 13 }) + 12;
    blocks.forEach((block, i) => { block({ measure: false, x: area.x, y, w: area.w }); y += heights[i] + 14; });
  });
  drawNav('events');
}

// A card with a title row, a paragraph and rows: ['line', text] | ['table', rows] | ['button', label, onTap, disabled].
function cardBlock({ measure, x, y, w }, [title, aside], body, rows) {
  const bodyLines = body ? wrap(g, body, w - 24, 12).length : 0;
  let h = 16 + 28 + bodyLines * 19 + 8;
  for (const row of rows) h += row[0] === 'line' ? 24 : row[0] === 'button' ? 52 : 6 + row[1].length * 34;
  h += 10;
  if (measure) return h;
  plate(g, x, y, w, h, { radius: 20, top: '#fffae9', bottom: '#fff4dc', edge: '#c6a36c', depth: 4, border: '#e6ca8d' });
  let cy = y + 30;
  text(g, title, x + 14, cy, { size: 18, weight: 900, color: '#9a6d32', align: 'left', maxWidth: w - 120 });
  if (aside) text(g, aside, x + w - 14, cy, { size: 11, weight: 700, color: '#9a7d55', align: 'right' });
  cy += 18;
  if (body) cy += paragraph(g, body, x + 12, cy, w - 24, { size: 12, color: '#927953', lineHeight: 1.55 });
  cy += 8;
  rows.forEach((row, i) => {
    if (row[0] === 'line') { text(g, row[1], x + 14, cy + 11, { size: 12, weight: 800, color: '#7a5d3a', align: 'left', maxWidth: w - 28 }); cy += 24; }
    else if (row[0] === 'button') { button(`ev-${title}-${i}`, { x: x + 12, y: cy, w: w - 24, h: 42 }, row[1], 'teal', row[2], { disabled: row[3], size: 13 }); cy += 52; }
    else {
      cy += 6;
      for (const r of row[1]) {
        roundRect(g, x + 10, cy, w - 20, 30, 10); g.fillStyle = r.self ? '#dcefcf' : '#fff9e7'; g.fill();
        text(g, String(r.position ?? r.rank), x + 30, cy + 15, { size: 12, weight: 900, color: '#b48d4e' });
        text(g, r.self ? t('you') : `${t('player')} ${String(r.identity ?? r.id).padStart(4, '0')}`, x + 52, cy + 15, { size: 12, weight: 700, color: r.self ? '#548456' : '#6f5434', align: 'left' });
        text(g, String(r.score), x + w - 22, cy + 15, { size: 12, weight: 900, color: '#ac7e35', align: 'right' });
        cy += 34;
      }
    }
  });
  return h;
}
function claimEvent(kind, target) {
  task(async () => {
    const result = await game.claimEvent(kind, target);
    eventsStatus = null;
    if (result) toast(t('claimResult', { n: result.added }));
  });
}

// ---------------------------------------------------------------- dialog bodies
const dailyBody = {
  height: () => 7 * 44 + 68,
  draw(x, y, w) {
    const status = game.daily();
    const displayDay = !status.claimable && status.claimed > 0 ? (status.claimed - 1) % DAILY_REWARDS.length + 1 : status.day;
    const icons = img(MAIN_IMAGES.icons);
    DAILY_REWARDS.forEach((reward, index) => {
      const today = index === displayDay - 1, done = index < displayDay - 1 || (today && !status.claimable);
      const ry = y + index * 44;
      roundRect(g, x, ry, w, 38, 12);
      g.fillStyle = today && status.claimable ? '#ffe9a6' : done ? '#e6efd9' : '#fffaf0'; g.fill();
      g.lineWidth = today ? 2 : 1; g.strokeStyle = today ? '#e6b450' : '#ead7ad'; g.stroke();
      text(g, `${done ? '✓ ' : ''}${t('dailyDay', { n: index + 1 })}`, x + 14, ry + 19, { size: 13, weight: 800, color: done ? '#5b8a45' : '#7a5d3a', align: 'left' });
      const kind = Object.keys(reward)[0];
      if (kind === 'stamina') glyph(g, 'heart', x + w * 0.5, ry + 19, 22, COLORS.red);
      else atlasIcon(g, icons, kind, x + w * 0.5, ry + 19, 30);
      text(g, rewardText(reward), x + w - 12, ry + 19, { size: 12, weight: 800, color: '#7a5d3a', align: 'right', maxWidth: w * 0.4 });
    });
    button('daily-claim', { x, y: 7 * 44 + y + 12, w, h: 46 }, t(status.claimable ? 'dailyClaim' : 'dailyDone'), 'primary', claimDaily, { disabled: !status.claimable });
  },
};

const SETTINGS = [['sorting-music', 'music', false], ['sorting-sound', 'sound', false], ['sorting-haptics', 'haptics', false], ['sorting-flash', 'reduceFlash', true], ['sorting-motion', 'reduceMotion', true]];
const settingsBody = {
  height: w => SETTINGS.length * 52 + 24 + noteHeight(w) + (snap().player.frontier >= 2 ? 56 : 0) + 56 + 40 + (versionTaps >= 5 ? 90 : 0),
  draw(x, y, w) {
    for (const [key, title, inverted] of SETTINGS) {
      const on = inverted ? setting(key) === 'off' : key === 'sorting-haptics' ? setting(key) === 'on' : setting(key) !== 'off';
      g.fillStyle = '#e6cf9d'; g.fillRect(x, y, w, 1);
      text(g, t(title), x, y + 26, { size: 14, weight: 750, color: '#785734', align: 'left', maxWidth: w - 70 });
      const sx = x + w - 52, sy = y + 13;
      roundRect(g, sx, sy, 52, 28, 14); g.fillStyle = on ? '#4d9d76' : '#d8c7a2'; g.fill();
      g.beginPath(); g.arc(on ? sx + 38 : sx + 14, sy + 14, 11, 0, Math.PI * 2); g.fillStyle = '#ffffff'; g.fill();
      ui.hit({ x, y, w, h: 52 }, () => {
        const next = !on;
        try { store.setItem(key, inverted ? (next ? 'off' : 'on') : (next ? 'on' : 'off')); } catch {}
        if (key === 'sorting-music') audio.refreshMusic();
        if (!motion()) ui.clearEffects();
      }, `set-${key}`);
      y += 52;
    }
    y += 12;
    y += paragraph(g, `${t('entry')}\n${t('feedbackNote')}`, x, y, w, { size: 12, align: 'left' }) + 12;
    if (snap().player.frontier >= 2) { button('set-daily', { x, y, w, h: 44 }, t('dailyTitle'), 'secondary', () => { closeDialog(); openDaily(); }); y += 56; }
    button('set-share', { x, y, w, h: 44 }, t('share'), 'secondary', () => shareGame(snap().player.frontier)); y += 56;
    text(g, `${t('versionLabel')} ${MINIGAME_CONFIG.version}`, x + w / 2, y + 14, { size: 11, weight: 700, color: COLORS.muted });
    ui.hit({ x, y, w, h: 30 }, () => { versionTaps++; }, 'version');
    if (versionTaps >= 5) paragraph(g, diagnostics(), x, y + 34, w, { size: 10, align: 'left', lineHeight: 1.4 });
  },
};
const noteHeight = w => wrap(g, `${t('entry')}\n${t('feedbackNote')}`, w, 12).length * 12 * 1.6;
const diagnostics = () => `${host.kind} · ${info.platform} · ${W}×${H}@${dpr} · boot ${bootMs}ms · round ${roundMs}ms`;
let bootMs = -1, roundMs = -1;

const mapBody = {
  height: () => Math.min(H * 0.56, 480),
  draw(x, y, w) {
    const player = snap().player;
    const area = { x, y, w, h: this.height() };
    roundRect(g, x, y, w, area.h, 17);
    const bg = g.createRadialGradient(x + w / 2, y + area.h / 2, 10, x + w / 2, y + area.h / 2, Math.max(w, area.h));
    bg.addColorStop(0, '#c4df9c'); bg.addColorStop(0.7, '#9dbf82'); bg.addColorStop(1, '#88aa70');
    g.fillStyle = bg; g.fill();
    const pattern = [25, 52, 76, 62, 35, 17, 38, 66], rowH = 80;
    const tileX = number => x + w * pattern[(number - 1) % pattern.length] / 100;
    ui.scroll('map', area, 160 * rowH + 50, offset => {
      const first = Math.max(1, Math.floor((offset - 60) / rowH) + 1), last = Math.min(160, Math.ceil((offset + area.h) / rowH) + 1);
      g.lineWidth = 7; g.lineJoin = 'round'; g.lineCap = 'round'; g.strokeStyle = '#e9d39b';
      g.beginPath();
      for (let n = Math.max(1, first - 1); n <= Math.min(160, last + 1); n++) {
        const px = tileX(n), py = y - offset + (n - 1) * rowH + 46;
        if (n === Math.max(1, first - 1)) g.moveTo(px, py); else g.lineTo(px, py);
      }
      g.stroke();
      for (let number = first; number <= last; number++) {
        const rating = player.ratings[number] ?? 0, locked = number > player.frontier, current = number === player.frontier;
        const cx = tileX(number), cy = y - offset + (number - 1) * rowH + 46;
        const [top, bottom, edge] = locked ? ['#aec39a', '#88a373', '#718b5f'] : current ? ['#74c7a1', '#3b9d74', '#407a58'] : rating ? ['#ffd873', '#edaf39', '#9a7b3f'] : ['#f1d087', '#cea44f', '#9a7b3f'];
        if (current) { g.beginPath(); g.arc(cx, cy, 34, 0, Math.PI * 2); g.fillStyle = '#fff4bd66'; g.fill(); }
        g.beginPath(); g.ellipse(cx, cy + 5, 28, 26, 0, 0, Math.PI * 2); g.fillStyle = edge; g.fill();
        g.beginPath(); g.ellipse(cx, cy, 28, 26, 0, 0, Math.PI * 2); g.fillStyle = vertical(g, cy - 26, cy + 26, [[0, top], [1, bottom]]); g.fill();
        g.lineWidth = 3; g.strokeStyle = locked ? '#c5d7ac' : '#fff0bc'; g.stroke();
        if (locked) glyph(g, 'lock', cx, cy, 21, '#d9e5c9', { width: 2.6 });
        else text(g, String(number), cx, cy, { size: 22, weight: 900, color: '#fff9dc', shadow: '#9c7c3f', shadowY: 2 });
        for (let i = 0; i < 3; i++) glyph(g, 'star', cx - 18 + i * 18, cy + 28, 18, i < rating ? '#f7c44c' : '#baa57b', { shadow: i < rating ? '#b77c2c' : null, shadowY: 1 });
        if (!locked) ui.hit({ x: cx - 30, y: cy - 30, w: 60, h: 64 }, () => { closeAll(); openRound(number); }, `level-${number}`);
      }
    });
  },
};

function requestBody(group) {
  const paths = requestPictures(game.payload, group);
  const per = 4;
  return {
    height: w => Math.ceil(paths.length / per) * (w / per),
    draw(x, y, w) {
      const cell = w / per;
      paths.forEach((path, i) => {
        const image = img(path);
        if (image) picture(g, image, x + (i % per) * cell + 6, y + Math.floor(i / per) * cell + 6, cell - 12, cell - 12, { mode: 'contain' });
      });
    },
  };
}

// ---------------------------------------------------------------- dialog drawing
function drawDialog(d) {
  ui.pushLayer();
  g.fillStyle = '#183e386b';
  g.fillRect(0, 0, W, H);
  const w = Math.min(W - 32, 420), x = (W - w) / 2, inner = w - 36;
  const messageH = d.message ? wrap(g, d.message, inner, 13).length * 13 * 1.7 + 8 : 0;
  const bodyH = d.body ? d.body.height(inner) + 12 : 0;
  const actionsH = d.actions.length * 56;
  const contentH = messageH + bodyH + actionsH;
  const maxH = H - TOP - 60 - Math.max(20, H - BOTTOM);
  const h = Math.min(maxH, 70 + contentH + 12);
  const y = Math.max(TOP + 40, (H - h) / 2);
  plate(g, x, y, w, h, { radius: 26, top: '#fff9e5', bottom: '#f1dfb9', edge: '#a77b40', depth: 7, border: '#ffe8a8', borderWidth: 4, shadow: '#26372a50' });
  text(g, d.title, W / 2, y + 36, { size: 22, weight: 900, color: '#9b7139', maxWidth: w - 100 });
  // Close (every popup can be closed).
  const cx = x + w - 28, cy = y + 28;
  const pressed = ui.pressed('dialog-close');
  g.beginPath(); g.arc(cx, cy, 16, 0, Math.PI * 2); g.fillStyle = pressed ? '#e6cf9d' : '#f6e7c3'; g.fill();
  glyph(g, 'close', cx, cy, 18, '#9b7139', { width: 3 });
  ui.hit({ x: cx - 22, y: cy - 22, w: 44, h: 44 }, () => closeDialog(), 'dialog-close');
  const area = { x: x + 18, y: y + 62, w: inner, h: h - 74 };
  const draw = offset => {
    let cy2 = area.y - offset;
    if (d.message) cy2 += paragraph(g, d.message, area.x, cy2, area.w, { size: 13, color: '#785734', lineHeight: 1.7 }) + 8;
    if (d.body) { d.body.draw(area.x, cy2, area.w); cy2 += d.body.height(area.w) + 12; }
    d.actions.forEach(([label, onTap, style], i) => {
      button(`dlg-${dialogs.length}-${i}`, { x: area.x, y: cy2, w: area.w, h: 46 }, label, style === 'video' ? 'primary' : style ?? 'secondary', () => { closeDialog(); onTap(); }, { size: 15, video: style === 'video' });
      cy2 += 56;
    });
  };
  if (d.kind === 'map') draw(0);
  else ui.scroll(`dialog-${dialogs.length}`, area, contentH, draw);
}

// ---------------------------------------------------------------- frame loop
let previous = Date.now(), sinceSave = 0, frameErrors = 0, failedInARow = 0, frameHalted = false, errorShown = false;
function frame() {
  const now = Date.now();
  frameSnap = null;
  frameRound = null;
  const elapsed = Math.max(0, Math.min(0.25, (now - previous) / 1000));
  previous = now;
  try {
    if (frameHalted) return;
    if (game && view === 'game' && !dialogs.length && !uiBusy && !hidden && game.round?.inspect().phase === 'live') {
      const signals = game.advance(elapsed);
      if (signals.length) { showSignals(signals); frameRound = null; frameSnap = null; }
      sinceSave += elapsed;
      if (sinceSave >= 5) { sinceSave = 0; task(() => game.save()); }
    }
    if (view === 'game' && game && !snap().player.attempt && snap().result && !uiBusy) { view = 'result'; resultShownAt = now; disposeBoard(); }
    render(now);
    failedInARow = 0;
  } catch (error) {
    if (++frameErrors <= 5) console.error('Frame error', error);
    if (!errorShown) { errorShown = true; toast(t('frameError')); }
    if (++failedInARow >= 30) {
      frameHalted = true;
      try { game?.save()?.catch?.(() => {}); } catch {}
      dialog(t('frameHaltedTitle'), t('frameHalted'));
      try { render(now); } catch {}
    }
  } finally {
    if (!frameHalted) requestAnimationFrame(frame);
  }
}

function render(now) {
  g.setTransform(dpr, 0, 0, dpr, 0, 0);
  ui.beginFrame();
  ui.step();
  if (view === 'loading' || !game) drawLoading(now);
  else if (view === 'home') drawHome(now);
  else if (view === 'game') drawGame(now);
  else if (view === 'result') drawResult(now);
  else if (view === 'album') drawAlbum(now);
  else if (view === 'merits') drawMerits(now);
  else if (view === 'events') drawEvents(now);
  ui.drawEffects();
  for (const d of dialogs) drawDialog(d);
  if (uiBusy && loadingRound !== null) {
    ui.pushLayer();
    g.fillStyle = '#183e3840'; g.fillRect(0, 0, W, H);
    text(g, `${t('loadingRound')} ${Math.round(loadingRound * 100)}%`, W / 2, H / 2, { size: 16, color: '#fffef0', shadow: '#2f4a40', shadowY: 2 });
  }
  ui.drawToast(view === 'game' ? H * 0.72 : BOTTOM - 96);
}

host.onTouch((phase, p) => {
  if (phase === 'start') audio.gesture();
  ui.touch(phase, p);
});
host.onHide(() => {
  hidden = true;
  audio.pause();
  if (game && !uiBusy) task(() => game.save());
});
host.onShow(() => {
  hidden = false;
  previous = Date.now();
  audio.resume();
  if (game && sidebar.fromSidebar() && game.adStatus('sidebar').left > 0 && view === 'home' && !dialogs.length) openSidebar();
});

// ---------------------------------------------------------------- boot
async function boot() {
  const started = Date.now();
  loadProgress = 0;
  try {
    await Promise.all(Object.values(MAIN_IMAGES).map(loadImage));
    loadProgress = 0.05;
    await host.loadSubpackage('assets', p => { loadProgress = 0.05 + p * 0.7; });
    loadProgress = 0.75;
    host.enableShareMenu(t('shareTitle'));
    cachedRaw = store.getItem(SAVE_KEY);
    const bootGame = record => new Playthrough({
      record,
      zone: host.calendarZone(),
      loadStage,
      contentEdition: CAMPAIGN_EDITION,
      persist: async snapshot => {
        const raw = JSON.stringify(snapshot);
        store.setItem(SAVE_KEY, raw);
        cachedRaw = raw;
      },
    }).initialize();
    const restored = await restoreSavedGame({ raw: cachedRaw, key: SAVE_KEY, storage: store, boot: bootGame });
    game = restored.game;
    if (restored.recovered) { await game.save(); toast(t('saveRecovered')); }
    const first = game.inspect().player.attempt?.number ?? Math.min(160, game.inspect().player.frontier);
    await prepare(first, false).catch(() => {});
    loadProgress = 1;
    view = 'home';
    audio.scene('home');
    bootMs = Date.now() - started;
    ads.warm();
    sidebarSupported = await sidebar.supported();
    if (sidebar.fromSidebar() && game.adStatus('sidebar').left > 0) openSidebar();
  } catch (error) {
    console.error('Boot failed', error);
    loadError = t(/Subpackage|Image|File/.test(error?.message ?? '') ? 'loadingFailed' : loadFailureKey(error));
  }
}

requestAnimationFrame(frame);
boot();

// Test hook (minigame/test): read-only view of the state, and a way to wait for the game.
globalThis.__cozy = { get board() { return board; }, get view() { return view; }, get game() { return game; }, get dialogs() { return dialogs; }, get busy() { return uiBusy; }, slots, ui };
