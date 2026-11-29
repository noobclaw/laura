"""Prepare individually generated HD sprites and matching alpha geometry.

Generation is performed by built-in image_gen; this script only normalizes exports.
"""
import base64,hashlib,json,shutil
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'presentation/american-v1'
REV=BASE/'polish-20261129'
REV.mkdir(exist_ok=True)
rows=json.loads((ROOT/'qa/polish-generation-inputs-20261129.json').read_text())
extra=ROOT/'qa/stage8-hd-inputs-20261129.json'
if extra.exists():rows+=json.loads(extra.read_text())
for record in sorted((ROOT/'qa/hd-generation-20261129').glob('item-*.json')):
 if not record.name.endswith('-failure.json'):rows.append(json.loads(record.read_text()))
manifest=json.loads((BASE/'manifest.json').read_text())
backup=ROOT/'qa/polish-baseline-manifest-20261129.json'
if not backup.exists():backup.write_text(json.dumps(manifest,ensure_ascii=False,separators=(',',':')))
keys={'books':'item-046','plush':'item-056','pens':'item-103','keyboard':'item-060','mouse':'item-388','headphones':'item-389'}
rows=list({row.get('key',keys.get(row['name'],row['name'])):row for row in rows}.values())
def hull(points):
 p=sorted(set(points))
 def side(seq):
  out=[]
  for q in seq:
   while len(out)>1 and (out[-1][0]-out[-2][0])*(q[1]-out[-2][1])-(out[-1][1]-out[-2][1])*(q[0]-out[-2][0])<=0:out.pop()
   out.append(q)
  return out
 return side(p)[:-1]+side(reversed(p))[:-1]
report=[]
previous_report=REV/'technical-report.json'
previous={r['key']:r for r in json.loads(previous_report.read_text())} if previous_report.exists() else {}
for row in rows:
 name=row['name'];key=row.get('key',keys.get(name));source=Path(row['path']);copy=REV/f'{name}-source.png';shutil.copyfile(source,copy)
 (REV/f'{name}-prompt.txt').write_text(row['prompt']+'\n')
 if name=='porch':
  if (ROOT/'qa/bright-room-inputs-20261129.json').exists():continue
  image=Image.open(copy).convert('RGB');dest=REV/'room-porch.webp';image.save(dest,'WEBP',quality=96,method=6)
  manifest['rooms']['porch'].update(path=dest.relative_to(ROOT).as_posix(),pixels=list(image.size),source={'tool':'built-in image_gen','source':copy.relative_to(ROOT).as_posix(),'prompt':(REV/f'{name}-prompt.txt').relative_to(ROOT).as_posix(),'generated':'2026-11-29','sha256':hashlib.sha256(copy.read_bytes()).hexdigest()})
  continue
 cached=previous.get(key)
 if cached and manifest['items'][key].get('source',{}).get('generation_sha256')==hashlib.sha256(copy.read_bytes()).hexdigest() and (ROOT/cached['path']).exists() and hashlib.sha256((ROOT/cached['path']).read_bytes()).hexdigest()==cached['sha256']:
  report.append(cached)
  continue
 image=Image.open(copy).convert('RGBA');native=image.size
 # Remove only near-invisible generation matte noise, preserving antialiased edges.
 alpha=image.getchannel('A').point(lambda a:0 if a<32 else a);image.putalpha(alpha);bbox=alpha.getbbox();assert bbox
 image=image.crop(bbox);image.thumbnail((744,744),Image.Resampling.LANCZOS)
 padded=Image.new('RGBA',(image.width+24,image.height+24));padded.paste(image,(12,12));image=padded
 dest=REV/f'{name}.webp';image.save(dest,'WEBP',lossless=True,method=6)
 mask=image.getchannel('A').resize((48,48),Image.Resampling.NEAREST);bits=bytearray(288);points=[]
 for y in range(48):
  for x in range(48):
   if mask.getpixel((x,y))>=128:
    bit=y*48+x;bits[bit>>3]|=1<<(bit&7)
    points.extend([(x/48-.5,.5-y/48),((x+1)/48-.5,.5-(y+1)/48)])
 assert points and image.getchannel('A').getextrema()==(0,255)
 item=manifest['items'][key]
 item.update(path=dest.relative_to(ROOT).as_posix(),pixels=list(image.size),outline=hull(points),grid={'columns':48,'rows':48,'bits':base64.b64encode(bits).decode()},source={'kind':'built-in image_gen','source':copy.relative_to(ROOT).as_posix(),'prompt':(REV/f'{name}-prompt.txt').relative_to(ROOT).as_posix(),'generation_sha256':hashlib.sha256(copy.read_bytes()).hexdigest(),'generated':'2026-11-29'},sha256=hashlib.sha256(dest.read_bytes()).hexdigest(),technical_checks_passed=True,visual_review='HD family contact sheet reviewed; game-scale verification pending')
 item['source']['displayConcept']=row.get('displayConcept',item['category'])
 report.append({'key':key,'category':item['category'],'native':list(native),'pixels':list(image.size),'alpha':list(image.getchannel('A').getextrema()),'path':item['path'],'sha256':item['sha256']})
(BASE/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,separators=(',',':')))
(REV/'technical-report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2))
print(json.dumps(report))

if (ROOT/'qa/bright-room-inputs-20261129.json').exists():
 import runpy
 runpy.run_path(str(ROOT/'tools/apply-bright-rooms.py'),run_name='__main__')
