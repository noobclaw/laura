import {frontier,rotate,distance} from '../core/hex.js'
import {draw,placement} from '../core/engine.js'

// Suggestions never restrict normal placement. Recompute after undo or an alternate drop.
export function lesson(game,enabled){
  if(!enabled||!game?.starter||game.index>=3||game.status!=='playing')return null
  const step=game.index+1
  const original=draw(game,game.index)
  const turn=step===2&&original.every((e,i)=>e===game.active[i])
  const edges=turn?rotate(original):game.active
  const anchor=game.board[game.quests[0]?.id]
  let target,best=-Infinity
  for(const [q,r] of frontier(game.board)){
    const check=placement(game.board,q,r,edges)
    if(!check.valid)continue
    let score=check.points
    if(turn)score+=.01*(score-placement(game.board,q,r,original).points)
    if(step===3&&anchor&&distance(q,r,anchor.q,anchor.r)===1)score+=1000
    if(score>best){best=score;target={q,r}}
  }
  return {step,target,turn}
}

export const hand='<svg id="hand" aria-hidden="true" viewBox="0 0 54 62">'+
  '<path d="M20 7a5 5 0 0 1 10 0v17c0-6 9-6 10 0 5-3 9 0 9 5 4 0 5 4 4 9l-4 13-3 7H21L5 39c-4-6 2-12 7-8l8 8Z" fill="#fff4ce" stroke="#744523" stroke-width="3" stroke-linejoin="round"/>'+
  '<path d="M30 22v8m10-7v9m9-4v7" fill="none" stroke="#ad7244" stroke-width="2.4" stroke-linecap="round"/>'+
  '<rect x="19" y="52" width="30" height="8" rx="3" fill="#eea339" stroke="#744523" stroke-width="2.5"/></svg>'
