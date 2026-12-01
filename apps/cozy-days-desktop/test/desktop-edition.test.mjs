// Checks the desktop overlay merged over the mobile game, without needing pnpm or Electron.
import test from 'node:test';
import assert from 'node:assert/strict';
import {cpSync, mkdtempSync, readFileSync, readdirSync} from 'node:fs';
import {tmpdir} from 'node:os';
import path from 'node:path';
import {fileURLToPath, pathToFileURL} from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const desktop = path.resolve(here, '..');
const mobile = path.resolve(desktop, '../cozy-days');
const merged = mkdtempSync(path.join(tmpdir(), 'cozy-desktop-'));
cpSync(path.join(mobile, 'examples'), path.join(merged, 'examples'), {recursive: true});
cpSync(path.join(desktop, 'overlay', 'examples'), path.join(merged, 'examples'), {recursive: true});
const {translator} = await import(pathToFileURL(path.join(merged, 'examples/strings.js')));
const {languageOptions} = await import(pathToFileURL(path.join(merged, 'examples/locales/index.js')));
const {desktopText} = await import(pathToFileURL(path.join(merged, 'examples/desktop-text.js')));
const play = readFileSync(path.join(desktop, 'overlay/examples/play.js'), 'utf8');

const energyOrShop = /energ|体力|體力|エネルギー|에너지|طاقة|shop|boutique|tienda|negozio|loja|ショップ|상점|المتجر|补给站|補給站|商店|balance|saldo|guthaben|stock|残り3|3개 남음|übrig|restant|quedan|rimasti|restam|المتبقي|剩 \{n\}/i;

test('every shipped language has every desktop string', () => {
  const keys = Object.keys(desktopText.en);
  assert.deepEqual(Object.keys(desktopText).sort(), languageOptions.map(([id]) => id).sort());
  for (const [locale, rows] of Object.entries(desktopText)) assert.deepEqual(Object.keys(rows).sort(), [...keys].sort(), locale);
});

test('desktop wording never mentions energy, a shop or a tool balance in any language', () => {
  for (const [locale] of languageOptions) {
    const t = translator(locale);
    for (const key of Object.keys(desktopText.en)) {
      const text = t(key, {n: 3});
      assert.ok(text && text !== key, `${locale}.${key} missing`);
      assert.doesNotMatch(text, energyOrShop, `${locale}.${key}: ${text}`);
    }
  }
});

test('desktop strings used in play.js are covered (no mobile economy text on screen)', () => {
  for (const key of ['retry', 'confirmRestart', 'toolNote', 'sweepConfirm', 'achievementInfo', 'rescueReturn', 'rescueTray'])
    assert.match(play, new RegExp(`'${key}'`), `${key} is no longer shown; drop it from desktop-text.js`);
});

test('no Game Center, leaderboard or events screen is reachable in the desktop UI', () => {
  assert.doesNotMatch(play, /game-center|gameCenter|GameCenter|rankingsScreen|eventsScreen\(\)|view = 'events'|view = 'ranking'/);
  const nav = play.match(/byId\('navigation'\)\.replaceChildren\(\.\.\.\[([^\]]*)\]/);
  assert.ok(nav, 'navigation list not found');
  assert.deepEqual(nav[1].replace(/['\s]/g, '').split(','), ['home', 'album', 'merits']);
  assert.doesNotMatch(play.match(/scene\.append\(([^)]*)\)/)[1], /events|daily/);
});

test('no Game Center or leaderboard key is rendered by any desktop t() call', () => {
  const keys = [...play.matchAll(/\bt\('([A-Za-z0-9]+)'/g)].map(m => m[1]);
  assert.equal(keys.filter(k => /gameCenter|ranking|rank$/i.test(k)).length, 0, keys.join(','));
});
