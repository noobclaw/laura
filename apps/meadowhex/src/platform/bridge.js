import {target,adUnit} from './config.js'
export {target,brand,reviewURL,feedbackURL} from './config.js'
export const cn=target==='taptap_cn'
export const hasRealMoneyShop=()=>!cn
export function capsule(){
  if(!cn)return
  let rect
  try{rect=window.tap?.getMenuButtonBoundingClientRect?.()}catch{}
  const style=document.documentElement.style
  style.setProperty('--capsule-inset-right',(rect?innerWidth-rect.left+10:100)+'px')
  style.setProperty('--capsule-inset-top',(rect?(rect.bottom??rect.top+rect.height)+10:100)+'px')
}
export const storage={
  getItem(k){
    if(cn)try{
      const mirror=window.tap?.getStorageSync(k)
      if(mirror&&JSON.parse(mirror)?.schemaVersion===1)return mirror
    }catch{}
    return localStorage.getItem(k)
  },
  setItem(k,v){
    let ok=false
    if(cn&&window.tap?.setStorageSync)try{window.tap.setStorageSync(k,v);ok=true}catch{}
    try{localStorage.setItem(k,v)}catch(e){if(!ok)throw e}
  }
}
export function send(type,data=''){
  const payload={type,data}
  if(window.webkit?.messageHandlers?.meadow){
    window.webkit.messageHandlers.meadow.postMessage(payload)
  }else if(window.MeadowNative){
    window.MeadowNative.postMessage(JSON.stringify(payload))
  }else return false
  return true
}
export function external(url){
  if(!send('open',url))window.open(url,'_blank','noopener')
}
export async function share(data){
  if(send('share',data))return
  const file=new File([await (await fetch(data)).blob()],'MeadowHex.png',{type:'image/png'})
  if(navigator.canShare?.({files:[file]}))return navigator.share({files:[file]})
  const a=document.createElement('a')
  a.download=file.name;a.href=data;a.click()
}
export const canWatch=()=>!!(cn&&adUnit&&window.tap?.createRewardedVideoAd)
let showing=false
export async function watchRewardedAd(){
  if(!canWatch()||showing)return false
  showing=true
  let ad
  try{
    ad=window.tap.createRewardedVideoAd({adUnitId:adUnit})
    return await new Promise(resolve=>{
      const failed=()=>resolve(false)
      ad.onClose(result=>resolve(result?.isEnded===true))
      ad.onError(failed)
      Promise.resolve(ad.show()).catch(()=>ad.load().then(()=>ad.show())).catch(failed)
    })
  }catch{return false}
  finally{showing=false;ad?.destroy?.()}
}
