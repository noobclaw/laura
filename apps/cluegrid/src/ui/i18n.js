import languages from './locales.json'
export {languages}
export function describe(p,a,lang) {
  const t=languages[lang],fmt=t[a.type]
  const params={...a,truth:t[a.truth],role:t[a.role],name:p.cells[a.id]?.name,a:p.cells[a.idA]?.name,b:p.cells[a.idB]?.name}
  return fmt.replace(/\{(\w+)\}/g,(_,k)=>{
    if(params[k]==null)throw Error('Missing '+k)
    return params[k]
  })
}
