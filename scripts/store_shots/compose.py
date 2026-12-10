#!/usr/bin/env python3
"""Captioned App Store screenshots (6.9", 1290x2796) from raw simulator captures.

  compose.py <bundle> <raw dir with one subfolder per language> <out dir>

Raw captures come from .github/workflows/store-shots.yml (one folder per
SHOT_LANG: en, zh, and for PixelLift also zht, ja, es, pt, de, fr). Writes
<out>/<bundle>/<locale>/NN.jpg for every App Store locale that language serves
(en -> en-US, en-GB, en-AU, en-CA). A caption whose raw capture is missing is
reported and skipped — never replaced by another picture.

Each app's page uses its own design tokens (tokens.md): the background, ink
and accent of the app, so the store page reads as the app itself.
Fonts: Inter Display (Latin) and Noto Sans CJK (SC/TC/JP) from /usr/share/fonts.
"""
import os, shutil, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1290, 2796
LATIN_B = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
LATIN_M = "/usr/share/fonts/opentype/inter/InterDisplay-Medium.otf"
CJK_B = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
CJK_R = "/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc"
CJK_INDEX = {"ja": 0, "ko": 1, "zh": 2, "zht": 3}  # NotoSansCJK.ttc faces: JP, KR, SC, TC
# Korean puts spaces between words: wrap it at spaces like Latin, in the CJK face.
WORD_WRAP_CJK = {"ko"}

LOCALES = {
    "en": ["en-US", "en-GB", "en-AU", "en-CA"],
    "zh": ["zh-Hans"],
    "zht": ["zh-Hant"],
    "ja": ["ja"],
    "es": ["es-MX", "es-ES"],
    "pt": ["pt-BR"],
    "de": ["de-DE"],
    "fr": ["fr-FR"],
    "ko": ["ko"],
    "it": ["it"],
}


