import {products,KEY} from '../core/save.js'
export const {id,adUnit,listing}=window.platform
export const cn=id==='taptap_cn',tap=window.tap
export const storage={
  getItem(k){
    try{return localStorage.getItem(k)??(cn?tap?.getStorageSync(k):null)}
    catch{return cn?tap?.getStorageSync(k):null}
  },
  setItem(k,v){
    let saved=false
    try{localStorage.setItem(k,v);saved=true}catch{}
    if(cn&&tap?.setStorageSync){tap.setStorageSync(k,v);saved=true}
    if(!saved)throw Error(KEY)
  }
}
function capsule(){
  const r=tap?.getMenuButtonBoundingClientRect?.()
  document.body.style.setProperty('--capsule',Math.max(0,Math.ceil((r?.bottom||44)+6-innerHeight*.018))+'px')
}
if(cn){capsule();window.addEventListener('resize',capsule)}
export function send(action,data={}){
  const msg={action,...data}
  if(window.webkit?.messageHandlers?.arcade)window.webkit.messageHandlers.arcade.postMessage(msg)
  else if(window.Arcade)window.Arcade.postMessage(JSON.stringify(msg))
  else return false
  return true
}
export const prices=()=>send('products',{products})
export function external(url){
  if(!send('external',{url}))window.open(url,'_blank','noopener')
}
export function rate(){
  external(listing||({
    ios:'https://apps.apple.com/us/search?term=PegBurst',
    android:'https://play.google.com/store/apps/details?id=com.laura.pegburst',
    taptap_io:'https://www.taptap.io/search/PegBurst',
    taptap_cn:'https://www.taptap.cn/search/PegBurst'
  })[id])
}
export function share(canvas){
  const png=canvas.toDataURL('image/png')
  if(send('share',{png}))return
  canvas.toBlob(async blob=>{
    const file=new File([blob],'PegBurst.png',{type:'image/png'})
    if(navigator.canShare?.({files:[file]})){
      try{await navigator.share({files:[file]});return}catch(e){if(e.name==='AbortError')return}
    }
    const a=document.createElement('a')
    a.href=png;a.download=file.name;a.click()
  })
}
export function video(){
  return new Promise(resolve=>{
    if(!cn||!adUnit||!tap?.createRewardedVideoAd)return resolve(false)
    const ad=tap.createRewardedVideoAd({adUnitId:adUnit})
    let done=false
    function finish(result){
      if(done)return
      done=true
      resolve(result?.isEnded===true)
      ad.offClose?.(finish);ad.offError?.(fail);ad.destroy?.()
    }
    const fail=()=>finish(null)
    ad.onClose(finish);ad.onError(fail)
    Promise.resolve(ad.load?.()).then(()=>ad.show()).catch(fail)
  })
}
