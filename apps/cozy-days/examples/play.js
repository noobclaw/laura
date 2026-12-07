import '../src/compat.js'; // must stay first: fallbacks for older Android WebViews (TapTap)
import {updateMusic,setMusicScene} from './music.js';
import {languageOptions,supportedLocale,directionFor} from './locales/index.js';
import { createGameCenterBridge,starScore } from '../src/game-center.js';
import { createNativeBridge, shouldAskReview } from '../src/native-bridge.js';
import { loadFailureKey } from '../src/load-failure.js';
import { neighborNoteKey } from '../src/feedback-profile.js';
import { restoreSavedGame } from '../src/save-recovery.js';
import { createPlatform } from '../src/platform/host.js';
import { AD_TOOL_KINDS } from '../src/ad-rewards.js';
import {
  Playthrough
} from '../src/playthrough.js?v=0.2.0';
import {
  readCampaignStage,
  CAMPAIGN_EDITION,
  toolUnlock
} from '../src/campaign.js';
import {
  shopProducts,
  SHOP_PRODUCTS,
  DAILY_REWARDS,
  productPresentation
} from '../src/shop.js';
import { requestLabel, requestPictures, requestExamples } from '../src/requests.js';
import {
  meritCatalog
} from '../src/collections.js?v=0.2.0';
import {
  translator,
  meritTitle
} from './strings.js?v=0.2.0-2';
import {
  loadPictures
} from './board.js?v=0.2.0';
// The 3D views (three.js, React, physics) are about half of the script. They load in the background after the home
// screen is up, so the first screen appears and responds sooner, which matters most in the TapTap WebView.
let scenesModule = null;
const loadScenes = () => (scenesModule ??= import('../web/scenes.jsx').catch(error => { scenesModule = null; throw error; }));
import {
  icon
} from './icons.js';
import { applyAmericanArt, newArt } from '../src/art.js';
import {
  sound,
  fly,
  pop,
  celebrate,
  cleanupFeedback,
  finishBox,
  praise,
  boardFeedback,
  motionAllowed
} from './feedback.js';

const byId = id => document.getElementById(id);
const content = byId('content'),
  modal = byId('modal');
const SAVE_KEY = 'sorting-playthrough-v1';
// Web/native: browser storage, no ads. TapTap mini-game build: tap storage + rewarded video (src/platform).
const platform = createPlatform();
const saveStore = platform.storage;
const ads = platform.ads;
// TapTap's capsule covers the top-right corner: keep our top-right controls clear of it (examples/game.css).
if (platform.kind === 'taptap') {
  const app = byId('app');
  app.dataset.host = 'taptap';
  const fitCapsule = () => {
    const rect = platform.menuButton?.(), box = app.getBoundingClientRect();
    if (!rect) return;
    app.style.setProperty('--capsule-gap', `${Math.max(0, Math.round(box.right - rect.left + 6))}px`);
    app.style.setProperty('--capsule-bottom', `${Math.max(0, Math.round(rect.bottom - box.top + 4))}px`);
  };
  fitCapsule();
  addEventListener('resize', fitCapsule);
}
// First launch follows the system language; unsupported languages fall back to English.
const systemLocale=()=>supportedLocale(navigator.languages??[navigator.language]);
let locale = saveStore.getItem('sorting-language') ?? systemLocale();
if (!languageOptions.some(([id])=>id===locale)) locale=systemLocale();
document.documentElement.lang = locale;
document.documentElement.dir=directionFor(locale);
// Set by the iOS/Android shell (apps/cozy-days-ios loads index.html?shell=app).
const IN_APP_SHELL = new URLSearchParams(location.search).get('shell') === 'app';
const flag = key => { try { return saveStore.getItem(key) === '1'; } catch { return false; } };
const setFlag = key => { try { saveStore.setItem(key, '1'); } catch {} };
let t = translator(locale),
  view = 'home',
  uiBusy = false,
  board, packing, builtAttempt, eraseMode = false;
let cachedRaw = saveStore.getItem(SAVE_KEY),
  game,
  toastTimer;
let collectionStreak = 0, lastCollectionAt = 0;
const assets = new Map(),
  stageCache = new Map();
