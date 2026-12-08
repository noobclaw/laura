# App Store listing for Lathewise / 车工宝 (used by scripts/asc_release.py).
# Limits: name ≤ 30, subtitle ≤ 30, keywords ≤ 100, promotional text ≤ 170 characters.
# Rules: no competitor app names and no control makers' trademarks in name/subtitle/keywords;
# describe only what M1 ships (PLAN §4/§16).

ZH_DESC = """车工宝是给数控车工的计算与编程工具：图纸上的切点、刀尖补偿后的坐标、粗精车程序，几秒出结果，每一步都画图让你自己核对。

【切点：不限图形】
• 直线、外圆、端面、锥面（角度）、圆弧（到点或给圆心）任意串联，任意拐角加 R 或倒角，所有切点自动算出。
• 两个交点时可一键换另一个解。
• 一键模板：台阶倒圆倒角、球头接外圆、锥面两端倒圆、外圆 R 槽、内孔 R 环槽、盲孔直角 R、凸弧接凹弧。

【刀尖圆弧补偿】
• 整条轮廓偏置，输出假想刀尖坐标，没有 G41/G42 的机床也能直接用；凸角自动走刀尖圆弧。
• 凹圆弧小于刀尖 R、槽比刀窄时直接提示，不给错数。
• 也可输出 G41/G42 程序并提示方位号。

【一键出程序】
• G71 粗车 + G70 精车；轮廓有凹进时自动改用 G73；端面件可选 G72。
• 刀路图画出每一刀粗车。
• 程序格式按 FANUC 式循环，常见国产系统通用；可复制、可分享到电脑。

【螺纹】
• 公制粗细牙、UNC/UNF、55° 管螺纹 G 与 R/Rc、NPT、梯形 Tr、自定义 60°。
• 大径、中径、小径，内外螺纹分别计算；公制 6g/6h/6H/6G 上下限（ISO 965-2 / GB/T 197）。
• 分层进刀表（递减），G92 或 G76 程序，多头螺纹。

【工具（17 个）】
• 锥度：大小头、长度、锥角、锥度比任三求余，含刀尖补偿与进退刀延长。
• 切槽：外圆/内孔 G75、端面 G74；燕尾槽：槽底宽、角点坐标与程序。
• 蜗杆：模数蜗杆全部尺寸（齿顶宽 0.843m、齿根槽宽 0.697m、法向齿厚），左右切削程序与宏程序，多头。
• 滚花（GB/T 6403.3）：滚花前直径，自动选整数齿避免乱纹。
• 八字油槽、深孔钻（递减啄深、全退排屑）宏程序。
• 孔轴配合 ISO 286 / GB/T 1800：78 个公差带，上下偏差、极限尺寸、间隙/过盈。
• 椭圆、抛物线：宏程序或直线逼近点。
• 三角函数、解三角形、对角（四方/六方）、重量、转速与进给、粗糙度、G/M 代码速查、刀尖方位号。

【程序编辑】
• 生成的程序可直接在手机上改：重新编号（G71/G70 的 P、Q 跟着改）、检查（缺小数点、中文字符、括号不配对、P/Q 指向不存在的段号、缺 M30），保存到作业。

【不登录、一次买断】
• 免费：全部工具、全部模板与切点（4 段以内）、螺纹基本尺寸、作业保存。
• 车工宝 Pro 一次付费，不是会员：轮廓不限段数、刀尖补偿、所有程序生成、螺纹公差与分层、刀路图。可家人共享，换手机用 Apple ID 恢复。
• 完全离线，不收集任何数据。输入自动保存，切到后台不丢。
• 更新只加功能，不删功能。

程序请先在机床上空运行或单段核对后再加工。"""

