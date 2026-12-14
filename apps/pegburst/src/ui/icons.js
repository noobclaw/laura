const paths={
  daily:'M6 10H10V5H14V10H26V5H30V10H34V35H6ZM9 16V32H31V16ZM20 17L22 22L28 22L23 26L25 31L20 28L15 31L17 26L12 22L18 22Z',
  shop:'M1 6H8L10 10H15L21 4L28 7L30 10H37L31 24H14L15 27H31V30H12L5 9H1ZM13 34A3 3 0 1 0 19 34A3 3 0 1 0 13 34M25 34A3 3 0 1 0 31 34A3 3 0 1 0 25 34',
  codex:'M10 4H33V30H11Q7 32 11 34H33V37H10Q5 36 5 31V10Q5 4 10 4M12 12V21Q17 20 20 24Q23 20 28 21V12Q23 10 20 14Q17 10 12 12',
  share:'M5 17H13V21H9V34H31V21H27V17H35V38H5ZM18 26V10L12 16L9 13L20 2L31 13L28 16L22 10V26Z'
}
paths.settings=Array.from({length:40},(_,i)=>{
  const a=i*Math.PI/20,r=i%4<2?19:15
  return (i?'L':'M')+(20+r*Math.cos(a))+' '+(20+r*Math.sin(a))
}).join('')+'Z M13 20A7 7 0 1 0 27 20A7 7 0 1 0 13 20'
export function icon(id){
  return '<svg aria-hidden="true" viewBox="0 0 40 40"><defs><linearGradient id="g'+id+'" x2="0" y2="1"><stop stop-color="#fff0b5"/><stop offset=".62" stop-color="#e0ad64"/><stop offset="1" stop-color="#a67436"/></linearGradient></defs><path fill-rule="evenodd" fill="url(#g'+id+')" stroke="#ffd991" stroke-width=".45" d="'+paths[id]+'"/></svg>'
}
