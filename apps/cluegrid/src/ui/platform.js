export const platform=CONFIG.platform
export const cn=platform==='taptap_cn'
export const store=cn&&window.tap?.setStorageSync?{
  getItem:key=>tap.getStorageSync(key)||null,
  setItem:(key,value)=>tap.setStorageSync(key,value)
}:localStorage
export function safeArea(){
  if(!cn)return
  const rect=window.tap?.getMenuButtonBoundingClientRect?.()
  document.documentElement.style.setProperty('--cap',(rect?.bottom||48)+6+'px')
}
export function send(type,data={}){
  const msg={type,...data}
  if(window.webkit?.messageHandlers?.clue){window.webkit.messageHandlers.clue.postMessage(msg);return true}
  if(window.ClueNative){window.ClueNative.postMessage(JSON.stringify(msg));return true}
  return false
}
export function external(url){
  if(!send('open',{url}))window.open(url,'_blank','noopener')
}
export async function share(png){
  if(send('share',{png}))return
  const file=new File([await (await fetch(png)).blob()],'ClueGrid.png',{type:'image/png'})
  if(navigator.canShare?.({files:[file]})){
    try{await navigator.share({files:[file],title:'ClueGrid'})}catch{}
    return
  }
  const a=document.createElement('a')
  a.href=png;a.download=file.name;a.click()
}
let ad,busy=false
export function video(callback){
  if(busy)return
  if(!cn||!window.tap?.createRewardedVideoAd)return callback(false)
  busy=true
  let finished=false
  const complete=ok=>{
    if(finished)return
    finished=true;busy=false
    ad?.offClose?.(close);ad?.offError?.(error)
    callback(ok)
  }
  const close=r=>complete(r?.isEnded===true),error=()=>complete(false)
  try{
    ad??=tap.createRewardedVideoAd({orientation:'portrait'})
    ad.onClose(close);ad.onError(error)
    Promise.resolve(ad.show()).catch(error)
  }catch{error()}
}