EN_DESC = """Lathewise is a calculator and programming tool for CNC lathe turners: tangent points from the drawing, nose-radius-compensated coordinates and roughing/finishing programs in seconds — with every step drawn so you can check it.

TANGENT POINTS FOR ANY SHAPE
• Chain lines, diameters, faces, tapers (by angle) and arcs (to a point or by centre) in any order; add R or chamfer to any corner. Every tangent point is solved.
• Two intersections? Switch to the other one with a tap.
• One-tap templates: shoulder with R and chamfers, ball end into a diameter, taper with R at both ends, outer R groove, inner R ring groove, blind bore corner R, convex arc into concave arc.

NOSE RADIUS COMPENSATION
• The whole profile is offset and the imaginary-tip coordinates are output, so programs run on controls without G41/G42. Convex corners get the nose arc.
• Concave arcs smaller than the nose and grooves narrower than the tool are flagged instead of giving wrong numbers.
• Or output G41/G42 with the tip number to enter.

PROGRAMS IN ONE TAP
• G71 roughing + G70 finishing; G73 is chosen automatically when the contour dips; G72 for face work.
• Every roughing pass is drawn.
• FANUC-style cycles read by common controls; copy or share to your PC.

THREADS
• Metric coarse/fine, UNC/UNF, 55° pipe G and R/Rc, NPT, trapezoidal Tr, custom 60°.
• Major, pitch and minor diameters for internal and external threads; metric 6g/6h/6H/6G limits (ISO 965-2).
• Decreasing infeed table, G92 or G76 programs, multi-start threads.

17 TOOLS
• Taper: any three of large Ø, small Ø, length, angle or ratio, with nose compensation and lead-in/run-out.
• Grooving: OD/ID G75, face G74; dovetail grooves with bottom width, corner points and program.
• Worm: every module-worm dimension (0.843m top land, 0.697m root space, normal thickness), left-right cutting program or macro, multi-start.
• Knurling (GB/T 6403.3): blank diameter with a whole number of teeth.
• Figure-8 oil groove and deep-hole drilling (shrinking pecks, full retract).
• Fits ISO 286: 78 tolerance classes, limits, clearance or interference.
• Ellipse and parabola: macro or point list.
• Trig, triangle solver, across corners, weight, speed and feed, roughness, G/M code reference, tip numbers.

PROGRAM EDITOR
• Edit any program on the phone: renumber (G71/G70 P and Q follow), check for missing decimal points, non-ASCII characters, unmatched brackets, missing targets and M30, save to Jobs.

NO ACCOUNT, ONE PAYMENT
• Free: every tool, all templates and tangent points (up to 4 elements), thread basic sizes, saved jobs.
• Lathewise Pro is a one-time purchase, not a subscription: unlimited profiles, nose compensation, all programs, thread limits and infeed, toolpath preview. Family Sharing; restore with your Apple ID.
• Fully offline, no data collected. Inputs are kept automatically.

Always dry-run or single-block a program on your control before cutting."""


def short(intro, bullets, pro, note):
    return intro + "\n\n" + "\n".join("• " + b for b in bullets) + "\n\n" + pro + "\n\n" + note


