"""Subset OFL font inputs for the current localized resources; never copies system fonts."""
import json
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
root=Path(__file__).resolve().parents[1]
source=root/'build/font-sources'
out=root/'assets/fonts';out.mkdir(exist_ok=True)
strings=json.loads((root/'data/strings.json').read_text())
locales=json.loads((root/'data/locales.json').read_text())
text=''.join(value for lang in strings.values() for value in lang.values())+''.join(item['name'] for item in locales)+''.join(chr(i) for i in range(32,127))+'★✓♣♦♥♠'
records=[]
coverage=set()
for src,name,weight in [('NotoSansSC.ttf','BayText',600),('NotoSansJP.ttf','BayJP',600),('NotoSansKR.ttf','BayKR',600),('NotoSansTC.ttf','BayTC',600),('NotoSerif.ttf','BayRanks',700)]:
 font=TTFont(source/src)
 if 'fvar' in font:
  loc={axis.axisTag:(weight if axis.axisTag=='wght' else axis.defaultValue) for axis in font['fvar'].axes}
  font=instantiateVariableFont(font,loc,inplace=True)
 required=text if name!="BayRanks" else "0123456789JQKA"
 cmap=font.getBestCmap();missing=sorted({c for c in required if ord(c)>31 and ord(c) not in cmap})
 options=subset.Options();options.name_IDs=['*'];options.name_legacy=True;options.name_languages=['*'];options.recalc_timestamp=False
 sub=subset.Subsetter(options);sub.populate(text=text);sub.subset(font)
 for row in font['name'].names:
  if row.nameID in [1,2,3,4,6,16,17]:
   value='Regular' if row.nameID in [2,17] else name
   row.string=value.encode(row.getEncoding(),errors='replace')
 target=out/(name+'.ttf');font.save(target)
 if name!='BayRanks': coverage.update(font.getBestCmap())
 records.append({'file':str(target.relative_to(root)),'source':src,'size':target.stat().st_size,'requested_weight':weight,'missing_characters_in_this_face':missing,'cmap_count':len(font.getBestCmap()),'note':'Subset/renamed OFL font. Locale-specific primary with bundled fallback faces covers all current UI; not a full character library.'})
for family in ['NotoSansSC','NotoSansJP','NotoSansKR','NotoSansTC','NotoSerif']:
 (out/('OFL-'+family+'.txt')).write_text((source/('OFL-'+family+'.txt')).read_text())
missing=sorted({c for c in text if ord(c)>31 and ord(c) not in coverage})
assert not missing, missing
records.append({'combined_missing_characters':missing,'languages':list(strings),'required_characters':len(set(text))})
(root/'qa/results/font-report.json').write_text(json.dumps(records,ensure_ascii=False,indent=2))
print(json.dumps(records,ensure_ascii=False))
