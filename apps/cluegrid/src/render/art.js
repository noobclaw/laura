const paths={
  back:'M20 6L10 16l10 10',undo:'M12 6L4 13l8 7M5 13h13c12 0 12 14 2 14h-7',
  redo:'M20 6l8 7-8 7m7-7H14C2 13 2 27 12 27h7',
  settings:'M13 3h6l1 4 3 1 4-1 3 5-3 3v3l3 3-3 5-4-1-3 1-1 4h-6l-1-4-3-1-4 1-3-5 3-3v-3l-3-3 3-5 4 1 3-1ZM21 16a5 5 0 1 0-10 0 5 5 0 1 0 10 0',
  archive:'M3 16l5-12h16l5 12v11H3ZM3 16h8l2 4h6l2-4h8M10 8h12M9 12h14M4 24h24',
  calendar:'M4 7h24v21H4ZM4 13h24M10 4v6m12-6v6M9 17h1m5 0h1m5 0h1M9 22h1m5 0h1m5 0h1',
  shop:'M2 27h28l-2-4H4ZM5 21C5 4 27 4 27 21ZM14 6a2 2 0 1 1 4 0v2h-4ZM9 17q1-5 6-5',
  pencil:'M4 28l2-8L23 3l6 6-17 17ZM6 20l6 6m8-20 6 6M9 23 23 9',
  hint:'M11 22c0-4-5-5-5-11a10 10 0 0 1 20 0c0 6-5 7-5 11Zm1 4h8m-6 3h4m-2-7v-8l-3-3m3 3 3-3',
  check:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0ZM19 19l3-1 8 9-3 3-9-9ZM8 12l3 3 5-6',
  reveal:'M15 3q1 12 12 13-11 1-12 13Q14 17 3 16 14 15 15 3ZM26 2v8m-4-4h8M5 23v6m-3-3h6',
  shield:'M16 2Q11 6 4 6q0 19 12 24Q28 25 28 6 21 6 16 2ZM10 15l4 5 8-9',
  share:'M10 12H5v17h22V12h-5M16 20V3l-6 6m6-6 6 6',
  close:'M7 7l18 18M7 25 25 7',time:'M27 18a11 11 0 1 1-22 0 11 11 0 1 1 22 0ZM13 3h6m-3 0v4m0 5v6l4 2'
}
export function icon(k){
  return '<svg aria-hidden="true" viewBox="0 0 32 32" class="icon '+k+'"><path stroke="currentColor" stroke-width="1.85" stroke-linejoin="round" stroke-linecap="round" fill="'+(['archive','shop','calendar','hint','pencil','reveal'].includes(k)?'#e3be81':'none')+'" d="'+paths[k]+'"/></svg>'
}
export const wax='<span class="wax"><i>✦</i></span>'
export const desk=`<svg class="desk" viewBox="0 0 400 700" preserveAspectRatio="none" aria-hidden="true">
<defs>
<radialGradient id="pin" cx=".33" cy=".2"><stop stop-color="#ffb39b"/><stop offset=".42" stop-color="#be4b39"/><stop offset="1" stop-color="#601f18"/></radialGradient>
<linearGradient id="metal" x2="1" y2=".7"><stop stop-color="#71411f"/><stop offset=".3" stop-color="#ffe3a3"/><stop offset=".6" stop-color="#b58749"/><stop offset=".9" stop-color="#f0cd87"/><stop offset="1" stop-color="#6c4122"/></linearGradient>
<symbol id="note" viewBox="0 0 104 136">
<rect x="1" y="1" width="102" height="134" fill="#efddba"/><path d="M12 18h48M12 30h80M12 35h80M12 40h65M12 45h70M12 55h55M12 60h75M12 65h70M12 70h75" opacity=".65"/>
<rect x="12" y="80" width="80" height="40" fill="#897c5c" opacity=".35"/></symbol>
<g id="tack" stroke="#602c21"><circle r="8" fill="#9c392a"/><circle r="7" cy="-5" cx="-2" fill="url(#pin)"/></g>
</defs>
<g stroke="#8d6946" stroke-width=".8"><use href="#note" width="104" height="136" transform="translate(-60 86) rotate(26)"/><use href="#note" width="104" height="136" transform="translate(359 90) rotate(-23)"/>
<use href="#note" width="104" height="136" transform="translate(49 619) rotate(15)"/><use href="#note" width="104" height="136" transform="translate(-30 648) rotate(-17)"/><use href="#note" width="104" height="136" transform="translate(277 677) rotate(-12)"/></g>
<g fill="none" stroke="#9f3a2d" opacity=".82" stroke-width="3"><path d="M-5 14L42 66 186 -5M-8 87L42 66 -8 159M414 4L355 60 211 -6M410 86L355 60 415 164M-4 520L29 622 -8 640M410 501L357 638 391 718M412 652L357 638 209 704"/></g>
<use href="#tack" x="42" y="66"/><use href="#tack" x="355" y="60"/><use href="#tack" x="357" y="638"/>
<g transform="translate(281 637) rotate(44)" stroke="#593b20"><rect x="-7" y="36" width="14" height="103" rx="7" fill="#815137"/><rect x="-8" y="33" width="16" height="21" rx="4" fill="url(#metal)"/><circle r="39" fill="url(#metal)"/><circle r="33" fill="#ced9ce" fill-opacity=".78" stroke-width="2"/><path d="M-26 4Q-26-23 4-26" stroke="white" opacity=".72" stroke-width="5" fill="none"/></g></svg>`
// The bust is drawn in layers so uniforms, hair, glasses and hats can vary independently.
const headgear={
  chef:'<path fill="#fff7dd" d="M19 31l-1-9C6 19 10 5 22 8Q27 1 36 6Q44 1 50 8C64 6 66 19 55 22l-1 9Q36 25 19 31Z"/><path fill="none" d="M19 25Q36 19 55 25M26 23l-2-8m13 7V11m10 12 2-7"/>',
  baker:'<path fill="#e9cc99" d="M15 31C6 25 10 14 19 14Q36 1 52 12Q63 16 59 25L55 31Z"/><path fill="#fcf3d9" d="M16 26q22-9 41-2l-1 8q-19-7-39 0Z"/><path fill="none" d="M19 14l4 9m26-11-3 10"/>',
  pilot:'<path fill="#344553" d="M17 28L9 18Q36-2 63 18l-8 11Z"/><path fill="#242225" d="M15 26Q35 19 57 26Q49 36 15 29Z"/><path fill="#efc267" d="M23 16l10 1 3-4 3 4 10-1-8 5H31Z"/>',
  guard:'<path fill="#5f6b57" d="M13 28L9 21Q35-1 62 19l-5 10Z"/><path fill="#403731" d="M14 26q22-9 43 0l-1 3Q36 36 14 26Z"/><path fill="#d9a953" d="M31 15l5-3 5 3-2 6-3 2-4-2Z"/>',
  doctor:'<path fill="#e7dbc4" d="M16 28q19-8 40 0v4q-19-7-40 0Z"/><circle cx="44" cy="24" r="9" fill="#afbdba"/><circle cx="44" cy="24" r="3"/><path d="M39 22l4-3" stroke="white"/>',
  artist:'<path fill="#953b31" d="M16 29C3 26 7 12 31 10L30 6l4-1 2 4C59 6 67 19 55 27Q36 21 16 29Z"/><path d="M15 27q24-10 41-3v5q-19-5-40 2Z" fill="#562f28"/>',
  botanist:'<path fill="#d8b573" d="M17 24Q20 2 35 10Q52 4 55 24C82 29 68 35 55 33Q36 28 16 34C-4 34 1 27 17 24Z"/><path fill="#596c48" d="M17 21q19 5 38-1v6q-18 5-38 0ZM52 22q-2-11 10-10-1 9-10 10Z"/>',
  tailor:'<path fill="#a87e53" d="M16 25L22 9Q23 6 35 10Q50 4 51 11L56 25Q78 31 58 33Q32 28 13 33Q-4 30 16 25Z"/><path fill="#583b32" d="M18 19q16 5 36 0l2 7q-19 5-40 0Z"/>'
}
export function portrait(c) {
  const n='Alma Otto Iris Theo Vera Hugo Leon June Rosa Ezra Nora Arlo Ruth Max Ella Luca Ada Remy Cleo Finn'.split(' ').indexOf(c.name)
  const long=[0,2,4,7,8,10,12,14,16,18].includes(n)
  const skin=['#f4c69b','#ca8960','#865039','#eab385','#af704b','#ffe0b5'][n%6]
  const hair=['#432d24','#312625','#8c4630','#65503f','#342221','#c4ad89','#352d29'][n%7]
  const suit=({doctor:'#edebd9',pilot:'#415567',chef:'#f5e8ca',guard:'#586753',baker:'#dcc393',botanist:'#78815d',artist:'#a54c3d',tailor:'#695344'})[c.role]
  const glasses=n%4===1||n===10
  const eye=side=>`<g transform="translate(${side?72:0} 0) scale(${side?-1:1} 1)">
    <path fill="${hair}" d="M22 37q5-${n%3+3} 10 -1l-1 1q-4-1-9 1Z"/>
    <path d="M23 41q4-4 9 0-5 3-9 0" fill="#fff8e5" stroke-width=".7"/>
    <ellipse cx="27.7" cy="40.7" rx="1.85" ry="2.35" fill="#30241c" stroke="none"/><circle cx="27" cy="40" r=".58" fill="white" stroke="none"/>
    <path d="M24 44q3 1 6 0" fill="none" opacity=".42" stroke-width=".65"/>
    <ellipse cx="25" cy="47" rx="4" ry="2.3" fill="#c44e35" opacity=".23" stroke="none"/>
    ${glasses||(!side&&n===6)?'<circle cx="27" cy="41" r="7" fill="#fff" fill-opacity=".12" stroke-width="1.6"/>':''}</g>`
  return `<svg class="portrait" viewBox="0 0 72 86" preserveAspectRatio="xMidYMax meet" aria-hidden="true">
  <g stroke="#3d2a21" stroke-linejoin="round" stroke-linecap="round" stroke-width="1.15">
  <path fill="${hair}" d="${long?'M17 28Q10 31 14 43Q4 51 13 57Q8 67 25 70H49Q63 67 58 59Q68 51 58 41Q65 29 53 24Z':'M17 44Q9 12 35 13Q62 10 55 46Z'}"/>
  <path fill="${suit}" d="M1 87Q0 71 13 69L30 62H42L59 69Q71 71 71 87Z"/>
  <path fill="${skin}" d="M29 55l-1 10 8 9 8-9-1-10Z"/>
  <path fill="#5c2b1b" opacity=".28" stroke="none" d="M29 56v9l14-2v-6Z"/>
  <path fill="#fff1d5" d="M28 62l8 10 8-10 7 6-14 19-16-19Z"/>
  <path fill="${suit}" d="M26 63l8 24-15-12 5-2-7-3Zm20 0-8 24 15-12-5-2 7-3Z"/>
  <path fill="${long?'#a44532':'#593127'}" d="${long||c.role==='chef'?'M36 72l-9-3v9l9-4 9 4v-9Z':'M32 71h8l-2 5 2 10h-8l2-10Z'}"/>
  <path fill="none" d="M10 80l1 6m50-6-1 6" opacity=".6"/>
  <path fill="${skin}" d="M19 43C11 34 13 51 21 50M53 43C61 34 59 51 51 50"/>
  <path fill="${skin}" d="M18 32Q17 17 36 16Q56 17 54 32L52 49Q51 56 ${long?'39 62Q36 64 33 62':'43 61Q36 65 29 61'}Q20 56 20 49Z"/>
  <path fill="#81391e" opacity=".13" stroke="none" d="M19 30l3 20 8 10-5-10-2-15 28-5ZM37 42l-4 6 5 1"/>
  <path fill="${hair}" d="${long?'M18 42Q12 27 19 19Q39 10 54 23Q58 32 53 42Q52 33 42 28Q32 36 23 32Z':'M18 42Q10 22 25 18Q59 8 54 41L50 30Q28 29 22 32Z'}"/>
  ${eye(false)}${eye(true)}
  ${glasses?'<path d="M34 40q2-2 4 0" fill="none"/>':''}
  <path d="M36 42l-2 6 4 1" fill="none" stroke-width=".85"/>
  <path fill="${long?'#a7392b':'none'}" d="M30 53q5 ${n%3} 12 0q-6 ${long?5:n%4} -12 0Z"/>
  ${!long&&n%3!==0?`<path fill="${hair}" d="M36 51q-4-3-12 4 5 2 12-1 7 3 12 1-8-7-12-4Z"/>`:''}
  ${headgear[c.role]}</g></svg>`
}
