#!/usr/bin/env python3
"""Captioned App Store screenshots (6.9", 1290x2796) from raw simulator captures.

  compose.py <bundle> <raw dir with en/ and zh/ subfolders> <out dir>

Writes <out>/<bundle>/en-US/NN.jpg (also copied to en-GB, en-AU, en-CA) and
<out>/<bundle>/zh-Hans/NN.jpg. A caption whose raw capture is missing is
reported and skipped — never replaced by another picture.
Fonts: Inter Display (Latin) and Noto Sans CJK (zh) from /usr/share/fonts.
"""
import os, shutil, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1290, 2796
LATIN_B = "/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf"
LATIN_M = "/usr/share/fonts/opentype/inter/InterDisplay-Medium.otf"
CJK_B = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
CJK_R = "/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc"

# bundle: (brand rgb, [(raw name, (en title, en sub), (zh title, zh sub)), ...])
APPS = {
    "com.noobclaw.remcard": ((0, 137, 123), [
        ("01-decks", ("Flashcards that schedule themselves", "FSRS spaced repetition, fully offline"),
                     ("记忆卡，自动排好复习", "FSRS 间隔重复，完全离线")),
        ("02-question", ("One card at a time", "Only what is due today — nothing more"),
                        ("一次只看一张", "只复习今天到期的，不多也不少")),
        ("03-answer", ("Grade it, FSRS does the rest", "Each grade shows when you'll see it again"),
                      ("打个分，剩下交给 FSRS", "每个按钮都告诉你下次什么时候见")),
        ("04-deck", ("Your decks, your phone", "Import CSV or .apkg — no account, no ads"),
                    ("牌组都在你手机里", "导入 CSV 或 .apkg，无账号、无广告")),
    ]),
    "com.noobclaw.daycount": ((231, 98, 95), [
        ("01-home", ("Every big day, counted", "Trips, birthdays, exams and anniversaries"),
                    ("重要的日子，一眼看到", "旅行、生日、考试、纪念日")),
        ("02-detail", ("Days until, at a glance", "Yearly repeats roll over on their own"),
                      ("还有几天，一目了然", "每年重复的日子自动续上")),
        ("03-edit", ("Add a day in seconds", "Pick an emoji and a color"),
                    ("几秒加一个日子", "选个表情和颜色")),
    ]),
    "com.noobclaw.echojot": ((124, 77, 255), [
        ("01-home", ("Talk. Text appears.", "Offline dictation — your voice stays on your phone"),
                    ("说话，文字就出来", "离线听写，声音不出手机")),
        ("02-note", ("Notes you can actually use", "Copy, share or export every note"),
                    ("真正能用的笔记", "一键复制、分享、导出")),
    ]),
    "com.noobclaw.fieldstamp": ((46, 125, 50), [
        ("01-gallery", ("GPS stamped into every photo", "Coordinates, bearing and time, burned in at capture"),
                       ("每张照片都烙上定位", "经纬度、方位、时间，拍下即写入")),
        ("02-photo", ("Site evidence you can hand over", "Notes per photo, PDF and CSV reports"),
                     ("拿得出手的现场证据", "逐张备注，导出 PDF / CSV 报告")),
    ]),
    "com.noobclaw.goldenscout": ((245, 166, 35), [
        ("01-today", ("Golden hour, to the minute", "Sunrise, sunset and blue hour for your spot"),
                     ("黄金时段，精确到分", "日出、日落、蓝调时刻一屏看完")),
        ("02-plan", ("Plan any day ahead", "Know the light before you travel"),
                    ("提前规划任意一天", "出发前就知道光线")),
        ("03-spots", ("Save your favorite spots", "Works offline — no network at all"),
                     ("收藏你的机位", "完全离线，不联网")),
    ]),
    "com.noobclaw.orbit": ((47, 107, 255), [
        ("01-passes", ("When to look up", "Visible satellite passes for your spot"),
                      ("几点抬头", "你所在位置的可见卫星过境")),
        ("02-pass", ("And exactly where", "Rise, peak and set on a sky chart"),
                    ("朝哪儿看，画给你", "升起、最高、落下都在星图上")),
        ("03-targets", ("ISS, Tiangong, Hubble and more", "Predicted offline from orbital elements"),
                       ("空间站、天宫、哈勃…", "离线用轨道根数计算")),
    ]),
}


def font(lang, size, bold=True):
    if lang == "zh":
        return ImageFont.truetype(CJK_B if bold else CJK_R, size, index=2)
    return ImageFont.truetype(LATIN_B if bold else LATIN_M, size)


def wrap(d, text, f, maxw, cjk):
    if cjk:
        return [text]
    words, lines, cur = text.split(" "), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if d.textlength(t, font=f) <= maxw or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    return lines + [cur]


def fitted(d, text, lang, size, maxw, bold=True, max_lines=2):
    cjk = lang == "zh"
    while size > 40:
        f = font(lang, size, bold)
        lines = wrap(d, text, f, maxw, cjk)
        if len(lines) <= max_lines and max(d.textlength(l, font=f) for l in lines) <= maxw:
            return f, lines
        size -= 4
    f = font(lang, size, bold)
    return f, wrap(d, text, f, maxw, cjk)