LOCALES = {
    "zh-Hans": ("车工宝：车床计算器·数控编程", "切点·刀尖补偿·G71程序·螺纹公差",
                "车床,数控车床,编程,切点,刀补,刀尖补偿,螺纹,公差,G71,G76,G92,宏程序,锥度,切槽,圆弧,计算器,CNC,椭圆,车削,粗车",
                "任意轮廓自动算切点，整条刀尖补偿，一键出 G71/G70 程序；螺纹带 6g/6H 公差。一次买断，不登录，不要会员，离线可用。",
                ZH_DESC),
    "zh-Hant": ("車工寶：車床計算器·數控編程", "切點·刀尖補償·G71程式·螺紋公差",
                "車床,數控車床,編程,切點,刀補,刀尖補償,螺紋,公差,G71,G76,G92,巨集,錐度,切槽,圓弧,計算機,CNC,橢圓,車削",
                "任意輪廓自動算切點，整條刀尖補償，一鍵出 G71/G70 程式；螺紋帶 6g/6H 公差。一次買斷、免登入、離線可用。",
                short("車工寶是給數控車工的計算與編程工具：切點、刀尖補償座標、粗精車程式，每一步都畫圖讓你核對。",
                      ["切點不限圖形：直線、外徑、端面、錐面、圓弧任意串聯，拐角可加 R 或倒角；7 個一鍵模板（含內孔 R 環槽、球頭）。",
                       "刀尖圓弧補償：整條輪廓輸出假想刀尖座標，或輸出 G41/G42；刀太大時直接提示。",
                       "一鍵程式：G71/G70，凹進輪廓自動改 G73，端面可選 G72，畫出每一刀粗車。",
                       "螺紋：公制、UNC/UNF、55° 管螺紋、NPT、梯形；公制 6g/6h/6H/6G 上下限；G92/G76 程式。",
                       "工具：錐度、切槽 G75/G74、橢圓與拋物線、三角、對角、重量、轉速進給、粗糙度、G/M 代碼、刀尖方位號。"],
                      "車工寶 Pro 一次付費、不是會員：輪廓不限段數、刀尖補償、所有程式、螺紋公差。可家人共享。",
                      "程式請先空運行或單段核對再加工。")),
    "en-US": ("Lathewise: CNC Lathe Calc", "Tangent points & G71 programs",
              "turning,cnc,lathe,machinist,tangent,nose radius,compensation,thread,g71,g76,g92,taper,groove,gcode",
              "Tangent points for any profile, nose radius compensation for the whole contour and G71/G70 programs in one tap. One payment, no account, offline.",
              EN_DESC),
    "ja": ("Lathewise: 旋盤計算・NC", "接点計算・ノーズR補正・G71",
           "旋盤,NC,CNC,接点,ノーズR,補正,ねじ切り,公差,G71,G76,G92,テーパ,溝入れ,マクロ,円弧,楕円,計算",
           "どんな輪郭でも接点を計算し、輪郭全体のノーズR補正、G71/G70 プログラムをワンタップで。買い切り・アカウント不要・オフライン。",
           short("Lathewise は CNC 旋盤オペレーターのための計算・プログラム作成ツールです。接点、補正後の座標、荒・仕上げプログラムを数秒で。すべて図で確認できます。",
                 ["接点：直線・外径・端面・テーパ・円弧を自由につなぎ、角に R や面取りを追加。7 つのテンプレート。",
                  "ノーズR補正：輪郭全体の仮想刃先座標を出力、または G41/G42。工具が大きすぎる場合は警告。",
                  "プログラム：G71/G70、くぼみのある輪郭は自動で G73、端面は G72。荒加工パスを図示。",
                  "ねじ：メートル・UNC/UNF・管用・NPT・台形。メートルねじ 6g/6h/6H/6G の上下限、G92/G76。",
                  "ツール：テーパ、溝入れ G75/G74、楕円・放物線、三角、対角、重量、回転数と送り、粗さ、G/M コード。"],
                 "Lathewise Pro は買い切り（サブスクではありません）：要素数無制限、ノーズR補正、全プログラム、ねじ公差。ファミリー共有対応。",
                 "加工前に必ず機械でドライランしてください。")),
    "ko": ("Lathewise: CNC 선반 계산", "접점 계산·노즈 R 보정·G71",
           "선반,CNC,접점,노즈,보정,나사,공차,G71,G76,G92,테이퍼,홈,매크로,원호,타원,계산기,가공",
           "어떤 윤곽이든 접점을 계산하고, 윤곽 전체 노즈 R 보정과 G71/G70 프로그램을 한 번에. 한 번 결제, 계정 없음, 오프라인.",
           short("Lathewise는 CNC 선반 작업자를 위한 계산·프로그래밍 도구입니다. 접점, 보정 좌표, 황삭·정삭 프로그램을 몇 초 만에, 모두 그림으로 확인하세요.",
                 ["접점: 직선, 외경, 단면, 테이퍼, 원호를 자유롭게 연결하고 모서리에 R이나 모따기. 템플릿 7개.",
                  "노즈 R 보정: 윤곽 전체의 가상 인선 좌표 또는 G41/G42 출력. 공구가 너무 크면 경고.",
                  "프로그램: G71/G70, 오목한 윤곽은 자동 G73, 단면은 G72. 황삭 패스 표시.",
                  "나사: 미터, UNC/UNF, 관용, NPT, 사다리꼴. 미터 6g/6h/6H/6G 공차, G92/G76.",
                  "도구: 테이퍼, 홈 G75/G74, 타원·포물선, 삼각, 대각, 무게, 회전수·이송, 거칠기, G/M 코드."],
                 "Lathewise Pro는 한 번 결제(구독 아님): 요소 무제한, 노즈 R 보정, 모든 프로그램, 나사 공차. 가족 공유 지원.",
                 "가공 전에 반드시 기계에서 드라이런으로 확인하세요.")),
    "de-DE": ("Lathewise: CNC-Drehen Rechner", "Konturpunkte, SRK & G71",
              "drehen,cnc,drehmaschine,dreher,tangente,schneidenradius,gewinde,toleranz,g71,g76,g92,kegel,einstich",
              "Übergangspunkte für jede Kontur, Schneidenradiuskompensation für die ganze Kontur und G71/G70-Programme per Tipp. Einmal zahlen, kein Konto, offline.",
              short("Lathewise ist ein Rechen- und Programmierwerkzeug für CNC-Dreher: Übergangspunkte, kompensierte Koordinaten und Schrupp-/Schlichtprogramme in Sekunden – alles gezeichnet zum Prüfen.",
                    ["Konturpunkte: Geraden, Durchmesser, Planflächen, Kegel und Bögen frei verketten, jede Ecke mit R oder Fase. 7 Vorlagen.",
                     "Schneidenradiuskompensation: theoretische Spitzenkoordinaten der ganzen Kontur oder G41/G42; Warnung, wenn das Werkzeug zu groß ist.",
                     "Programme: G71/G70, bei Einstichen automatisch G73, Planbearbeitung mit G72; alle Schruppschnitte gezeichnet.",
                     "Gewinde: metrisch, UNC/UNF, Rohrgewinde, NPT, Trapez; metrische Grenzmaße 6g/6h/6H/6G; G92/G76.",
                     "Werkzeuge: Kegel, Einstechen G75/G74, Ellipse und Parabel, Dreiecke, Eckmaß, Gewicht, Drehzahl & Vorschub, Rauheit, G/M-Codes."],
                    "Lathewise Pro – einmal zahlen, kein Abo: unbegrenzte Konturen, SRK, alle Programme, Gewindetoleranzen. Familienfreigabe.",
                    "Programme vor dem Zerspanen immer an der Steuerung prüfen.")),
    "fr-FR": ("Lathewise : calcul tour CN", "Tangences, rayon de bec, G71",
              "tournage,cn,tour,tourneur,tangence,rayon,bec,compensation,filetage,tolérance,g71,g76,g92,cône,gorge",
              "Points de tangence pour tout profil, compensation du rayon de bec sur tout le contour et programmes G71/G70 en un geste. Un seul paiement, hors ligne.",
              short("Lathewise est un outil de calcul et de programmation pour tourneurs CN : tangences, coordonnées compensées et programmes d’ébauche/finition en quelques secondes, tout dessiné pour vérifier.",
                    ["Tangences : enchaînez droites, diamètres, faces, cônes et arcs, R ou chanfrein à chaque angle. 7 modèles.",
                     "Compensation du rayon de bec : coordonnées de pointe théorique sur tout le profil, ou G41/G42 ; alerte si l’outil est trop gros.",
                     "Programmes : G71/G70, G73 automatique si le profil plonge, G72 en dressage ; passes d’ébauche dessinées.",
                     "Filetages : métrique, UNC/UNF, gaz, NPT, trapézoïdal ; tolérances métriques 6g/6h/6H/6G ; G92/G76.",
                     "Outils : cône, rainurage G75/G74, ellipse et parabole, triangles, sur angles, poids, vitesse et avance, rugosité, codes G/M."],
                    "Lathewise Pro — un seul paiement, pas d’abonnement : profils illimités, compensation, tous les programmes, tolérances. Partage familial.",
                    "Vérifiez toujours un programme sur la commande avant d’usiner.")),
    "es-MX": ("Lathewise: Cálculo torno CNC", "Tangencias, radio punta, G71",
              "torno,cnc,tornero,tangencia,radio,punta,compensación,rosca,tolerancia,g71,g76,g92,cono,ranura,macro",
              "Tangencias para cualquier perfil, compensación del radio de punta en todo el contorno y programas G71/G70 en un toque. Un solo pago, sin cuenta, sin conexión.",
              short("Lathewise es una herramienta de cálculo y programación para torneros CNC: tangencias, coordenadas compensadas y programas de desbaste y acabado en segundos, todo dibujado para comprobar.",
                    ["Tangencias: encadena rectas, diámetros, caras, conos y arcos, con R o chaflán en cada esquina. 7 plantillas.",
                     "Compensación del radio de punta: coordenadas de punta teórica en todo el perfil, o G41/G42; aviso si la herramienta es demasiado grande.",
                     "Programas: G71/G70, G73 automático si el perfil tiene entrantes, G72 para caras; cada pasada de desbaste dibujada.",
                     "Roscas: métrica, UNC/UNF, de tubería, NPT, trapecial; tolerancias métricas 6g/6h/6H/6G; G92/G76.",
                     "Herramientas: cono, ranurado G75/G74, elipse y parábola, triángulos, entre aristas, peso, velocidad y avance, rugosidad, códigos G/M."],
                    "Lathewise Pro: un solo pago, no es suscripción. Perfiles ilimitados, compensación, todos los programas y tolerancias. Compartido en familia.",
                    "Comprueba siempre el programa en el control antes de cortar.")),
    "pt-BR": ("Lathewise: Cálculo Torno CNC", "Tangências, raio da ponta, G71",
              "torno,cnc,torneiro,tangência,raio,ponta,compensação,rosca,tolerância,g71,g76,g92,cone,canal,macro",
              "Tangências para qualquer perfil, compensação do raio da ponta em todo o contorno e programas G71/G70 num toque. Pagamento único, sem conta, offline.",
              short("O Lathewise é uma ferramenta de cálculo e programação para torneiros CNC: tangências, coordenadas compensadas e programas de desbaste e acabamento em segundos, tudo desenhado para conferir.",
                    ["Tangências: encadeie retas, diâmetros, faces, cones e arcos, com R ou chanfro em cada canto. 7 modelos.",
                     "Compensação do raio da ponta: coordenadas da ponta teórica em todo o perfil, ou G41/G42; aviso se a ferramenta for grande demais.",
                     "Programas: G71/G70, G73 automático quando o perfil tem rebaixos, G72 para faces; cada passe de desbaste desenhado.",
                     "Roscas: métrica, UNC/UNF, de tubo, NPT, trapezoidal; tolerâncias métricas 6g/6h/6H/6G; G92/G76.",
                     "Ferramentas: cone, canal G75/G74, elipse e parábola, triângulos, entre cantos, peso, rotação e avanço, rugosidade, códigos G/M."],
                    "Lathewise Pro: pagamento único, não é assinatura. Perfis ilimitados, compensação, todos os programas e tolerâncias. Compartilhamento familiar.",
                    "Sempre confira o programa no comando antes de usinar.")),
    "it": ("Lathewise: calcoli tornio CNC", "Tangenze, raggio punta, G71",
           "tornio,cnc,tornitore,tangenza,raggio,punta,compensazione,filettatura,tolleranza,g71,g76,cono,gola",
           "Punti di tangenza per qualsiasi profilo, compensazione del raggio di punta su tutto il contorno e programmi G71/G70 con un tocco. Un solo pagamento, offline.",
           short("Lathewise è uno strumento di calcolo e programmazione per tornitori CNC: tangenze, coordinate compensate e programmi di sgrossatura e finitura in pochi secondi, tutto disegnato per verificare.",
                 ["Tangenze: concatena rette, diametri, facce, coni e archi, con R o smusso a ogni angolo. 7 modelli.",
                  "Compensazione del raggio di punta: coordinate della punta teorica su tutto il profilo, o G41/G42; avviso se l’utensile è troppo grande.",
                  "Programmi: G71/G70, G73 automatico se il profilo ha rientranze, G72 per le facce; ogni passata disegnata.",
                  "Filettature: metrica, UNC/UNF, gas, NPT, trapezoidale; tolleranze metriche 6g/6h/6H/6G; G92/G76.",
                  "Strumenti: cono, gole G75/G74, ellisse e parabola, triangoli, diagonale, peso, velocità e avanzamento, rugosità, codici G/M."],
                 "Lathewise Pro: un solo pagamento, nessun abbonamento. Profili illimitati, compensazione, tutti i programmi e tolleranze. Condivisione in famiglia.",
                 "Verifica sempre un programma sul controllo prima di tagliare.")),
}

