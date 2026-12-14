'use strict';
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('CATS_DESKTOP',{
  defaultServerUrl:'wss://256btc.com/ws',
  startLanHost:opts=>ipcRenderer.invoke('cats:host',opts),
  stopLanHost:()=>ipcRenderer.invoke('cats:stop'),
  scanLanRooms:()=>ipcRenderer.invoke('cats:scan'),
  onLanRooms(cb){
    const listener=(_,rooms)=>cb(rooms);
    ipcRenderer.on('cats:rooms',listener);
    return ()=>ipcRenderer.removeListener('cats:rooms',listener);
  }
});
