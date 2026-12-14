'use strict';
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('CATS_DESKTOP',{
  defaultServerUrl:'wss://256btc.com/ws',
  readLocalMap:id=>ipcRenderer.invoke('cats:readLocalMap',{id}),
  hasMapCache:(id,sha256)=>ipcRenderer.invoke('cats:hasMapCache',{id,sha256}),
  readMapCache:(id,sha256)=>ipcRenderer.invoke('cats:readMapCache',{id,sha256}),
  writeMapCache:(id,sha256,text)=>ipcRenderer.invoke('cats:writeMapCache',{id,sha256,text}),
  startLanHost:opts=>ipcRenderer.invoke('cats:host',opts),
  stopLanHost:()=>ipcRenderer.invoke('cats:stop'),
  scanLanRooms:()=>ipcRenderer.invoke('cats:scan'),
  onLanRooms(cb){
    const listener=(_,rooms)=>cb(rooms);
    ipcRenderer.on('cats:rooms',listener);
    return ()=>ipcRenderer.removeListener('cats:rooms',listener);
  }
});
