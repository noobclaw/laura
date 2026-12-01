# Cut a draft Steam trailer (1920x1080, 30 fps, H.264) from real gameplay captured by qa/e2e.mjs --video.
# usage: python3 make_trailer.py <gameplay-capture.mp4> <frames.json with marks> <out.mp4> [music.m4a]
# No new art: title/end cards reuse the game logo and home art; overlays are plain text.
import json, os, subprocess, sys, tempfile, glob
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance
HERE = os.path.dirname(os.path.abspath(__file__))
ART = os.path.join(HERE, '../../../../cozy-days/presentation/american-v1/')
LOGO = Image.open(os.path.join(HERE, '../capsules/logo.png'))
FONT = (glob.glob('/usr/share/fonts/**/FiraSans-Black.ttf', recursive=True) + glob.glob('/usr/share/fonts/**/DejaVuSans-Bold.ttf', recursive=True))[0]
src, meta, out = sys.argv[1:4]; music = sys.argv[4] if len(sys.argv) > 4 else None
info = json.load(open(meta)); marks = info['marks']; picks = info.get('picks', [])
t0 = info['frames'][0][1] * 1000  # video t=0 is the first screencast frame
sec = lambda k: (marks[k] - t0) / 1000
tmp = tempfile.mkdtemp()

def card(name, sub=None, dim=0.8):
    bg = Image.open(ART + 'home-world.webp').convert('RGB')
    s = 1920 / bg.width; bg = bg.resize((1920, round(bg.height * s)), Image.LANCZOS).crop((0, 300, 1920, 1380))
    bg = ImageEnhance.Brightness(bg.filter(ImageFilter.GaussianBlur(5))).enhance(dim).convert('RGBA')
    lw = 900; l = LOGO.resize((lw, round(LOGO.height * lw / LOGO.width)), Image.LANCZOS)
    bg.alpha_composite(l, ((1920 - lw) // 2, 300 - l.height // 2 + 120))
    if sub:
        d = ImageDraw.Draw(bg); f = ImageFont.truetype(FONT, 64)
        d.text((960, 860), sub, font=f, fill=(255, 248, 223), anchor='mm', stroke_width=6, stroke_fill=(120, 62, 22))
    p = os.path.join(tmp, f'{name}.png'); bg.convert('RGB').save(p); return p

def caption(name, text):
    im = Image.new('RGBA', (1920, 1080), (0, 0, 0, 0)); d = ImageDraw.Draw(im); f = ImageFont.truetype(FONT, 72)
    w = d.textlength(text, font=f)
    d.rounded_rectangle((960 - w / 2 - 50, 930 - 62, 960 + w / 2 + 50, 930 + 62), radius=60, fill=(255, 248, 223, 235), outline=(165, 98, 40, 255), width=6)
    d.text((960, 930), text, font=f, fill=(140, 72, 26), anchor='mm')
    p = os.path.join(tmp, f'{name}.png'); im.save(p); return p

title = card('title', 'Sort & Tidy Up')
end = card('end', 'Windows · macOS  —  Buy once, no ads')
caps = [caption('c1', 'Tidy cozy rooms, one box at a time'), caption('c2', '160 hand-arranged levels'),
        caption('c3', 'Every helper included'), caption('c4', 'No ads · No energy · No in-game purchases')]
# Gameplay: a montage of short clips around each pick (skips the keyboard focus moving between objects),
# then the level-clear celebration, then a second level. Falls back to plain segments without pick marks.
L12, RES, L33, END = sec('level12'), sec('result'), sec('level33'), sec('end')
def run(args): subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', *args], check=True)
parts = []
def still(img, dur, name):
    p = os.path.join(tmp, f'{name}.mp4')
    run(['-i', img, '-vf', f"scale=1920:1080,zoompan=z='min(zoom+0.0006,1.06)':d={int(dur*30)}:s=1920x1080:fps=30,fade=t=in:st=0:d=0.6,fade=t=out:st={dur-0.6}:d=0.6,format=yuv420p", '-c:v', 'libx264', '-crf', '18', '-r', '30', p]); return p
def montage(name, times, cap, lead=0.15, tail=0.85):
    clips = []
    for i, t in enumerate(times):
        c = os.path.join(tmp, f'{name}-{i:03d}.mp4')
        run(['-ss', f'{max(0, t - lead):.3f}', '-t', f'{lead + tail:.3f}', '-i', src, '-an', '-vf', 'scale=1920:1080,fps=30,format=yuv420p', '-c:v', 'libx264', '-crf', '17', c])
        clips.append(c)
    lst = os.path.join(tmp, f'{name}.txt'); open(lst, 'w').write(''.join(f"file '{c}'\n" for c in clips))
    joined = os.path.join(tmp, f'{name}-joined.mp4'); run(['-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', joined])
    return overlay(name, joined, cap)
def overlay(name, clip, cap, start=0.4, length=4.5):
    dur = float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', clip], capture_output=True, text=True).stdout)
    p = os.path.join(tmp, f'{name}-cap.mp4')
    run(['-i', clip, '-i', cap, '-filter_complex', f"[0:v][1:v]overlay=0:0:enable='between(t,{start},{min(dur - 0.3, start + length):.2f})',fade=t=in:st=0:d=0.3,fade=t=out:st={dur - 0.3:.2f}:d=0.3,format=yuv420p", '-c:v', 'libx264', '-crf', '17', '-r', '30', p])
    return p
def segment(name, a, b, cap):
    c = os.path.join(tmp, f'{name}-raw.mp4'); run(['-ss', f'{a:.2f}', '-t', f'{b - a:.2f}', '-i', src, '-an', '-vf', 'scale=1920:1080,fps=30,format=yuv420p', '-c:v', 'libx264', '-crf', '17', c])
    return overlay(name, c, cap)
rel = [(t - t0) / 1000 for t in picks]
p12 = [t for t in rel if L12 < t < RES - 8][:20]; p33 = [t for t in rel if L33 < t < END][:16]
parts.append(still(title, 3.5, 'p0'))
if p12:
    parts.append(montage('m12', p12[:10], caps[0])); parts.append(montage('m12b', p12[10:20], caps[1]))
else:
    parts.append(segment('s12', max(0, L12 - 1.5), min(L12 + 14, RES - 6), caps[0]))
parts.append(segment('res', RES - 5.5, RES - 0.2, caps[2]))
parts.append(montage('m33', p33, caps[3]) if p33 else segment('s33', L33 + 1, min(L33 + 12, END), caps[3]))
parts.append(still(end, 4, 'p9'))
lst = os.path.join(tmp, 'list.txt'); open(lst, 'w').write(''.join(f"file '{p}'\n" for p in parts))
silent = os.path.join(tmp, 'silent.mp4')
run(['-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', silent])
if music:
    run(['-i', silent, '-i', music, '-shortest', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '192k', '-af', 'afade=t=out:st=0:d=0', out])
else:
    # Steam accepts silent video, but a trailer should get a licensed music bed before upload (ART-FIX AF-D06).
    run(['-i', silent, '-f', 'lavfi', '-i', 'anullsrc=r=48000:cl=stereo', '-shortest', '-c:v', 'copy', '-c:a', 'aac', out])
print(out)
