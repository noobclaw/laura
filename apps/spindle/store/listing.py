# App Store listing for Spindle (used by scripts/asc_release.py).
# Limits: name ≤ 30, subtitle ≤ 30, keywords ≤ 100, promotional text ≤ 170 characters.
# No "Synology" in name, subtitle or keywords (trademark); the description names it only as compatibility.

EN_DESC = """Spindle plays the music you keep on your NAS or server — and makes it look like a record shelf again.

ADD YOUR SERVER IN A MINUTE
• WebDAV: works with Synology (WebDAV Server), QNAP, Nextcloud, rclone and most home servers.
• Any folder in the Files app: this iPhone, iCloud Drive, or an SMB server you connected in Files.
• Not ready yet? A demo shelf with eight short pieces is there from the first launch.

YOUR LIBRARY, INSTANTLY
• Albums appear as soon as the folders are listed, then tags and artwork fill in quietly in the background.
• Artwork is kept on your iPhone, so it’s still there after a restart or a network change.
• Search every source at once: songs, albums, artists.

PLAYBACK THAT KEEPS GOING
• Picks up again after calls and notifications, and quietly reconnects a stalled stream at the same spot.
• Lock screen and Control Center controls, AirPlay, shuffle and repeat, a queue you can reorder.
• Pauses when you unplug your headphones.

TAKE IT WITH YOU
• Download albums and playlists for offline listening.
• Playlists that mix songs from different servers.

SHARE YOUR SHELF
• A record-shelf card or a “listening now” card — without server names or addresses.

PRIVATE BY DESIGN
• No account. Spindle collects no data. Passwords stay in your iPhone’s Keychain; music goes straight from your server to you.
• 10 languages, switchable inside the app.

SPINDLE PRO — ONE PAYMENT, NOT A SUBSCRIPTION
Free: one server or folder plus the demo shelf, two playlists, 20 offline songs.
Pro: unlimited sources, playlists and offline songs, plus a sleep timer with a gentle fade. Shared with your family.

Spindle plays MP3, AAC/M4A, ALAC, FLAC, WAV and AIFF. Synology and QNAP are trademarks of their owners; Spindle is not affiliated with them."""

