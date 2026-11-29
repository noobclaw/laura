"""Exit 0 when the bundled fonts already contain every character used by strings/locales; 1 otherwise.
Claude QA 2026-11-29: lets CI skip re-subsetting (which is not byte-stable) when nothing is missing."""
import json, sys
from pathlib import Path
from fontTools.ttLib import TTFont
APP = Path(__file__).resolve().parent.parent
fonts = [TTFont(APP / 'assets/fonts' / f'{n}.ttf') for n in ('BayText', 'BayJP', 'BayKR', 'BayTC', 'BayRanks')]
cover = set().union(*(set(f.getBestCmap()) for f in fonts))
words = json.loads((APP / 'data/strings.json').read_text(encoding='utf-8'))
text = ''.join(v for table in words.values() for v in table.values() if isinstance(v, str))
text += ''.join(o['name'] for o in json.loads((APP / 'data/locales.json').read_text(encoding='utf-8')))
missing = sorted({c for c in text if not c.isspace() and ord(c) not in cover})
print('missing glyphs:', ''.join(missing) or 'none')
sys.exit(1 if missing else 0)
