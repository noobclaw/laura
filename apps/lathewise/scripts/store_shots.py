#!/usr/bin/env python3
"""Lathewise: turn the CI UI-tour screenshots into captioned App Store screenshots (6.7", 1290x2796).

  store_shots.py <ui-shots dir>

Output: store/screenshots/<locale>/NN.jpg and store/screenshots/iap-review.jpg
Fonts: Inter Display (Latin) and Noto Sans CJK (zh-Hans, zh-Hant, ja) from /usr/share/fonts.
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store", "screenshots")
W, H = 1290, 2796
PICK = ["01-profile", "02-points", "04-ring-groove", "03-program", "05-thread", "06-thread-program", "07-tools"]
LANGS = {"zh-Hans": "zh-Hans", "en": "en-US", "zh-Hant": "zh-Hant", "ja": "ja", "de": "de-DE"}

CAPTIONS = {
    "zh-Hans": [("任意轮廓，切点自动算", "直线、锥面、圆弧任意串联，拐角加 R 或倒角"),
                ("整条刀尖补偿", "直接给出假想刀尖坐标，没有 G41/G42 也能用"),
                ("内孔 R 环槽也能算", "刀太大时直接提示，不给错数"),
                ("一键出 G71/G70 程序", "凹进轮廓自动改用 G73"),
                ("螺纹带公差", "公制 6g/6h/6H/6G 上下限"),
                ("分层进刀，G92/G76", "首刀可设上限，多头螺纹"),
                ("17 个车工工具", "蜗杆、燕尾槽、滚花、孔轴配合、深孔钻…")],
    "en": [("Tangent points for any profile", "Lines, tapers and arcs in any order, R or chamfer on any corner"),
           ("Nose radius compensation", "Imaginary-tip coordinates for the whole contour"),
           ("Bores and ring grooves too", "Too big a tool is flagged, never a wrong number"),
           ("G71/G70 programs in one tap", "G73 is chosen when the contour dips"),
           ("Threads with tolerances", "Metric 6g/6h/6H/6G limits"),
           ("G92 / G76 infeed table", "First-pass cap, multi-start threads"),
           ("17 turning tools", "Worm, dovetail, knurling, ISO fits, deep holes…")],
    "zh-Hant": [("任意輪廓，切點自動算", "直線、錐面、圓弧任意串聯，拐角加 R 或倒角"),
                ("整條刀尖補償", "直接給出假想刀尖座標"),
                ("內孔 R 環槽也能算", "刀太大時直接提示，不給錯數"),
                ("一鍵出 G71/G70 程式", "凹進輪廓自動改用 G73"),
                ("螺紋帶公差", "公制 6g/6h/6H/6G 上下限"),
                ("分層進刀，G92/G76", "首刀可設上限，多頭螺紋"),
                ("17 個車工工具", "蝸桿、燕尾槽、滾花、孔軸配合、深孔鑽…")],
    "ja": [("どんな輪郭でも接点計算", "直線・テーパ・円弧を自由に、角に R や面取り"),
           ("輪郭全体のノーズR補正", "仮想刃先の座標をそのまま出力"),
           ("内径の R 溝も計算", "工具が大きすぎるときは警告"),
           ("G71/G70 をワンタップ", "くぼみのある輪郭は自動で G73"),
           ("ねじの公差まで", "メートルねじ 6g/6h/6H/6G"),
           ("切込み表と G92/G76", "1回目の上限、多条ねじ"),
           ("旋盤ツール 17 種", "ウォーム、あり溝、ローレット、はめあい…")],
    "de": [("Konturpunkte für jede Kontur", "Geraden, Kegel und Bögen frei, R oder Fase an jeder Ecke"),
           ("Schneidenradiuskompensation", "Koordinaten der theoretischen Spitze für die ganze Kontur"),
           ("Auch Bohrungen und Einstiche", "Zu großes Werkzeug wird gemeldet"),
           ("G71/G70 per Tipp", "G73 automatisch bei Hinterschnitt"),
           ("Gewinde mit Toleranzen", "Metrische Grenzmaße 6g/6h/6H/6G"),
           ("Zustellung, G92 oder G76", "Erste Zustellung begrenzbar, mehrgängig"),
           ("17 Werkzeuge zum Drehen", "Schnecke, Schwalbenschwanz, Rändeln, Passungen …")],
}

LATIN_B = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
LATIN_M = "/usr/share/fonts/opentype/inter/InterDisplay-Medium.otf"
CJK_B = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
CJK_INDEX = {"ja": 0, "zh-Hans": 2, "zh-Hant": 3}


def font(lang, size, bold=True):
    if lang in CJK_INDEX:
        return ImageFont.truetype(CJK_B, size, index=CJK_INDEX[lang])
    return ImageFont.truetype(LATIN_B if bold else LATIN_M, size)


def fit(draw, text, lang, size, maxw, bold=True):
    while size > 40:
        f = font(lang, size, bold)
        if draw.textlength(text, font=f) <= maxw:
            return f
        size -= 4
    return font(lang, size, bold)


def wrap(draw, text, f, maxw):
    words, lines, cur = text.split(" "), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=f) <= maxw or not cur:
            cur = t
        else:
            lines.append(cur); cur = w
    return lines + [cur]


def background():
    top, bot = (14, 20, 24), (12, 92, 84)
    bg = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(bg)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    return bg


# Template screens: start the card lower so the full-size preview of the cut is in view.
CROP_TOP = {}


def compose(shot, lang, title, sub, crop=0.0):
    im = background()
    d = ImageDraw.Draw(im)
    maxw = W - 160
    tf = font(lang, 112)
    lines = wrap(d, title, tf, maxw) if lang not in CJK_INDEX else [title]
    if len(lines) > 2 or lang in CJK_INDEX:
        tf = fit(d, title, lang, 112, maxw) if lang in CJK_INDEX else font(lang, 96)
        lines = wrap(d, title, tf, maxw) if lang not in CJK_INDEX else [title]
    while max(d.textlength(ln, font=tf) for ln in lines) > maxw and tf.size > 48:   # one very long word
        tf = font(lang, tf.size - 6)
        lines = wrap(d, title, tf, maxw) if lang not in CJK_INDEX else [title]
    y = 170
    for ln in lines:
        d.text((W // 2, y), ln, font=tf, fill="white", anchor="ma")
        y += int(tf.size * 1.15)
    if lang in CJK_INDEX:
        sf = fit(d, sub, lang, 58, maxw, bold=False)
        slines = [sub]
    else:
        sf = font(lang, 54, bold=False)
        slines = wrap(d, sub, sf, maxw)
    y += 30
    for ln in slines:
        d.text((W // 2, y), ln, font=sf, fill=(120, 232, 212), anchor="ma")
        y += int(sf.size * 1.25)
    top = y + 70

    # Device-like card: screenshot with rounded corners, running off the bottom edge.
    sw = 1080
    s = Image.open(shot).convert("RGB")
    if crop:
        s = s.crop((0, int(s.height * crop), s.width, s.height))
    s = s.resize((sw, int(s.height * sw / s.width)), Image.LANCZOS)
    pad = 18
    card = Image.new("RGB", (sw + 2 * pad, s.height + 2 * pad), (16, 20, 26))
    card.paste(s, (pad, pad))
    r = 120
    mask = Image.new("L", card.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, card.width - 1, card.height - 1], r, fill=255)
    inner = Image.new("L", s.size, 0)
    ImageDraw.Draw(inner).rounded_rectangle([0, 0, s.width - 1, s.height - 1], r - pad, fill=255)
    card.paste(s, (pad, pad), inner)
    x = (W - card.width) // 2
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle([x, top + 30, x + card.width, top + 30 + card.height], r, fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(40))
    im.paste(Image.new("RGB", (W, H), (4, 14, 24)), (0, 0), shadow)
    im.paste(card, (x, top), mask)
    return im


for lang, folder in LANGS.items():
    n = 0
    for name, (title, sub) in zip(PICK, CAPTIONS[lang]):
        p = os.path.join(SRC, lang, name + ".png")
        if not os.path.exists(p):
            continue
        n += 1
        os.makedirs(os.path.join(OUT, folder), exist_ok=True)
        compose(p, lang, title, sub, CROP_TOP.get(name, 0.0)).save(os.path.join(OUT, folder, f"{n:02d}.jpg"), "JPEG", quality=90)
    print(folder, n)

pay = Image.open(os.path.join(SRC, "en", "10-paywall.png")).convert("RGB").resize((W, H), Image.LANCZOS)
pay.save(os.path.join(OUT, "iap-review.jpg"), "JPEG", quality=90)
print("iap-review.jpg")
