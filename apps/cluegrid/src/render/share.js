export function clock(ms){
  const s=Math.floor(ms/1000)
  return [Math.floor(s/60),s%60].map(v=>String(v).padStart(2,'0')).join(':')
}
export function dossier(game,t){
  const canvas=document.createElement('canvas')
  canvas.width=1080;canvas.height=1350
  const c=canvas.getContext('2d')
  c.fillStyle='#f6efe2';c.fillRect(0,0,1080,1350)
  for(let i=0;i<65000;i++){
    c.fillStyle='rgba(141,83,32,.055)'
    c.fillRect(Math.random()*1080,Math.random()*1350,2,2)
  }
  c.strokeStyle='#966931'
  for(const n of [42,56]){c.lineWidth=n===42?6:2;c.strokeRect(n,n,1080-2*n,1350-2*n)}
  c.textAlign='center'
  function line(text,y,font,color='#322316'){
    c.font=font;c.fillStyle=color;c.fillText(text,540,y,900)
  }
  line('ClueGrid',211,'bold 126px Georgia')
  line('—  ✦  —',288,'54px Georgia','#916329')
  if(game){
    line(t.closed.toUpperCase(),400,'bold 76px Georgia','#ac3929')
    const {rows,cols,cells}=game.p
    for(const {row,col,id} of cells){
      c.fillStyle=game.board.marks[id]==='GUILTY'?'#bf4235':'#237654'
      c.beginPath()
      c.roundRect(540+(col-1-cols/2)*131,747+(row-1-rows/2)*108,121,98,12);c.fill()
    }
    line(clock(game.elapsed),1118,'bold 65px Arial')
    line(!game.errors?'✦ '+t.clean+' ✦':t.daily,1225,'italic 58px Georgia','#966931')
  }else{
    line(t.daily,463,'bold 74px Georgia')
    for(let i=0;i<9;i++){
      c.fillStyle=i%2?'#ac3929':'#237654'
      c.beginPath();c.roundRect(339+i%3*140,565+Math.floor(i/3)*140,122,122,16);c.fill()
    }
    line('?',813,'bold 110px Georgia','#fff3da')
    line(t.solve,1160,'bold 72px Georgia')
  }
  return canvas.toDataURL('image/png')
}
