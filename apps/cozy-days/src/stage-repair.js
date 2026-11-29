import selected from '../data/repair-stages.json' with { type: 'json' };
export const REPAIRED_STAGES = Object.freeze([...selected]);
// Versioned content only: keep all placements and requests, change stacking order.
// Earlier requests sit above later requests; unrelated surplus stays underneath.
export function repairStage(payload, number) {
  if (!REPAIRED_STAGES.includes(number)) return payload;
  const pool = new Map();
  payload.stage.specimens.forEach((token,id)=>{
    if(!pool.has(token.group))pool.set(token.group,[]);
    pool.get(token.group).push(id);
  });
  const rank = new Map();
  payload.stage.shipments.forEach((request, wave)=>{
    const ids=pool.get(request.group)??[];
    if(ids.length<request.quantity)throw new RangeError(`Stage ${number}: insufficient category ${request.group}`);
    for(let i=0;i<request.quantity;i++)rank.set(ids.pop(),wave);
  });
  const permutation=payload.stage.specimens.map((_,id)=>id).sort((a,b)=>(rank.get(b)??payload.stage.shipments.length)-(rank.get(a)??payload.stage.shipments.length)||a-b);
  return {...payload,stage:{...payload.stage,specimens:permutation.map(id=>structuredClone(payload.stage.specimens[id]))}};
}
