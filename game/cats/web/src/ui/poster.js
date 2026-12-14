(function(SG){
  'use strict';
  const {t}=SG.i18n;
  let capture,seed;
  function surface(w,h){
    const cv=document.createElement('canvas');cv.width=w;cv.height=h;return cv;
  }
  function cover(ctx,img,x,y,w,h){
    const scale=Math.max(w/img.width,h/img.height);
    ctx.drawImage(img,(img.width-w/scale)/2,(img.height-h/scale)/2,w/scale,h/scale,x,y,w,h);
  }
  function text(ctx,str,x,y,size,color='#fff',width=450){
    ctx.fillStyle=color;ctx.font='bold '+size+'px '+getComputedStyle(document.body).fontFamily;
    ctx.fillText(String(str),x,y,width);
  }
  function compose(r,title,nameOf){
    const g=SG.game,s=g.state,cv=surface(1280,720),ctx=cv.getContext('2d');
    const orange='#ffc266',mint='#67ead8',sky='#9bd4ff';
    const bg=ctx.createLinearGradient(0,0,1280,720);
    bg.addColorStop(0,'#1b5981');bg.addColorStop(1,'#0c1933');
    ctx.fillStyle=bg;ctx.fillRect(0,0,1280,720);
    ctx.fillStyle=orange;ctx.fillRect(0,0,1280,10);
    text(ctx,'🐾  '+t('title'),38,81,50,orange);
    text(ctx,'CATS  HIDE  •  DOGS  SEEK',410,74,22,sky);
    ctx.fillStyle='#fff';ctx.fillRect(36,114,684,558);
    cover(ctx,capture||document.querySelector('#gl'),46,124,664,461);
    text(ctx,t(SG.room.map)+'  /  '+t(g.settings.mode),62,642,30,'#153252',620);
    text(ctx,title,762,90,57,orange,470);
    const best=score=>s.order.reduce((a,b)=>score(s.players[b])>score(s.players[a])?b:a);
    const hits=p=>p.hits||p.found.length;
    const winners=[['🏆  MVP',s.battle?.mvp||g.fly?.mvp?.id||best(p=>p.score+hits(p)*10)],['👁  '+t('sneakStar'),best(p=>p.team==='cat'?p.score:-1)],['🎯  '+t('hunterStar'),best(p=>p.hunter?hits(p):-1)]];
    winners.forEach(([label,id],i)=>{
      const y=127+i*104;
      ctx.fillStyle='#ffffff10';ctx.fillRect(758,y,480,94);
      text(ctx,label,780,y+33,23,[orange,mint,sky][i]);
      text(ctx,nameOf(id),780,y+74,33,'white',431);
    });
    text(ctx,SG.platform.displayName(),765,499,32,mint,300);
    text(ctx,s.players.you.score+' '+t('points')+'   +'+r.amount*(r.double?2:1)+' '+t('coins'),765,551,25,orange,300);
    const room=g.net;
    if(room){
      const tap=SG.platform.isTapBuild||SG.platform.name==='taptap';
      text(ctx,'# '+room.code,765,tap?613:646,44,'white',284);
      let href;
      if(tap){
        href='https://www.taptap.cn/app/1162490';
        text(ctx,t('tapSearch'),765,661,25,sky,284);
      }else{
        const url=new URL(SG.net.base(room.url));url.search=SG.platform.card().query;
        href=url.href;
      }
      const svg=SG.ui2.qrSVG(href);
      if(svg){
        // Same numeric QR path as the invitation. Four pixels per module.
        const path=new DOMParser().parseFromString(svg,'image/svg+xml').querySelector('path');
        ctx.fillStyle='white';ctx.fillRect(1064,490,180,180);
        ctx.translate(1080,506);ctx.scale(4,4);ctx.fillStyle='black';ctx.fill(new Path2D(path.getAttribute('d')));
      }
    }
    return cv;
  }
  SG.poster={
    frame(canvas,g){
      if(g.mode!=='play'||!g.state)return;
      if(g.state.phase==='prep'){capture=null;seed=null;return;}
      if(g.state.phase!=='reveal'||seed===g.roomSeed)return;
      capture=surface(1280,720);cover(capture.getContext('2d'),canvas,0,0,1280,720);seed=g.roomSeed;
    },
    controls(parent,r,title,nameOf){
      const {h}=SG.ui,row=h('div','party-rewards','',parent);
      const double=h('button','btn cat coin-ic','',row);
      function draw(){
        double.disabled=r.double;
        double.textContent='+'+r.amount*(r.double?2:1)+(r.double?'  2× ✓':'  🎬 '+t('doubleCoins'));
      }
      draw();double.onclick=async()=>{double.disabled=true;await SG.party.double(r);draw();};
      h('button','btn dog','📸 '+t('partyPoster'),row).onclick=()=>{
        const d=SG.ui2.dialog(t('partyPoster'));d.classList.add('poster');
        const cv=compose(r,title,nameOf);
        d.append(cv);
        for(const album of [false,true]){
          const b=h('button','btn '+(album?'save':'dog moment'),album?'💾 '+t('savePoster'):'🔥 '+t('postMoment'),d);
          b.onclick=()=>SG.platform.imageAction(cv,album);
        }
      };
    }
  };
})(window.SG);
