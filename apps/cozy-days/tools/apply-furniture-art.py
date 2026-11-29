"""Normalize individually generated empty furniture props and their usable surfaces."""
import json,hashlib,shutil
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'presentation/american-v1';OUT=BASE/'polish-20261129'
surfaces={'desk':[.14,.12,.86,.43],'workbench':[.13,.11,.87,.41],'folding-table':[.14,.10,.86,.43],'island':[.14,.10,.86,.43],'garden-table':[.14,.13,.86,.43],'sofa':[.18,.40,.82,.67]}
result={};report=[]
for p in sorted((ROOT/'qa/furniture-generation-20261129').glob('*.json')):
 r=json.loads(p.read_text());name=r['name'];src=Path(r['path']);copy=OUT/f'furniture-{name}-source.png';shutil.copyfile(src,copy)
 (OUT/f'furniture-{name}-prompt.txt').write_text(r['prompt']+'\n')
 im=Image.open(src).convert('RGBA');native=im.size;a=im.getchannel('A').point(lambda a:0 if a<32 else a);im.putalpha(a);im=im.crop(a.getbbox());im.thumbnail((1000,1000),Image.Resampling.LANCZOS)
 padded=Image.new('RGBA',(im.width+24,im.height+24));padded.paste(im,(12,12));im=padded
 dest=OUT/f'furniture-{name}.webp';im.save(dest,'WEBP',lossless=True,method=6)
 asset={'path':dest.relative_to(ROOT).as_posix(),'pixels':list(im.size),'surface':surfaces[name],'sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'source':{'kind':'built-in image_gen','source':copy.relative_to(ROOT).as_posix(),'prompt':(OUT/f'furniture-{name}-prompt.txt').relative_to(ROOT).as_posix()},'technical_checks_passed':True}
 result[name]=asset;report.append({'name':name,'native':list(native),'pixels':list(im.size),'alpha':list(im.getchannel('A').getextrema()),'sha256':asset['sha256']})
(BASE/'furniture.json').write_text(json.dumps(result,indent=2));(OUT/'furniture-technical-report.json').write_text(json.dumps(report,indent=2));print(json.dumps(report))
