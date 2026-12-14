// Desktop shell: opens the game in a single window. No remote content is ever loaded.
const { app, BrowserWindow, Menu, shell, ipcMain } = require('electron');
const path = require('path');

const {pathToFileURL}=require('url');
let createRoomServer,lan;
let scanner,service,beacon,queue=Promise.resolve();
async function stop(){
  beacon?.close();beacon=null;
  if(service)await service.close();
  service=null;
}
function serial(fn){
  const next=queue.then(fn);
  queue=next.catch(()=>{});
  return next;
}
async function host(opts={}){
  await stop();
  service=createRoomServer();
  let port=18769;
  for(;;){
    try{await service.listen(port);break;}
    catch(e){if(e.code!=='EADDRINUSE'||port>=18869)throw e;port++;}
  }
  const ip=lan.lanIP(),url='http://'+ip+':'+port+'/';
  const invite=service.createRoom(opts);
  if(opts.public!==false)beacon=lan.broadcast(()=>{
    const info=service?.summary(invite.code);
    return info&&{...info,port,url};
  });
  return {...invite,ip,port,url,wsUrl:'ws://'+ip+':'+port+'/ws'};
}
function handle(name,fn){
  ipcMain.handle('cats:'+name,(event,opts)=>{
    if(event.senderFrame!==event.sender.mainFrame ||
       event.senderFrame.url!==pathToFileURL(path.join(__dirname,'app','index.html')).href)
      throw Error('Local game window required');
    return fn(event.sender,opts);
  });
}
handle('host',(_,opts)=>serial(()=>host(opts)));
handle('stop',()=>serial(stop));
handle('scan',sender=>{
  if(!scanner)scanner=lan.scan(rooms=>{if(!sender.isDestroyed())sender.send('cats:rooms',rooms);});
  return scanner.refresh();
});
function createWindow() {
  const win = new BrowserWindow({
    width: 1600,
    height: 900,
    minWidth: 960,
    minHeight: 540,
    title: '貓躲狗找 — Cats Hide Dogs Seek',
    backgroundColor: '#141820',
    autoHideMenuBar: true,
    show: false,
    webPreferences: { preload:path.join(__dirname,"preload.js"), contextIsolation: true, nodeIntegration: false, sandbox: true, backgroundThrottling: false }
  });
  win.on('closed',()=>{scanner?.close();scanner=null;serial(stop);});
  Menu.setApplicationMenu(null);
  win.once('ready-to-show', () => win.show());
  win.loadFile(path.join(__dirname, 'app', 'index.html'));

  // F11 or Alt+Enter toggles fullscreen. Ctrl/Cmd+Shift+I opens dev tools for bug reports.
  win.webContents.on('before-input-event', (event, input) => {
    if (input.type !== 'keyDown') return;
    if (input.key === 'F11' || (input.key === 'Enter' && input.alt)) {
      win.setFullScreen(!win.isFullScreen());
      event.preventDefault();
    } else if (input.key.toLowerCase() === 'i' && input.shift && (input.control || input.meta)) {
      win.webContents.toggleDevTools();
      event.preventDefault();
    }
  });

  // Never navigate away from the game; open any external link in the system browser.
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https?:/.test(url)) shell.openExternal(url);
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (event, url) => {
    event.preventDefault();
  });
}

app.whenReady().then(async () => {
  ({createRoomServer}=await import('./app/server/room-server.js'));
  lan=await import('./app/server/lan.js');
  createWindow();
  app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
});
app.on('window-all-closed', () => app.quit());
