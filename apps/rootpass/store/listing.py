# App Store listing for Rootpass (used by scripts/asc_release.py).
# Limits: name ≤ 30, subtitle ≤ 30, keywords ≤ 100, promotional text ≤ 170 characters.
# Rules: no competitor names or trademarks (Construction Master, Pipe Trades Pro, Calculated Industries …)
# in any field; describe only what M1 actually ships (PLAN §16).

EN_DESC = """Rootpass is a pipe layout tool for pipefitters and welders: work out offsets and cut lengths in seconds, then print a 1:1 wrap-around template you can tape to the pipe and trace.

PRINT TEMPLATES AT 1:1
• Fish-mouth (cope) for a branch meeting a header — any size up to the header, 45° to 90°.
• Lateral (Y) branches, with the toe and heel marked on the paper.
• Saddle hole to trace on the header.
• Miter cuts for a turn without an elbow — choose the number of welds.
• Set-on or set-in branches; for set-on, pick the branch wall so the bore is right.
• Prints straight from your iPhone at true size, with a 2-inch check ruler on every sheet. Long templates split across pages with matching ◆ lines to overlap.

OFFSETS AND CUTS
• Offset: travel, run and multiplier for 11¼°, 22½°, 30°, 45°, 60° or any angle, drawn to scale as you type.
• Rolling offset: rise and roll in, true offset, travel and setback out — on a 3D box you can turn with a finger.
• Parallel runs: cutback for each pipe.
• Elbow cut: take-out and heel, centerline and throat marks for cutting long-radius, short-radius and 3R elbows.
• Cut length: center to center minus both take-outs and the root gaps.
• Slope: total drop, drop per foot and angle.
• Feet-inch-fraction calculator with big keys and a paper tape.

PIPE DATA
• Carbon-steel pipe from 1/8" to 48": OD, wall and ID for Sch 10, 40, STD, 80, XS and 160, weight per foot, water per foot, elbow take-outs and NPT thread make-up.

BUILT FOR THE JOB
• Type measurements the way you say them: 8' 6 3/8", 6-3/8 or 250mm.
• Fractions to 1/8, 1/16, 1/32 or 1/64; millimetres alongside if you want.
• Fully offline. No account. No data collected.
• Share any result or template as a clean card.
• 10 languages, including Spanish, switchable inside the app.

ROOTPASS PRO — ONE PAYMENT, NOT A SUBSCRIPTION
Free: every calculator, common pipe sizes, and printing templates for 2" to 4" pipe.
Pro: templates and data for every size up to 48", and templates saved as PDF. Shared with your family.

Rootpass is a layout aid. Always measure and verify before you cut."""

ES_DESC = """Rootpass es una herramienta de trazo para tuberos y soldadores: calcula desvíos y largos de corte en segundos y luego imprime una plantilla 1:1 para envolver el tubo y marcar.

PLANTILLAS A TAMAÑO REAL
• Boca de pescado para un ramal que entra al cabezal, de 45° a 90°.
• Ramales laterales (Y), con la punta y el talón marcados en el papel.
• Agujero de montura para trazar en el cabezal.
• Cortes a inglete para una curva sin codo; elige cuántas soldaduras.
• Ramal montado o insertado; en montado eliges la pared del ramal para que el diámetro interior sea el correcto.
• Se imprime directo desde tu iPhone a tamaño real, con una regla de 2 pulgadas en cada hoja. Las plantillas largas se dividen en hojas con líneas ◆ para empalmarlas.

DESVÍOS Y CORTES
• Desvío: recorrido, avance y multiplicador para 11¼°, 22½°, 30°, 45°, 60° o cualquier ángulo, dibujado a escala mientras escribes.
• Desvío rodante: elevación y rodado; desvío real, recorrido y retroceso en una caja 3D que giras con el dedo.
• Tubos paralelos: retroceso de cada tubo.
• Corte de codo: descuento y marcas en talón, línea central y garganta para codos de radio largo, corto y 3R.
• Largo de corte: centro a centro menos los descuentos y las separaciones de raíz.
• Pendiente: caída total, caída por pie y ángulo.
• Calculadora de pies, pulgadas y fracciones con teclas grandes y cinta de papel.

DATOS DE TUBERÍA
• Tubo de acero al carbono de 1/8" a 48": DE, pared y DI para cédulas 10, 40, STD, 80, XS y 160, peso por pie, agua por pie, descuentos de codo y entrada de rosca NPT.

HECHA PARA LA OBRA
• Escribe las medidas como las dices: 8' 6 3/8", 6-3/8 o 250mm.
• Fracciones a 1/8, 1/16, 1/32 o 1/64, y milímetros si quieres.
• Funciona sin conexión. Sin cuenta. No recopila datos.
• Comparte cualquier resultado o plantilla como tarjeta.
• 10 idiomas, se cambian dentro de la app.

ROOTPASS PRO — UN SOLO PAGO, NO ES SUSCRIPCIÓN
Gratis: todas las calculadoras, los diámetros comunes e imprimir plantillas de 2" a 4".
Pro: plantillas y datos para todos los diámetros hasta 48" y plantillas en PDF. Se comparte con tu familia.

Rootpass es una ayuda de trazo. Mide y verifica siempre antes de cortar."""

