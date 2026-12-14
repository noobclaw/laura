export function dateSeed(day){
  if(!/^\d{4}-\d{2}-\d{2}$/.test(day)||!Number.isFinite(Date.parse(day))||
    new Date(day).toISOString().slice(0,10)!==day) throw RangeError('date')
  return Number(day.replaceAll('-',''))
}
export function mulberry32(seed){
  return ()=>{
    let t=seed=(seed+0x6D2B79F5)>>>0
    t=Math.imul(t^t>>>15,t|1)
    t^=t+Math.imul(t^t>>>7,t|61)
    return ((t^t>>>14)>>>0)/4294967296
  }
}
