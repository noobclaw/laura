# Draft Steam capsules composed only from existing Cozy Days game art (no new generated art).
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__))
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance
ART = os.path.join(HERE, '../../../../cozy-days/presentation/american-v1/')
world = Image.open(ART + 'home-world.webp').convert('RGB')
logo = Image.open(os.path.join(HERE, 'logo.png'))  # cut from branding/app-icon-1024.png by colour key
HD = {n: Image.open(ART + f'polish-20261129/{n}.webp').convert('RGBA') for n in ['plush', 'mug', 'books', 'cushion', 'headphones', 'backpack', 'tote', 'glasses', 'notebook']}
box = Image.open(ART + 'items/item-005.webp').convert('RGBA')
import glob
FONT = (glob.glob('/usr/share/fonts/**/FiraSans-Black.ttf', recursive=True) or glob.glob('/usr/share/fonts/**/ArchivoBlack*.ttf', recursive=True))[0]

def cover(img, W, H, fx=0.5, fy=0.5):
    s = max(W / img.width, H / img.height)
    r = img.resize((round(img.width * s), round(img.height * s)), Image.LANCZOS)
    x = round((r.width - W) * fx); y = round((r.height - H) * fy)
    return r.crop((x, y, x + W, y + H))

def place(canvas, sprite, cx, cy, h, rot=0, shadow=True):
    s = sprite.resize((round(sprite.width * h / sprite.height), round(h)), Image.LANCZOS)
    if rot: s = s.rotate(rot, expand=True, resample=Image.BICUBIC)
    x, y = round(cx - s.width / 2), round(cy - s.height / 2)
    if shadow:
        sh = Image.new('RGBA', s.size, (60, 40, 20, 0)); a = s.getchannel('A').point(lambda v: v * 0.45)
        sh.putalpha(a); sh = sh.filter(ImageFilter.GaussianBlur(max(2, h * 0.04)))
        canvas.alpha_composite(sh, (x + round(h * 0.03), y + round(h * 0.06)))
    canvas.alpha_composite(s, (x, y))

def tagline(canvas, text, cx, cy, size):
    d = ImageDraw.Draw(canvas); f = ImageFont.truetype(FONT, size)
    w = d.textlength(text, font=f); pad = size * 0.55
    x0, y0 = cx - w / 2 - pad, cy - size * 0.75
    d.rounded_rectangle((x0, y0, cx + w / 2 + pad, cy + size * 0.75), radius=size * 0.75, fill=(255, 248, 223, 245), outline=(165, 98, 40, 255), width=max(2, size // 9))
    d.text((cx, cy), text, font=f, fill=(140, 72, 26, 255), anchor='mm')

def glow(canvas, cx, cy, rx, ry, alpha=150):
    g = Image.new('RGBA', canvas.size, (0, 0, 0, 0)); d = ImageDraw.Draw(g)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(255, 246, 220, alpha))
    canvas.alpha_composite(g.filter(ImageFilter.GaussianBlur(min(rx, ry) * 0.45)))

def pile(canvas, cx, base, h):
    # a small heap of everyday items, back to front
    spec = [('cushion', -0.55, -0.18, 0.62, -12), ('books', 0.5, -0.2, 0.6, 8), ('backpack', -0.95, 0.05, 0.62, -6),
            ('mug', 0.05, 0.02, 0.5, 4), ('headphones', 0.95, 0.06, 0.52, 10), ('plush', -0.2, 0.12, 0.72, -3), ('glasses', 0.6, 0.3, 0.32, -8)]
    for name, dx, dy, sc, rot in spec: place(canvas, HD[name], cx + dx * h, base + dy * h, h * sc, rot)

def capsule(W, H, fy, logo_c, logo_w, tag=None, pile_c=None, pile_h=None, fx=0.5, dim=1.0):
    bg = cover(world, W, H, fx, fy)
    if dim != 1.0: bg = ImageEnhance.Brightness(bg).enhance(dim)
    c = bg.convert('RGBA')
    if pile_c: pile(c, pile_c[0], pile_c[1], pile_h)
    lw = logo_w; lh = round(logo.height * lw / logo.width)
    glow(c, logo_c[0], logo_c[1] + (tag[1] * 0.4 if tag else 0), lw * 0.62, lh * 0.75)
    l = logo.resize((lw, lh), Image.LANCZOS)
    c.alpha_composite(l, (round(logo_c[0] - lw / 2), round(logo_c[1] - lh / 2)))
    if tag: tagline(c, 'Sort & Tidy Up', logo_c[0], logo_c[1] + lh / 2 + tag[1] * 0.25, tag[1])
    return c.convert('RGB')

out = {
  'header_capsule_920x430':  capsule(920, 430, 0.30, (300, 170), 400, tag=(0, 34), pile_c=(700, 320), pile_h=170),
  'small_capsule_462x174':   capsule(462, 174, 0.30, (231, 82), 240, dim=0.92),
  'main_capsule_1232x706':   capsule(1232, 706, 0.32, (380, 260), 540, tag=(0, 44), pile_c=(900, 520), pile_h=260),
  'vertical_capsule_748x896': capsule(748, 896, 0.25, (374, 230), 560, tag=(0, 46), pile_c=(374, 700), pile_h=230),
  'library_capsule_600x900': capsule(600, 900, 0.25, (300, 220), 470, tag=(0, 40), pile_c=(300, 700), pile_h=200),
  'library_header_920x430':  capsule(920, 430, 0.30, (300, 170), 400, tag=(0, 34), pile_c=(700, 320), pile_h=170),
  'page_background_1438x810': ImageEnhance.Brightness(cover(world, 1438, 810, 0.5, 0.35).filter(ImageFilter.GaussianBlur(6))).enhance(0.85),
}
# Library hero: artwork only, no logo or text. The source art is 1086 px wide, so this is upscaled and soft.
out['library_hero_3840x1240_LOWRES'] = cover(world, 3840, 1240, 0.5, 0.33)
lg = Image.new('RGBA', (1280, 720), (0, 0, 0, 0)); ll = logo.resize((1100, round(logo.height * 1100 / logo.width)), Image.LANCZOS)
lg.alpha_composite(ll, ((1280 - ll.width) // 2, (720 - ll.height) // 2)); out['library_logo_1280x720_transparent'] = lg
for k, im in out.items():
    im.save(os.path.join(HERE, f'{k}-DRAFT.png')); print(k, im.size)