def short(intro, bullets, pro, note):
    return intro + "\n\n" + "\n".join("• " + b for b in bullets) + "\n\n" + pro + "\n\n" + note

LOCALES = {
    "en-US": ("Rootpass: Pipe Fitter Calc", "Offsets & 1:1 pipe templates",
              "rolling,offset,fishmouth,cope,saddle,miter,welder,pipefitting,takeout,fraction,feet,inch,layout,tee",
              "Work out offsets in seconds and print 1:1 fish-mouth, saddle and miter templates. One payment, no subscription, works offline.",
              EN_DESC),
    "es-MX": ("Rootpass: Calculadora Tubero", "Desvíos y plantillas de tubo",
              "desvio,rodante,boca de pescado,montura,inglete,soldador,tuberia,plantilla,pulgadas,codo,trazo",
              "Calcula desvíos en segundos e imprime plantillas 1:1 de boca de pescado, montura e inglete. Un solo pago, sin suscripción, sin conexión.",
              ES_DESC),
    "zh-Hant": ("Rootpass：管工計算", "偏移計算與 1:1 管道樣板",
                "管工,焊工,偏移,滾動偏移,魚嘴,馬鞍,斜接,樣板,放樣,彎頭,下料,英寸,分數,配管",
                "幾秒算出偏移，並直接列印 1:1 魚嘴、馬鞍與斜接樣板。一次付費、不訂閱、離線可用。",
                short("Rootpass 是給管工與焊工的放樣工具：幾秒算出偏移與下料長度，再列印 1:1 纏繞樣板，貼在管上直接畫線。",
                      ["1:1 列印魚嘴、斜三通（標示趾端與跟端）、馬鞍開孔、斜接樣板；騎座式可選支管壁厚。每頁附 2 英寸校準尺，長樣板以 ◆ 線拼接。",
                       "偏移、滾動偏移（可旋轉的 3D 方塊）、平行管後退量、彎頭切割與扣減長度、下料長度、坡度。",
                       "英尺英寸分數計算器，大按鍵、帶紙帶記錄。",
                       "碳鋼管資料 1/8\"–48\"：外徑、壁厚、內徑、每英尺重量、彎頭扣減、NPT 旋入量。",
                       "可輸入 8' 6 3/8\"、6-3/8 或 250mm；完全離線、免帳號、不收集資料；10 種語言。"],
                      "Rootpass Pro 一次付費、不是訂閱：解鎖所有管徑到 48\" 的樣板與資料，並可存成 PDF。可家人共享。免費版包含所有計算器，並可列印 2\"–4\" 樣板。",
                      "Rootpass 是放樣輔助工具，下料前請務必實測核對。")),
    "zh-Hans": ("Rootpass：管工计算", "偏移计算与 1:1 管道样板",
                "管工,焊工,偏移,滚动偏移,鱼嘴,马鞍,斜接,样板,放样,弯头,下料,英寸,分数,配管",
                "几秒算出偏移，并直接打印 1:1 鱼嘴、马鞍与斜接样板。一次付费、不订阅、离线可用。",
                short("Rootpass 是给管工与焊工的放样工具：几秒算出偏移与下料长度，再打印 1:1 缠绕样板，贴在管上直接画线。",
                      ["1:1 打印鱼嘴、斜三通（标示趾端与跟端）、马鞍开孔、斜接样板；骑座式可选支管壁厚。每页附 2 英寸校准尺，长样板用 ◆ 线拼接。",
                       "偏移、滚动偏移（可旋转的 3D 方块）、平行管后退量、弯头切割与扣减长度、下料长度、坡度。",
                       "英尺英寸分数计算器，大按键、带纸带记录。",
                       "碳钢管数据 1/8\"–48\"：外径、壁厚、内径、每英尺重量、弯头扣减、NPT 旋入量。",
                       "可输入 8' 6 3/8\"、6-3/8 或 250mm；完全离线、免账号、不收集数据；10 种语言。"],
                      "Rootpass Pro 一次付费、不是订阅：解锁所有管径到 48\" 的样板与数据，并可保存为 PDF。可家人共享。免费版包含所有计算器，并可打印 2\"–4\" 样板。",
                      "Rootpass 是放样辅助工具，下料前请务必实测核对。")),
    "ja": ("Rootpass: 配管オフセット計算", "オフセットと原寸の配管型紙",
           "配管,溶接,オフセット,ローリング,魚口,鞍形,マイター,型紙,けがき,エルボ,切断長,インチ,分数",
           "オフセットを数秒で計算し、魚口・鞍形・マイターの原寸型紙をそのまま印刷。買い切り、サブスクなし、オフライン対応。",
           short("Rootpass は配管工・溶接工のためのけがきツールです。オフセットと切断長を数秒で出し、管に巻いてなぞれる原寸の型紙を印刷できます。",
                 ["魚口・Y 分岐（トウとヒールを表示）・鞍形開口・マイターの型紙を原寸で印刷。セットオンは枝管の肉厚を選べます。各ページに 2 インチの確認スケール、長い型紙は ◆ 線で貼り合わせ。",
                  "オフセット、ローリングオフセット（指で回せる 3D ボックス）、平行配管、エルボ切断と取り代、切断長、勾配。",
                  "大きなキーと記録テープ付きのフィート・インチ・分数電卓。",
                  "炭素鋼管データ 1/8\"〜48\"：外径・肉厚・内径・重量・エルボ取り代・NPT ねじ込み代。",
                  "8' 6 3/8\"、6-3/8、250mm のように入力可能。完全オフライン、アカウント不要、データ収集なし。10 言語対応。"],
                 "Rootpass Pro は買い切り（サブスクではありません）：48\" までの全サイズの型紙とデータ、PDF 保存。ファミリー共有対応。無料版でもすべての計算と 2\"〜4\" の型紙印刷が使えます。",
                 "Rootpass はけがきの補助です。切断前に必ず実測して確認してください。")),
    "ko": ("Rootpass: 배관 오프셋 계산", "오프셋 계산과 1:1 배관 템플릿",
           "배관,용접,오프셋,롤링,피시마우스,새들,마이터,템플릿,레이아웃,엘보,절단,인치,분수",
           "오프셋을 몇 초 만에 계산하고 피시마우스·새들·마이터 템플릿을 1:1로 인쇄하세요. 한 번 결제, 구독 없음, 오프라인 작동.",
           short("Rootpass는 배관공과 용접공을 위한 레이아웃 도구입니다. 오프셋과 절단 길이를 몇 초 만에 구하고, 관에 감아 그릴 수 있는 1:1 템플릿을 인쇄하세요.",
                 ["피시마우스, 래터럴(토·힐 표시), 새들 구멍, 마이터 템플릿을 1:1로 인쇄. 세트온은 분기관 두께 선택. 페이지마다 2인치 확인 자, 긴 템플릿은 ◆ 선으로 이어 붙임.",
                  "오프셋, 롤링 오프셋(손가락으로 돌리는 3D 상자), 평행 배관, 엘보 절단·테이크아웃, 절단 길이, 구배.",
                  "큰 키와 기록 테이프가 있는 피트·인치·분수 계산기.",
                  "탄소강관 데이터 1/8\"~48\": 외경, 두께, 내경, 무게, 엘보 테이크아웃, NPT 체결 길이.",
                  "8' 6 3/8\", 6-3/8, 250mm처럼 입력. 완전 오프라인, 계정 불필요, 데이터 수집 없음. 10개 언어."],
                 "Rootpass Pro는 한 번 결제(구독 아님): 48\"까지 모든 규격의 템플릿과 데이터, PDF 저장. 가족 공유 지원. 무료로도 모든 계산과 2\"~4\" 템플릿 인쇄가 가능합니다.",
                 "Rootpass는 레이아웃 보조 도구입니다. 자르기 전에 꼭 실측해 확인하세요.")),
    "de-DE": ("Rootpass: Rohrleitungsbau", "Rohrversatz & 1:1-Schablonen",
              "rohrleger,schweißer,versatz,raumversatz,fischmaul,sattel,gehrung,schablone,anriss,bogen,zoll,abzweig",
              "Rohrversätze in Sekunden berechnen und Fischmaul-, Sattel- und Gehrungsschablonen 1:1 drucken. Einmal zahlen, kein Abo, offline.",
              short("Rootpass ist ein Anreiß-Werkzeug für Rohrleger und Schweißer: Versätze und Zuschnittlängen in Sekunden, dann eine 1:1-Wickelschablone drucken, ums Rohr legen und anreißen.",
                    ["1:1-Schablonen für Fischmaul, schrägen Abzweig (Spitze und Ferse markiert), Sattelausschnitt und Gehrung; aufgesetzte Abzweige mit wählbarer Wand. 2-Zoll-Prüflineal auf jeder Seite, lange Schablonen mit ◆-Linien zum Überlappen.",
                     "Versatz, Raumversatz (3D-Box zum Drehen), Parallelleitungen, Bogen kürzen mit Abzugsmaß, Zuschnittlänge, Gefälle.",
                     "Fuß-Zoll-Bruch-Rechner mit großen Tasten und Papierstreifen.",
                     "C-Stahl-Rohrdaten 1/8\" bis 48\": AD, Wand, ID, Gewicht, Bogen-Abzugsmaße, NPT-Einschraublänge.",
                     "Eingabe wie gesprochen: 8' 6 3/8\", 6-3/8 oder 250mm. Komplett offline, kein Konto, keine Datenerhebung. 10 Sprachen."],
                    "Rootpass Pro – einmal zahlen, kein Abo: Schablonen und Daten für alle Größen bis 48\" und PDF-Export. Familienfreigabe. Gratis: alle Rechner und Schablonen für 2\" bis 4\".",
                    "Rootpass ist eine Anreißhilfe. Vor dem Schneiden immer nachmessen.")),
    "fr-FR": ("Rootpass : calcul tuyauterie", "Dévoiements et gabarits 1:1",
              "tuyauteur,soudeur,dévoiement,gueule de loup,selle,onglet,gabarit,traçage,coude,piquage,pouce",
              "Calculez vos dévoiements en quelques secondes et imprimez des gabarits gueule de loup, selle et onglet à l’échelle 1:1. Un seul paiement.",
              short("Rootpass est un outil de traçage pour tuyauteurs et soudeurs : dévoiements et longueurs de coupe en quelques secondes, puis un gabarit 1:1 à enrouler autour du tube pour tracer.",
                    ["Gabarits 1:1 gueule de loup, piquage oblique (pointe et talon indiqués), trou de selle et onglet ; piquage posé avec choix de la paroi. Règle de contrôle de 2 pouces sur chaque page, gabarits longs raccordés par des traits ◆.",
                     "Dévoiement, dévoiement en biais (boîte 3D à faire tourner), tubes parallèles, coupe de coude et encombrement, longueur de coupe, pente.",
                     "Calculatrice pieds-pouces-fractions avec grandes touches et bande papier.",
                     "Données tubes acier carbone de 1/8\" à 48\" : DE, paroi, DI, poids, encombrements de coudes, vissage NPT.",
                     "Saisie naturelle : 8' 6 3/8\", 6-3/8 ou 250mm. Hors ligne, sans compte, aucune donnée collectée. 10 langues."],
                    "Rootpass Pro — un seul paiement, pas d’abonnement : gabarits et données pour toutes les tailles jusqu’à 48\" et export PDF. Partage familial. Gratuit : tous les calculs et les gabarits de 2\" à 4\".",
                    "Rootpass est une aide au traçage. Mesurez toujours avant de couper.")),
    "pt-BR": ("Rootpass: Cálculo de Tubulação", "Desvios e gabaritos 1:1",
              "encanador,soldador,desvio,boca de lobo,sela,meia esquadria,gabarito,traçagem,cotovelo,polegada",
              "Calcule desvios em segundos e imprima gabaritos 1:1 de boca de lobo, sela e meia-esquadria. Pagamento único, sem assinatura, offline.",
              short("O Rootpass é uma ferramenta de traçagem para encanadores industriais e soldadores: desvios e comprimentos de corte em segundos e um gabarito 1:1 para enrolar no tubo e riscar.",
                    ["Gabaritos 1:1 de boca de lobo, derivação em Y (ponta e calcanhar marcados), furo de sela e meia-esquadria; derivação sobreposta com escolha da parede. Régua de 2 polegadas em cada página e linhas ◆ para emendar folhas.",
                     "Desvio, desvio rolante (caixa 3D que gira com o dedo), tubos paralelos, corte de cotovelo e desconto, comprimento de corte, inclinação.",
                     "Calculadora de pés, polegadas e frações com teclas grandes e fita.",
                     "Dados de tubo de aço-carbono de 1/8\" a 48\": DE, parede, DI, peso, descontos de cotovelo, engate NPT.",
                     "Digite como fala: 8' 6 3/8\", 6-3/8 ou 250mm. Totalmente offline, sem conta, sem coleta de dados. 10 idiomas."],
                    "Rootpass Pro — pagamento único, não é assinatura: gabaritos e dados para todas as bitolas até 48\" e PDF. Compartilhamento familiar. Grátis: todas as calculadoras e gabaritos de 2\" a 4\".",
                    "O Rootpass é um auxílio de traçagem. Meça sempre antes de cortar.")),
    "it": ("Rootpass: calcolo tubisti", "Sfalsamenti e dime 1:1",
           "tubista,saldatore,sfalsamento,bocca di lupo,sella,fetta,dima,tracciatura,curva,innesto,pollici",
           "Calcola gli sfalsamenti in pochi secondi e stampa dime 1:1 a bocca di lupo, sella e fetta. Un solo pagamento, niente abbonamento, offline.",
           short("Rootpass è uno strumento di tracciatura per tubisti e saldatori: sfalsamenti e lunghezze di taglio in pochi secondi, poi una dima 1:1 da avvolgere sul tubo e tracciare.",
                 ["Dime 1:1 a bocca di lupo, innesto obliquo (punta e tallone indicati), foro a sella e giunto a fetta; innesto appoggiato con scelta della parete. Righello di 2 pollici su ogni pagina, dime lunghe unite con linee ◆.",
                  "Sfalsamento, sfalsamento spaziale (box 3D da ruotare), tubi paralleli, taglio curva e ingombro, lunghezza di taglio, pendenza.",
                  "Calcolatrice piedi-pollici-frazioni con tasti grandi e nastro.",
                  "Dati tubi in acciaio al carbonio da 1/8\" a 48\": DE, parete, DI, peso, ingombri curve, avvitamento NPT.",
                  "Scrivi come parli: 8' 6 3/8\", 6-3/8 o 250mm. Completamente offline, nessun account, nessun dato raccolto. 10 lingue."],
                 "Rootpass Pro — un solo pagamento, non un abbonamento: dime e dati per tutti i diametri fino a 48\" e PDF. Condivisione in famiglia. Gratis: tutti i calcoli e le dime da 2\" a 4\".",
                 "Rootpass è un aiuto alla tracciatura. Misura sempre prima di tagliare.")),
}