def hx(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


# bundle: (bg, soft, ink, accent, [(raw name, {lang: (title, subtitle)}), ...])
APPS = {
    "com.noobclaw.remcard": ("#F6F4ED", "#E1EEE6", "#203A34", "#007C70", [
        ("01-decks", {"en": ("Flashcards that schedule themselves", "FSRS spaced repetition, fully offline"),
                      "zh": ("记忆卡，自动排好复习", "FSRS 间隔重复，完全离线")}),
        ("02-question", {"en": ("One card at a time", "Only what is due today, nothing more"),
                         "zh": ("一次只看一张", "只复习今天到期的，不多也不少")}),
        ("03-answer", {"en": ("Grade it, FSRS does the rest", "Each grade shows when you'll see it again"),
                       "zh": ("打个分，剩下交给 FSRS", "每个按钮都告诉你下次什么时候见")}),
        ("05-done", {"en": ("Done for today", "See what you reviewed and what's next"),
                     "zh": ("今天的复习完成了", "复习了多少、下次是什么，一目了然")}),
        ("04-deck", {"en": ("Your decks, your phone", "Import CSV or .apkg decks, no account"),
                     "zh": ("牌组都在你手机里", "导入 CSV 或 .apkg 牌组，无需账号")}),
        ("06-settings", {"en": ("Set the recall you want", "Target retention from 80% to 95%"),
                         "zh": ("想记多牢，你来定", "目标记忆保持率 80% 到 95%")}),
    ]),
    "com.noobclaw.daycount": ("#F6F0E5", "#F2DAD3", "#322E2B", "#AD393B", [
        ("01-home", {"en": ("Every big day, counted", "Trips, birthdays, exams and anniversaries"),
                     "zh": ("重要的日子，一眼看到", "旅行、生日、考试、纪念日")}),
        ("02-detail", {"en": ("Days until, at a glance", "Yearly repeats roll over on their own"),
                       "zh": ("还有几天，一目了然", "每年重复的日子自动续上")}),
        ("03-edit", {"en": ("Add a day in seconds", "Pick an emoji and an ink colour"),
                     "zh": ("几秒加一个日子", "选个表情，再选个颜色")}),
        ("04-widgets", {"en": ("On your Home Screen", "Widgets that count down for you"),
                        "zh": ("放到桌面上", "小组件替你倒数")}),
        ("05-share", {"en": ("Share the countdown", "A clean card, ready to send"),
                      "zh": ("把倒数分享出去", "一张干净的卡片，直接发")}),
    ]),
    "com.noobclaw.echojot": ("#F7F4EE", "#EDE6F7", "#2C292D", "#6940CD", [
        ("01-home", {"en": ("Talk. Text appears.", "Offline dictation, your voice stays on your phone"),
                     "zh": ("说话，文字就出来", "离线听写，声音不出手机")}),
        ("03-note", {"en": ("Notes you can use", "Edit, copy and share every note"),
                     "zh": ("真正能用的笔记", "编辑、复制、分享，随手就好")}),
        ("04-engine", {"en": ("Two on-device engines", "The system recognizer or the bundled Whisper model"),
                       "zh": ("两个本机引擎", "系统识别，或内置的 Whisper 模型")}),
        ("08-how", {"en": ("Nothing leaves the phone", "No upload, no account, no recording kept"),
                    "zh": ("什么都不出手机", "不上传、不用账号、不留录音")}),
    ]),
    "com.noobclaw.fieldstamp": ("#F2F4EF", "#E5EEE0", "#19241C", "#2E7D32", [
        ("02-photo-burned", {"en": ("GPS stamped into the photo", "Coordinates, bearing and time, burned in at capture"),
                             "zh": ("定位直接写进照片", "经纬度、方位、时间，拍下即写入")}),
        ("03-gallery", {"en": ("Filed by site", "Every project keeps its own photos"),
                        "zh": ("按现场归档", "每个项目各管各的照片")}),
        ("04-select-export", {"en": ("Hand over the record", "PDF report and CSV ledger in two taps"),
                              "zh": ("记录拿得出手", "两下导出 PDF 报告和 CSV 台账")}),
        ("05-photo", {"en": ("Every detail, kept", "Altitude, accuracy, bearing and a note per photo"),
                      "zh": ("每个细节都留着", "海拔、精度、方位，每张还能备注")}),
        ("07-projects", {"en": ("Switch sites before you shoot", "Projects for every job"),
                         "zh": ("拍前切换现场", "每个工程一个项目")}),
    ]),
    "com.noobclaw.goldenscout": ("#F4F1E9", "#E7E5DB", "#30352F", "#9A6A1F", [
        ("01-today", {"en": ("Know your light", "Golden hour, blue hour, sunrise and sunset"),
                      "zh": ("先知道光线", "黄金时刻、蓝调时刻、日出日落")}),
        ("02-compass", {"en": ("Where the sun will be", "A live sun and moon compass"),
                        "zh": ("太阳会在哪儿", "实时的日月罗盘")}),
        ("03-plan", {"en": ("Plan any date", "See the light days or months ahead"),
                     "zh": ("任何一天都能计划", "提前几天、几个月看光线")}),
        ("04-spots", {"en": ("Save your spots", "Your shooting locations, on your phone"),
                      "zh": ("存下你的机位", "拍摄地点只存在你手机里")}),
        ("05-share-image", {"en": ("Share the plan", "A light card for your crew"),
                            "zh": ("把计划分享出去", "一张光线卡片发给同伴")}),
    ]),
    "com.noobclaw.orbit": ("#F0F3F7", "#E3EBFA", "#233042", "#285DD1", [
        ("01-passes", {"en": ("See it fly over", "Visible passes of the ISS and more, offline"),
                       "zh": ("看着它从头顶飞过", "空间站等可见卫星过境，离线预报")}),
        ("02-pass", {"en": ("Know where to look", "Rise, peak and set, with the sunlit track"),
                     "zh": ("知道往哪儿看", "升起、最高点、落下，标出受照轨迹")}),
        ("03-align", {"en": ("Point your phone at the sky", "The compass shows where it will appear"),
                      "zh": ("举起手机对准天空", "指南针告诉你它从哪儿出现")}),
        ("04-targets", {"en": ("150+ naked-eye satellites", "Pick the ones you care about"),
                        "zh": ("150 多颗肉眼可见卫星", "挑你关心的来跟")}),
        ("06-site", {"en": ("Your sky, your site", "Location stays on this device"),
                     "zh": ("你的天空，你的观测点", "位置只保存在这台手机上")}),
    ]),
    "com.noobclaw.astropile": ("#F0F1F0", "#DDECF0", "#252B2E", "#14749A", [
        ("01-home", {"en": ("One sky. Less noise.", "Stack your night photos on the phone"),
                     "zh": ("一片星空，少一点噪点", "在手机上叠加夜空照片")}),
        ("02-frames", {"en": ("Every frame checked", "Exposure and size mismatches flagged first"),
                       "zh": ("每一张都先检查", "曝光、画幅不一致的先标出来")}),
        ("04-run", {"en": ("Watch it align", "Stars matched frame by frame, on-device"),
                    "zh": ("看着它对齐", "逐帧匹配星点，全在本机")}),
        ("05-result", {"en": ("Tune the result", "Black point, brightness and saturation, live"),
                       "zh": ("调出你要的样子", "黑点、亮度、饱和度，实时预览")}),
        ("06-report", {"en": ("Every frame accounted for", "Why a frame was kept or dropped"),
                       "zh": ("每一张都有交代", "哪张留下、哪张丢弃，都说明原因")}),
        ("03-calibration", {"en": ("Darks and flats", "Remove hot pixels, vignetting and dust"),
                            "zh": ("暗场与平场校准", "去掉热噪、暗角和灰尘印")}),
    ]),
    "com.noobclaw.autosnore": ("#F5F1F3", "#EDE2EF", "#352E37", "#84369B", [
        ("01-home", {"en": ("Find out how you snore", "Overnight snore log, fully offline"),
                     "zh": ("看看你是怎么打鼾的", "整夜鼾声记录，完全离线")}),
        ("02-recording", {"en": ("Set it and sleep", "Listens on your phone, no audio kept"),
                          "zh": ("放好就睡", "在手机上收音，不保存音频")}),
        ("03-report", {"en": ("Your morning report", "Events, snore index and the loudest moment"),
                       "zh": ("晨间报告", "鼾声次数、鼾声指数、最响时刻")}),
        ("04-trends", {"en": ("See the trend", "Week by week, weighted by hours listened"),
                       "zh": ("看看趋势", "按周统计，按收音时长加权")}),
        ("05-history", {"en": ("Every night, kept", "Your history stays on this phone"),
                        "zh": ("每一晚都在", "历史记录只存在这台手机上")}),
    ]),
    "com.noobclaw.photolift": ("#F3F0EC", "#F2E2E9", "#332D30", "#B8265B", [
        ("01-home", {
            "en": ("Restore old photos", "AI upscaling on your phone, nothing uploaded"),
            "zh": ("修复老照片", "AI 高清放大，在手机上完成，不上传"),
            "zht": ("修復老照片", "AI 高清放大，在手機上完成，不上傳"),
            "ja": ("昔の写真がよみがえる", "スマホ内でAI高画質化、アップロードなし"),
            "es": ("Restaura fotos antiguas", "Mejora con IA en tu móvil, sin subir nada"),
            "pt": ("Restaure fotos antigas", "IA no seu celular, sem enviar nada"),
            "de": ("Alte Fotos restaurieren", "KI-Hochskalierung auf dem Handy, ohne Upload"),
            "fr": ("Restaurez vos vieilles photos", "IA sur votre téléphone, rien n'est envoyé"),
            "ko": ("옛날 사진을 되살리세요", "휴대폰에서 AI로 고화질화, 업로드 없음"),
            "it": ("Restaura le foto antiche", "IA sul telefono, nulla viene caricato")}),
        ("02-setup", {
            "en": ("2x or 4x, your choice", "Pick the scale and how much noise to remove"),
            "zh": ("2 倍还是 4 倍，你定", "选好倍数和降噪强度"),
            "zht": ("2 倍還是 4 倍，你決定", "選好倍數和降噪強度"),
            "ja": ("2倍か4倍か、選べます", "倍率とノイズ除去の強さを選択"),
            "es": ("2x o 4x, tú eliges", "Elige la escala y cuánto ruido quitar"),
            "pt": ("2x ou 4x, você escolhe", "Escolha a escala e quanto ruído remover"),
            "de": ("2x oder 4x, du entscheidest", "Skalierung und Rauschminderung wählen"),
            "fr": ("2x ou 4x, à vous de choisir", "Choisissez l'échelle et le débruitage"),
            "ko": ("2배 또는 4배, 직접 고르세요", "배율과 노이즈 제거 강도를 선택"),
            "it": ("2x o 4x, scegli tu", "Scegli la scala e quanto rumore togliere")}),
        ("03-processing", {
            "en": ("Restored on this device", "Tile by tile, even in airplane mode"),
            "zh": ("就在这台手机上修复", "一块一块处理，飞行模式也能用"),
            "zht": ("就在這台手機上修復", "一塊一塊處理，飛航模式也能用"),
            "ja": ("このスマホの中で復元", "タイルごとに処理、機内モードでもOK"),
            "es": ("Restaurada en tu móvil", "Bloque a bloque, incluso en modo avión"),
            "pt": ("Restaurada no seu celular", "Bloco a bloco, até no modo avião"),
            "de": ("Auf diesem Gerät restauriert", "Kachel für Kachel, auch im Flugmodus"),
            "fr": ("Restaurée sur l'appareil", "Tuile par tuile, même en mode avion"),
            "ko": ("이 기기에서 바로 복원", "블록 단위로, 비행기 모드에서도"),
            "it": ("Restaurata sul dispositivo", "Blocco per blocco, anche in modalità aereo")}),
        ("04-result", {
            "en": ("Compare every detail", "Before and after, with a 100% loupe"),
            "zh": ("每个细节都能对比", "前后对比，带 100% 放大镜"),
            "zht": ("每個細節都能對比", "前後對比，附 100% 放大鏡"),
            "ja": ("細部まで見比べる", "100%ルーペ付きビフォー・アフター"),
            "es": ("Compara cada detalle", "Antes y después, con lupa al 100 %"),
            "pt": ("Compare cada detalhe", "Antes e depois, com lupa a 100%"),
            "de": ("Jedes Detail vergleichen", "Vorher und nachher, mit 100-%-Lupe"),
            "fr": ("Comparez chaque détail", "Avant et après, loupe à 100 %"),
            "ko": ("디테일까지 비교하세요", "100% 돋보기로 전후 비교"),
            "it": ("Confronta ogni dettaglio", "Prima e dopo, con lente al 100%")}),
        ("06-paywall", {
            "en": ("Pay once, keep it", "No subscription, ever"),
            "zh": ("一次买断，一直能用", "永远没有订阅"),
            "zht": ("一次買斷，一直能用", "永遠沒有訂閱"),
            "ja": ("買い切りでずっと使える", "サブスクはありません"),
            "es": ("Paga una vez, para siempre", "Sin suscripciones"),
            "pt": ("Pague uma vez, é seu", "Sem assinatura, nunca"),
            "de": ("Einmal zahlen, für immer", "Kein Abo, niemals"),
            "fr": ("Payez une fois, c'est à vous", "Jamais d'abonnement"),
            "ko": ("한 번 사면 계속 사용", "구독은 절대 없습니다"),
            "it": ("Paghi una volta, è tua", "Nessun abbonamento, mai")}),
    ]),
    "com.noobclaw.picbox": ("#F2F2E9", "#E5EDCE", "#252E20", "#4D6F23", [
        ("01-home", {"en": ("Six photo tools, offline", "Compress, resize, convert, crop, strip EXIF, watermark"),
                     "zh": ("六个图片工具，全离线", "压缩、缩放、转格式、裁剪、去 EXIF、加水印")}),
        ("02-tool-compress", {"en": ("Hit any size limit", "Compress to a target size, in batches"),
                              "zh": ("压到任意大小", "按目标体积批量压缩")}),
        ("05-result", {"en": ("See what changed", "Before and after size for every photo"),
                       "zh": ("看清改了什么", "每张图的前后体积都列出来")}),
        ("06-compare", {"en": ("Check the quality", "Drag to compare before and after"),
                        "zh": ("画质看得见", "拖动分割线对比前后")}),
        ("03-tool-exif", {"en": ("Remove hidden location", "See and strip GPS and camera data"),
                          "zh": ("抹掉隐藏的定位", "查看并清除 GPS 和相机信息")}),
        ("04-tool-watermark", {"en": ("Sign your work", "Text watermarks, placed or tiled"),
                               "zh": ("给作品署名", "文字水印，定点或平铺")}),
    ]),
}


# Captions for the other eight languages live in captions_l10n.py.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from captions_l10n import EXTRA  # noqa: E402

for _bundle, _extra in EXTRA.items():
    for _name, _caps in APPS[_bundle][4]:
        for _lang, _pair in _extra.get(_name, {}).items():
            _caps.setdefault(_lang, _pair)

def font(lang, size, bold=True):
    if lang in CJK_INDEX:
        return ImageFont.truetype(CJK_B if bold else CJK_R, size, index=CJK_INDEX[lang])
    return ImageFont.truetype(LATIN_B if bold else LATIN_M, size)


def wrap(d, text, f, maxw, cjk):
    if "|" in text:
        # An explicit break hint (captions_l10n.py): CJK lines split there,
        # so a word is never cut in half.
        parts = [p for p in text.split("|") if p]
        text = "".join(parts)
        if d.textlength(text, font=f) <= maxw:
            return [text]
        if all(d.textlength(p, font=f) <= maxw for p in parts):
            return parts
    if cjk:
        # CJK: break between characters only when the line is too wide.
        lines, cur = [], ""
        for ch in text:
            if d.textlength(cur + ch, font=f) <= maxw or not cur:
                cur += ch
            else:
                lines.append(cur)
                cur = ch
        lines = lines + [cur]
        if len(lines) > 1:
            # Balance the lines so a title never ends on a stray character.
            n = -(-len(text) // len(lines))
            lines = [text[i:i + n] for i in range(0, len(text), n)]
        return lines
    words, lines, cur = text.split(" "), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=f) <= maxw or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    lines = lines + [cur]
    if len(lines) == 2:
        # Balance two lines so neither ends on a lone word ("... hors / ligne").
        best = None
        for i in range(1, len(words)):
            a, b = " ".join(words[:i]), " ".join(words[i:])
            wa, wb = d.textlength(a, font=f), d.textlength(b, font=f)
            if max(wa, wb) <= maxw and (best is None or max(wa, wb) < best[0]):
                best = (max(wa, wb), [a, b])
        if best:
            lines = best[1]
    return lines


def fitted(d, text, lang, size, maxw, bold=True, max_lines=2):
    cjk = lang in CJK_INDEX and lang not in WORD_WRAP_CJK
    while size > 40:
        f = font(lang, size, bold)
        lines = wrap(d, text, f, maxw, cjk)
        if len(lines) <= max_lines and max(d.textlength(l, font=f) for l in lines) <= maxw:
            return f, lines
        size -= 4
    f = font(lang, size, bold)
    return f, wrap(d, text, f, maxw, cjk)


def background(bg, soft):
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = (y / H) ** 1.4
        d.line([(0, y), (W, y)], fill=tuple(int(bg[i] + (soft[i] - bg[i]) * t) for i in range(3)))
    return im


def status_bar(s):
    """Flutter's own capture has no system status bar; draw the standard one
    (9:41, full signal, wifi, battery, Dynamic Island) in the screen's own ink."""
    k = s.width / 440.0                      # points -> pixels (iPhone 6.9")
    d = ImageDraw.Draw(s)
    px = s.getpixel((int(20 * k), int(20 * k)))[:3]
    ink = (0, 0, 0) if sum(px) / 3 > 140 else (255, 255, 255)
    cy = 31 * k
    f = ImageFont.truetype(LATIN_B, int(17 * k))
    d.text((52 * k, cy), "9:41", font=f, fill=ink, anchor="mm")
    iw, ih, it = 126 * k, 37 * k, 11 * k
    d.rounded_rectangle([s.width / 2 - iw / 2, it, s.width / 2 + iw / 2, it + ih], ih / 2, fill=(0, 0, 0))
    x0 = s.width - 118 * k
    for i in range(4):
        h = (4 + i * 2.6) * k
        d.rounded_rectangle([x0 + i * 4.6 * k, cy + 5.5 * k - h, x0 + i * 4.6 * k + 3.2 * k, cy + 5.5 * k], 1 * k, fill=ink)
    wx, wy = s.width - 84 * k, cy + 5 * k
    for r in (11, 7.5, 4):
        d.arc([wx - r * k, wy - r * k, wx + r * k, wy + r * k], 225, 315, fill=ink, width=int(2.2 * k))
    d.ellipse([wx - 1.6 * k, wy - 3.2 * k, wx + 1.6 * k, wy], fill=ink)
    bx, by = s.width - 64 * k, cy - 6 * k
    d.rounded_rectangle([bx, by, bx + 25 * k, by + 12 * k], 3.5 * k, outline=ink, width=int(1.2 * k))
    d.rounded_rectangle([bx + 2 * k, by + 2 * k, bx + 23 * k, by + 10 * k], 2 * k, fill=ink)
    d.rounded_rectangle([bx + 26.5 * k, by + 4 * k, bx + 28 * k, by + 8 * k], 1 * k, fill=ink)
    return s


def compose(raw, lang, title, sub, pal):
    bg, soft, ink, accent = pal
    im = background(bg, soft)
    d = ImageDraw.Draw(im)
    maxw = W - 160
    tf, lines = fitted(d, title, lang, 104, maxw)
    y = 170
    for ln in lines:
        d.text((W // 2, y), ln, font=tf, fill=ink, anchor="ma")
        y += int(tf.size * 1.18)
    sf, slines = fitted(d, sub, lang, 52, maxw, bold=False)
    y += 22
    for ln in slines:
        d.text((W // 2, y), ln, font=sf, fill=accent, anchor="ma")
        y += int(sf.size * 1.3)
    top = y + 64

    sw = 1040
    s = status_bar(Image.open(raw).convert("RGB"))
    s = s.resize((sw, int(s.height * sw / s.width)), Image.LANCZOS)
    pad, r = 14, 112
    frame = tuple(int(c * 0.35) for c in ink)
    card = Image.new("RGB", (sw + 2 * pad, s.height + 2 * pad), frame)
    inner = Image.new("L", s.size, 0)
    ImageDraw.Draw(inner).rounded_rectangle([0, 0, s.width - 1, s.height - 1], r - pad, fill=255)
    card.paste(s, (pad, pad), inner)
    mask = Image.new("L", card.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, card.width - 1, card.height - 1], r, fill=255)
    x = (W - card.width) // 2
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle([x, top + 24, x + card.width, top + 24 + card.height], r, fill=70)
    shadow = shadow.filter(ImageFilter.GaussianBlur(44))
    im.paste(Image.new("RGB", (W, H), tuple(int(c * 0.5) for c in ink)), (0, 0), shadow)
    im.paste(card, (x, top), mask)
    return im


def main():
    bundle, raw, out = sys.argv[1], sys.argv[2], sys.argv[3]
    bg, soft, ink, accent, plan = APPS[bundle]
    pal = (hx(bg), hx(soft), hx(ink), hx(accent))
    langs = [l for l in LOCALES if any(l in caps for _, caps in plan)]
    missing = []
    for lang in langs:
        locs = LOCALES[lang]
        n = 0
        dst = os.path.join(out, bundle, locs[0])
        shutil.rmtree(dst, ignore_errors=True)
        for name, caps in plan:
            if lang not in caps:
                continue
            p = os.path.join(raw, lang, name + ".png")
            if not os.path.exists(p):
                missing.append(f"{lang}/{name}")
                continue
            n += 1
            os.makedirs(dst, exist_ok=True)
            title, sub = caps[lang]
            compose(p, lang, title, sub, pal).save(os.path.join(dst, f"{n:02d}.jpg"), "JPEG", quality=90)
        for extra in locs[1:]:
            e = os.path.join(out, bundle, extra)
            shutil.rmtree(e, ignore_errors=True)
            if n:
                shutil.copytree(dst, e)
        print(f"{bundle} {lang}: {n} screenshots")
    if missing:
        print("MISSING raw captures (skipped):", ", ".join(missing))
        sys.exit(2)


if __name__ == "__main__":
    main()
