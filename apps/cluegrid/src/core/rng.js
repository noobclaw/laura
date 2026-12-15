export const utcDay = (ms=Date.now()) => new Date(ms).toISOString().slice(0,10)
export function rng(seed) {
  let n=2166136261
  for(const c of String(seed)) n=Math.imul(n^c.charCodeAt(0),16777619)
  return () => {
    n=(n+0x6D2B79F5)|0
    let a=Math.imul(n^(n>>>15),1|n)
    a^=a+Math.imul(a^(a>>>7),61|a)
    return ((a^(a>>>14))>>>0)/4294967296
  }
}
export function shuffled(items, random) {
  const a=items.slice()
  for(let i=a.length-1;i>0;--i){
    const j=Math.floor(random()*(i+1))
    ;[a[i],a[j]]=[a[j],a[i]]
  }
  return a
}