const clockText = value => {
  const seconds = Math.max(0, Math.ceil(value));
  return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`;
};
const remainingTime = end => {
  const seconds = Math.max(0, Math.ceil((end - Date.now()) / 1000));
  return seconds < 3600 ? clockText(seconds) : `${Math.floor(seconds / 3600)}:${String(Math.floor(seconds / 60) % 60).padStart(2, '0')}:${String(seconds % 60).padStart(2, '0')}`;
};
const el = (tag, className, text) => {
  const node = document.createElement(tag);
  if (className) node.className = className;
  if (text !== undefined) node.textContent = text;
  return node;
};

function button(text, handler, className = 'secondary') {
  const node = el('button', className, text);
  node.type = 'button';
  node.onclick = () => {
    if (!uiBusy) handler();
  };
  return node;
}

function toast(message) {
  byId('toast').textContent = message;
  byId('toast').classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => byId('toast').classList.remove('show'), 3500);
}

function dialog(title, message, actions = []) {
  modal.className = '';
  delete modal.dataset.kind;
  const box = byId('modal-content');
  box.replaceChildren(el('h2', '', title));
  box.firstChild.id = 'modal-title';
  if (message) box.append(el('p', '', message));
  if (actions.length) {
    const row = el('div', 'row');
    actions.forEach(([label, callback, style]) => row.append(button(label, () => {
      modal.close();
      callback();
    }, style)));
    box.append(row);
  }
  byId('modal-close').textContent = t('close');
  if (!modal.open) modal.showModal();
}
async function task(operation) {
  if (uiBusy) return;
  uiBusy = true;
  byId('app').setAttribute('aria-busy', 'true');
  try {
    await operation();
    await renderCurrent();
    byId('save-status').textContent = t(IN_APP_SHELL ? 'localDevice' : 'local');
  } catch (error) {
    console.error('Playthrough action failed', error);
    dialog(t('saveFailed'), t('saveError'), [
      [t('reload'), () => window.location.reload(), 'primary']
    ]);
    // The coordinator keeps the previous committed state on failure.
    if (view === 'game' && byId('play-board')) updateGame();
  } finally {
    uiBusy = false;
    byId('app').removeAttribute('aria-busy');
  }
}
async function loadStage(number, {
  edition = CAMPAIGN_EDITION
} = {}) {
  const key = `${edition}:${number}`;
  if (!stageCache.has(key)) stageCache.set(key, applyAmericanArt(await readCampaignStage(number, {
    edition
  })));
  return stageCache.get(key);
}
async function prepare(number, restart = false) {
  const active = game.inspect().player.attempt;
  const payload = !restart && active?.number === number ? game.payload : await loadStage(number);
  performance.mark('round-stage');
  // Reuse pictures warmed in the background for this same payload (same stage and edition).
  if (assets.get(number)?.payload !== payload) {
    // A tap that waits on pictures shows how far along they are next to the busy spinner.
    const app = byId('app');
    const pictures = await loadPictures(payload, (done, total) => {
      if (app.getAttribute('aria-busy') === 'true') app.dataset.busyText = `${t('loadingRound')} ${Math.round(done / total * 100)}%`;
    });
    delete app.dataset.busyText;
    pictures.payload = payload;
    assets.set(number, pictures);
  }
  performance.mark('round-pictures');
}

function header() {
  const player = game.inspect().player,
    power = game.powerStatus();
  meter('power', 'heart', `${power.amount}/${power.capacity}`, t('energy', {
    n: power.amount,
    max: power.capacity
  }));
  const stars = Object.values(player.ratings).reduce((sum, n) => sum + n, 0);
  meter('stars', 'star', String(stars), t('totalStars', {
    n: stars
  }));
  byId('lab-link').textContent = t('lab');
  byId('save-status').textContent = t(IN_APP_SHELL ? 'localDevice' : 'local');
  byId('language').value = locale;
  byId('shop').setAttribute('aria-label',t('shop'));byId('settings').setAttribute('aria-label',t('settings'));byId('navigation').setAttribute('aria-label',t('home'));
  document.documentElement.lang = locale;
document.documentElement.dir=directionFor(locale);
  // The ranking tab is Apple Game Center, so the TapTap mini-game edition leaves it out.
  byId('navigation').replaceChildren(...['home', 'album', 'merits', 'events', ...(platform.kind === 'taptap' ? [] : ['ranking'])].map(name => {
    const node = button('', () => task(async () => {
      await game.save();
      disposeBoard();
      view = name;
      eraseMode = false;
      window.scrollTo({
        top: 0
      });
      content.scrollTop = 0;
    }), '');
    node.append(icon(name), el('span', 'nav-label', t(name)));
    node.setAttribute('aria-label', t(name));
    if (view === name || (name === 'home' && ['game', 'result'].includes(view))) node.setAttribute('aria-current', 'page');
    return node;
  }));
}

function meter(id, glyph, value, label) {
  const node = byId(id);
  if (!node.querySelector('strong')) node.replaceChildren(icon(glyph), el('strong'));
  node.querySelector('strong').textContent = value;
  node.setAttribute('aria-label', label);
  node.title = label;
}

function disposeBoard() {
  clearTimeout(coachTimer);document.querySelector('.first-pick-guide')?.remove();
  collectionStreak = 0; lastCollectionAt = 0;
  cleanupFeedback();
  board?.dispose();
  packing?.dispose();
  board = null;
  packing = null;
  builtAttempt = null;
}

function screenTitle(key, description) {
  content.replaceChildren(el('h1', '', t(key)), el('p', 'screen-intro', t(description)));
}

function home() {
  disposeBoard();
  const player = game.inspect().player;
  const scene = el('section', 'home-scene');
  const title = el('h1', 'game-logo');
  title.append(el('span', '', 'COZY'), el('span', '', 'DAYS'));
  const subtitle = el('p', 'world-name', t('townName'));
  const number = player.attempt?.number ?? player.cursor;
  const play = button('', () => openRound(number), 'play-button');
  const playText = el('span', 'play-label', t(player.attempt ? 'continue' : 'startGame'));
  const next = el('small', 'play-level', t('level', {
    n: number
  }));
  const arrow = icon('play');
  play.append(arrow, playText, next);
  const map = button('', openMap, 'scene-shortcut map-shortcut');
  map.append(icon('map'), el('span', '', t('stages')));
  map.setAttribute('aria-label', t('stages'));
  const album = button('', () => task(async () => {
    disposeBoard();
    view = 'album';
  }), 'scene-shortcut album-shortcut');
  album.append(icon('album'), el('span', '', t('album')));
  const albumBadge = el('small', 'shortcut-badge', player.frontier < 5 ? t('locked', {
    n: 5
  }) : `${game.albumStatus().count}/48`);
  album.append(albumBadge);
  const events = button('', () => task(async () => {
    disposeBoard();
    view = 'events';
  }), 'scene-shortcut event-shortcut');
  events.append(icon('events'), el('span', '', t('events')), el('small', 'shortcut-badge', player.frontier < 12 ? t('locked', {
    n: 12
  }) : t('raceReady')));
  const toys = el('div', 'packing-view');
  toys.tabIndex = 0;
  toys.setAttribute('role', 'img');
  const progress = el('div', 'journey-pill', t('progress', {
    n: Object.keys(player.ratings).length
  }));
  const light = el('div', 'scene-motes');
  light.setAttribute('aria-hidden', 'true');
  for (let i = 0; i < 7; i++) light.append(el('i'));
  const daily = button('', openDaily, 'daily-shortcut');
  daily.setAttribute('aria-label', t('dailyTitle'));
  daily.dataset.claimable = String(game.daily().claimable);
  daily.append(icon('events'), el('span', '', t('dailyTitle')));
  scene.append(light, title, subtitle, album, events, map, toys, play, progress, daily);
  content.replaceChildren(scene);
  // Offer today's check-in once per launch, after the first level so it never covers the tutorial.
  if (!dailyOffered && player.frontier >= 2 && game.daily().claimable) {
    dailyOffered = true;
    setTimeout(() => { if (view === 'home' && !modal.open && !uiBusy) openDaily(); }, 700);
  }
  // Light tier (TapTap H5): the decorative 3D toy box is left out; the room art behind it stays.
  if (document.documentElement.dataset.tier !== 'lite') loadScenes().then(({ attachPacking }) => {
    if (view === 'home' && toys.isConnected && !packing) packing = attachPacking(toys,{onToss:()=>sound('box')});
  }).catch(() => {});
}

function openMap() {
  const player = game.inspect().player;
  dialog(t('stages'), t('progress', {
    n: Object.keys(player.ratings).length
  }));
  modal.classList.add('map-dialog');
  const scroll = el('div', 'map-scroll'),
    trail = el('div', 'level-map');
  const pattern = [25, 52, 76, 62, 35, 17, 38, 66],
    rowHeight = 80;
  trail.style.height = `${160*rowHeight+50}px`;
  const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
  svg.setAttribute('viewBox', `0 0 100 ${160*20+20}`);
  svg.setAttribute('preserveAspectRatio', 'none');
  svg.classList.add('map-road');
  const path = document.createElementNS(svg.namespaceURI, 'path');
  path.setAttribute('d', Array.from({
    length: 160
  }, (_, i) => `${i?'L':'M'}${pattern[i%pattern.length]} ${i*20+13}`).join(' '));
  svg.append(path);
  trail.append(svg);
  for (let number = 1; number <= 160; number++) {
    const rating = player.ratings[number] ?? 0;
    const node = button('', () => {
      modal.close();
      openRound(number);
    }, `level-tile${rating?' cleared':''}${number===player.frontier?' current':''}`);
    node.dataset.level = number;
    node.style.left = `${pattern[(number-1)%pattern.length]}%`;
    node.style.top = `${(number-1)*rowHeight+20}px`;
    if (number > player.frontier) node.append(icon('lock'));
    else node.append(el('strong', '', String(number)));
    const stars = el('small', 'map-stars');
    for (let i = 0; i < 3; i++) {
      const star = icon('star');
      if (i >= rating) star.classList.add('unearned');
      stars.append(star);
    }
    node.append(stars);
    node.disabled = number > player.frontier;
    node.setAttribute('aria-label', `${t('level', { n: number })} · ${rating}/3`);
    trail.append(node);
  }
  scroll.append(trail);
  byId('modal-content').append(scroll);
  scroll.scrollTop = Math.max(0, (player.frontier - 1) * rowHeight - 120);
}

function openRound(number, restart = false) {
  performance.mark('round-tap');
  task(async () => {
    await prepare(number, restart);
    const status = await game.start(number, {
      restart
    });
    if (status === 'energy') return dialog(t('energy', {
      n: game.powerStatus().amount,
      max: game.powerStatus().capacity
    }), t('noEnergy'), energyVideoActions(number, restart));
    if (status === 'locked') return toast(t('locked', {
      n: number
    }));
    disposeBoard();
    view = 'game';
    eraseMode = false;
    window.scrollTo({
      top: 0
    });
  });
}

function restartDialog() {
  dialog(t('retry'), t('confirmRestart'), [
    [t('retry'), () => openRound(game.number, true), 'primary']
  ]);
}

function pauseDialog() {
  const power=game.powerStatus(),stars=Object.values(game.inspect().player.ratings).reduce((sum,n)=>sum+n,0);
  dialog(t('paused'), `${t('energy',{n:power.amount,max:power.capacity})} · ${t('totalStars',{n:stars})}`, [
    [t('resume'), () => {}, 'primary'],
    [t('back'), () => task(async () => {
      await game.save();
      disposeBoard();
      view = 'home';
    })],
    [t('retry'), restartDialog],
    ...(ads && !ads.available() ? [] : [[t('shop'),()=>openShop()]]),
    [t('settings'),()=>byId('settings').click()]
  ]);
  modal.classList.add('pause-menu');
  byId('modal-close').textContent = t('closeMenu');
}

function makeGame() {
  const run = game.inspect().player.attempt;
  if (!run) {
    view = 'result';
    return resultScreen();
  }
  if (builtAttempt === run.attemptId && board) return updateGame();
  disposeBoard();
  const section = el('section', 'game');
  const heading = el('div', 'game-head');
  const pause = button('', pauseDialog, 'round-button');
  pause.append(icon('pause'));
  pause.setAttribute('aria-label', t('pause'));
  const badge=el('h2','stage-badge');badge.setAttribute('aria-label',t('level',{n:run.number}));badge.append(el('small','',t('stageLabel')),el('strong','',String(run.number)));
  // On TapTap the head row's right end sits under the host capsule, so pause moves to the board's top-left corner.
  if (platform.kind === 'taptap') { pause.classList.add('board-pause'); heading.append(badge); }
  else heading.append(badge,pause);
  const status = el('div', 'game-status');
  for (const id of ['play-phase', 'play-time', 'play-left']) {
    const item = el('span');
    item.id = id;
    status.append(item);
  }
  const bays = el('section', 'bays');
  bays.id = 'play-bays';
  bays.setAttribute('aria-label', t('request'));
  const wrapper = el('div', 'board'),
    canvas = el('div');
  canvas.id = 'play-board';
  canvas.tabIndex = 0;
  canvas.setAttribute('role', 'application');
  canvas.setAttribute('aria-label', t('intro'));
  const zoom = button('', () => {
    const scale = board?.toggleZoom();
    zoom.setAttribute('aria-label', t(scale > 1 ? 'zoomOut' : 'zoomIn'));
    zoom.setAttribute('aria-pressed', String(scale > 1));
    if (scale > 1) toast(t('dragToLook'));
  }, 'board-zoom');
  zoom.append(icon('scan'));
  zoom.setAttribute('aria-label', t('zoomIn'));
  zoom.setAttribute('aria-pressed', 'false');
  const atmosphere=el('div','room-atmosphere');atmosphere.setAttribute('aria-hidden','true');
  atmosphere.append(el('i','sunbeam'),el('i','sun-dust'),el('i','sun-dust dust-two'));
  wrapper.append(canvas, atmosphere, zoom);
  if (pause.classList.contains('board-pause')) wrapper.append(pause);
  const tray = el('section', 'tray');
  tray.id = 'play-tray';
  tray.setAttribute('aria-label', t('tray'));
  const tools = el('div', 'tools');
  tools.id = 'play-tools';
  const tip = el('div', 'board-tip', t('firstGoal'));
  tip.hidden = run.number > 2;
  wrapper.append(tip);
  const criteria = el('p', 'criteria', t('criteria', {
    fast: clockText(game.payload.stage.rating?.fast ?? game.payload.stage.specimens.length * 3),
    medium: clockText(game.payload.stage.rating?.medium ?? game.payload.stage.specimens.length * 5)
  }));
  const help = el('p', 'game-help', t(run.number < 3 ? 'lockedTools' : 'toolNote'));
  const loss = el('div');
  loss.id = 'play-loss';
  section.append(heading, status, bays, wrapper, tray, tools, criteria, help, loss);
  content.replaceChildren(section);
  builtAttempt = run.attemptId;
  updateGame();
  updateFirstPickGuide();
  performance.mark('round-view');
  loadScenes().then(({ attachThreeBoard }) => {
  performance.mark('round-scenes');
  // The round may have been left while the 3D code was loading.
  if (!canvas.isConnected || view !== 'game' || board) return;
  requestAnimationFrame(() => requestAnimationFrame(() => performance.mark('round-frame')));
  board = attachThreeBoard(canvas, {
    payload: game.payload,
    pictures: assets.get(run.number),
    currentRound: () => game.round,
    label: t('intro'),
    onPick: (point, radius, tokenId) => {
      if (uiBusy || modal.open || canvas.dataset.graphics === 'lost') return;
      task(async () => {
        if (eraseMode) {
          const id = tokenId ?? game.round.locateErase(point);
          if (id === null) return;
          await applyTool('rub', id);
          eraseMode = false;
        } else showSignals(await game.move(tokenId === undefined ? {
          kind: 'pointer',
          point,
          radius,
          preference: 'careful'
        } : {
          kind: 'collect',
          tokenId
        }));
        if (game.round?.inspect().phase === 'done') {
          updateGame();
          await new Promise(resolve => setTimeout(resolve, motionAllowed() ? 430 : 0));
        }
      });
    }
  });
  performance.mark('board-attached');
  updateGame();
  updateFirstPickGuide();
  }).catch(error => { scenesModule = null; console.error('3D board failed to load', error); window.dispatchEvent(new ErrorEvent('error', { message: `3D board: ${error?.message ?? error}` })); toast(t('loadFailureTitle')); });
}


function previewCard(picture,title,description){
 const card=el('section','preview-card'),art=el('div','preview-art');
 art.append(icon(picture));card.append(art,el('h3','',title),el('p','',description));return card;
}
let coachTimer;
function updateFirstPickGuide(){
 clearTimeout(coachTimer);document.querySelector('.first-pick-guide')?.remove();
 if(view!=='game'||game.number!==1||flag('sorting-first-pick-done')||!game.round)return;
 coachTimer=setTimeout(()=>{
  if(view!=='game'||modal.open||flag('sorting-first-pick-done'))return;
  const state=game.round.inspect();if(state.phase!=='live')return;
  const id=[...state.board].reverse().find(id=>!game.round.isObstructed(id)&&state.bays.some(b=>b.available&&b.group===game.round.tokenInfo(id).group&&b.filled<b.required));
  const point=id===undefined?null:board?.project(id);if(!point)return;
  const guide=el('div','first-pick-guide');guide.setAttribute('aria-hidden','true');
  guide.innerHTML='<svg viewBox="0 0 64 72" fill="none"><path d="M24 34V10c0-7 10-7 10 0v20c4-6 10-4 11 1 6-3 11 0 11 6 7 0 8 6 6 14L53 68H29L13 47c-5-7 3-14 8-7l3 3" fill="#fff7e9" stroke="#526d60" stroke-width="3" stroke-linejoin="round"/></svg>';
  Object.assign(guide.style,{left:point.x+'px',top:point.y+'px'});document.body.append(guide);
 },250);
}

function showRequest(group) {
  const name = requestLabel(group, locale);
  dialog(name, t('requestContents'));
  const gallery = el('div', 'request-gallery');
  for (const path of requestPictures(game.payload, group)) {
    const image = el('img'); image.src = path; image.alt = name;
    gallery.append(image);
  }
  byId('modal-content').append(gallery);
}

function updateGame() {
  if (!game.round || !byId('play-bays')) return;
  const state = game.round.inspect(),
    number = game.number;
  byId('play-phase').textContent = t(state.phase === 'live' ? 'playing' : state.phase === 'lost' ? 'lost' : 'done');
  byId('play-time').textContent = clockText(state.seconds);
  byId('play-left').textContent = t('objects', {
    n: state.board.length
  });
  byId('play-bays').replaceChildren(...state.bays.slice(0, game.round.visibleBays).map(bay => {
    if (!bay.available) {
      const locked = button('', () => {const n=toolUnlock('bay',game.inspect().roundEdition);dialog(t('request'),number<n?t('locked',{n}):t(ads?'requestHelpVideo':'requestHelp'),number<n?[]:[[t('useNow'),()=>task(()=>applyTool('bay')),'primary']]);}, 'bay locked');
      locked.append(icon('lock'),el('small','bay-unlock-label',t('request')));
      locked.setAttribute('aria-label', t('request'));
      return locked;
    }
    const node = bay.group === -1 ? el('div', 'bay') : button('', () => showRequest(bay.group), 'bay request-category');
    node.dataset.feedbackKey = `bay-${state.bays.indexOf(bay)}`;
    if (bay.group === -1) node.textContent = '✓';
    else {
      const name = requestLabel(bay.group, locale), pictures = requestPictures(game.payload, bay.group);
      const examples = el('span', 'request-examples');
      for (const path of requestExamples(pictures)) {
        const image = el('img'); image.src = path; image.alt = '';
        examples.append(image);
      }
      const count = `${bay.filled}/${bay.required}`;
      node.append(examples, el('span', 'request-count', count), el('span', 'request-name', name));
      node.setAttribute('aria-label', `${name} ${count} · ${t('requestDetails')}`);
      node.title = `${name} · ${t('requestDetails')}`;
      node.style.setProperty('--filled', `${bay.filled/bay.required*100}%`);
    }
    return node;
  }));
  byId('play-tray').replaceChildren(...state.tray.map(cell => {
    if (!cell.available) {
      const node = button('+', () => task(() => applyTool('tray')), 'cell locked');
      node.setAttribute('aria-label', t('tray'));
      return node;
    }
    const node = el('div', cell.tokenId===null?'cell empty':'cell');
    node.dataset.feedbackKey = `tray-${state.tray.indexOf(cell)}`;
    if (cell.tokenId !== null) {
      const image = el('img');
      image.src = game.payload.scene.sprites[game.payload.stage.specimens[cell.tokenId].form];
      image.alt = '';
      node.append(image);
    }
    return node;
  }));
  byId('play-tools').replaceChildren(...['sweep', 'return', 'scan', 'rub'].map(kind => {
    const node = button('', () => {
      if (number < toolUnlock(kind, game.inspect().roundEdition ?? 'classic')) {
        toast(t('locked', { n: toolUnlock(kind, game.inspect().roundEdition ?? 'classic') }));
        return;
      }
      // A paid tool is not spent by one stray tap: explain it the first time (C-18).
      if (kind === 'sweep' && game.wallet(kind) > 0 && state.phase === 'live' && !flag('sorting-sweep-known')) {
        dialog(t('sweep'), t('sweepConfirm'), [[t('useNow'), () => { setFlag('sorting-sweep-known'); task(() => applyTool(kind)); }, 'primary']]);
        return;
      }
      if (kind === 'rub' && number >= toolUnlock(kind, game.inspect().roundEdition ?? 'classic') && game.wallet(kind) > 0 && state.phase === 'live') {
        eraseMode = !eraseMode;
        updateGame();
        if (eraseMode) toast(t('selectedErase'));
        return;
      }
      task(() => applyTool(kind));
    }, eraseMode && kind === 'rub' ? 'selected' : '');
    const unlock = toolUnlock(kind, game.inspect().roundEdition ?? 'classic');
    const count = game.wallet(kind);
    const countBadge=el('b','tool-count');
    if(number<unlock){countBadge.classList.add('tool-locked');countBadge.append(icon('lock'));}else countBadge.textContent=String(count);
    node.append(icon(kind),countBadge,el('span','',t(`${kind}Short`)));
    node.title = t(kind);

    node.dataset.tool = kind;
    node.setAttribute('aria-label',`${t(kind)} · ${number<unlock?t('locked',{n:unlock}):count}`);
    node.disabled = state.phase === 'done';
    if (number < unlock) node.setAttribute('aria-disabled', 'true');
    return node;
  }));
  // Hook for the tray warning style (visuals: Codex). free = open cells still empty.
  const freeCells = state.tray.filter(cell => cell.available && cell.tokenId === null).length;
  byId('play-tray').dataset.warning = freeCells===0?'full':state.phase==='live'&&freeCells===1?'last':'none';
  const loss = byId('play-loss');
  loss.replaceChildren();
  if (state.phase === 'lost') {
    const box = el('div', 'lost-card');
    box.append(el('h3', '', t('lost')), el('p', 'game-help', t('trayFullHelp')), el('p','neighbor-retry',t('neighborRetry')));
    // Rescue before restart (C-18): the kernel lets Return and an extra tray cell continue a lost round.
    const edition = game.inspect().roundEdition ?? 'classic';
    if (number >= toolUnlock('return', edition)) {
      const rescue = button(t('rescueReturn', { n: game.wallet('return') }), () => task(() => applyTool('return')), 'rescue');
      rescue.prepend(icon('return'));
      rescue.dataset.rescue = 'return';
      box.append(rescue);
    }
    if (state.tray.some(cell => !cell.available) && game.inspect().player.frontier >= 5) {
      const rescue = button(t('rescueTray', { n: game.wallet('tray') }), () => task(() => applyTool('tray')), 'rescue');
      rescue.prepend(icon('sweep'));
      rescue.dataset.rescue = 'tray';
      box.append(rescue);
    }
    box.append(
      button(t('retry'), restartDialog), button(t('back'), () => task(async () => {
        await game.save();
        disposeBoard();
        view = 'home';
      })));
    loss.append(box);
  }
  const tip = content.querySelector('.board-tip');
  if (tip) tip.hidden = number > 2 || state.board.length < game.payload.stage.specimens.length - 2;
  board?.draw();
}

function showSignals(signals = []) {
  if (signals.some(signal => ['selectionBlocked','trayStored','selectionReversed','trayReturned','tokenErased'].includes(signal.kind))) collectionStreak = 0;
  if(signals.some(signal=>signal.kind==='boardDelivered')&&game.number===1){setFlag('sorting-first-pick-done');clearTimeout(coachTimer);document.querySelector('.first-pick-guide')?.remove();}
  if (signals.some(signal => signal.kind === 'boardDelivered')) {
    const now = performance.now();
    collectionStreak = now-lastCollectionAt < 5000 ? collectionStreak+1 : 1;
    lastCollectionAt = now;
    if ([3,5,8].includes(collectionStreak)) praise(byId('play-board'), t(`streakPraise${collectionStreak}`,{n:collectionStreak}), collectionStreak);
  }
  if (signals.some(signal => signal.kind === 'trayStored') && game.round?.inspect().phase === 'live') {
    const free = game.round.inspect().tray.filter(cell => cell.available && cell.tokenId === null).length;
    if (!flag('sorting-tray-known')) { setFlag('sorting-tray-known'); toast(t('trayIntro')); }
    else if (free === 1) toast(t('trayLast'));
  }
  if (signals.some(signal => signal.kind === 'selectionBlocked')) {
    boardFeedback(byId('play-board'), 'blocked');
    toast(t('blocked'));
    sound('blocked');
  }
  for (const signal of signals) {
    if (!['boardDelivered', 'trayStored', 'trayDelivered'].includes(signal.kind)) continue;
    const token = game.payload.stage.specimens[signal.tokenId];
    const key = signal.kind === 'trayStored' ? `tray-${signal.cell}` : `bay-${signal.bay}`;
    const target = document.querySelector(`[data-feedback-key="${key}"]`);
    let from = board?.project(signal.tokenId);
    if (signal.kind === 'trayDelivered') {
      const cell = document.querySelector(`[data-feedback-key="tray-${signal.cell}"]`),
        r = cell?.getBoundingClientRect();
      if (r) from = {
        x: r.left + r.width / 2,
        y: r.top + r.height / 2,
        size: r.width
      };
    }
    fly(game.payload.scene.sprites[token.form],from,target,{correct:signal.kind==='boardDelivered'});
    board?.burst(signal.tokenId, signals.some(item => item.kind === 'bayCompleted'));
    const material=/glass|bottle|metal|key|can|coin|tool/i.test(requestLabel(token.group,'en'))?'metal':'soft';
    sound('pickup',material);
  }
  if (signals.some(signal => signal.kind === 'bayCompleted')) {
    sound('box');
    for (const item of signals.filter(item => item.kind === 'bayCompleted')) finishBox(`bay-${item.bay}`);
  }
  for (const signal of signals) {
    if (signal.kind==='tokenErased') board?.burst(signal.tokenId,true);
    if (['scanHighlighted','scanFocused','trayReturned','selectionReversed','tokenErased'].includes(signal.kind)) {
      boardFeedback(byId('play-board'),'tool');sound('tool');
    }
  }
}
async function applyTool(kind, id) {
  const response = await game.use(kind, id);
  if (response.status === 'empty') {
    if (ads) toolVideoDialog(kind, id);
    else if (game.inspect().player.frontier >= 5) openShop(kind);
    else dialog(t(kind === 'bay' ? 'request' : kind === 'tray' ? 'tray' : kind), t('noCredit'));
  } else if (response.status === 'locked') toast(t('locked', {
    n: toolUnlock(kind, game.inspect().roundEdition ?? 'classic')
  }));
  else if (response.status === 'unavailable') toast(t('unavailable'));
  else {
    showSignals(response.signals);
    if (kind === 'scan') {
      // Say what happened, not how hints are priced (C-23): n items are now marked on the board.
      const marked = game.round?.inspect().scanTokens.length ?? 0;
      toast(marked ? t('scanShown', { n: marked }) : t('introScan'));
    }
  }
}

function photoImage(serial) {
  const image = el('div', 'photo-image story-photo');
  const rooms=['laundry','garage','kitchen','porch','studio','playroom','market','garden'];
  const room=rooms[Math.floor((serial-1)/6)], moment=(serial-1)%6;
  image.style.backgroundImage=`url("${newArt.rooms[room].path}")`;
  image.style.backgroundPosition=`${25+moment*10}% 30%`;
  const stories={laundry:['Tops','Towels','School Bags','Hats','Shoes','Gloves'],garage:['Tools','Sports Gear','Tape Measures','Flashlights','Car Keys','Buckets'],kitchen:['Fruit','Cups','Bread','Seasonings','Cooking Pots','Cookies'],porch:['Storage Baskets','Cushions','Books','Cups','Scarves','Umbrellas'],studio:['PC Accessories','Notebooks','Desk Lamps','Pens','Cameras','Folders'],playroom:['Plush Toys','Toy Vehicles','Blocks','Puzzle Cubes','Game Pieces','Dolls'],market:['Paper Bags','Boxes','Fruit','Gift Boxes','Tote Bags','Wallets'],garden:['Potted Plants','Empty Flower Pots','Flower Baskets','garden watering cans','garden hand trowels','Pumpkins']};
  for (let i=0;i<3;i++) {
    const art=Object.values(newArt.items).find(x=>x.category===stories[room][(moment+i)%6]);
    if (!art) continue;
    const item=el('img','story-prop');item.src=art.path;item.alt='';
    item.style.left=`${16+i*29}%`;item.style.bottom=`${8+(i%2)*9}%`;
    image.append(item);
  }
  image.setAttribute('role', 'img');
  image.setAttribute('aria-label', t('photo', {
    n: serial
  }));
  return image;
}

function resultScreen() {
  disposeBoard();
  const result = game.inspect().result;
  if (!result) {
    view = 'home';
    return home();
  }
  const box = el('section', 'result');
  const stars = el('div', 'result-stars');
  for (let i = 0; i < 3; i++) {
    const star = icon('star');
    if (i >= result.stars) star.classList.add('unearned');
    stars.append(star);
  }
  box.append(el('p', 'eyebrow', t('level', {
      n: result.number
    })), el('h1', '', t('done')),
    stars,
    el('p', '', t('resultTime', {
      time: clockText(result.seconds)
    })), el('p', 'muted', t('best', {
      time: clockText(result.best)
    })));
  if (result.photo) {
    const photo = el('div', 'new-photo');
    photo.append(photoImage(result.photo), el('small', '', t('newPhoto', {
      n: result.photo
    })));
    box.append(photo);
  }
  const actions = el('div', 'row');
  if (result.number < 160) actions.append(button(t('next'), () => openRound(result.next), 'primary'));
  else box.append(el('p', '', t('allDone')));
  actions.append(button(t('retry'), () => openRound(result.number, true)), button(t('back'), () => task(async () => {
    view = 'home';
  })));
  if (result.gift) box.append(rewardCard(result.gift, t('stageGift', { tool: t(`${result.gift}Short`) }), 'stage-gift'));
  if (result.albumGift) box.append(rewardCard(result.albumGift, t('albumGift', { tool: t(`${result.albumGift}Short`) }), 'stage-gift album-gift'));
  if (native.available()) actions.append(button(t('share'), () => { native.share(t('shareText', { n: result.number })).catch(() => {}); }));
  if (native.available() && !result.reviewChecked) {
    result.reviewChecked = true;
    const last = Number(saveStore.getItem('sorting-review-at'));
    if (shouldAskReview({ stars: result.stars, number: result.number, lastAskedAt: last || NaN, now: Date.now() })) {
      try { saveStore.setItem('sorting-review-at', String(Date.now())); } catch {}
      // After the celebration; the system decides whether the prompt is actually shown.
      setTimeout(() => { native.review().catch(() => {}); }, 2600);
    }
  }
  const note=el('aside','neighbor-note');note.append(el('small','',t('neighborFrom')),el('p','',t(neighborNoteKey(result.number))));
  box.append(el('p','victory-praise',t('victoryPraise')),note,actions);
  content.replaceChildren(box);
  celebrate(box);
}

function albumScreen() {
  screenTitle('album', 'albumInfo');
  const record = game.inspect(),
    album = game.albumStatus();
  if (record.player.frontier < 5) content.append(el('div', 'lock-banner', t('locked', {
    n: 5
  })));
  content.append(el('p', 'rank-summary', t('albumProgress', {
    n: album.count,
    points: album.points
  })));
  for (let page = 0; page < 8; page++) {
    content.append(el('h3', '', t('page', {
      n: page + 1
    })));
    const grid = el('div', 'album-grid');
    for (let index = 0; index < 6; index++) {
      const serial = page * 6 + index + 1,
        collected = album.pages.find(entry => entry.serial === serial);
      const node = button('', () => task(async () => {
        await game.readPhoto(serial);
        dialog(t('photo', {
          n: serial
        }), '');
        byId('modal-content').append(photoImage(serial));
      }), 'photo-card');
      node.disabled = !collected;
      const image = collected ? photoImage(serial) : el('div', 'photo-image');
      if (!collected) image.append(icon('lock'));
      node.append(image, el('span', '', t(collected&&!collected.read?'newPhoto':'photo',{n:serial})));
      grid.append(node);
    }
    content.append(grid);
  }
}

function meritsScreen() {
  screenTitle('merits', 'achievementInfo');
  const facts = game.facts(),
    grid = el('div', 'achievement-grid');
  for (const {
      key,
      metric,
      target
    }
    of meritCatalog()) {
    const value = Math.min(target, Number(facts[metric] ?? 0)),
      complete = value >= target;
    const card = el('div', `achievement${complete ? ' complete' : ''}`),
      copy = el('div');
    copy.append(el('h3', '', meritTitle(key, locale)), el('small', '', complete ? `✓ ${t('earned')}` : `${value}/${target}`));
    const progress = el('progress');
    progress.max = target;
    progress.value = value;
    progress.setAttribute('aria-label', copy.firstChild.textContent);
    copy.append(progress);
    const badge = el('div', 'badge');
    badge.append(icon('merits'));
    card.append(badge, copy);
    grid.append(card);
  }
  content.append(grid);
}

function standingTable(rows, scoreKey = 'score') {
  const table = el('table', 'standings'),
    head = el('tr');
  ['rank', 'player', scoreKey === 'score' ? 'points' : 'score'].forEach(key => head.append(el('th', '', t(key))));
  const thead = el('thead');
  thead.append(head);
  table.append(thead);
  const body = el('tbody');
  rows.forEach(row => {
    const tr = el('tr', row.self ? 'self' : '');
    tr.append(el('td', '', String(row.position ?? row.rank)), el('td', '', row.self ? t('you') : `${t('player')} \u2068${String(row.identity ?? row.id).padStart(4, '0')}\u2069`), el('td', '', String(row[scoreKey])));
    body.append(tr);
  });
  table.append(body);
  return table;
}
async function eventsScreen() {
  screenTitle('events', 'eventInfo');
  const status = await game.eventsStatus();
  if (status.locked) {
    content.append(previewCard('events',t('locked',{n:12}),t('raceInfo')));
    return;
  }
  const race = el('section', 'event-card'),
    top = el('div', 'event-top');
  top.append(el('h3', '', t('sprint')), el('small', '', t('starts', {
    n: status.starts
  })));
  race.append(top, el('p', '', t('raceInfo')));
  if (status.sprint) {
    const sprint = status.sprint;
    race.append(el('p', '', `${sprint.score}/30 · ${t('ends', { time: remainingTime(sprint.end) })}`), standingTable(sprint.table));
    if (sprint.final) {
      const claim = button(t(sprint.claimed ? 'claimed' : 'claim'), () => claimEvent('sprint'), 'primary');
      claim.disabled = sprint.claimed;
      race.append(claim);
    }
  }
  if (status.canEnter) race.append(button(t('enterRace'), () => task(async () => {
    await game.enterSprint();
  }), 'primary'));
  content.append(race);
  const league = el('section', 'event-card'),
    season = status.season;
  league.append(el('h3', '', t('season')), el('p', '', t('leagueInfo')),
    el('p', '', t('leagueStats', {
      tier: season.tier + 1,
      score: season.weeklyScore,
      rank: season.position
    })), el('p', 'muted', t('ends', {
      time: remainingTime(season.end)
    })));
  const milestones = el('div', 'milestones');
  season.milestones.forEach((milestone, index) => {
    const node = button(`${t('milestone', { n: milestone.threshold, power: milestone.power })} · ${t(milestone.claimed ? 'claimed' : 'claim')}`, () => claimEvent('checkpoint', index));
    node.disabled = !milestone.reached || milestone.claimed;
    milestones.append(node);
  });
  league.append(milestones, standingTable(season.table));
  content.append(league);
  if (status.pending) {
    const old = el('section', 'event-card');
    old.append(el('h3', '', t('lastSeason', {
      rank: status.pending.position
    })), button(t('claim'), () => claimEvent('season', status.pending.begin), 'primary'));
    content.append(old);
  }
}

function claimEvent(kind, target) {
  task(async () => {
    const result = await game.claimEvent(kind, target);
    if (result) toast(t('claimResult', {
      n: result.added
    }));
  });
}
const gameCenter=createGameCenterBridge();
async function rankingsScreen() {
  screenTitle('ranking','gameCenterInfo');
  const score=starScore(game.inspect().player.ratings);
  content.append(previewCard('ranking',t('totalStars',{n:score}),t('gameCenterInfo')));
  const open=button(t('gameCenterOpen'),async()=>{
    open.disabled=true;
    try{await gameCenter.open(score);}catch(error){toast(t(error.message==='notAuthenticated'?'gameCenterSignIn':'gameCenterError'));}
    finally{open.disabled=!gameCenter.available();}
  },'primary');
  open.disabled=!gameCenter.available();content.append(open);
  content.append(el('p','settings-note',t(gameCenter.available()?'gameCenterConsent':'gameCenterIOS')));
}
async function renderCurrent() {
  if (view === 'game' && game.inspect().result && !game.inspect().player.attempt) view = 'result';
  byId('app').dataset.view = view;
  setMusicScene(view);
  if (view === 'home') home();
  else if (view === 'game') makeGame();
  else if (view === 'result') resultScreen();
  else if (view === 'album') albumScreen();
  else if (view === 'merits') meritsScreen();
  else if (view === 'events') await eventsScreen();
  else if (view === 'ranking') await rankingsScreen();
  header();
}

function changeLocale(next) {
  if (uiBusy) {
    byId('language').value = locale;
  byId('shop').setAttribute('aria-label',t('shop'));byId('settings').setAttribute('aria-label',t('settings'));byId('navigation').setAttribute('aria-label',t('home'));
    return;
  }
  task(async () => {
    const keepSettings = modal.open && modal.dataset.kind === 'settings';
    locale = next;
    document.documentElement.lang = locale;
document.documentElement.dir=directionFor(locale);
    t = translator(locale);
    saveStore.setItem('sorting-language', locale);
    disposeBoard();
    if (keepSettings) openSettings();
    else if (modal.open) modal.close();
  });
}
byId('language').replaceChildren(...languageOptions.map(([value,name])=>{const option=el('option','',name);option.value=value;return option;}));
byId('language').onchange = () => changeLocale(byId('language').value);

// Daily check-in (C-22): seven-day cycle, one claim per local day; missing a day never resets the cycle.
const rewardText = reward => Object.entries(reward).map(([kind, n]) => `${t(kind === 'stamina' ? 'powerName' : `${kind}Short`)} × ${n}`).join(' · ');
let dailyOffered = false;
function rewardCard(tool, text, className) {
  const card = el('div', className);
  card.append(icon(tool), el('span', '', text));
  return card;
}
function openDaily() {
  const status = game.daily();
  const displayDay = !status.claimable && status.claimed > 0 ? (status.claimed - 1) % DAILY_REWARDS.length + 1 : status.day;
  dialog(t('dailyTitle'), t('dailyInfo'));
  modal.dataset.kind = 'daily';
  const box = byId('modal-content'), list = el('div', 'daily-list');
  DAILY_REWARDS.forEach((reward, index) => {
    const row = el('div', 'daily-day');
    const today = index === displayDay - 1, done = index < displayDay - 1 || (today && !status.claimable);
    row.dataset.state = done ? 'claimed' : today ? (status.claimable ? 'today' : 'next') : 'later';
    row.append(el('span', '', `${done ? '✓ ' : ''}${t('dailyDay', { n: index + 1 })}`), icon(Object.keys(reward)[0] === 'stamina' ? 'heart' : Object.keys(reward)[0]), el('b', '', rewardText(reward)));
    if (today) row.setAttribute('aria-current', 'date');
    list.append(row);
  });
  box.append(list);
  const claim = button(t(status.claimable ? 'dailyClaim' : 'dailyDone'), () => task(async () => {
    const got = await game.claimDaily();
    modal.close();
    if (got) {
      sound('box'); home();
      const target = document.querySelector('.daily-shortcut');
      if (target) { pop(target); target.classList.add('reward-received'); }
      toast(t('dailyGot', { reward: rewardText(got.reward) }));
    }
  }), 'primary');
  claim.disabled = !status.claimable;
  box.append(claim);
}
// Store (C-19). Prices come only from the App Store; without the app shell the shop stays a preview.
const native = createNativeBridge();
let storefront = null, buying = false;
async function loadStorefront() {
  if (!native.available()) return null;
  try { storefront = await native.products(SHOP_PRODUCTS.map(item => item.id)); } catch { storefront = storefront ?? null; }
  return storefront;
}
async function deliverPurchase({ productId, transactionId }) {
  const outcome = await game.redeem(productId, transactionId);
  // 'duplicate' means it was granted before the shell heard back; finishing is still right.
  if (outcome === 'granted' || outcome === 'duplicate') {
    await game.save();
    native.finish(transactionId).catch(() => {});
  }
  if (outcome === 'granted') {
    toast(t('purchaseDone'));
    if (view === 'game') updateGame(); else await renderCurrent();
  }
}
native.onPurchase(detail => { deliverPurchase(detail).catch(error => console.error('Purchase delivery failed', error)); });
function openShop(kind) {
  const frontier = game.inspect().player.frontier;
  if(frontier<5){dialog(t('shop'),'');byId('modal-content').append(previewCard('sweep',t('locked',{n:5}),t('shopInfo')));return;}
  dialog(t('shop'), t('shopInfo'));
  modal.classList.add('shop-dialog');
  const receipts = game.inspect().player.receipts ?? [];
  const products = shopProducts(frontier, kind, receipts);
  const box = byId('modal-content');
  const cards = el('div', 'product-list');
  box.append(cards);
  // TapTap edition: packs are earned with videos instead of money (AD_PACK_COST in src/ad-rewards.js).
  let watching = false;
  const redraw = () => { if (modal.open && modal.classList.contains('shop-dialog')) draw(); };
  const watchForPack = async productId => {
    if (watching) return;
    watching = true;
    redraw();
    try {
      await task(async () => {
        const outcome = await ads.watch();
        if (outcome === 'rewarded') {
          const result = await game.adPackStep(productId, crypto.randomUUID());
          if (result?.status === 'granted') { toast(t('adPackDone')); if (view === 'game') updateGame(); }
          else if (result?.status === 'progress') toast(t('adPackStep', { n: result.progress, m: result.cost }));
          else if (result === 'limit') toast(t('adShopNone'));
        } else if (outcome === 'closed') toast(t('adClosed'));
        else if (outcome === 'unavailable') toast(t('adUnavailable'));
      });
    } finally {
      watching = false;
      redraw();
    }
  };
  const draw = () => {
    cards.replaceChildren();
    for (const item of (products.length ? products : shopProducts(frontier, undefined, game.inspect().player.receipts ?? []))) {
      const offer = productPresentation(item, storefront),
        card = el('section', 'product-card'),
        head = el('div', 'product-heading');
      head.append(icon(item.kind === 'energyPack' ? 'heart' : 'sweep'), el('h3', '', t(item.kind)));
      card.append(head);
      if (item.once) card.append(el('span', 'offer-badge', t('onceOffer')));
      if (item.kind === 'helpers') card.append(el('span', 'offer-badge', t('toolBundleCount', { n: Object.values(item.contents).reduce((a, b) => a + b, 0) })));
      const items = el('div', 'product-contents');
      for (const [tool, count] of Object.entries(item.contents)) {
        const row = el('div', 'product-item');
        row.append(icon(tool === 'stamina' ? 'heart' : ['bay', 'tray'].includes(tool) ? 'sweep' : tool), el('span', '', `${t(tool==='stamina'?'powerName':tool==='bay'?'request':tool)} × ${count}`));
        items.append(row);
      }
      card.append(items);
      if (ads) {
        const status = game.adPackStatus(item.id),
          meter = el('div', 'ad-pack-meter'),
          fill = el('i');
        fill.style.width = `${Math.round(status.progress / status.cost * 100)}%`;
        meter.append(fill);
        card.append(meter);
        const go = button(t('adPackWatch', { n: status.progress, m: status.cost }), () => watchForPack(item.id), 'primary');
        go.dataset.product = item.id;
        go.disabled = watching || !ads.available() || status.left < 1;
        card.append(go);
        cards.append(card);
        continue;
      }
      const buy = button(offer.displayPrice ?? t(native.available() ? 'priceLoading' : 'purchaseUnavailable'), async () => {
        if (buying) return;
        buying = true;
        buy.disabled = true;
        try {
          await native.buy(item.id); // the items arrive through onPurchase
        } catch (error) {
          if (!/cancel/i.test(error.message)) toast(t(/pending/i.test(error.message) ? 'purchasePending' : 'purchaseFailed'));
        } finally {
          buying = false;
          if (modal.open && modal.classList.contains('shop-dialog')) draw();
        }
      }, 'primary');
      buy.dataset.product = item.id;
      buy.disabled = !offer.purchasable || buying;
      card.append(buy);
      cards.append(card);
    }
  };
  draw();
  box.append(el('p', 'settings-note', ads ? t('shopAdInfo', { n: game.adPackStatus(SHOP_PRODUCTS[0].id).left }) : t(native.available() ? 'shopStore' : 'shopOffline')));
  if (native.available()) loadStorefront().then(() => { if (modal.open && modal.classList.contains('shop-dialog')) draw(); });
}
byId('shop').replaceChildren(icon('sweep'));
byId('shop').onclick = () => openShop();
// The TapTap mini-game edition has no in-app purchases (no ISBN): its shop trades videos for packs, and stays
// hidden while no ad unit is configured.
if (ads && !ads.available()) byId('shop').hidden = true;

// Rewarded video (TapTap mini-game edition only; `ads` is null in the web preview and the native apps).
// The player always chooses to watch; the reward is granted only after the video is watched to the end, and the
// daily caps live in src/ad-rewards.js.
const videoTitle = kind => t(kind === 'bay' ? 'request' : kind === 'tray' ? 'tray' : kind);
// `after` runs once the busy state is released, so it may start its own task (open the level, use the tool).
async function watchVideo(placement, kind, after) {
  if (!ads) return;
  let granted = false;
  await task(async () => {
    const outcome = await ads.watch();
    if (outcome === 'rewarded') {
      const result = await game.adReward(placement, kind, crypto.randomUUID());
      if (result === 'granted') {
        granted = true;
        toast(t('adGranted'));
      } else if (result === 'limit') toast(t('adNone'));
    } else if (outcome === 'closed') toast(t('adClosed'));
    else if (outcome === 'unavailable') toast(t('adUnavailable'));
  });
  if (granted && after) after();
}
function energyVideoActions(number, restart) {
  if (!ads?.available()) return [];
  const left = game.adStatus('energy').left;
  if (left < 1) return [];
  return [[t('adEnergy', { n: left }), () => watchVideo('energy', null, () => openRound(number, restart)), 'primary']];
}
function toolVideoDialog(kind, id) {
  const left = game.adStatus('tool').left;
  if (!ads.available() || !AD_TOOL_KINDS.includes(kind)) return dialog(videoTitle(kind), t('adUnavailable'));
  if (left < 1) return dialog(videoTitle(kind), t('adNone'), game.inspect().player.frontier >= 5 ? [[t('adShopLink'), () => openShop(kind)]] : []);
  dialog(videoTitle(kind), t('adToolInfo', { n: left }), [
    [t('adWatch'), () => watchVideo('tool', kind, () => task(() => applyTool(kind, id))), 'primary'],
    ...(game.inspect().player.frontier >= 5 ? [[t('adShopLink'), () => openShop(kind)]] : [])
  ]);
}
byId('settings').replaceChildren(icon('gear'));
function loadReport() {
  const nav = performance.getEntriesByType('navigation')[0];
  const files = performance.getEntriesByType('resource');
  const ready = performance.getEntriesByName('cozy-ready-mark')[0]?.startTime;
  const slow = [...files].sort((a, b) => b.duration - a.duration).slice(0, 6);
  const mark = name => Math.round(performance.getEntriesByName(name).at(-1)?.startTime ?? -1);
  return [
    `origin ${location.protocol}//${location.host}`,
    `html ${Math.round(nav?.responseEnd ?? -1)}ms · dom ${Math.round(nav?.domContentLoadedEventEnd ?? -1)}ms · ready ${Math.round(ready ?? -1)}ms`,
    `files ${files.length} · ${Math.round(files.reduce((n, f) => n + (f.transferSize || 0), 0) / 1024)}KB over network`,
    ...slow.map(f => `${Math.round(f.duration)}ms ${f.name.split('/').slice(-2).join('/').slice(0, 48)}`),
    `round tap→pictures ${mark('round-pictures') - mark('round-tap')}ms · →frame ${mark('round-frame') - mark('round-tap')}ms`,
    `${navigator.userAgent.slice(0, 120)}`,
  ].join('\n');
}
function openSettings() {
  dialog(t('settings'), t(IN_APP_SHELL ? 'localDevice' : 'local'));
  modal.dataset.kind = 'settings';
  const box = byId('modal-content'),
    language = el('select');
  language.setAttribute('aria-label', t('language'));
  for (const [value, name] of languageOptions) {
    const option = el('option', '', name);
    option.value = value;
    language.append(option);
  }
  language.value = locale;
  language.onchange = () => changeLocale(language.value);
  const label = el('label', 'setting-row', t('language'));
  label.append(language);
  box.append(label);
  for (const [key, title, inverted] of [
      ['sorting-music', 'music', false],
      ['sorting-sound', 'sound', false],
      ['sorting-haptics', 'haptics', false],
      ['sorting-flash', 'reduceFlash', true],
      ['sorting-motion', 'reduceMotion', true]
    ]) {
    const row = el('label', 'setting-row', t(title)),
      input = el('input');
    input.type = 'checkbox';
    input.checked = inverted ? saveStore.getItem(key) === 'off' : key==='sorting-haptics' ? saveStore.getItem(key)==='on' : saveStore.getItem(key) !== 'off';
    input.onchange = () => {
      saveStore.setItem(key, (inverted ? !input.checked : input.checked) ? 'on' : 'off');
      if(key==='sorting-music')updateMusic();
      document.documentElement.dataset.motion = saveStore.getItem('sorting-motion') ?? 'on';
      document.documentElement.dataset.flash = saveStore.getItem('sorting-flash') ?? 'on';
      if (!motionAllowed()) cleanupFeedback();
      if (view === 'home') home();
    };
    row.append(input);
    box.append(row);
  }
  box.append(el('p', 'settings-note', t(game.inspect().player.attempt && !String(game.inspect().roundEdition).startsWith('neighborhood-') ? 'classicEntry' : 'entry')), el('p', 'settings-note', t('intro')));
  if (game.inspect().player.frontier >= 2) box.append(button(t('dailyTitle'), openDaily, 'secondary'));
  if (native.available()) {
    const row = el('div', 'row');
    row.append(button(t('rateApp'), () => { native.openStorePage().catch(() => {}); }, 'secondary'), button(t('share'), () => { native.share(t('shareText', { n: game.inspect().player.frontier })).catch(() => {}); }, 'secondary'));
    box.append(row);
  }
  // The level sandbox (unlimited test tools) is a web preview aid only; app builds do not ship lab.html (C-17).
  if (window.COZY_VERSION) {
    const version = el('p', 'settings-note settings-version', `${t('versionLabel')} ${window.COZY_VERSION}`);
    let taps = 0;
    // Five taps show where loading time goes (for phone screenshots during TapTap self-tests).
    version.onclick = () => { if (++taps === 5) version.after(el('pre', 'settings-note load-report', loadReport())); };
    box.append(version);
  }
  if (!IN_APP_SHELL && platform.kind !== 'taptap') box.append(button(t('lab'), () => task(async () => {
    await game.save();
    location.href = './lab.html';
  })));
}
byId('settings').onclick = openSettings;
if (IN_APP_SHELL || platform.kind === 'taptap') byId('lab-link').hidden = true;
byId('lab-link').onclick = event => {
  if (uiBusy) {
    event.preventDefault();
    return;
  }
  event.preventDefault();
  task(async () => {
    await game.save();
    window.location.href = './lab.html';
  });
};
let previous = performance.now(),
  lastSecond = -1,
  sinceSave = 0,
  sinceHeader = 0;

