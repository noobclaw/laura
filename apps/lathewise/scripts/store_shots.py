#!/usr/bin/env python3
"""Turn the CI UI-tour screenshots into captioned App Store screenshots (6.7", 1290x2796).

  store_shots.py <ui-shots dir>

Output: store/screenshots/<locale>/NN.jpg and store/screenshots/iap-review.jpg
Fonts: Inter Display (Latin) and Noto Sans CJK (zh-Hant, ja) from /usr/share/fonts.
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store", "screenshots")
W, H = 1290, 2796
PICK = ["01-offset", "04-template-cope", "02-rolling", "06-template-miter", "07-pipe-data", "03-calculator"]
LANGS = {"en": "en-US", "es": "es-MX", "zh-Hant": "zh-Hant", "ja": "ja", "de": "de-DE"}

CAPTIONS = {
    "en": [("Offsets in seconds", "Travel, run and multiplier at any angle"),
           ("Print 1:1 fish-mouth templates", "Wrap it on the pipe. Trace. Cut."),
           ("Rolling offsets you can turn", "Rise and roll in — travel and setback out"),
           ("Miter turns without an elbow", "Pick the number of welds"),
           ("Pipe data to 48\"", "OD, wall, ID, weight and take-outs"),
           ("Feet-inch fractions", "One payment. No subscription.")],
    "es": [("Desvíos en segundos", "Recorrido, avance y multiplicador"),
           ("Plantillas de boca de pescado 1:1", "Envuélvela en el tubo, marca y corta"),
           ("Desvío rodante en 3D", "Elevación y rodado; recorrido y retroceso"),
           ("Ingletes sin codo", "Elige cuántas soldaduras"),
           ("Datos de tubo hasta 48\"", "DE, pared, DI, peso y descuentos"),
           ("Pies, pulgadas y fracciones", "Un solo pago. Sin suscripción.")],
    "zh-Hant": [("幾秒算出偏移", "任意角度的斜長、前進與倍數"),
                ("1:1 列印魚嘴樣板", "包在管上，畫線，下料"),
                ("可旋轉的滾動偏移", "輸入升高與滾動，得出斜長與後退"),
                ("不用彎頭的斜接", "自選焊口數"),
                ("管材資料到 48\"", "外徑、壁厚、內徑、重量、扣減"),
                ("英尺英寸分數計算", "一次付費，不訂閱")],
    "ja": [("オフセットを数秒で", "どの角度でも斜長・前進・倍率"),
           ("魚口型紙を原寸印刷", "管に巻いて、なぞって、切る"),
           ("回せるローリングオフセット", "上げとずれから斜長とセットバック"),
           ("エルボなしのマイター", "溶接箇所の数を選べます"),
           ("48\"までの配管データ", "外径・肉厚・内径・重量・取り代"),
           ("フィート・インチ・分数電卓", "買い切り。サブスクなし。")],
    "de": [("Rohrversatz in Sekunden", "Schräglänge, Lauf und Faktor – jeder Winkel"),
           ("Fischmaul-Schablonen 1:1", "Ums Rohr legen, anreißen, schneiden"),
           ("Raumversatz zum Drehen", "Steigung und Seitenversatz rein, Maße raus"),
           ("Gehrung ohne Bogen", "Anzahl der Schweißnähte wählen"),
           ("Rohrdaten bis 48\"", "AD, Wand, ID, Gewicht, Abzugsmaße"),
           ("Fuß-Zoll-Bruch-Rechner", "Einmal zahlen. Kein Abo.")],
}

LATIN_B = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
LATIN_M = "/usr/share/fonts/opentype/inter/InterDisplay-Medium.otf"
CJK_B = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
CJK_INDEX = {"ja": 0, "zh-Hant": 3}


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
    top, bot = (11, 42, 68), (31, 111, 168)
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
    y = 170
    for ln in lines:
        d.text((W // 2, y), ln, font=tf, fill="white", anchor="ma")
        y += int(tf.size * 1.15)
    sf = fit(d, sub, lang, 58, maxw, bold=False)
    d.text((W // 2, y + 30), sub, font=sf, fill=(255, 196, 120), anchor="ma")
    top = y + 30 + int(sf.size * 1.3) + 70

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

pay = Image.open(os.path.join(SRC, "en", "09-paywall.png")).convert("RGB").resize((W, H), Image.LANCZOS)
pay.save(os.path.join(OUT, "iap-review.jpg"), "JPEG", quality=90)
print("iap-review.jpg")
