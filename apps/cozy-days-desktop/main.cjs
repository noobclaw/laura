const {app, BrowserWindow, shell} = require('electron');
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const root = path.join(__dirname, 'game');
const types = {'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json','.png':'image/png','.webp':'image/webp','.jpg':'image/jpeg','.svg':'image/svg+xml','.wasm':'application/wasm','.mp3':'audio/mpeg','.ogg':'audio/ogg'};
let server;
app.whenReady().then(() => {
  if (process.platform === 'darwin' && app.dock) app.dock.setIcon(path.join(root, 'icon.png'));
  server = http.createServer((req,res) => {
    let pathname;
    try { pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname); } catch { res.writeHead(400).end(); return; }
    const file = path.resolve(root, '.' + (pathname === '/' ? '/index.html' : pathname));
    if (!file.startsWith(root + path.sep)) { res.writeHead(403).end(); return; }
    fs.readFile(file, (error,data) => { if (error) { res.writeHead(404).end(); return; } res.writeHead(200, {'Content-Type':types[path.extname(file)] || 'application/octet-stream','X-Content-Type-Options':'nosniff'}); res.end(data); });
  });
  server.listen(47322,'127.0.0.1',() => {
    const window = new BrowserWindow({width:1000,height:800,minWidth:540,minHeight:600, title:'Cozy Days',webPreferences:{nodeIntegration:false,contextIsolation:true,sandbox:true}});
    window.webContents.setWindowOpenHandler(() => ({action:'deny'}));
    window.webContents.on('will-navigate',(event,url)=>{if (!url.startsWith('http://127.0.0.1:47322/')) event.preventDefault();});
    window.loadURL('http://127.0.0.1:47322/');
  });
});
app.on('window-all-closed',()=>app.quit());
app.on('before-quit',()=>server?.close());