let frameErrorShown = false,
  frameErrors = 0,
  failedInARow = 0,
  frameHalted = false,
  frameHandle = 0;
const HALT_AFTER = 30; // about half a second of failing frames in a row
// Schedule the loop at most once, however many times boot or a caller asks.
function scheduleFrame() {
  if (!frameHandle) frameHandle = requestAnimationFrame(frame);
}
// A failing frame must not stop the loop: log it, tell the player once, keep running.
// If frames keep failing, stop the round clock, save, and offer a reload (C-13, Codex review of C-08).
function frame(at) {
  frameHandle = 0;
  try {
    if (frameHalted) return;
    const elapsed = Math.max(0, Math.min(.25, (at - previous) / 1000));
    previous = at;
    if (game && view === 'game' && !modal.open && !uiBusy && !document.hidden && byId('play-board')?.dataset.graphics !== 'lost' && game.round?.inspect().phase === 'live') {
      const signals = game.advance(elapsed);
      if (signals.length) {
        showSignals(signals);
        board?.draw();
      }
      const second = Math.floor(game.round.inspect().seconds);
      if (second !== lastSecond && byId('play-time')) {
        byId('play-time').textContent = clockText(second);
        lastSecond = second;
      }
      sinceSave += elapsed;
      if (sinceSave >= 5) {
        sinceSave = 0;
        task(() => game.save());
      }
    }
    sinceHeader += elapsed;
    if (game && sinceHeader >= 1 && !uiBusy) {
      sinceHeader = 0;
      const power = game.powerStatus();
      meter('power', 'heart', `${power.amount}/${power.capacity}`, t('energy', {
        n: power.amount,
        max: power.capacity
      }));
      const note = byId('energy-note');
      if (note) note.textContent = `${t('entry')} · ${power.refillIn === null ? t('full') : t('refill', { time: clockText(power.refillIn) })}`;
    }
    failedInARow = 0;
  } catch (error) {
    // Log the first few only, so a repeating failure does not flood the console every frame.
    if (++frameErrors <= 5) console.error('Frame error', error);
    if (!frameErrorShown) {
      frameErrorShown = true;
      toast(t('frameError'));
    }
    if (++failedInARow >= HALT_AFTER) {
      frameHalted = true;
      try {
        game?.save()?.catch?.(() => {});
      } catch {}
      try {
        dialog(t('frameHaltedTitle'), t('frameHalted'), [[t('reload'), () => location.reload(), 'primary']]);
      } catch {}
    }
  } finally {
    if (!frameHalted) scheduleFrame();
  }
}
document.addEventListener('visibilitychange', () => {
  document.documentElement.dataset.visibility=document.hidden?'hidden':'visible';
  if (document.hidden && game && !uiBusy) task(() => game.save());
  previous = performance.now();
});
window.addEventListener('pagehide', () => {
  // Synchronous final checkpoint; never overwrite a newer save from another tab.
  if (game && !game.busy && saveStore.getItem(SAVE_KEY) === cachedRaw) {
    try {
      const raw = JSON.stringify(game.inspect());
      saveStore.setItem(SAVE_KEY, raw);
      cachedRaw = raw;
    } catch {
      /* Keep the last durable checkpoint. */ }
  }
});
try {
  document.documentElement.dataset.motion = saveStore.getItem('sorting-motion') ?? 'on';
  document.documentElement.dataset.flash = saveStore.getItem('sorting-flash') ?? 'on';
  document.documentElement.dataset.visibility=document.hidden?'hidden':'visible';
  const boot = record => new Playthrough({
    record,
    // Daily and weekly events follow the player's own time zone (new saves only).
    zone: Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC',
    loadStage,
    contentEdition: CAMPAIGN_EDITION,
    persist: async snapshot => {
      if (saveStore.getItem(SAVE_KEY) !== cachedRaw) throw new Error('Save changed in another tab. Reload this page.');
      const raw = JSON.stringify(snapshot);
      saveStore.setItem(SAVE_KEY, raw);
      cachedRaw = raw;
    }
  }).initialize();
  const restored = await restoreSavedGame({raw: cachedRaw, key: SAVE_KEY, storage: saveStore, boot});
  game = restored.game;
  const recovered = restored.recovered;
  if (recovered) await game.save();
  document.documentElement.dataset.artEdition='american-v1';

  await renderCurrent();
  if (recovered) toast(t('saveRecovered'));
  scheduleFrame();
  // Asks the shell for prices; the shell also re-sends purchases that were paid but not yet delivered.
  if (native.available()) loadStorefront();
  // TapTap mini-game: preload the first rewarded video once the page is laid out.
  ads?.warm();
  // Ready means everything the first tap needs is in memory: the home screen's pictures decoded, the 3D
  // module parsed, and the round "Play"/"Continue" opens loaded with its pictures decoded. The loading screen
  // stays up meanwhile (bounded so one bad file cannot hold it forever), so Play answers at once afterwards.
  const firstRound = game.inspect().player.attempt?.number ?? Math.min(160, game.inspect().player.frontier);
  await Promise.race([
    Promise.all([
      ...[...document.images].map(image => image.decode?.().catch(() => {})),
      loadScenes().catch(() => {}),
      prepare(firstRound).catch(() => {}),
    ]),
    new Promise(resolve => setTimeout(resolve, 25000)),
  ]);
  performance.mark('cozy-ready-mark');
  window.dispatchEvent(new Event('cozy-ready'));
  // Warm the next round in the background so "Play" answers at once: the 3D module (the slow part to parse on
  // a phone), then the next stage's data and pictures. Started after the home screen has settled, when idle.
  const idle = window.requestIdleCallback ?? (fn => setTimeout(fn, 1));
  setTimeout(() => idle(() => {
    loadScenes().then(() => idle(() => {
      // The round "Continue" resumes, else the next new one.
      const next = game.inspect().player.attempt?.number ?? Math.min(160, game.inspect().player.frontier);
      if (!assets.has(next)) prepare(next).catch(() => {});
    })).catch(() => {});
  }, { timeout: 2000 }), 1500);
} catch (error) {
  // The save is untouched here; offer a reload instead of a dead end.
  content.replaceChildren(el('h1', '', t('loadFailureTitle')), el('p', '', t(loadFailureKey(error))), button(t('reload'), () => location.reload(), 'primary'));
  console.error('Preview initialization failed', error);
  window.dispatchEvent(new ErrorEvent('error', { message: `init: ${error?.stack ?? error?.message ?? error}` }));
}
