from pathlib import Path
from check_l10n import ROOT,check
from hashlib import sha256
from render_icon import render, verify, IOS
import os, argparse, json, shutil

targets=['ios','android','taptap_cn','taptap_io']

def build(name):
    root=ROOT/'dist'/name
    if root.is_symlink() or root.resolve().parent!=ROOT/'dist': raise ValueError(root)
    out=root/'pkg/pegburst' if name=='taptap_cn' else root/'web'
    if root.exists():shutil.rmtree(root)
    shutil.copytree(ROOT/'src',out,ignore=shutil.ignore_patterns('bot.js'))
    if name.startswith('taptap'):
        shutil.copyfile(ROOT/'platforms'/name/'icon.png',out/'icon.png')
    env=name.upper()
    config={'id':name,'listing':os.getenv(env+'_LISTING_URL',''),
            'adUnit':os.getenv('TAPTAP_CN_AD_UNIT','') if name=='taptap_cn' else ''}
    if name=='ios':
        # Independent of the request for strings.txt, including a stalled response body.
        config['fallbackStrings']=(out/'ui/strings.txt').read_text('utf8')
    if config['listing'] and not config['listing'].startswith('https://'): raise ValueError('listing URL')
    (out/'config.js').write_text('window.platform='+json.dumps(config)+'\n',encoding='utf8')
    files={p.relative_to(root).as_posix():sha256(p.read_bytes()).hexdigest() for p in sorted(root.rglob('*')) if p.is_file()}
    (root/'manifest.json').write_text(json.dumps({'platform':name,'sha256':files},indent=2)+'\n',encoding='utf8')
    print(name,len(files),'SHA-256 entries',out)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    group=parser.add_mutually_exclusive_group(required=True)
    group.add_argument('--all',action='store_true')
    group.add_argument('--platform','--target',choices=targets)
    args=parser.parse_args()
    check()
    render()
    verify(IOS,1024)
    for name in targets if args.all else [args.platform]:build(name)
