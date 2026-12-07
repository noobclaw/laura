"""Store each distinct stage form once in the TapTap package (lossless).

The 160 stage files repeat the same forms (outline + hit-mask grid) under different ids: 23,741 form entries
but only 7,375 distinct contents (53 MB -> 16 MB raw, ~10 MB -> ~2.6 MB zipped). Each distinct form is written to
data/f/<hash>.json and the stage keeps the hash; src/catalog.js readStage puts the forms back on load.
    python3 tools/taptap-dedupe-forms.py <package dir>
"""
import hashlib, json, sys
from pathlib import Path

data = Path(sys.argv[1]) / 'data'
store = data / 'f'
store.mkdir(exist_ok=True)
before = after = refs = 0
seen = set()
for stage in sorted(data.glob('stage-*.json')):
    raw = stage.read_text(encoding='utf-8')
    before += len(raw.encode())
    payload = json.loads(raw)
    forms = payload.get('forms')
    if isinstance(forms, dict):
        for form_id, form in list(forms.items()):
            if isinstance(form, str):
                continue
            text = json.dumps(form, separators=(',', ':'), ensure_ascii=False)
            digest = hashlib.sha256(text.encode()).hexdigest()[:24]
            forms[form_id] = digest
            refs += 1
            if digest not in seen:
                seen.add(digest)
                (store / f'{digest}.json').write_text(text, encoding='utf-8')
                after += len(text.encode())
    out = json.dumps(payload, separators=(',', ':'), ensure_ascii=False)
    stage.write_text(out, encoding='utf-8')
    after += len(out.encode())
print(f'forms: {refs} entries -> {len(seen)} files; stage data {before / 1e6:.1f} MB -> {after / 1e6:.1f} MB')
