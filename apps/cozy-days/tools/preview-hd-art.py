"""Make labelled QA contact sheets; never modify production images."""
import json,sys
from pathlib import Path
from PIL import Image,ImageDraw
ROOT=Path(__file__).resolve().parents[1]
OUT=Path(sys.argv[1]);OUT.mkdir(parents=True,exist_ok=True)
rows=[json.loads(p.read_text()) for p in sorted((ROOT/'qa/hd-generation-20261129').glob('item-*.json')) if not p.name.endswith('-failure.json')]
for batch in range((len(rows)+23)//24):
 group=rows[batch*24:(batch+1)*24];sheet=Image.new('RGB',(1200,1000),'#e4ece0');draw=ImageDraw.Draw(sheet)
 for i,row in enumerate(group):
  im=Image.open(row['path']).convert('RGBA');alpha=im.getchannel('A').point(lambda a:0 if a<32 else a);im.putalpha(alpha);im=im.crop(alpha.getbbox());im.thumbnail((184,207));x=i%6*200+(200-im.width)//2;y=i//6*250+8;sheet.paste(im,(x,y),im);draw.text((i%6*200+5,i//6*250+220),row['key']+' '+row['category'][:19],fill='#233e34')
 dest=OUT/f'cozy-hd-clean-sheet-{batch+1:02}.jpg';sheet.save(dest,quality=94)
 (OUT/f'cozy-hd-clean-sheet-{batch+1:02}.json').write_text(json.dumps([{'key':r['key'],'path':r['path'],'category':r['category']} for r in group],indent=2))
print(json.dumps({'generated':len(rows),'sheets':(len(rows)+23)//24,'failed':len(list((ROOT/'qa/hd-generation-20261129').glob('*-failure.json')))}))