# locale: (name, subtitle, keywords, promotional text, description or None for EN_DESC)
LOCALES = {
    "en-US": ("Spindle: NAS Music Player", "NAS, WebDAV & offline music",
              "nas,webdav,smb,flac,music player,offline,server,private cloud,home server,library,lossless,stream",
              "Your own music, from your own server, on a shelf that looks like records. No account, no subscription, no data collected.",
              None),
    "zh-Hant": ("Spindle：NAS 音樂播放器", "NAS、WebDAV 與離線音樂",
                "NAS,WebDAV,SMB,FLAC,音樂播放器,離線,伺服器,無損,串流,曲庫,家用伺服器,私有雲,黑膠",
                "你自己的音樂，從你自己的伺服器，排成一整排唱片。不用帳號、不用訂閱、不收集任何資料。",
                """Spindle 播放你存在 NAS 或伺服器上的音樂，並把它們重新排成一整排唱片。

一分鐘接上你的伺服器
• WebDAV：支援 Synology（WebDAV Server）、QNAP、Nextcloud、rclone 等大多數家用伺服器。
• 「檔案」App 裡的任何資料夾：這支 iPhone、iCloud 雲碟，或你在「檔案」連上的 SMB 伺服器。
• 還沒準備好？第一次打開就有 8 首示範曲的唱片架。

曲庫立即可用
• 列出資料夾後專輯就出現，標籤和封面在背景慢慢補齊。
• 封面存在 iPhone 上，重開機或換網路也不會消失。
• 一次搜尋所有來源：歌曲、專輯、演出者。

播放不中斷
• 來電和通知後自動接著播，串流卡住會在原位置悄悄重連。
• 鎖定畫面與控制中心、AirPlay、隨機與重複、可排序的播放佇列。
• 拔掉耳機自動暫停。

帶著走
• 下載專輯和播放清單離線聽。
• 播放清單可以混合不同伺服器的歌。

分享你的唱片架
• 唱片架卡片或「正在聽」卡片，不會出現伺服器名稱或位址。

隱私優先
• 不用帳號，Spindle 不收集任何資料。密碼只存在 iPhone 的鑰匙圈，音樂直接從你的伺服器傳到你手上。
• 10 種語言，App 內切換。

SPINDLE PRO：一次買斷，不是訂閱
免費：一個伺服器或資料夾加示範唱片架、2 個播放清單、20 首離線歌曲。
Pro：來源、播放清單、離線歌曲無限，外加會慢慢淡出的睡眠定時。可與家人共享。

支援 MP3、AAC/M4A、ALAC、FLAC、WAV、AIFF。Synology 與 QNAP 為其各自擁有者的商標，Spindle 與其無關聯。"""),
    "zh-Hans": ("Spindle：NAS 音乐播放器", "NAS、WebDAV 与离线音乐",
                "NAS,WebDAV,SMB,FLAC,音乐播放器,离线,服务器,无损,串流,曲库,家用服务器,私有云,黑胶",
                "你自己的音乐，来自你自己的服务器，排成一整排唱片。不用账号、不用订阅、不收集任何数据。",
                """Spindle 播放你存在 NAS 或服务器上的音乐，并把它们重新排成一整排唱片。

一分钟连上你的服务器
• WebDAV：支持 Synology（WebDAV Server）、QNAP、Nextcloud、rclone 等大多数家用服务器。
• “文件”App 里的任何文件夹：这台 iPhone、iCloud 云盘，或你在“文件”里连接的 SMB 服务器。
• 还没准备好？第一次打开就有 8 首示范曲的唱片架。

曲库立即可用
• 列出文件夹后专辑就出现，标签和封面在后台慢慢补齐。
• 封面保存在 iPhone 上，重启或换网络也不会丢。
• 一次搜索所有来源：歌曲、专辑、艺人。

播放不中断
• 来电和通知后自动继续播放，串流卡住会在原位置悄悄重连。
• 锁屏与控制中心、AirPlay、随机与重复、可排序的播放队列。
• 拔掉耳机自动暂停。

随身带走
• 下载专辑和播放列表离线收听。
• 播放列表可以混合不同服务器的歌曲。

分享你的唱片架
• 唱片架卡片或“正在听”卡片，不会显示服务器名称或地址。

隐私优先
• 不用账号，Spindle 不收集任何数据。密码只保存在 iPhone 的钥匙串，音乐直接从你的服务器传到你手上。
• 10 种语言，App 内切换。

SPINDLE PRO：一次买断，不是订阅
免费：一个服务器或文件夹加示范唱片架、2 个播放列表、20 首离线歌曲。
Pro：来源、播放列表、离线歌曲无限，外加会慢慢淡出的睡眠定时。可与家人共享。

支持 MP3、AAC/M4A、ALAC、FLAC、WAV、AIFF。Synology 与 QNAP 为其各自所有者的商标，Spindle 与其无关联。"""),
    "ja": ("Spindle：NAS 音楽プレーヤー", "NAS・WebDAV・オフライン再生",
           "NAS,WebDAV,SMB,FLAC,音楽プレーヤー,オフライン,サーバー,ハイレゾ,ロスレス,ライブラリ,ホームサーバー,レコード",
           "自分の音楽を、自分のサーバーから、レコード棚のように。アカウント不要、サブスクなし、データ収集なし。",
           """Spindle は NAS やサーバーに保存した音楽を再生し、もう一度レコード棚のように並べます。

1 分でサーバーを追加
• WebDAV：Synology（WebDAV Server）、QNAP、Nextcloud、rclone など多くの家庭用サーバーに対応。
• 「ファイル」App のフォルダ：この iPhone、iCloud Drive、「ファイル」で接続した SMB サーバー。
• まだ準備ができていなくても、最初から 8 曲のデモ棚があります。

すぐ使えるライブラリ
• フォルダを読み込むとすぐアルバムが並び、タグとアートワークはバックグラウンドで補完。
• アートワークは iPhone に保存されるので、再起動やネットワーク切り替え後も消えません。
• すべてのソースを一度に検索：曲、アルバム、アーティスト。

止まらない再生
• 電話や通知のあとも再生を再開、ストリームが止まっても同じ位置で静かに再接続。
• ロック画面とコントロールセンター、AirPlay、シャッフルとリピート、並べ替えできるキュー。
• ヘッドフォンを抜くと一時停止。

持ち歩く
• アルバムやプレイリストをダウンロードしてオフライン再生。
• 複数のサーバーの曲を混ぜたプレイリスト。

棚をシェア
• レコード棚カードや「再生中」カード。サーバー名やアドレスは表示されません。

プライバシー重視
• アカウント不要、Spindle はデータを一切収集しません。パスワードは iPhone のキーチェーンにだけ保存され、音楽はサーバーから直接届きます。
• アプリ内で 10 言語を切り替え。

SPINDLE PRO：買い切り、サブスクではありません
無料：サーバーまたはフォルダ 1 つとデモ棚、プレイリスト 2 つ、オフライン 20 曲。
Pro：ソース・プレイリスト・オフライン曲が無制限、ゆっくりフェードするスリープタイマー付き。ファミリー共有対応。

MP3、AAC/M4A、ALAC、FLAC、WAV、AIFF に対応。Synology と QNAP は各社の商標であり、Spindle とは無関係です。"""),
    "ko": ("Spindle: NAS 음악 플레이어", "NAS, WebDAV, 오프라인 음악",
           "NAS,WebDAV,SMB,FLAC,음악플레이어,오프라인,서버,무손실,스트리밍,라이브러리,홈서버,개인클라우드",
           "내 음악을, 내 서버에서, 레코드 선반처럼. 계정도 구독도 데이터 수집도 없습니다.",
           """Spindle은 NAS나 서버에 보관한 음악을 재생하고, 다시 레코드 선반처럼 보여 줍니다.

1분 만에 서버 추가
• WebDAV: Synology(WebDAV Server), QNAP, Nextcloud, rclone 등 대부분의 가정용 서버 지원.
• 파일 앱의 모든 폴더: 이 iPhone, iCloud Drive, 파일 앱에서 연결한 SMB 서버.
• 아직 준비가 안 됐다면? 처음부터 8곡짜리 데모 선반이 있습니다.

바로 쓰는 라이브러리
• 폴더를 읽자마자 앨범이 나타나고, 태그와 아트워크는 백그라운드에서 채워집니다.
• 아트워크는 iPhone에 저장되어 재시작이나 네트워크 변경 후에도 그대로입니다.
• 모든 소스를 한 번에 검색: 노래, 앨범, 아티스트.

끊기지 않는 재생
• 전화나 알림 후 다시 재생하고, 스트림이 멈추면 같은 위치에서 조용히 재연결합니다.
• 잠금 화면과 제어 센터, AirPlay, 셔플과 반복, 순서를 바꿀 수 있는 대기열.
• 이어폰을 빼면 일시 정지.

들고 다니기
• 앨범과 재생목록을 다운로드해 오프라인으로 듣기.
• 여러 서버의 노래를 섞은 재생목록.

선반 공유
• 레코드 선반 카드나 '지금 듣는 중' 카드. 서버 이름과 주소는 표시되지 않습니다.

개인정보 우선
• 계정 없음. Spindle은 어떤 데이터도 수집하지 않습니다. 비밀번호는 iPhone 키체인에만 저장되고, 음악은 서버에서 바로 전달됩니다.
• 앱 안에서 10개 언어 전환.

SPINDLE PRO: 한 번 구매, 구독 아님
무료: 서버나 폴더 1개와 데모 선반, 재생목록 2개, 오프라인 노래 20곡.
Pro: 소스, 재생목록, 오프라인 노래 무제한, 서서히 줄어드는 수면 타이머. 가족 공유 지원.

MP3, AAC/M4A, ALAC, FLAC, WAV, AIFF 재생. Synology와 QNAP은 각 소유자의 상표이며 Spindle과 무관합니다."""),
    "de-DE": ("Spindle: NAS-Musikplayer", "NAS, WebDAV & Offline-Musik",
              "nas,webdav,smb,flac,musikplayer,offline,server,heimserver,private cloud,mediathek,lossless,streaming",
              "Deine Musik, von deinem eigenen Server, auf einem Regal voller Platten. Kein Konto, kein Abo, keine Datensammlung.",
              """Spindle spielt die Musik, die du auf deinem NAS oder Server hast – und stellt sie wieder wie Platten ins Regal.

SERVER IN EINER MINUTE HINZUFÜGEN
• WebDAV: funktioniert mit Synology (WebDAV Server), QNAP, Nextcloud, rclone und den meisten Heimservern.
• Jeder Ordner in der Dateien-App: dieses iPhone, iCloud Drive oder ein dort verbundener SMB-Server.
• Noch nicht so weit? Ein Demo-Regal mit acht kurzen Stücken ist vom ersten Start an da.

DEINE MEDIATHEK, SOFORT
• Alben erscheinen, sobald die Ordner gelesen sind; Tags und Cover kommen still im Hintergrund dazu.
• Cover bleiben auf deinem iPhone – auch nach Neustart oder Netzwechsel.
• Alle Quellen auf einmal durchsuchen: Titel, Alben, Interpreten.

WIEDERGABE, DIE WEITERLÄUFT
• Läuft nach Anrufen und Mitteilungen weiter und verbindet einen hängenden Stream an derselben Stelle neu.
• Sperrbildschirm und Kontrollzentrum, AirPlay, Zufall und Wiederholen, sortierbare Warteschlange.
• Pausiert, wenn du die Kopfhörer abziehst.

FÜR UNTERWEGS
• Alben und Playlists für offline laden.
• Playlists mit Titeln von verschiedenen Servern.

DEIN REGAL TEILEN
• Eine Regal-Karte oder eine „Läuft gerade“-Karte – ohne Servernamen oder Adressen.

PRIVAT VON GRUND AUF
• Kein Konto. Spindle sammelt keine Daten. Passwörter bleiben im Schlüsselbund deines iPhone; die Musik kommt direkt von deinem Server.
• 10 Sprachen, direkt in der App umschaltbar.

SPINDLE PRO – EINMAL ZAHLEN, KEIN ABO
Gratis: ein Server oder Ordner plus Demo-Regal, zwei Playlists, 20 Offline-Titel.
Pro: unbegrenzt Quellen, Playlists und Offline-Titel, dazu ein Schlaftimer mit sanftem Ausblenden. Mit der Familie teilbar.

Spielt MP3, AAC/M4A, ALAC, FLAC, WAV und AIFF. Synology und QNAP sind Marken ihrer Inhaber; Spindle steht in keiner Verbindung zu ihnen."""),
    "fr-FR": ("Spindle : lecteur NAS", "NAS, WebDAV, écoute hors ligne",
              "nas,webdav,smb,flac,lecteur,musique,hors ligne,serveur,cloud privé,bibliothèque,lossless,vinyle",
              "Votre musique, depuis votre propre serveur, rangée comme des vinyles. Sans compte, sans abonnement, sans collecte de données.",
              """Spindle lit la musique que vous gardez sur votre NAS ou votre serveur – et la range à nouveau comme une étagère de vinyles.

AJOUTEZ VOTRE SERVEUR EN UNE MINUTE
• WebDAV : compatible Synology (WebDAV Server), QNAP, Nextcloud, rclone et la plupart des serveurs domestiques.
• N’importe quel dossier de l’app Fichiers : cet iPhone, iCloud Drive ou un serveur SMB connecté dans Fichiers.
• Pas encore prêt ? Une étagère de démo avec huit courts morceaux est là dès le premier lancement.

VOTRE BIBLIOTHÈQUE, TOUT DE SUITE
• Les albums apparaissent dès que les dossiers sont lus ; tags et pochettes se complètent en arrière-plan.
• Les pochettes restent sur votre iPhone, même après un redémarrage ou un changement de réseau.
• Cherchez dans toutes les sources à la fois : titres, albums, artistes.

UNE LECTURE QUI CONTINUE
• Reprend après les appels et notifications, et se reconnecte discrètement au même endroit si le flux cale.
• Écran verrouillé et Centre de contrôle, AirPlay, aléatoire et répétition, file d’attente réorganisable.
• Pause quand vous débranchez les écouteurs.

EMPORTEZ-LA
• Téléchargez albums et playlists pour l’écoute hors ligne.
• Des playlists qui mélangent plusieurs serveurs.

PARTAGEZ VOTRE ÉTAGÈRE
• Une carte étagère ou « en écoute » – sans nom ni adresse de serveur.

CONFIDENTIEL PAR NATURE
• Pas de compte. Spindle ne collecte aucune donnée. Les mots de passe restent dans le trousseau de votre iPhone ; la musique vient directement de votre serveur.
• 10 langues, à changer dans l’app.

SPINDLE PRO – UN SEUL PAIEMENT, PAS D’ABONNEMENT
Gratuit : un serveur ou dossier plus l’étagère de démo, deux playlists, 20 titres hors ligne.
Pro : sources, playlists et titres hors ligne illimités, plus une minuterie de sommeil avec fondu. Partage familial.

Lit MP3, AAC/M4A, ALAC, FLAC, WAV et AIFF. Synology et QNAP sont des marques de leurs propriétaires ; Spindle n’y est pas affilié."""),
    "es-ES": ("Spindle: reproductor NAS", "NAS, WebDAV y música offline",
              "nas,webdav,smb,flac,reproductor,música,offline,servidor,nube privada,biblioteca,sin pérdida",
              "Tu propia música, desde tu propio servidor, en una estantería de vinilos. Sin cuenta, sin suscripción, sin recopilar datos.",
              """Spindle reproduce la música que guardas en tu NAS o servidor, y la vuelve a ordenar como una estantería de vinilos.

AÑADE TU SERVIDOR EN UN MINUTO
• WebDAV: funciona con Synology (WebDAV Server), QNAP, Nextcloud, rclone y la mayoría de servidores domésticos.
• Cualquier carpeta de la app Archivos: este iPhone, iCloud Drive o un servidor SMB conectado en Archivos.
• ¿Aún no estás listo? Desde el primer día hay una estantería de prueba con ocho piezas cortas.

TU BIBLIOTECA, AL INSTANTE
• Los álbumes aparecen en cuanto se leen las carpetas; etiquetas y portadas se completan en segundo plano.
• Las portadas se guardan en tu iPhone, también tras reiniciar o cambiar de red.
• Busca en todas las fuentes a la vez: canciones, álbumes, artistas.

REPRODUCCIÓN QUE NO SE CORTA
• Sigue tras llamadas y notificaciones, y se reconecta en el mismo punto si el streaming se atasca.
• Pantalla bloqueada y Centro de control, AirPlay, aleatorio y repetición, cola reordenable.
• Se pausa al desconectar los auriculares.

LLÉVALA CONTIGO
• Descarga álbumes y listas para escuchar sin conexión.
• Listas que mezclan canciones de varios servidores.

COMPARTE TU ESTANTERÍA
• Una tarjeta de estantería o de «escuchando ahora», sin nombres ni direcciones de servidor.

PRIVADO POR DISEÑO
• Sin cuenta. Spindle no recopila datos. Las contraseñas quedan en el llavero de tu iPhone; la música va directa de tu servidor a ti.
• 10 idiomas, se cambian dentro de la app.

SPINDLE PRO: UN SOLO PAGO, SIN SUSCRIPCIÓN
Gratis: un servidor o carpeta más la estantería de prueba, dos listas, 20 canciones offline.
Pro: fuentes, listas y canciones offline ilimitadas, y temporizador de sueño con fundido suave. Compartible en familia.

Reproduce MP3, AAC/M4A, ALAC, FLAC, WAV y AIFF. Synology y QNAP son marcas de sus propietarios; Spindle no está afiliado a ellas."""),
    "pt-BR": ("Spindle: player de música NAS", "NAS, WebDAV e música offline",
              "nas,webdav,smb,flac,player,música,offline,servidor,nuvem privada,biblioteca,sem perdas,vinil",
              "Sua própria música, do seu próprio servidor, numa estante de discos. Sem conta, sem assinatura, sem coleta de dados.",
              """O Spindle toca a música que você guarda no seu NAS ou servidor, e a organiza de novo como uma estante de discos.

ADICIONE SEU SERVIDOR EM UM MINUTO
• WebDAV: funciona com Synology (WebDAV Server), QNAP, Nextcloud, rclone e a maioria dos servidores domésticos.
• Qualquer pasta do app Arquivos: este iPhone, o iCloud Drive ou um servidor SMB conectado no Arquivos.
• Ainda não está pronto? Desde a primeira abertura há uma estante de demonstração com oito faixas curtas.

SUA BIBLIOTECA, NA HORA
• Os álbuns aparecem assim que as pastas são lidas; tags e capas são completadas em segundo plano.
• As capas ficam no seu iPhone, mesmo depois de reiniciar ou trocar de rede.
• Busque em todas as fontes de uma vez: músicas, álbuns, artistas.

REPRODUÇÃO QUE NÃO PARA
• Retoma após chamadas e notificações e reconecta discretamente no mesmo ponto se o streaming travar.
• Tela bloqueada e Central de Controle, AirPlay, aleatório e repetição, fila reordenável.
• Pausa ao desconectar os fones.

LEVE COM VOCÊ
• Baixe álbuns e playlists para ouvir offline.
• Playlists que misturam músicas de servidores diferentes.

COMPARTILHE SUA ESTANTE
• Um cartão da estante ou de “ouvindo agora”, sem nomes ou endereços de servidor.

PRIVACIDADE EM PRIMEIRO LUGAR
• Sem conta. O Spindle não coleta dados. As senhas ficam nas Chaves do seu iPhone; a música vai direto do seu servidor para você.
• 10 idiomas, alternáveis dentro do app.

SPINDLE PRO: UM PAGAMENTO, SEM ASSINATURA
Grátis: um servidor ou pasta mais a estante de demonstração, duas playlists, 20 músicas offline.
Pro: fontes, playlists e músicas offline ilimitadas, mais timer de sono com fade suave. Compartilhável com a família.

Toca MP3, AAC/M4A, ALAC, FLAC, WAV e AIFF. Synology e QNAP são marcas de seus proprietários; o Spindle não tem afiliação com elas."""),
    "it": ("Spindle: lettore musicale NAS", "NAS, WebDAV e musica offline",
           "nas,webdav,smb,flac,lettore,musica,offline,server,cloud privato,libreria,lossless,streaming",
           "La tua musica, dal tuo server, su uno scaffale di dischi. Nessun account, nessun abbonamento, nessuna raccolta di dati.",
           """Spindle riproduce la musica che tieni sul tuo NAS o server, e la rimette in ordine come uno scaffale di dischi.

AGGIUNGI IL TUO SERVER IN UN MINUTO
• WebDAV: funziona con Synology (WebDAV Server), QNAP, Nextcloud, rclone e la maggior parte dei server domestici.
• Qualsiasi cartella dell’app File: questo iPhone, iCloud Drive o un server SMB collegato in File.
• Non sei ancora pronto? Dal primo avvio c’è uno scaffale demo con otto brevi brani.

LA TUA LIBRERIA, SUBITO
• Gli album compaiono appena le cartelle sono lette; tag e copertine si completano in background.
• Le copertine restano sul tuo iPhone, anche dopo un riavvio o un cambio di rete.
• Cerca in tutte le sorgenti insieme: brani, album, artisti.

RIPRODUZIONE CHE NON SI FERMA
• Riprende dopo chiamate e notifiche e si ricollega nello stesso punto se lo stream si blocca.
• Schermata di blocco e Centro di Controllo, AirPlay, casuale e ripetizione, coda riordinabile.
• Si mette in pausa quando scolleghi le cuffie.

PORTALA CON TE
• Scarica album e playlist per l’ascolto offline.
• Playlist che mescolano brani di server diversi.

CONDIVIDI IL TUO SCAFFALE
• Una scheda dello scaffale o «in ascolto ora», senza nomi o indirizzi dei server.

PRIVACY PRIMA DI TUTTO
• Nessun account. Spindle non raccoglie dati. Le password restano nel portachiavi del tuo iPhone; la musica arriva direttamente dal tuo server.
• 10 lingue, da cambiare nell’app.

SPINDLE PRO: UN SOLO PAGAMENTO, NESSUN ABBONAMENTO
Gratis: un server o cartella più lo scaffale demo, due playlist, 20 brani offline.
Pro: sorgenti, playlist e brani offline illimitati, più un timer di spegnimento con dissolvenza. Condivisione in famiglia.

Riproduce MP3, AAC/M4A, ALAC, FLAC, WAV e AIFF. Synology e QNAP sono marchi dei rispettivi proprietari; Spindle non è affiliato a loro."""),
}