SHOT_DIRS = {"en-US": "en-US", "es-MX": "es-MX", "zh-Hant": "zh-Hant", "ja": "ja", "de-DE": "de-DE"}

REVIEW_NOTES = ("No account, server or purchase is needed to test. The first screen is the offset calculator with a worked answer. "
                "What makes Rootpass different from a plain calculator is the Templates tab: it draws 1:1 wrap-around cutting "
                "templates (fish-mouth, lateral, saddle hole, miter) and prints them at true size through the system print sheet. "
                "Printing a 2\"–4\" template is free, so the full feature can be tried without buying. "
                "Pro (one-time, non-consumable) unlocks every pipe size to 48\" and PDF export; Restore Purchases is on the paywall. "
                "The app makes no network requests and collects no data.")

IAP_REVIEW_NOTE = ("Non-consumable one-time unlock: templates and pipe data for every size up to 48 inches, and saving templates as PDF. "
                   "To see the paywall, open Templates and tap Save PDF, or open Settings › Rootpass Pro.")

if __name__ == "__main__":
    for loc, (name, sub, kw, promo, desc) in LOCALES.items():
        assert len(name) <= 30, (loc, "name", len(name), name)
        assert len(sub) <= 30, (loc, "subtitle", len(sub), sub)
        assert len(kw) <= 100, (loc, "keywords", len(kw))
        assert len(promo) <= 170, (loc, "promo", len(promo))
        assert len(desc) <= 4000, (loc, "desc", len(desc))
        low = (name + sub + kw + promo + desc).lower()
        for bad in ["construction master", "pipe trades", "calculated industries"]:
            assert bad not in low, (loc, bad)
    print("listing OK:", len(LOCALES), "locales")
