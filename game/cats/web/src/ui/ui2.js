/* 貓躲狗找 — menus and HUD pieces that follow the layout logic of the original (functions and placement, not artwork):
   main menu, room setup and advanced rules, options, lobby with the hunter lottery, body picker,
   radial pose wheel (8 / 10 + cancel), right-edge key column, bottom-centre clone slots and context keys. */
(function () {
  'use strict';
  var SG = (window.SG = window.SG || {}), G, bus, ui, E, h, show, root, hud, els = {};
  var T = {
    zh: { create: '建立房間', find: '尋找房間', options: '設定', quit: '結束遊戲', maps: '地圖', mode: '遊戲模式', prep: '繪畫時間（秒）', seek: '搜索時間（秒）', reveal: '對答案時間（秒）', meow: '挑釁時間 (秒)', doubleW:'雙擊 W', runHint:'連按兩次 W 或 ↑，第二下按住快跑，放開停止。', board: '向獵犬顯示遺漏排行榜', on: '開啟', off: '關閉', start: '開始遊戲', back: '返回', filters: '篩選', mono: '單色', horror: '恐怖', mosaic: '像素（馬賽克）', map: '地圖', random: '隨機', soon: '準備中',
      basic: '基本', infection: '感染', double: '雙重', basicD: '獵犬數量固定，被找到的躲藏者出局。<br>時間到還有躲藏者沒被找到，躲藏方獲勝。', infectionD: '被抓到就會變成獵犬。<br>躲到最後即可勝利。', doubleD: '一開始所有人一起躲藏。<br>之後所有人一起找，最先找到所有人的獲勝。',
      custom: '自訂規則', night: '夜晚模式（關燈，獵犬有手電筒）', breedEyes: '犬種有不同的視角高度', paintAids: '塗色輔助：花紋筆', knockNoise: '撞倒東西的聲音會引來獵犬', unlimited: '彈藥不限量', ammo: '彈藥數', dogs: '獵犬數量',
      lottery: '獵犬抽選', stand: '請站在這裡', ready: '人在大廳', body: '身體類型', lobbyTip: '站到墊子上＝報名當獵犬（鬼）。倒數結束時抽選。', users: '玩家管理', friends: '好友列表', audio: '聲音', video: '圖像', general: '一般', faq: '常見問題', master: '主音量', sfx: '音效', amb: '環境音', quality: '畫質', low: '低', high: '高', res: '解析度縮放', shadows: '陰影', post: '後製（泛光、陰影感）', lang: '語言', sens: '滑鼠靈敏度', invert: '反轉 Y 軸', fov: '獵犬視野（FOV）',
      noNet: '連線失敗', quitWeb: '在瀏覽器裡請直接關閉分頁。', nofriends: '好友列表需要連線功能，尚未完成。', k_chat: '聊天', k_taunt: '挑釁', k_pose: '姿勢', k_paint: '繪畫模式', k_lock: '鎖定朝向', k_tags: '切換名牌顯示', k_thru: '切換穿透描繪', k_mic: '麥克風', k_ear: '耳機', k_fire: '開火', k_third: '第三人稱', k_jump: '跳', k_crouch: '蹲', k_run: '跑', climb: '攀爬', free: '切換到自由鏡頭', watch: '看其他玩家', next: '換人', rel: '放開', down: '往下', up: '往上', cancel: '取消', more: '更多姿勢', eyedrop: '按住預覽 · 放開吸色', brush: '筆刷大小', shade: '陰影', camrot: '鏡頭旋轉', zoom: '縮放', skip: '好了／跳過' },
    ja: { create: 'サーバーを立てる', find: 'サーバーを探す', options: '設定', quit: 'ゲーム終了', maps: 'マップ', mode: 'ゲームモード', prep: 'ペイント時間（秒）', seek: '探索時間（秒）', reveal: '答え合わせ時間（秒）', meow: '挑発時間 (秒)', doubleW:'W 2回', runHint:'W または ↑ を2回押し、2回目を押し続けると走ります。', board: '見落としランキングを犬に表示', on: 'オン', off: 'オフ', start: 'ゲーム開始', back: '戻る', filters: 'フィルター', mono: 'モノクロ', horror: 'ホラー', mosaic: 'モザイク', map: 'マップ', random: 'ランダム', soon: '準備中',
      basic: 'ベーシック', infection: '増え鬼', double: 'ダブル', basicD: '犬の数は固定。見つかった猫は脱落。<br>時間切れまで隠れきれば猫チームの勝ち。', infectionD: '捕まると犬になる。<br>最後まで隠れきれば勝ち。', doubleD: '最初は全員で隠れる。<br>その後は全員で探し、最初に全員を見つけた人の勝ち。',
      custom: 'カスタムルール', lottery: '鬼の抽選', stand: 'ここに立ってください', ready: '人がロビーにいます', body: 'ボディタイプ', users: 'ユーザー管理', friends: 'フレンド', audio: 'サウンド', video: 'グラフィック', general: 'ゲーム全般', faq: 'よくある質問', master: 'マスター音量', sfx: '効果音', amb: '環境音', lang: '言語', sens: 'マウス感度', invert: 'Y軸反転', fov: '犬の視野（FOV）', k_chat: 'チャット', k_taunt: '挑発', k_pose: 'ポーズ', k_paint: 'ペイントモード', k_lock: '回転ロック', k_tags: '名札の切り替え', k_thru: '貫通描画の切り替え', climb: 'よじ登る', free: 'フリーカメラに切り替え', rel: '放開', down: '往下', up: '往上', cancel: 'キャンセル' },
    en: { create: 'Create room', find: 'Find room', options: 'Settings', quit: 'Quit', maps: 'Maps', mode: 'Game mode', prep: 'Painting time (s)', seek: 'Search time (s)', reveal: 'Reveal time (s)', meow: 'Taunt interval (s)', doubleW:'Double W', runHint:'Double-tap W or ↑ and hold the second press to run.', board: 'Show overlooked ranking to dogs', on: 'On', off: 'Off', start: 'Start game', back: 'Back', filters: 'Filters', mono: 'Monochrome', horror: 'Horror', mosaic: 'Mosaic', map: 'Map', random: 'Random', soon: 'coming',
      basic: 'Basic', infection: 'Infection', double: 'Double', basicD: 'Fixed number of dogs; a found cat is out.<br>If any cat is still hidden when time runs out, the cats win.', infectionD: 'If you are caught you become a dog.<br>Stay hidden to the end to win.', doubleD: 'Everyone hides together first.<br>Then everyone searches; the first to find all the others wins.',
      custom: 'Custom rules', lottery: 'Dog lottery', stand: 'Stand here', ready: 'in the lobby', body: 'Body type', users: 'Players', friends: 'Friends', audio: 'Audio', video: 'Graphics', general: 'General', faq: 'FAQ', master: 'Master volume', sfx: 'Effects', amb: 'Ambience', lang: 'Language', sens: 'Mouse sensitivity', invert: 'Invert Y', fov: 'Dog field of view', k_chat: 'Chat', k_taunt: 'Taunt', k_pose: 'Pose', k_paint: 'Paint mode', k_lock: 'Rotation lock', k_tags: 'Name tags', k_thru: 'See-through painting', climb: 'Climb', free: 'Free camera', rel: 'Release', down: 'Down', up: 'Up', cancel: 'Cancel' }
  };
  // Keep menu and input labels together across all three locales.
  var labels = {
    mirror:['對稱 M','対称 M','Flip M'],
    'play-reverse':['直接開玩：逆算找貓','逆算チャレンジ','Reverse hunt'],
    rear:['抬頭','背伸び','Rear up'],
    reverse:['逆算挑戰','逆算チャレンジ','Reverse hunt'],
    reverseD:['記住三張通緝照，90 秒內找出藏身的貓咪！','写真を覚えて90秒以内にネコを探せ！','Memorise the portraits. Find the cats in 90 seconds!'],
    wanted:['本局通緝懸賞','指名手配','WANTED'],
    caught:['已抓獲','確保済','CAUGHT'],
    clues:['通緝線索','手がかり','Clues'],
    skipPoster:['移動、開火或空白鍵跳過','移動・発射・スペースでスキップ','Move, fire or press Space to skip'],
    'play-cat':['直接開玩：當貓躲藏','猫で隠れる','Hide as a cat'],
    'play-dog':['直接開玩：當狗抓貓','犬で探す','Hunt as a dog'],
    readyHunt:['躲好了！開找 (Enter)','準備OK！探索開始','Ready! Start Hunt'],
    orbitBlank:['左鍵拖空白＝轉視角','背景を左ドラッグで回転','Left-drag background to orbit'],
    opacity:['不透明度','不透明度','Opacity'],
    stamps:['表情印章','顔スタンプ','Face stamps'],
    eyes:['豆豆眼','まん丸目','Googly eyes'],shock:['驚恐臉','びっくり','Shock'],
    catmouth:['貓貓嘴','猫の口','Whiskers'],shades:['酷墨鏡','サングラス','Shades'],
    blush:['腮紅','ほっぺ','Blush'],question:['大問號','はてな','Question mark'],
    changeQuality: ['重新載入後套用畫質','再読み込み後に画質を適用','Reload to apply quality'],
    fly: ['飛行','飛行','Fly'], backToBody: ['回到身體','体に戻る','Return to body'],
    lobbyOn: ['已站上墊子 · 按 F 為獵犬塗鴉','このラウンドは犬（鬼）です','You are a dog this round'],
    house:['捉迷藏玩具洋館','かくれんぼおもちゃ館','Toy Mansion'],
    market:['熱鬧奇幻市集','にぎやかな幻想市場','Fantasy Market'],
    street:['潮玩步行商業街','ポップな歩行者天国','Pop Street'],
    menu:['選單','メニュー','Menu'],pause:['暫停選單','一時停止','Paused'],
    instant:['立即開始','今すぐ開始','Start now'],
    resume:['繼續遊戲','再開','Resume'],quick:['快速設定','クイック設定','Quick settings'],
    controls:['操作說明','操作方法','Controls'],toLobby:['返回房間大廳','ロビーへ','Return to lobby'],
    leaveRoom:['離開房間 · 返回主選單','退室してタイトルへ','Leave room · Main menu'],
    bringAll:['帶全員回大廳','全員でロビーへ','Bring everyone back'],
    live:['線上對局仍在進行','オンライン対戦は進行中です','Online play continues'],
    along:['沿牆移動','壁を移動','Move along wall'],
    team:['隊伍戰','チーム戦','Team Battle'],
    teamD:['兩局換邊，累計眼皮底下分。每人存活 +300，抓獲 +500。','攻守交代。生存 +300、発見 +500。','Switch sides after round one. Earn missed points, +300 per survivor and +500 per catch.'],
    boardEvery: ['排行更新間隔（秒）','ランキング更新間隔（秒）','Ranking interval (s)'], limit: ['彈數限制','弾数制限','Limit ammo'], filterHint: ['只改變獵犬的視野，讓搜索更有挑戰性。','犬の視界だけを変えて、難易度を上げます。','These effects make it harder for dogs to spot cats.'],
    levels: [['關閉','弱','中','強'],['オフ','弱','中','強'],['Off','Low','Medium','High']],
    music: ['音樂','音楽','Music'], searchMusic: ['搜索時播放音樂（可能蓋過腳步聲）','探索中も音楽を流す（足音が聞きづらくなります）','Play music during search (may mask footsteps)'],
    fps: ['幀率上限','フレームレート上限','Frame rate limit'], fpsOn: ['顯示 FPS（F3）','FPS 表示（F3）','Show FPS (F3)'], uncapped: ['不限','無制限','Unlimited'],
    empty: ['建立房間後，這裡會列出所有玩家。','ルームを作成するとプレイヤーが表示されます。','Create a room to see the player list.'],
    localeNote: ['選單與部分操作提示支援三種語言，其餘文字為繁體中文。','メニューと一部の操作説明以外は繁体字中国語です。','Menus and some controls are translated. Other text is in Traditional Chinese.'],
    spawn:['回出生點','初期位置に戻る','Back to spawn'],
    arrived:['已回到出生點！','初期位置に戻りました！','Back at spawn!'],
    cloneRule:['分身能擋一槍，只有打中本體才會被抓。','分身は一発だけ防ぎます。本体に当たると捕まります。','A clone takes one shot. Only hitting the real cat counts as a catch.'],
    popped:['💥 打爆了假分身！快找附近的本體！','💥 分身を撃破！近くの本体を探そう！','💥 Clone popped! Look nearby for the real cat!'],
    saved:['🎭 分身替你擋了一槍！','🎭 分身が一発防いだ！','🎭 Your clone took the shot!'],
    taunting:['挑釁口哨','挑発の口笛','Taunt'],forcedCall:['強制口哨','強制の口笛','Forced whistle'],
    above:['高處','上方','Above'],
    bearings:[['前方','右前方','右側','右後方','後方','左後方','左側','左前方'],
      ['前','右前','右','右後ろ','後ろ','左後ろ','左','左前'],
      ['Ahead','Front right','Right','Back right','Behind','Back left','Left','Front left']],
    foldKeys:['收合鍵位','キーを隠す','Hide keys'], expandKeys:['展開鍵位','キーを表示','Show keys'],
    clones:['分身','分身','Clones'], poseTip:['滾輪調幅度 · 左鍵拖曳微調朝向','ホイールで調整・ドラッグで回転','Scroll to adjust · Drag to turn'],
    flip: ['點擊換頁','クリックで切替','Click to turn page'], ears: ['耳朵','耳','Ears'], flat: ['貼平','伏せる','Flat'], upright: ['立起','立てる','Up'],
    kickOff:['跳開','壁ジャンプ','Jump off'], climbWall:['爬牆','壁登り','Climb'],
    space: ['空白','スペース','Space'], right: ['右鍵','右クリック','RMB'], left: ['左鍵','左クリック','LMB'], dragR: ['右鍵拖','右ドラッグ','Drag RMB'], dragM: ['中鍵拖','中ドラッグ','Drag MMB'], wheel: ['滾輪','ホイール','Wheel'], twice: ['雙擊','ダブルクリック','Double-click'],
    area: ['填滿這一塊','塗りつぶす','Fill area'], bare: ['顯示沒塗到的','塗り残し','Unpainted'], jumpWall: ['跳 / 貼牆','ジャンプ／壁に付く','Jump / cling'], turn: ['原地轉身','その場で回る','Turn in place'], host: ['房主設定','ルーム設定','Room settings']
  };
  Object.keys(labels).forEach(function (k) { ['zh','ja','en'].forEach(function (lang,i) { T[lang][k] = labels[k][i]; }); });
  Object.assign(T.en, {
    lobbyTip:'Stand on the mat to play as a dog.', night:'Night mode', breedEyes:'Breed-specific eye height', paintAids:'Pattern brush', knockNoise:'Noise attracts dogs', ammo:'Ammo', dogs:'Dogs',
    noNet:'Use Find room to join friends or host on your local network.', quitWeb:'Close this tab to quit.', nofriends:'Friends require online play.', quality:'Quality', low:'Low', high:'High', res:'Render scale', shadows:'Shadows', post:'Post-processing',
    k_fire:'Fire', k_third:'Third person', k_jump:'Jump', k_crouch:'Crouch', k_run:'Run', free:'Free camera', watch:'Spectate', next:'Next player', skip:'Skip', eyedrop:'Hold · release to sample', brush:'Brush size', shade:'Shadows', camrot:'Orbit', zoom:'Zoom'
  });
  Object.assign(T.ja, {
    lobbyTip:'犬（鬼）になるにはマットに乗ってください。', night:'夜間モード', breedEyes:'犬種ごとに視点を変える', paintAids:'模様ブラシ', knockNoise:'物音で犬を引き寄せる', ammo:'弾数', dogs:'犬の数',
    noNet:'ルームを探す画面から友達と遊べます。', quitWeb:'タブを閉じて終了します。', nofriends:'フレンド機能はオンライン専用です。', quality:'画質', low:'低', high:'高', res:'解像度', shadows:'影', post:'ポスト処理',
    k_fire:'発射', k_third:'三人称', k_jump:'ジャンプ', k_crouch:'しゃがむ', k_run:'走る', watch:'観戦', next:'次の人', skip:'スキップ', eyedrop:'離すと採色', brush:'ブラシの太さ', shade:'影', camrot:'視点回転', zoom:'ズーム'
  });
  function t(k) { var L = T[SG.game.opts.lang] || T.zh; return L[k] || T.zh[k] || k; }
  var MODES = ['infection','basic','double','team','reverse'], MAPS = [...SG.maps,'random'];
  var menuIcons = {
    create: 'M3 11 12 3l9 8M5 10v11h14V10M9 15h6m-3-3v6',
    find: 'M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0Zm-2 5 6 6',
    options: 'M3 6h4m4 0h10M3 18h10m4 0h4M7 6a2 2 0 1 0 4 0 2 2 0 1 0-4 0Zm6 12a2 2 0 1 0 4 0 2 2 0 1 0-4 0Z',
    quit: 'M12 3v9m-5-7a9 9 0 1 0 10 0',
  };
  function menuLabel(k) {
    return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="' + menuIcons[k] + '"/></svg>' + t(k);
  }
  function key(k) { return '<span class="key">' + k + '</span>'; }
  function cyc(parent, label, vals, get, set, fmt) { // ‹ value › selector, as in the original's settings
    var r = h('div', 'cyc', (label ? '<label>' + label + '</label>' : '') + '<div><b class="pv hit">‹</b><span></span><b class="nx hit">›</b></div>', parent), sp = r.querySelector('span');
    function draw() { sp.textContent = fmt ? fmt(get()) : get(); } function step(d) { var i = vals.indexOf(get()); set(vals[(i + d + vals.length) % vals.length]); draw(); if (SG.audio) SG.audio.play('click'); }
    r.querySelector('.pv').onclick = function () { step(-1); }; r.querySelector('.nx').onclick = function () { step(1); }; draw(); r.draw = draw; return r;
  }
  function num(S, parent, label, k, min, max) { var r = h('div', 'numf', '<label>' + label + '</label><input type="number" min="' + min + '" max="' + max + '">', parent), i = r.lastChild; i.dataset.f = k; i.value = S[k]; i.onchange = function () { S[k] = Math.max(min, Math.min(max, Math.round(+i.value || 0))); i.value = S[k];  }; i.addEventListener('keydown', function (e) { e.stopPropagation(); }); return r; }
  function tog(parent, label, k, obj, on) { obj = obj || G.settings; return cyc(parent, label, [false, true], function () { return !!obj[k]; }, function (v) { obj[k] = v; if (on) on(v); }, function (v) { return v ? t('on') : t('off'); }); }

  /* ------------------------------------------------------------------ main menu (on the title) */
  function buildMenu() {
    var ti = E.title; document.documentElement.lang = G.opts.lang === 'zh' ? 'zh-Hant' : G.opts.lang;
    if (els.mm) els.mm.remove(); if (els.langs) els.langs.remove();
    var m = els.mm = h('div', 'mm', '', ti);
    [['create', openHost], ['find',openFind], ['options', function () { openOptions('audio'); }],
     ['quit', function () { if (G.electron) window.close(); else ui.toast(t('quitWeb')); }]
    ].forEach(function (b) {
      var x = h('button', 'btn', menuLabel(b[0]), m);
      x.dataset.act = 'mm-' + b[0]; x.onclick = b[1];
    });
  }
  function info(title, text) { var m = h('div', 'ov2', '<div class="panel box"><h3>' + title + '</h3><p>' + text + '</p></div>', root); h('button', 'btn', t('back'), m.firstChild).onclick = function () { m.remove(); }; }

  /* ------------------------------------------------------------------ room settings */
  function roomFields(parent){
    const box=h('div','roomfields','<h4><i>1</i> 怎麼玩</h4><div class="mp-buttons"></div>'+
      '<div class="room-options"><div><input aria-label="房間名稱" maxlength="22" value="彩虹貓咪同樂會">'+
      '<label>人數 <input aria-label="人數上限" type="number" min="2" max="16" value="6"></label></div>'+
      '<div><label><input type="checkbox" checked> 公開房間</label><label><input type="checkbox"> 補齊機器人</label></div></div>'+
      '<small></small>',parent);
    const items=box.querySelectorAll('input'),hint=box.lastChild;
    let selected=0;
    ['🎮 單機練習','🌐 線上開房','🏠 局域網開房'].forEach((name,index)=>{
      const b=h('button','btn',name,box.children[1]);
      b.dataset.host=index;
      b.onclick=()=>{
        selected=index;
        for(const el of box.querySelectorAll('button'))el.classList.toggle('dog',el===b);
        box.children[2].hidden=!index;
        hint.textContent=!index?'':index===1?SG.net.address():
          window.CATS_DESKTOP?'在這台電腦開房，朋友可用瀏覽器加入':'使用目前的房間伺服器，分享房號邀請朋友';
      };
      if(!index)b.onclick();
    });
    return async function(){
      if(!selected)return G.enterLobby();
      hint.textContent='正在連線…';
      await SG.net.create({...G.settings,name:items[0].value,maxPlayers:+items[1].value,public:items[2].checked,bots:items[3].checked},selected===2);
    };
  }
  function badges(parent,r,lobby=false){
    const wrap=h('div','rule-badges','',parent);
    const add=(text,kind='')=>h('b',kind,'',wrap).textContent=text;
    if(!r)return add('規則未提供');
    if(lobby&&MODES.includes(r.mode))add(t(r.mode));
    if(SG.maps.includes(r.map)){
      if(!lobby){
        const img=h('img','city-thumb','',wrap);
        img.src=G.mapImage(r.map);img.alt=t(r.map);img.width=56;img.height=42;
        img.style.borderRadius='5px';
      }
      add(t(r.map),'place');
    }
    if(!r.ammoText)return add('規則未提供');
    add('躲 '+r.prepSec+'s / 找 '+r.seekSec+'s');
    if(r.meowEvery!=null)add('挑釁 '+(r.meowEvery?r.meowEvery+'s':t('off')));
    add(r.ammoText,'supply');
    if(r.filters.length)for(const f of r.filters)add(f+'濾鏡','filter');
    else add('無濾鏡');
  }
  function openFind(){
    const D=window.CATS_DESKTOP,N=SG.net;
    const o=h('div','ov2 finder','',root),panel=h('div','panel find-box',
      '<header><h3>尋找房間</h3><button class="btn">Esc　返回</button></header>'+
      '<div class="address"><label>伺服器</label><input aria-label="伺服器位址" spellcheck="false">'+
      '<button class="btn">wss://256btc.com/ws</button><button class="btn">本機 127.0.0.1</button></div>'+
      '<div class="join-code"><div><b>輸入房號</b><small>向房主索取 5 碼邀請碼</small></div>'+
      '<input aria-label="5 碼房號" maxlength="5" placeholder="ABCDE" autocomplete="off"><button class="btn cat">快速加入</button></div>'+
      '<div class="mp-tabs"><button class="btn">公開房間</button><button class="btn">局域網房間</button><button class="btn">↻　重新整理</button><label><input type="checkbox" checked> 只看等待中</label></div>'+
      '<div class="room-list"></div><small role="status"></small>',o);
    const [back,pub,local,quick,online,lan,renew]=panel.querySelectorAll('button');
    const [server,code]=panel.querySelectorAll('input'),list=panel.querySelector('.room-list'),status=panel.lastChild;
    let nearby=false,version=0,off;
    server.value=N.address();
    const close=els.closeFind=()=>{version++;off?.();o.remove();els.closeFind=null;};
    back.onclick=close;
    function error(e){status.textContent=e.message||'連線失敗';}
    async function join(value,url){
      if(!/^[A-HJ-NP-Z2-9]{5}$/i.test(value))return error(Error('請輸入有效的 5 碼房號'));
      try{
        if(!url)N.setAddress(server.value);
        status.textContent='正在加入…';quick.disabled=true;
        await N.join(value,url);close();
      }catch(e){error(e);}finally{quick.disabled=false;}
    }
    const ages=new Map();
    function lanInfo(rows){
      for(const r of rows){
        const a=ages.get(r.url+r.code);
        if(a)r.age=Math.max(0,Math.floor((Date.now()-a)/1000));
        else if(a===undefined){
          ages.set(r.url+r.code,null);
          N.list(r.url.replace(/^http:/,'ws:')+'ws').then(list=>{
            const match=list.find(s=>s.code===r.code);
            if(!match)return;
            ages.set(r.url+r.code,Date.now()-1000*match.age);
            if(nearby&&o.isConnected)display(lanInfo(latest));
          }).catch(()=>{});
        }
      }
      return rows;
    }
    const waiting=panel.querySelector('[type=checkbox]');
    let latest=[];
    waiting.onchange=()=>display(latest);
    function display(rows){
      latest=rows;
      if(waiting.checked)rows=rows.filter(r=>r.phase==='lobby');
      list.replaceChildren();
      if(!rows.length){status.textContent=nearby?'正在搜尋同一網路的房間…':'暫無公開房間，可以建立房間邀請朋友。';return;}
      status.textContent='共 '+rows.length+' 間房間';
      h('div','room-row head','<span>房間名稱</span><span>房主</span><span>模式</span><span>人數</span><span>狀態</span>',list);
      for(const r of rows){
        const row=h('div','room-row','',list);
        const age=Number.isFinite(r.age)?' · '+Math.floor(r.age/60)+':'+String(r.age%60).padStart(2,'0'):'';
        for(const v of [r.name+age,r.host,MODES.includes(r.mode)?t(r.mode):'—',r.players+' / '+r.maxPlayers,
          ({lobby:'等待中',prep:'躲藏',seek:'搜索中',reveal:'對答案'})[r.phase]||'—']){
          h('span','','',row).textContent=v;
        }
        const b=h('button','btn dog','加入',row);
        badges(row,r);
        b.disabled=r.phase!=='lobby'||r.players>=r.maxPlayers;
        b.onclick=()=>join(r.code,nearby?r.url.replace(/^http:/,'ws:')+'ws':undefined);
      }
    }
    async function refresh(useLan){
      const v=++version;nearby=useLan;off?.();off=null;
      online.classList.toggle('dog',!nearby);lan.classList.toggle('dog',nearby);
      status.textContent='搜尋中…';list.replaceChildren();
      try{
        if(nearby&&!D){
          status.textContent='在瀏覽器開啟房主分享的 http://<LAN_IP>:<port>/ ，再輸入房號即可加入。';
          return;
        }
        if(nearby)off=D.onLanRooms(rows=>{if(v===version)display(nearby?lanInfo(rows):rows);});
        else server.value=N.setAddress(server.value);
        const rows=await (nearby?D.scanLanRooms():N.list());
        if(v===version)display(nearby?lanInfo(rows):rows);
      }catch(e){if(v===version)error(e);}
    }
    online.onclick=()=>refresh(false);lan.onclick=()=>refresh(true);renew.onclick=()=>refresh(nearby);
    pub.onclick=()=>{server.value=N.preset;refresh(false);};
    local.onclick=()=>{server.value='ws://127.0.0.1:18769/ws';refresh(false);};
    server.onchange=()=>{try{N.setAddress(server.value);}catch(e){error(e);}};
    server.onkeydown=e=>{if(e.key==='Enter')refresh(false);};
    code.oninput=()=>{code.value=code.value.toUpperCase();};
    code.onkeydown=e=>{if(e.key==='Enter')quick.click();};
    quick.onclick=()=>join(code.value);
    refresh(false);code.focus();
  }
  function multiplayerHUD(){
    const net=SG.net;
    const card=h('div','panel room-card hide','',hud);
    const msg=h('div','mp-message hide','',hud);
    let signature='',tid;
    bus.on('message',m=>{
      msg.textContent=m.name+'　'+m.text;show(msg,true);
      clearTimeout(tid);tid=setTimeout(()=>show(msg,false),5500);
    });
    bus.on('networkError',text=>info('連線提示',text));
    bus.on('mode',()=>{
      if(els.hs?.dataset.edit==='online'&&!G.net){els.hs.remove();els.hs=null;}
      signature='';show(card,false);show(msg,false);hud.classList.toggle('online',!!G.net);
      if(ui.liveTags){Object.values(ui.liveTags).forEach(e=>e.remove());ui.liveTags=null;}
    });
    bus.on('room',m=>{
      const session=G.net;
      if(els.hs?.dataset.edit&&(!G.lobby||!session.host)){els.hs.remove();els.hs=null;}
      if(!G.lobby){
        show(card,false);
        if(['prep','reveal'].includes(m.st.phase)){
          const need=Object.values(m.st.players).filter(p=>p.connected&&!p.bot);
          const txt='投票跳過 Y　'+Object.keys(m.st.votes).filter(id=>m.st.players[id===session.id?'you':id]?.connected).length+'/'+need.length+' 已投票';
          if(E.vote.textContent!==txt)E.vote.textContent=txt;
        }
        return;
      }
      const key=JSON.stringify([m.host,m.code,m.summary,m.actors.map(p=>[p.id,p.ready,p.mat])]);
      if(key===signature)return;
      signature=key;show(card,true);card.replaceChildren();
      h('strong','','',card).textContent=m.settings.name;
      badges(card,m.summary,true);
      if(session.host)h('button','btn edit-rules','修改規則',card).onclick=()=>openHost();
      const invite=h('button','btn code','房號　<b>'+m.code+'</b>　複製',card);
      function copy(value){
        return async()=>{try{await navigator.clipboard.writeText(value);ui.toast('已複製');}catch{window.prompt('複製邀請',value);}};
      }
      invite.onclick=copy(m.code);
      if(session.lan?.url){
        h('small','','同一網路的朋友用瀏覽器開啟',card);
        const url=h('button','btn lan-url','',card);
        url.textContent=session.lan.url;url.onclick=copy(session.lan.url);
        h('small','','線上預設　'+net.preset,card);
      }
      const rows=h('div','roster','',card);
      for(const a of m.actors){
        const row=h('div','','',rows);
        h('span','','',row).textContent=(a.id==='you'?'你 · ':'')+a.name;
        h('small','','',row).textContent=(a.id===(session.host?'you':m.host)?'房主 ':'')+(a.mat?'報名 ':'')+(a.ready?'已準備':'');
        if(session.host&&a.id!=='you')h('button','btn','踢出',row).onclick=()=>net.send({type:'kick',id:a.id});
      }
      const actions=h('div','mp-buttons','',card);
      if(session.host)h('button','btn cat','開始遊戲',actions).onclick=()=>{net.move();net.send({type:'start'});};
      h('button','btn dog',m.actors.find(a=>a.id==='you').ready?'取消準備':'準備',actions).onclick=()=>net.vote();
      h('button','btn','離開',actions).onclick=()=>G.toTitle();
      h('small','','T 聊天　 V 麥克風　 B 耳機',card);
    });
  }
  function mapList(parent,S){
    const ls=h('div','maplist','',parent);
    for(const id of MAPS){
      const b=h('button',S.map===id?'on':'','',ls);
      b.dataset.map=id;
      b.style.gridColumn='auto';
      b.style.minWidth='0';
      if(id==='random'){
        h('div','dice','🎲',b);h('span','','隨機地圖',b);
      }else{
      const img=h('img','mapimg','',b);
      img.src=G.mapPhoto(id);img.alt=t(id);
      h('span','',t(id),b);
      }
      b.onclick=()=>{S.map=id;ls.querySelectorAll('button').forEach(x=>x.classList.toggle('on',x===b));};
    }
  }
  function openHost() {
    if (els.hs) els.hs.remove();
    G.unlockPointer();G.stopInput();
    const editing=G.lobby&&(!G.net||G.net.host);
    const S=editing?{...G.settings}:G.settings;
    const o=els.hs=h('div','ov2 hs','',root);
    const card=h('div','host panel','',o);
    const title=h('header','',editing?'房主設定':'建立房間',card);
    const create=editing?()=>{
      if(G.net)SG.net.send({type:'settings',settings:S});
      else {Object.assign(G.settings,S);G.enterLobby();}
    }:roomFields(card);
    if(editing)o.dataset.edit=G.net?'online':'solo';
    h('h4','',editing?'選擇地圖':'<i>2</i> 選擇地圖',card);
    mapList(card,S);
    h('h4','',editing?'遊戲模式':'<i>3</i> 遊戲模式',card);
    const row=h('div','mode-row','',card),modes=h('select','','',row);
    modes.dataset.f='mode';modes.setAttribute('aria-label',t('mode'));
    const interval=num(S,row,t('meow'),'meowEvery',0,600).lastChild;
    interval.id='taunt-seconds';interval.previousElementSibling.htmlFor=interval.id;
    interval.value=S.forcedMeow?S.meowEvery:0;
    interval.onchange=()=>{
      const v=Math.max(0,Math.min(600,Math.round(+interval.value||0)));
      S.forcedMeow=v>0;
      S.meowEvery=v?Math.max(SG.RULES.cat.forcedMeowMinSec,v):0;
      interval.value=S.meowEvery;
    };
    const cap=h('div','modecap2','',card);
    const footer=h('footer','','',card),brief=h('div','','',footer);
    const summary=h('div','summary','',brief),more=h('button','more','⚙️ 更多規則與濾鏡',brief);
    const advanced=h('div','advanced','',card),L=h('div','','',advanced),M=h('div','','',advanced);
    advanced.id='host-options';more.setAttribute('aria-controls',advanced.id);
    function expand(on){
      advanced.hidden=!on;more.setAttribute('aria-expanded',String(on));
      if(on)requestAnimationFrame(()=>advanced.scrollIntoView({block:'nearest'}));
    }
    more.onclick=()=>expand(advanced.hidden);expand(!!editing);
    function update(){
      const filters=[S.fMono&&t('mono'),S.fHorror&&t('horror'),S.fMosaic&&t('mosaic')].filter(Boolean);
      summary.textContent='目前規則：躲 '+S.prep+'s · 找 '+(S.mode==='reverse'?90:S.seek)+'s · '+
        '挑釁 '+(S.forcedMeow?S.meowEvery+'s':t('off'))+' · '+(S.unlimited?'無限彈':S.ammo+' 發')+' · '+(filters.join(' / ')||'無濾鏡');
    }
    card.addEventListener('click',update);
    card.addEventListener('change',update);
    h('h5','','時間與計分',L);
    num(S,L, t('prep'), 'prep', 5, 999999); var seekInput = num(S,L, t('seek'), 'seek', 10, 999999).lastChild; num(S,L, t('reveal'), 'reveal', 5, 999999);
    tog(L, t('board'), 'board',S).dataset.k = 'board'; num(S,L, t('boardEvery'), 'boardEvery', 1, 600);
    var d=M;h('h5','','環境與輔助',M);
    ['night', 'breedEyes', 'paintAids', 'knockNoise'].forEach(function (k) { tog(d, t(k), k,S).dataset.k = k; });
    const dogInput=num(S,L, t('dogs'), 'dogs', 1, 3).lastChild;
    cyc(L, t('limit'), [false, true], function () { return !S.unlimited; }, function (v) { S.unlimited = !v; am.style.display = v ? '' : 'none'; }, function (v) { return v ? t('on') : t('off'); }).dataset.k = 'ammoLimit'; var am = num(S,L, t('ammo') + ' (1–99)', 'ammo', 1, 99); am.style.display = S.unlimited ? 'none' : ''; // the original's optional rule since 2.3.0, at the bottom of the list
    const bk=h('button','btn',key('Esc')+' '+t('back'),title);
    bk.dataset.act='hs-back';bk.onclick=()=>{o.remove();els.hs=null;};
    const st=h('button','btn cat big',editing?'套用規則':'開始遊戲',footer);
    st.dataset.act='hs-start';
    st.onclick=async()=>{
      st.disabled=true;
      try{await create();o.remove();els.hs=null;}
      catch(e){(card.querySelector('.roomfields small')||h('small','','',footer)).textContent=e.message;}
      finally{st.disabled=false;}
    };
    h('h5','',t('filters'),M).title=t('filterHint');
    tog(M, t('mono'), 'fMono',S).dataset.k = 'fMono'; var LV = t('levels');
    [['fHorror', 'horror'], ['fMosaic', 'mosaic']].forEach(function (f) { cyc(M, t(f[1]), [0, 1, 2, 3], function () { return +S[f[0]] || 0; }, function (v) { S[f[0]] = v; }, function (v) { return LV[v]; }).dataset.k = f[0]; });
    for(const id of MODES)modes.add(new Option(t(id),id));
    modes.value=S.mode;
    modes.onchange=()=>{S.mode=modes.value;drawCap();};
    function drawCap() {
      dogInput.disabled = S.mode==='team'||S.mode==='double';
      dogInput.value = dogInput.disabled?'':S.dogs;
      dogInput.placeholder = dogInput.disabled?'—':'';
      seekInput.disabled = S.mode === 'reverse';
      seekInput.value = seekInput.disabled ? 90 : S.seek;
      cap.textContent=t(S.mode+'D').replace(/<br>/g,' ');update(); } drawCap();
  }
  /* ------------------------------------------------------------------ options */
  function openOptions(tab) {
    if (els.op) els.op.remove();
    var O = G.opts, o = els.op = h('div', 'ov2 op', '', root), L = h('div', 'side', '', o), P = h('div', 'pane panel', '', o), A = SG.audio;
    ['users', 'friends', 'audio', 'video', 'general', 'faq'].forEach(function (k) { var b = h('button', 'btn' + (k === tab ? ' on' : ''), t(k), L); b.dataset.tab = k; b.onclick = function () { openOptions(k); }; });
    var bk = h('button', 'btn', key('Esc') + ' ' + t('back'), L); bk.dataset.act = 'op-back'; bk.onclick = function () { o.remove(); els.op = null; buildMenu(); };
    h('h3', '', t(tab), P);
    var sl = function (label, min, max, val, fmt, on) { return ui.slider(P, label, { wide: true, min: min, max: max, value: val, fmt: fmt, on: on }); }, pc = function (v) { return Math.round(v) + '%'; };
    if (tab === 'users') { var st = G.state; h('p', '', st ? Object.keys(st.players).map(function (id) { var e = G.ent(id); return (e ? e.name : id) + (st.players[id].bot ? '（機器人）' : '（你，房主）'); }).join('<br>') : t('empty'), P); }
    if (tab === 'friends') h('p', '', t('nofriends'), P);
    if (tab === 'audio') { sl(t('master'), 0, 100, A ? A.volume * 100 : 70, pc, function (v) { if (A) A.setVolume(v / 100); }).row.dataset.s = 'master'; sl(t('sfx'), 0, 100, O.sfx * 100, pc, function (v) { O.sfx = v / 100; if (A) A.setLevel('sfx', O.sfx); }).row.dataset.s = 'sfx'; sl(t('amb'), 0, 100, O.amb * 100, pc, function (v) { O.amb = v / 100; if (A) A.setLevel('amb', O.amb); }).row.dataset.s = 'amb'; sl(t('music'), 0, 100, O.music * 100, pc, function (v) { O.music = v / 100; if (A) { A.levels.mus = O.music; if (A.mus && A.mus.gainNode) A.mus.gainNode.gain.value = O.music; } }).row.dataset.s = 'music'; tog(P, t('searchMusic'), 'searchMusic', O).dataset.k = 'searchMusic'; }
    if (tab === 'video') { cyc(P, t('quality'), ['low', 'high'], function () { return O.quality; }, function (v) { O.quality = v; G.applyOpts(); }, function (v) { return t(v); }); sl(t('res'), 50, 150, O.res * 100, pc, function (v) { O.res = v / 100; G.applyOpts(); }).row.dataset.s = 'res'; tog(P, t('shadows'), 'shadows', O, G.applyOpts).dataset.k = 'shadows'; tog(P, t('post'), 'post', O, G.applyOpts).dataset.k = 'post'; cyc(P, t('fps'), [0, 60, 120, 144], function () { return O.fpsCap; }, function (v) { O.fpsCap = v; }, function (v) { return v ? v + ' fps' : t('uncapped'); }).dataset.k = 'fpsCap'; tog(P, t('fpsOn'), 'showFps', O).dataset.k = 'showFps'; }
    if (tab === 'general') { cyc(P, t('lang'), ['zh', 'ja', 'en'], function () { return O.lang; }, function (v) { O.lang = v; buildMenu(); openOptions('general'); keycol(); cbar(); }, function (v) { return { zh: '繁體中文', ja: '日本語', en: 'English' }[v]; }).dataset.k = 'lang'; sl(t('sens'), 30, 300, O.sens * 100, pc, function (v) { O.sens = v / 100; }).row.dataset.s = 'sens'; tog(P, t('invert'), 'invertY', O).dataset.k = 'invertY'; sl(t('fov'), 80, 110, O.fov, function (v) { return Math.round(v) + '°'; }, function (v) { O.fov = Math.round(v); }).row.dataset.s = 'fov'; h('p', 'note', t('localeNote'), P); }
    if (tab === 'faq' && O.lang !== 'zh') {
      h('div', 'faq', O.lang === 'ja'
        ? '<p><b>猫（隠れる側）</b><br>R でポーズ、F でペイント。スペースを押してプレビューし、離して採色します。3 で障害物越しに塗れます。</p><p><b>犬（鬼）</b><br>隠れた猫を探しましょう。犬の視界に入っても気づかれない猫にはポイントが入ります。</p><p>' + t('noNet') + '</p>'
        : '<p><b>Cats (hiders)</b><br>Hold R to pose. Press F to paint, then hold Space to preview and release to sample a colour. Press 3 to paint through objects.</p><p><b>Dogs (seekers)</b><br>Find the hidden cats. Cats earn points for staying still in sight without being spotted.</p><p>' + t('noNet') + '</p>', P);
    } else if (tab === 'faq') h('div', 'faq', '<p><b>'+key(t('doubleW'))+' · '+t('k_run')+'</b><br>'+t('runHint')+'</p><p><b>Q. 怎麼玩？</b><br>貓咪（躲藏者）：在繪畫時間裡找地方、擺姿勢（按住 ' + key('R') + '）、把自己塗成背景的顏色（' + key('F') + '）。獵犬（鬼）：搜索時間裡用漆彈槍找出躲藏者，限彈時打空會少一發，打中補一發。無限彈時連續打空 3 槍會過熱 2.5 秒。</p><p><b>Q. 分數是什麼？</b><br>獵犬的畫面裡有你、卻沒發現你，你的分數就一直漲；獵犬正對著你時每一跳 45 分。移動中不算分。</p><p><b>Q. 可以爬牆嗎？</b><br>可以。靠近任何東西按 ' + key(t('space')) + ' 就黏上去，' + key(t('space')) + ' 上、' + key('Ctrl') + ' 下、' + key('Shift') + ' 放開。黏著不動也不會滑下來。</p><p><b>Q. 被東西擋住畫不到？</b><br>按 ' + key('3') + ' 開啟穿透描繪。</p><p><b>Q. 可以連線嗎？</b><br>從「尋找房間」加入，或由桌面版開局域網房間。</p>', P);
  }

  /* ------------------------------------------------------------------ HUD: right-edge key column, bottom-centre clone slots + context keys */
  let folded=false;
  const held=new Map();
  const keyName=k=>k==='Space'?' ':k.length===1?k.toLowerCase():k;
  function highlight() {
    for (const btn of hud.querySelectorAll('[data-bind]')) {
      const k=btn.dataset.bind;
      const on=G.keys[keyName(k)] || [...held.values()].includes(k) ||
        (k==='Left' && G.mouse.down[0]) || (k==='Right' && G.mouse.down[2]);
      btn.classList.toggle('pressed',!!on);
    }
  }
  function sendKey(k,down) {
    if (k==='Left' || k==='Right') G.hudMouse(k==='Left'?0:2,down);
    else window.dispatchEvent(new KeyboardEvent(down?'keydown':'keyup',{key:keyName(k),cancelable:true}));
    highlight();
  }
  function bindBar(bar) {
    // Capture on the persistent bar. The individual cap may be replaced
    // mid-press, for example when a jump turns into a climb.
    bar.onpointerdown=e=>{
      const btn=e.target.closest('[data-bind]');
      if (!btn) return;
      e.preventDefault(); e.stopPropagation();
      if (e.button!==0) return;
      const k=btn.dataset.bind;
      bar.setPointerCapture(e.pointerId);
      held.set(e.pointerId,k);
      SG.audio?.unlock(); SG.audio?.play('click');
      if (k==='R') {
        if (els.pw2.classList.contains('hide')) bus.emit('wheel',{open:true});
        else show(els.pw2,false);
      } else sendKey(k,true);
      highlight();
    };
    bar.onpointerup=bar.onpointercancel=bar.onlostpointercapture=e=>{
      const k=held.get(e.pointerId);
      if (!k) return;
      e.preventDefault(); e.stopPropagation(); held.delete(e.pointerId);
      if (k==='Space' && e.type!=='pointerup') G.paint.sampling=false;
      if (k!=='R') sendKey(k,false);
      highlight();
    };
    bar.onclick=e=>{
      const btn=e.target.closest('[data-bind]');
      if (!btn) return;
      e.preventDefault(); e.stopPropagation();
      if (!e.detail) { // keyboard or assistive activation
        const k=btn.dataset.bind;
        if (k==='R') bus.emit('wheel',{open:true});
        else { sendKey(k,true); sendKey(k,false); }
      }
    };
    bar.oncontextmenu=e=>e.preventDefault();
  }
  function keycol() {
    const c=els.keycol, me=G.me, st=G.state;
    if (!me || !st || G.mode!=='play' || st.phase==='reveal') { c.replaceChildren(); return; }
    const row=(k,label,on=false,cap=k)=>'<button class="kc'+(on?' on':'')+'" data-bind="'+k+'">'+key(cap)+'<span>'+label+'</span></button>';
    let s=G.lobby?'':row('K',folded?'‹':t('foldKeys')+' ›',false);
    if (!folded || G.lobby) {
      if(!me.out&&!G.fly&&!G.paint.on)s+=row('H',t('spawn'));
      s+=row('T',t('k_chat'));
      if (G.fly) s+=G.fly.hide?row('5',t('backToBody')):row('4',t('watch'))+row('5',t('free'))+row('Left',t('next'),false,t('left'));
      else if (me.team==='cat') {
        if (st.phase==='prep') s+=row(G.net?'J':'B',t('body'));
        s+=row('1',t('k_taunt'))+row('R',t('k_pose'))+row('F',t('k_paint'))+
          row('Right',t('k_lock'),G.viewLock,t('right'))+row('2',t('k_tags'),G.tags)+
          row('3',t('k_thru'),G.seeThrough!==false)+row('5',t('free'));
        if(st.phase==='prep') s+=row('Y',t('skip'));
        if(st.phase==='seek'&&!G.paint.on&&!me.cling)s+=row('W',t('k_run'),false,t('doubleW'));
      } else s+=(st.phase==='prep'?row('F','塗鴉整活'):'')+row('Left',t('k_fire'),false,t('left'))+row('Right',t('k_third'),G.third,t('right'))+
        row('E',t('rear'))+row('2',t('k_tags'),G.tags);
      if(G.net) s+=row('V',t('k_mic'))+row('B',t('k_ear'));
    }
    c.innerHTML=s;
    if (!G.lobby) {
      c.firstChild.setAttribute('aria-expanded',String(!folded));
      c.firstChild.title=t(folded?'expandKeys':'foldKeys');
    }
    highlight();
  }
  function slotTimers() {
    els.cbar.querySelectorAll('[data-slot]').forEach((el,i)=>{
      const sl=G.decoySlots[i], sec=sl.e?0:Math.ceil(sl.cd);
      el.classList.toggle('used',!!sl.e);
      el.classList.toggle('cd',sec>0);
      const text=sec?sec+'s':'';
      if(el.firstChild.textContent!==text)el.firstChild.textContent=text;
    });
  }
  function cbar() {
    const c=els.cbar,me=G.me,st=G.state;
    if (!me || !st || G.mode!=='play' || st.phase==='reveal') { c.replaceChildren(); return; }
    const cap=(k,label,text=k)=>'<button class="cb" data-bind="'+k+'"><b>'+text+'</b> · '+label+'</button>';
    const space=label=>cap('Space',label,'<i aria-hidden="true">⎵</i> '+t('space'));
    let s='';
    if (me.team==='cat' && !G.fly && !G.paint.on) {
      s='<div class="slots"><small>'+t('clones')+'</small><button class="key" data-bind="Q">Q</button>'+
        G.decoySlots.map((_,i)=>'<i class="dia" data-slot="'+i+'"><u></u></i>').join('')+
        '<button class="key" data-bind="X">X</button></div>';
    }
    s+='<div class="ctx">';
    if (G.fly) s+=cap('4',G.fly.hide?t('fly'):t('watch'))+cap('5',G.fly.hide?t('backToBody'):t('free'));
    else if (G.paint.on) {
      const labels=({ja:['正面','側面','背面'],en:['Front','Side','Back']})[G.opts.lang]||['正面','側面','背面'];
      s+='<div class="views">'+cap('C','↻')+['front','side','back'].map((v,i)=>
        '<button class="cb" data-view="'+v+'">'+labels[i]+'</button>').join('')+'</div>';
      s+=space('吸色')+cap('F','完成塗色');
    } else if(me.team==='cat'&&!me.out&&!me.cling&&st.phase==='seek'){
      s+=cap('1','挑釁 (×2倍分)')+cap('Right','鎖定朝向',t('right'))+cap('5','自由鏡頭偷看')+space(t('jumpWall'));
    } else {
      if(me.cling)s+=space(t('kickOff'))+cap('WASD',t('climbWall'))+cap('Shift',t('rel'));
      else s+=space(t(me.team==='cat'?'jumpWall':'k_jump'))+cap('Control',t('k_crouch'),'Ctrl')+cap('W',t('k_run'),t('doubleW'));
    }
    c.innerHTML=s+'</div>'; slotTimers(); highlight();
    for(const b of c.querySelectorAll('[data-view]'))b.onclick=()=>{G.inspectPaint(b.dataset.view);b.blur();};
    markView();
  }
  function markView(){
    const active=['front','side','back','side'][G.paint.view];
    for(const b of els.cbar.querySelectorAll('[data-view]'))b.setAttribute('aria-pressed',b.dataset.view===active);
  }
  /* ------------------------------------------------------------------ radial pose wheel: 8 / 10 + cancel, mouse selected; second page with the rest */
  var page = 0, hover = null, amtPose = null;
  function poseIcon(pose) { try { return SG.poseIconURL ? SG.poseIconURL(pose, { size: 64, ears:'up', yaw:pose==='point'?1.02:.43, pitch:/prone|starfish/.test(pose)?.98:.26 }) : ''; } catch (e) { return ''; } }
  function drawWheel() {
    var w = els.pw2, PG = SG.POSE_PAGES, INFO = SG.POSE_INFO || {}, cur = G.me && G.me.c;
    w.innerHTML = '<div class="hub"><b>' + t('k_pose') + '</b><small>' + (page + 1) + ' / ' + PG.length + ' · ' + t('flip') + '</small><div class="amt"><i></i></div><small class="amtl"></small><small class="pose-tip">' + t('poseTip') + '</small></div>';
    var mk = function (pose, label, ang, cls) { var ic = pose === 'stand' ? '' : poseIcon(pose), b = h('button', 'seg ' + (cls || '') + (cur && cur.pose === pose ? ' cur' : ''), (ic ? '<img src="' + ic + '" alt="">' : '') + '<span>' + label + '</span>', w); b.dataset.pose = pose; b.style.left = Math.cos(ang) * 188 + 'px'; b.style.top = Math.sin(ang) * 188 + 'px'; b.onmouseenter = function () { setHover(b); }; b.onclick = function () { pick(pose); }; return b; };
    w.classList.toggle('dense',page===1);
    mk('stand', '✕ ' + t('cancel'), Math.PI / 2, 'cancel');
    var NP = PG[page].length; for (var i = 0; i < NP; i++) { var p = PG[page][i]; if (p) mk(p, (INFO[p].walkable?'★ ':'')+INFO[p].label, Math.PI / 2 + (i + 1) * (Math.PI * 2 / (NP + 1))); }
    var c = G.me && G.me.c;
    var eb = h('button', 'more earb', 'E · ' + t('ears') + ' · ' + t(c && c.earFlat ? 'flat' : 'upright'), w.querySelector('.hub')); eb.dataset.act = 'ears'; eb.onclick = function (e) { e.stopPropagation(); G.setEars(!G.me.c.earFlat); hover = null; drawWheel(); };
    amount();
  }
  function setHover(b) { hover = b ? b.dataset.pose : null; els.pw2.querySelectorAll('.seg').forEach(function (x) { x.classList.toggle('hov', x === b); }); amount(); }
  /* the bar in the hub: how far the hovered (or current) pose goes; the mouse wheel changes it while R is held */
  function amount() { var c = G.me && G.me.c, hub = els.pw2.querySelector('.amt'); if (!hub || !c) return; var pose = hover && hover !== 'stand' ? hover : c.pose, INFO = (SG.POSE_INFO || {})[pose], a = pose === c.pose ? c.poseAmount : (amtPose && amtPose[0] === pose ? amtPose[1] : INFO ? INFO.amount : 0.5);
    hub.firstChild.style.width = Math.round((a == null ? 0.5 : a) * 100) + '%'; hub.style.visibility = pose === 'stand' || pose === 'crouch' ? 'hidden' : ''; els.pw2.querySelector('.amtl').textContent = pose === 'stand' || pose === 'crouch' ? '' : t('wheel') + ' · ' + (G.opts.lang === 'zh' && INFO && INFO.hint ? INFO.hint + ' ' : '') + Math.round((a == null ? 0.5 : a) * 100) + '%'; }
  function scrollAmount(dir) { var c = G.me && G.me.c; if (!c) return; var pose = hover && hover !== 'stand' ? hover : c.pose; if (pose === 'stand' || pose === 'crouch') return; var INFO = (SG.POSE_INFO || {})[pose];
    if (pose === c.pose) G.setPoseAmount(c.poseAmount + dir * 0.1); // the pose you are in changes live
    else { var a0 = amtPose && amtPose[0] === pose ? amtPose[1] : INFO ? INFO.amount : 0.5; amtPose = [pose, Math.max(0, Math.min(1, a0 + dir * 0.1))]; }
    amount(); }
  function pick(pose) { G.setPose(pose); if (amtPose && amtPose[0] === pose) G.setPoseAmount(amtPose[1]); amtPose = null; show(els.pw2, false); hover = null; }

  /* ------------------------------------------------------------------ lobby HUD + body picker */
  function lobbyHud() {
    var L = G.lobby, el = els.lobby; hud.classList.toggle('inlobby', !!L); show(el, !!L); if (!L) { if (els.bp) show(els.bp, false); return; }
    if(!G.net){show(E.vote,true);const txt=t('instant')+' (Enter)';if(E.vote.textContent!==txt)E.vote.textContent=txt;}
    if (!el.dataset.built) { el.dataset.built = 1; el.innerHTML = '<div class="mapcard panel"><img><b>' + t(SG.room.map) + '</b></div><div class="cnt"><b></b><small></small></div><div class="lot"><b></b><small></small><p></p></div>'; el.querySelector('img').src = G.mapImage(); var bb = h('button', 'btn bodyb', key('B') + ' ' + t('body'), el); bb.dataset.act = 'body'; bb.onclick = function () { bodyPicker(); bb.blur(); }; }
    if(el.mapRoom!==SG.room||el.version!==SG.room.layoutVersion){
      el.querySelector('img').src=G.mapImage();el.version=SG.room.layoutVersion;el.mapRoom=SG.room;
    }
    el.querySelector('.mapcard b').textContent=t(SG.room.map);
    el.querySelector('.cnt b').textContent = L.n + ' / ' + (L.max||L.n); el.querySelector('.cnt small').textContent = t('ready');
    el.querySelector('.bodyb .key').textContent=G.net?'J':'B';
    if(G.net){
      el.querySelector('.lot b').textContent=t('lottery');
      el.querySelector('.lot small').textContent=L.on?'已報名':'站上地墊報名';
      el.querySelector('.lot p').textContent=L.on&&G.settings.mode!=='double'?t('lobbyOn'):'房主開始或全員準備後抽選';
      el.querySelector('.lot').classList.toggle('on',L.on);
      return;
    }
    if (!el.querySelector('.ehint')) h('div', 'ehint', key('E') + ' ' + t('host'), el);
    el.querySelector('.lot b').textContent = Math.max(0, Math.ceil(L.t)); el.querySelector('.lot small').textContent = t('lottery'); el.querySelector('.lot p').textContent = L.on ? (G.settings.mode==='double'?'雙重模式 · 全員先躲再找':t('lobbyOn')) : t('lobbyTip'); el.querySelector('.lot').classList.toggle('on', !!L.on);
  }
  function bodyPicker() {
    G.unlockPointer();G.stopInput();
    if(!els.bp){
      const p=els.bp=h('div','bp panel hide','<h3>'+t('body')+'</h3><div class="grid"></div>',hud);
      const grid=p.lastChild;
      for(const [id,spec] of Object.entries(SG.CATS)){
        const row=h('div','breed','',grid);
        row.append(SG.poseIcon('stand',{size:64,spec,ears:'up',yaw:.32,pitch:.16}));
        h('b','','',row).textContent=spec.name;
        h('small','','',row).textContent=spec.tag;
        for(const size of SG.RULES.cat.sizes){
          const b=h('button','','× '+size.toFixed(1),row);
          b.dataset.body=id+':'+size;
          b.setAttribute('aria-label',spec.name+' × '+size.toFixed(1));
          b.onclick=()=>{G.setBody(id,size);mark();b.blur();};
        }
      }
      h('button','btn',t('back'),p).onclick=()=>show(p,false);
    }
    function mark(){
      for(const b of els.bp.querySelectorAll('[data-body]')){
        const on=b.dataset.body===G.pick.cat.breed+':'+(G.pick.cat.size||1);
        b.classList.toggle('on',on);
        b.setAttribute('aria-pressed',on);
      }
    }
    mark(); show(els.bp, els.bp.classList.contains('hide'));
  }

  function resume(){
    if(!G.menuOpen)return;
    G.menuOpen=false;G.paused=els.prePause;
    show(E.modal,false);els.pause.remove();els.pause=null;
    G.stopInput();
  }
  function pauseMenu(){
    if(G.mode!=='play')return;
    if(G.menuOpen){resume();return;}
    G.unlockPointer();G.stopInput();held.clear();
    show(els.pw2,false);show(E.pw,false);show(E.chat,false);
    if(els.bp)show(els.bp,false);
    els.prePause=!!G.paused;
    if(!G.net)G.paused=true;
    G.menuOpen=true;
    const O=G.opts,A=SG.audio;
    const overlay=els.pause=h('div','pause-screen','',root);
    const panel=h('div','panel pause-panel','',overlay);
    panel.setAttribute('role','dialog');panel.setAttribute('aria-modal','true');
    panel.setAttribute('aria-label',t('pause'));
    const left=h('div','pause-actions','',panel);
    h('h2','',t('pause'),left);
    h('p','',t(SG.room.map)+'　·　'+t(G.settings.mode),left);
    const action=(name,caption,fn)=>{
      const b=h('button','btn',caption,left);b.dataset.act=name;b.onclick=fn;return b;
    };
    const go=action('resume',t('resume')+' (Esc)',resume);
    go.classList.add('cat');
    const back=action('lobby',t('toLobby')+(G.net?.host?' · '+t('bringAll'):''),()=>{
      resume();
      if(G.net){if(!G.lobby)SG.net.send({type:'lobby'});}
      else G.enterLobby();
    });
    back.disabled=!!G.net&&!G.net.host&&!G.lobby;
    action('help',t('controls'),()=>ui.openModal('help'));
    action('leave',t('leaveRoom'),()=>{resume();G.toTitle();});
    if(G.net)h('small','',t('live'),left);
    const pane=h('div','quick-options','',panel);
    h('h3','',t('quick'),pane);
    const range=(k,label,min,max,val,update)=>{
      const row=h('label','',t(label),pane);
      const input=h('input','','',row),value=h('output','','',row);
      Object.assign(input,{type:'range',min,max,value:Math.round(val*100)});
      input.dataset.s=k;
      value.textContent=input.value+'%';
      input.oninput=()=>{value.textContent=input.value+'%';update(+input.value/100);};
    };
    const toggle=(k,label=k)=>{
      const row=h('label','',t(label),pane),input=h('input','','',row);
      input.type='checkbox';input.checked=O[k];input.dataset.k=k;
      input.onchange=()=>{O[k]=input.checked;G.applyOpts();};
    };
    range('sens','sens',30,300,O.sens,v=>O.sens=v);toggle('invertY','invert');
    const select=h('select','','',h('label','',t('quality'),pane));
    for(const v of ['low','high'])select.add(new Option(t(v),v));
    select.value=O.quality;select.onchange=()=>{O.quality=select.value;G.applyOpts();};
    range('res','res',50,150,O.res,v=>{O.res=v;G.applyOpts();});
    toggle('shadows');toggle('post');toggle('showFps','fpsOn');
    range('master','master',0,100,A.volume,v=>A.setVolume(v));
    range('sfx','sfx',0,100,O.sfx,v=>A.setLevel('sfx',O.sfx=v));
    range('music','music',0,100,O.music,v=>{
      O.music=A.levels.mus=v;if(A.mus?.gainNode)A.mus.gainNode.gain.value=v;
    });
    go.focus();
  }

  SG.ui2 = {
    t: t, openHost: openHost, openOptions: openOptions,
    init: function () {
      G = SG.game; bus = SG.bus; ui = SG.ui; E = ui.els; h = ui.h; show = ui.show; hud = E.hud; root = hud.parentNode;
      els.keycol = h('div', 'keycol', '', hud); els.cbar = h('div', 'cbar', '', hud); els.pw2 = h('div', 'pw2 hide', '', hud); els.lobby = h('div', 'lobbyhud hide', '', hud);
      buildMenu(); drawWheel(); multiplayerHUD();
      bus.on('menu',pauseMenu);
      bus.on('mode',()=>{if(G.menuOpen)resume();});
      bus.on('wheel',d=>{if(d.open)G.unlockPointer();});
      bus.on('inspect',markView);
      bindBar(els.cbar); bindBar(els.keycol);
      window.addEventListener('keydown',e=>{
        if (e.repeat || e.target.matches?.('input,textarea') || G.mode!=='play') return;
        if (e.key.toLowerCase()==='k' && !G.lobby && !G.paint.on) {
          folded=!folded; keycol();
        }
        highlight();
      });
      for (const event of ['keyup','mousedown','mouseup']) window.addEventListener(event,highlight);
      window.addEventListener('blur',()=>{held.clear();highlight();});
      ['mode', 'phase', 'viewlock', 'third', 'tags', 'seethrough', 'paintmode', 'cling', 'spectate', 'follow', 'respawn', 'decoy', 'infected', 'role', 'pose'].forEach(function (ev) { bus.on(ev, function () { setTimeout(function () { keycol(); cbar(); }, 0); }); });
      bus.on('role',()=>{held.clear();hover=amtPose=null;show(els.pw2,false);});
      bus.on('phase', function (d) { if (els.bp) show(els.bp,false); if (d.phase === 'reveal') show(els.pw2, false); });
      bus.on('mode', function (d) { page = 0; if (d.mode === 'title') buildMenu(); show(els.pw2, false); lobbyHud(); });
      var n = 0; bus.on('frame', function () { if (G.lobby || !els.lobby.classList.contains('hide')) lobbyHud(); if (++n % 12 === 0) slotTimers(); });
      bus.on('wheel', function (d) { var ok = G.me && G.me.team === 'cat' && !G.me.out && G.state && G.state.phase !== 'reveal'; if (d.open && ok) { vx=vy=0; hover = amtPose = null; drawWheel(); show(els.pw2, true); } else if (!d.open && !els.pw2.classList.contains('hide')) { if (hover) pick(hover); else show(els.pw2, false); } });
      var vx = 0, vy = 0; window.addEventListener('mousemove', function (e) { if (els.pw2.classList.contains('hide') || !(e.movementX || e.movementY)) return; if (document.pointerLockElement == null && !e.buttons && e.target && e.target.closest && e.target.closest('.pw2')) return; vx = Math.max(-160, Math.min(160, vx + e.movementX)); vy = Math.max(-160, Math.min(160, vy + e.movementY)); if (Math.hypot(vx, vy) < 45) return; var a = Math.atan2(vy, vx), best = null, bd = 9; els.pw2.querySelectorAll('.seg').forEach(function (b) { var ba = Math.atan2(parseFloat(b.style.top), parseFloat(b.style.left)), dd = Math.abs(Math.atan2(Math.sin(a - ba), Math.cos(a - ba))); if (dd < bd) { bd = dd; best = b; } }); if (best && best.dataset.pose !== hover) setHover(best); });
      // Under pointer lock the cursor cannot click the ear button.
      window.addEventListener('keydown', function (e) {
        if (els.pw2.classList.contains('hide') || !/^e$/i.test(e.key) || e.ctrlKey || e.metaKey) return;
        e.preventDefault(); e.stopImmediatePropagation();
        if (!e.repeat) els.pw2.querySelector('[data-act=ears]').click();
      }, true);
      window.addEventListener('mousedown', function (e) { if (els.pw2.classList.contains('hide') || e.target.closest?.('.pw2 button,.keycol,.cbar')) return; page = (page + 1) % (SG.POSE_PAGES ? SG.POSE_PAGES.length : 2); hover = null; drawWheel(); e.stopPropagation(); }, true);
      window.addEventListener('wheel', function (e) { if (els.pw2.classList.contains('hide')) return; e.preventDefault(); e.stopPropagation(); scrollAmount(e.deltaY < 0 ? 1 : -1); }, { passive: false, capture: true }); // hold R + scroll: how far the pose goes
      window.addEventListener('keydown',e=>{
        const esc=e.key==='Escape',k=e.key.toLowerCase();
        const eat=()=>{e.stopImmediatePropagation();e.preventDefault();};
        if(esc && e.repeat){eat();return;}
        if(esc && els.closeFind){els.closeFind();eat();return;}
        if(G.menuOpen){
          if(esc){
            if(!E.modal.classList.contains('hide'))show(E.modal,false);
            else resume();
            eat();
          }else e.stopImmediatePropagation();
          return;
        }
        if(esc && els.bp && !els.bp.classList.contains('hide')){show(els.bp,false);eat();return;}
        if(els.hs||els.op){
          if(esc){(els.hs||els.op).remove();els.hs=els.op=null;eat();}
          else e.stopImmediatePropagation();
          return;
        }
        if(e.target.matches?.('input,textarea,select'))return;
        if(e.key==='F3'){eat();G.opts.showFps=!G.opts.showFps;return;}
        if(G.mode!=='play')return;
        if(!G.paint.on&&(G.net?k==='j':k==='b')&&!e.repeat&&(G.lobby||G.me?.team==='cat'&&G.state.phase==='prep')){
          bodyPicker();eat();return;
        }
        if(els.bp&&!els.bp.classList.contains('hide')){e.stopImmediatePropagation();return;}
        if(k==='e'&&!G.paint.on&&(!G.net||G.net.host)&&G.lobby&&!els.hs){openHost();eat();}
      },true);
      els.fps = h('div', 'fps hide', '', root); setInterval(function () { show(els.fps, !!G.opts.showFps); if (G.opts.showFps && G.ft) els.fps.textContent = Math.round(1 / G.ft) + ' fps　' + (G.ft * 1000).toFixed(1) + ' ms　CPU ' + (G.avgWork || 0).toFixed(1) + ' ms　' + (SG.post.sceneCalls || 0) + ' draw'; }, 250);
    }
  };
})();
