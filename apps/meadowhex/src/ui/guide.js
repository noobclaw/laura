import {bestMove} from '../core/engine.js'

// The practice board and paid suggestions use the same evaluator.
export function lesson(game,enabled){
  if(!enabled||!game?.starter||!game.fields||game.index>=3||game.status!=='playing')return null
  const {q,r,turns}=bestMove(game)
  return {step:game.index+1,target:{q,r},turn:game.index===1&&turns>0}
}

export const hand='<svg id="hand" aria-hidden="true" viewBox="0 0 54 62">'+
  '<path d="M20 7a5 5 0 0 1 10 0v17c0-6 9-6 10 0 5-3 9 0 9 5 4 0 5 4 4 9l-4 13-3 7H21L5 39c-4-6 2-12 7-8l8 8Z" fill="#fff4ce" stroke="#744523" stroke-width="3" stroke-linejoin="round"/>'+
  '<path d="M30 22v8m10-7v9m9-4v7" fill="none" stroke="#ad7244" stroke-width="2.4" stroke-linecap="round"/>'+
  '<rect x="19" y="52" width="30" height="8" rx="3" fill="#eea339" stroke="#744523" stroke-width="2.5"/></svg>'