SHOT_DIRS = {"zh-Hans": "zh-Hans", "en-US": "en-US", "zh-Hant": "zh-Hant", "ja": "ja", "de-DE": "de-DE"}

REVIEW_NOTES = ("No account, server or purchase is needed to test. The first screen is a solved turned profile (tangent points table "
                "and drawing). What makes Lathewise different from a plain calculator: a general geometry engine (lines, tapers and arcs "
                "in any order with corner R/C), nose-radius compensation of the whole contour, and roughing/finishing programs drawn pass "
                "by pass; metric thread tolerance limits from ISO 965-2. Free: every tool, all templates and tangent points for up to 4 "
                "elements. Pro (one-time, non-consumable) unlocks unlimited elements, compensation, program generation and thread limits; "
                "Restore Purchases is on the paywall. The app makes no network requests and collects no data. The attached recording "
                "shows the main screens.")

IAP_REVIEW_NOTE = ("Non-consumable one-time unlock: unlimited profile elements, nose radius compensation, program generation "
                   "(G71/G72/G73/G70, G92/G76, G75/G74, macros) and thread tolerance limits. To see the paywall, tap "
                   "Generate program on the first screen, or open Settings › Lathewise Pro.")

if __name__ == "__main__":
    for loc, (name, sub, kw, promo, desc) in LOCALES.items():
        assert len(name) <= 30, (loc, "name", len(name), name)
        assert len(sub) <= 30, (loc, "subtitle", len(sub), sub)
        assert len(kw) <= 100, (loc, "keywords", len(kw))
        assert len(promo) <= 170, (loc, "promo", len(promo))
        assert len(desc) <= 4000, (loc, "desc", len(desc))
        low = (name + sub + kw).lower()
        for bad in ["fanuc", "发那科", "广数", "gsk", "syntec", "新代", "knd", "凯恩帝", "数控车工计算"]:
            assert bad not in low, (loc, bad)
    print("listing OK:", len(LOCALES), "locales")
