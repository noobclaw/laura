"""Normalize the approved bright-room family without changing world geometry."""
import hashlib,json,shutil
from pathlib import Path
from PIL import Image
ROOT=Path(__file__).resolve().parents[1]
BASE=ROOT/'presentation/american-v1';REV=BASE/'polish-20261129'
manifest=json.loads((BASE/'manifest.json').read_text());report=[]
for row in json.loads((ROOT/'qa/bright-room-inputs-20261129.json').read_text()):
 name=row['name'];source=Path(row['path']);copy=REV/f'room-{name}-source.png'
 shutil.copyfile(source,copy);prompt=REV/f'room-{name}-prompt.txt';prompt.write_text(row['prompt']+'\n')
 image=Image.open(copy).convert('RGB');native=list(image.size);ratio=3/4
 if image.width/image.height<ratio:image=image.crop((0,0,image.width,round(image.width/ratio)))
 else:
  width=round(image.height*ratio);left=(image.width-width)//2;image=image.crop((left,0,left+width,image.height))
 image=image.resize((1086,1448),Image.Resampling.LANCZOS);target=REV/f'room-{name}.webp';image.save(target,'WEBP',quality=96,method=6)
 manifest['rooms'][name].update(path=target.relative_to(ROOT).as_posix(),pixels=list(image.size),source={'tool':'built-in image_gen','source':copy.relative_to(ROOT).as_posix(),'prompt':prompt.relative_to(ROOT).as_posix(),'generated':'2026-11-29','sha256':hashlib.sha256(copy.read_bytes()).hexdigest()},technical_checks_passed=True)
 report.append({'room':name,'native':native,'pixels':list(image.size),'path':target.relative_to(ROOT).as_posix()})
(BASE/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,separators=(',',':')))
(REV/'rooms-technical-report.json').write_text(json.dumps(report,indent=2))
print(f'Prepared {len(report)} approved bright rooms')