# Screenshot folders uploaded per locale; other locales fall back to en-US.
SHOT_DIRS = {"en-US": "en-US", "zh-Hant": "zh-Hant", "ja": "ja", "de-DE": "de-DE"}

REVIEW_NOTES = ("No account or server is needed to test. On first launch the Demo shelf contains eight short pieces generated "
                "by the app itself (no third-party content); every playback feature works with it: queue, shuffle, lock screen, "
                "offline download, playlists and share cards. To test a server, any WebDAV address can be added with the "
                "'WebDAV server' button at the top of the home screen (or Sources > Add a Source). Spindle Pro is a one-time "
                "non-consumable purchase submitted with this version. To see the paywall without a NAS: Settings (gear on the "
                "home screen) > Spindle Pro opens it directly, with Restore Purchases; or add one folder from Files (On My iPhone) "
                "and then try to add a second source (the demo shelf does not count). Local Network permission is requested only when the user adds a server on "
                "their home network. Photo Library 'add only' is used only to save a share card. The app collects no data and "
                "has no server; privacy policy: https://256btc.com/privacy/spindle/ . A screen recording of the full flow is attached.")

IAP_REVIEW_NOTE = ("Non-consumable one-time unlock: unlimited sources, playlists and offline songs, plus the sleep-timer fade. "
                   "Open Settings > Spindle Pro, or add a second source, to see the paywall. Restore Purchases is on the paywall.")

if __name__ == "__main__":
    for loc, (name, sub, kw, promo, desc) in LOCALES.items():
        assert len(name) <= 30, (loc, "name", len(name), name)
        assert len(sub) <= 30, (loc, "subtitle", len(sub), sub)
        assert len(kw) <= 100, (loc, "keywords", len(kw))
        assert len(promo) <= 170, (loc, "promo", len(promo))
        assert len(desc or EN_DESC) <= 4000, (loc, "description", len(desc or EN_DESC))
        assert not any(t in (name + sub + kw).lower() for t in ("synology", "群暉", "群晖", "시놀로지", "シノロジー", "qnap", "威聯通", "威联通", "큐냅", "nextcloud", "plex")), (loc, "trademark in name/subtitle/keywords")
        print(f"{loc:8} name {len(name):2} sub {len(sub):2} kw {len(kw):3} promo {len(promo):3} desc {len(desc or EN_DESC)}")