def background(rgb):
    top = tuple(int(c * 0.18) for c in rgb)
    bot = tuple(int(c * 0.62) for c in rgb)
    bg = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(bg)
    for y in range(H):
        t = y / H
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    return bg


def status_bar(s):
    """Flutter's own capture has no system status bar; draw the standard one
    (9:41, full signal, wifi, battery, Dynamic Island) in the screen's own ink."""
    k = s.width / 440.0                      # points -> pixels (iPhone 6.9")
    d = ImageDraw.Draw(s)
    bg = s.getpixel((int(20 * k), int(20 * k)))[:3]
    ink = (0, 0, 0) if sum(bg) / 3 > 140 else (255, 255, 255)
    cy = 31 * k
    f = ImageFont.truetype(LATIN_B, int(17 * k))
    d.text((52 * k, cy), "9:41", font=f, fill=ink, anchor="mm")
    # Dynamic Island
    iw, ih, it = 126 * k, 37 * k, 11 * k
    d.rounded_rectangle([s.width / 2 - iw / 2, it, s.width / 2 + iw / 2, it + ih], ih / 2, fill=(0, 0, 0))
    # signal bars
    x0 = s.width - 118 * k
    for i in range(4):
        h = (4 + i * 2.6) * k
        d.rounded_rectangle([x0 + i * 4.6 * k, cy + 5.5 * k - h, x0 + i * 4.6 * k + 3.2 * k, cy + 5.5 * k], 1 * k, fill=ink)
    # wifi: three arcs
    wx, wy = s.width - 84 * k, cy + 5 * k
    for r in (11, 7.5, 4):
        d.arc([wx - r * k, wy - r * k, wx + r * k, wy + r * k], 225, 315, fill=ink, width=int(2.2 * k))
    d.ellipse([wx - 1.6 * k, wy - 3.2 * k, wx + 1.6 * k, wy], fill=ink)
    # battery
    bx, by = s.width - 64 * k, cy - 6 * k
    d.rounded_rectangle([bx, by, bx + 25 * k, by + 12 * k], 3.5 * k, outline=ink, width=int(1.2 * k))
    d.rounded_rectangle([bx + 2 * k, by + 2 * k, bx + 23 * k, by + 10 * k], 2 * k, fill=ink)
    d.rounded_rectangle([bx + 26.5 * k, by + 4 * k, bx + 28 * k, by + 8 * k], 1 * k, fill=ink)
    return s


def compose(raw, lang, title, sub, rgb):
    im = background(rgb)
    d = ImageDraw.Draw(im)
    maxw = W - 160
    tf, lines = fitted(d, title, lang, 108, maxw)
    y = 160
    for ln in lines:
        d.text((W // 2, y), ln, font=tf, fill="white", anchor="ma")
        y += int(tf.size * 1.16)
    sf, slines = fitted(d, sub, lang, 56, maxw, bold=False)
    y += 26
    accent = tuple(min(255, int(c * 0.55 + 255 * 0.45)) for c in rgb)
    for ln in slines:
        d.text((W // 2, y), ln, font=sf, fill=accent, anchor="ma")
        y += int(sf.size * 1.28)
    top = y + 64

    sw = 1060
    s = status_bar(Image.open(raw).convert("RGB"))
    s = s.resize((sw, int(s.height * sw / s.width)), Image.LANCZOS)
    pad, r = 16, 116
    card = Image.new("RGB", (sw + 2 * pad, s.height + 2 * pad), (12, 14, 18))
    inner = Image.new("L", s.size, 0)
    ImageDraw.Draw(inner).rounded_rectangle([0, 0, s.width - 1, s.height - 1], r - pad, fill=255)
    card.paste(s, (pad, pad), inner)
    mask = Image.new("L", card.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, card.width - 1, card.height - 1], r, fill=255)
    x = (W - card.width) // 2
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle([x, top + 28, x + card.width, top + 28 + card.height], r, fill=140)
    shadow = shadow.filter(ImageFilter.GaussianBlur(40))
    im.paste(Image.new("RGB", (W, H), (0, 0, 0)), (0, 0), shadow)
    im.paste(card, (x, top), mask)
    return im


def main():
    bundle, raw, out = sys.argv[1], sys.argv[2], sys.argv[3]
    rgb, plan = APPS[bundle]
    missing = []
    for lang, locs in (("en", ["en-US", "en-GB", "en-AU", "en-CA"]), ("zh", ["zh-Hans"])):
        n = 0
        dst = os.path.join(out, bundle, locs[0])
        shutil.rmtree(dst, ignore_errors=True)
        for name, en, zh in plan:
            p = os.path.join(raw, lang, name + ".png")
            if not os.path.exists(p):
                missing.append(f"{lang}/{name}")
                continue
            n += 1
            os.makedirs(dst, exist_ok=True)
            title, sub = en if lang == "en" else zh
            compose(p, lang, title, sub, rgb).save(os.path.join(dst, f"{n:02d}.jpg"), "JPEG", quality=90)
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
