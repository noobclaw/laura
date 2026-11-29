"""Download official font inputs to ignored build/, rejecting unexpected bytes."""
import hashlib
import json
import urllib.request
from pathlib import Path

APP=Path(__file__).resolve().parents[1]

if __name__=='__main__':
    manifest=json.loads((APP/'tools/font-sources.json').read_text())
    target=APP/'build/font-sources';target.mkdir(parents=True,exist_ok=True)
    for entry in manifest['files']:
        data=urllib.request.urlopen(entry['url'],timeout=60).read()
        if hashlib.sha256(data).hexdigest()!=entry['sha256']:
            raise SystemExit('Upstream font content changed: '+entry['file']+'. Review and update the manifest explicitly.')
        (target/entry['file']).write_bytes(data)
        print('Verified',entry['file'])
