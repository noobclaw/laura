const {app, BrowserWindow, Menu, dialog, screen} = require('electron');
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const {sanitizeWindowState, visibleOn, isFullscreenShortcut, MIN} = require('./window-state.cjs');

const root = path.join(__dirname, 'game');
// The page origin (and so the localStorage save) is tied to this exact host and port. Never change it.
const PORT = 47322;
const ORIGIN = `http://127.0.0.1:${PORT}`;
const types = {'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json','.png':'image/png','.webp':'image/webp','.jpg':'image/jpeg','.svg':'image/svg+xml','.wasm':'application/wasm','.mp3':'audio/mpeg','.ogg':'audio/ogg','.m4a':'audio/mp4','.woff2':'font/woff2'};

// Keep saves in one stable folder ("Cozy Days") whatever the package name is.
const appData = app.getPath('appData');
const userData = path.join(appData, 'Cozy Days');
try {
  // Preview builds used the package name as the folder; carry their saves over once.
  const legacy = path.join(appData, 'cozy-days-windows', 'Local Storage');
  const target = path.join(userData, 'Local Storage');
  if (fs.existsSync(legacy) && !fs.existsSync(target)) fs.cpSync(legacy, target, {recursive: true});
} catch (error) { console.error('Save migration skipped', error); }
app.setPath('userData', userData);

let server, mainWindow;
const stateFile = () => path.join(app.getPath('userData'), 'window-state.json');
function readWindowState() {
  try { return sanitizeWindowState(JSON.parse(fs.readFileSync(stateFile(), 'utf8'))); } catch { return sanitizeWindowState(null); }
}
function writeWindowState(window) {
  try {
    const bounds = window.isFullScreen() || window.isMaximized() ? window.getNormalBounds() : window.getBounds();
    fs.writeFileSync(stateFile(), JSON.stringify({...bounds, fullscreen: window.isFullScreen()}));
  } catch (error) { console.error('Window state not saved', error); }
}

function setMenu() {
  if (process.platform !== 'darwin') { Menu.setApplicationMenu(null); return; }
  // macOS needs an app menu for Quit/Hide and the standard full-screen shortcut; no reload or developer tools.
  Menu.setApplicationMenu(Menu.buildFromTemplate([
    {role: 'appMenu', submenu: [{role: 'about'}, {type: 'separator'}, {role: 'hide'}, {role: 'hideOthers'}, {role: 'unhide'}, {type: 'separator'}, {role: 'quit'}]},
    {role: 'editMenu'},
    {label: 'View', submenu: [{role: 'togglefullscreen'}]},
    {role: 'windowMenu'}
  ]));
}

function startupError(error) {
  const busy = error && error.code === 'EADDRINUSE';
  const zh = app.getLocale().toLowerCase().startsWith('zh');
  const title = zh ? 'Cozy Days 无法启动' : 'Cozy Days could not start';
  const detail = busy
    ? (zh ? `本机端口 ${PORT} 正被其他程序占用。请关闭占用该端口的程序后再启动游戏。你的存档没有受影响。` : `Port ${PORT} on this computer is in use by another program. Close that program and start the game again. Your save is not affected.`)
    : String(error && error.message || error);
  dialog.showErrorBox(title, detail);
  app.exit(1);
}

function createWindow() {
  const state = readWindowState();
  const placed = visibleOn(state, screen.getAllDisplays().map(display => display.workArea));
  mainWindow = new BrowserWindow({
    width: state.width, height: state.height, ...(placed ? {x: state.x, y: state.y} : {}),
    minWidth: MIN.width, minHeight: MIN.height, title: 'Cozy Days', backgroundColor: '#344f43', show: false,
    fullscreenable: true,
    webPreferences: {nodeIntegration: false, contextIsolation: true, sandbox: true, devTools: !app.isPackaged}
  });
  if (state.fullscreen) mainWindow.setFullScreen(true);
  mainWindow.once('ready-to-show', () => mainWindow.show());
  mainWindow.webContents.setWindowOpenHandler(() => ({action: 'deny'}));
  mainWindow.webContents.on('will-navigate', (event, url) => { if (!url.startsWith(`${ORIGIN}/`)) event.preventDefault(); });
  mainWindow.webContents.on('before-input-event', (event, input) => {
    if (!isFullscreenShortcut(input, process.platform)) return;
    event.preventDefault();
    mainWindow.setFullScreen(!mainWindow.isFullScreen());
  });
  mainWindow.on('close', () => writeWindowState(mainWindow));
  mainWindow.loadURL(`${ORIGIN}/`);
}

if (!app.requestSingleInstanceLock()) {
  // A second launch (double-click, Steam "Play" twice) focuses the running game instead of failing on the port.
  app.quit();
} else {
  app.on('second-instance', () => {
    if (!mainWindow) return;
    if (mainWindow.isMinimized()) mainWindow.restore();
    mainWindow.show();
    mainWindow.focus();
  });
  app.whenReady().then(() => {
    setMenu();
    if (process.platform === 'darwin' && app.dock) app.dock.setIcon(path.join(root, 'icon.png'));
    server = http.createServer((req, res) => {
      let pathname;
      try { pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname); } catch { res.writeHead(400).end(); return; }
      const file = path.resolve(root, '.' + (pathname === '/' ? '/index.html' : pathname));
      if (!file.startsWith(root + path.sep)) { res.writeHead(403).end(); return; }
      fs.readFile(file, (error, data) => {
        if (error) { res.writeHead(404).end(); return; }
        res.writeHead(200, {'Content-Type': types[path.extname(file)] || 'application/octet-stream', 'X-Content-Type-Options': 'nosniff'});
        res.end(data);
      });
    });
    server.on('error', startupError);
    server.listen(PORT, '127.0.0.1', createWindow);
  });
  app.on('window-all-closed', () => app.quit());
  app.on('before-quit', () => server?.close());
}
