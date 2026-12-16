"""Register, verify and distribute the exact PegBurst iOS build selected by CI."""
import argparse
import base64
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from zipfile import ZipFile

from check_l10n import ROOT, LANGS

BUNDLE_ID='com.laura.pegburst'
API='https://api.appstoreconnect.apple.com'


class APIError(RuntimeError):
    def __init__(self,status,path,codes=''):
        self.status=status
        super().__init__(f'{path} HTTP {status} {codes}')


def token(kid,issuer,pem):
    from cryptography.hazmat.primitives import hashes,serialization
    from cryptography.hazmat.primitives.asymmetric import ec,utils
    key=serialization.load_pem_private_key(pem,password=None)
    if not isinstance(key,ec.EllipticCurvePrivateKey) or key.curve.name!='secp256r1':
        raise ValueError('A team P-256 API key is required')
    now=int(time.time())
    def encode(value):
        return base64.urlsafe_b64encode(value).decode().rstrip('=')
    parts=[{'typ':'JWT','alg':'ES256','kid':kid},
           {'iss':issuer,'aud':'appstoreconnect-v1','iat':now-10,'exp':now+600}]
    unsigned='.'.join(encode(json.dumps(p,separators=(',',':')).encode()) for p in parts)
    signature=key.sign(unsigned.encode(),ec.ECDSA(hashes.SHA256()))
    raw=b''.join(v.to_bytes(32,'big') for v in utils.decode_dss_signature(signature))
    return unsigned+'.'+encode(raw)


class Connect:
    def __init__(self):
        self.key_id=os.environ['ASC_KEY_ID']
        self.issuer=os.environ['ASC_ISSUER_ID']
        if not re.fullmatch('[A-Za-z0-9]+',self.key_id) or not self.issuer:
            raise ValueError('Missing team API key ID or issuer')
        self.pem=(Path(os.environ['ASC_KEY_PATH']).read_bytes() if os.getenv('ASC_KEY_PATH')
                  else os.environ['ASC_KEY_P8'].replace('\\n','\n').encode())

    def request(self,path,data=None):
        url=API+path if path.startswith('/') else path
        if not url.startswith(API+'/v1/'):
            raise ValueError('Unexpected API host or version')
        payload=None if data is None else json.dumps({'data':data}).encode()
        for attempt in range(4):
            headers={'Content-Type':'application/json',
                     'Authorization':'Bearer '+token(self.key_id,self.issuer,self.pem)}
            try:
                with urlopen(Request(url,data=payload,headers=headers),timeout=45) as response:
                    return json.loads(response.read() or b'{}')
            except HTTPError as error:
                if payload is not None or attempt==3 or error.code not in (429,500,502,503,504):
                    raise APIError(error.code,url.split('?')[0]) from None
            except (TimeoutError,URLError):
                if payload is not None or attempt==3:raise
            time.sleep(2**(attempt+1))

    def rows(self,path,**params):
        cursor=path+'?'+urlencode(dict(limit=200,**params))
        while cursor:
            page=self.request(cursor)
            yield from page['data']
            cursor=page.get('links',{}).get('next')


def register(asc):
    def lookup():
        rows=asc.rows('/v1/bundleIds',**{'filter[identifier]':BUNDLE_ID})
        return next((row for row in rows if row['attributes']['identifier']==BUNDLE_ID
                     and row['attributes']['platform'] in ('IOS','UNIVERSAL')),None)
    match=lookup()
    if match:return match
    attrs=dict(identifier=BUNDLE_ID,name='PegBurst',platform='IOS')
    try:
        return asc.request('/v1/bundleIds',dict(type='bundleIds',attributes=attrs))['data']
    except APIError as error:
        if error.status in (409,422):
            match=lookup()
            if match:return match
        raise


def verify(path):
    with ZipFile(path) as package:
        roots=[s[:-10] for s in package.namelist() if re.fullmatch(r'Payload/[^/]+\.app/Info\.plist',s)]
        if roots!=['Payload/PegBurst.app/']:raise ValueError('Expected Payload/PegBurst.app')
        root=roots[0]
        required=['PrivacyInfo.xcprivacy','_CodeSignature/CodeResources','web/index.html',
                  'web/bundle.js','web/ui/strings.txt','web/ui/game.css','web/favicon.png']
        required+=[f'{locale}.lproj/InfoPlist.strings' for locale in LANGS]
        for entry in required:
            if root+entry not in package.namelist() or not package.getinfo(root+entry).file_size:
                raise ValueError('Missing IPA resource '+entry)
        html=package.read(root+'web/index.html').decode('utf8')
        if (re.findall(r'<script\b[^>]*>',html,re.I)!=['<script src="./bundle.js">'] or
                '<link rel="stylesheet" href="./ui/game.css">' not in html):
            raise ValueError('Expected a single classic bundle.js and game.css in web/index.html')
        script=package.read(root+'web/bundle.js').decode('utf8')
        if ('window.platform.inlineStrings=' not in script or 'modules["ui/main.js"]' not in script or
                re.search(r'^(import|export)\s|\bfetch\s*\(',script,re.M)):
            raise ValueError('Expected self-contained web/bundle.js with inline translations')
        info=plistlib.loads(package.read(root+'Info.plist'))
        plistlib.loads(package.read(root+'PrivacyInfo.xcprivacy'))
    if info.get('CFBundleIdentifier')!=BUNDLE_ID:raise ValueError('Wrong bundle ID')
    if info.get('ITSAppUsesNonExemptEncryption') is not False:raise ValueError('Expected encryption flag false')
    ats=info.get('NSAppTransportSecurity')
    if not isinstance(ats,dict) or ats.get('NSAllowsLocalNetworking') is not True:
        raise ValueError('Expected NSAppTransportSecurity.NSAllowsLocalNetworking = true')
    number=str(info['CFBundleVersion'])
    if os.getenv('IOS_BUILD_NUMBER',number)!=number:raise ValueError('Build number mismatch')
    return info['CFBundleShortVersionString'],number


def ipa_info(path):
    return verify(path)


def find_build(asc,app,version,number):
    query={'filter[app]':app,'filter[version]':number,'include':'preReleaseVersion'}
    cursor='/v1/builds?'+urlencode(query)
    while cursor:
        page=asc.request(cursor)
        valid_trains={v['id'] for v in page.get('included',[]) if v['type']=='preReleaseVersions'
                      and v['attributes']['version']==version and v['attributes']['platform']=='IOS'}
        for row in page['data']:
            ref=row['relationships']['preReleaseVersion'].get('data')
            if ref and ref['id'] in valid_trains and row['attributes']['version']==number:return row
        cursor=page.get('links',{}).get('next')
    return None


def wait_for_build(asc,app,version,number,current=None,timeout=2400):
    end=time.monotonic()+timeout
    while True:
        attrs=current['attributes'] if current else {}
        status=attrs.get('processingState','WAITING')
        print(f'PegBurst {version} ({number}) {status}',flush=True)
        if status in ('INVALID','FAILED') or attrs.get('expired'):
            raise RuntimeError('Unusable or expired build')
        if status=='VALID':return current['id']
        if time.monotonic()>=end:raise TimeoutError('Waiting for App Store Connect')
        time.sleep(25)
        current=find_build(asc,app,version,number)


def link(asc,group,kind,item_id):
    if kind=='builds':
        path=f'/v1/builds/{item_id}/relationships/betaGroups'
        relationship={'type':'betaGroups','id':group}
    elif kind=='betaTesters':
        path=f'/v1/betaGroups/{group}/relationships/betaTesters'
        relationship={'type':'betaTesters','id':item_id}
    else:
        raise ValueError(kind)
    def attached():
        return any(row['id']==item_id for row in asc.rows(f'/v1/betaGroups/{group}/{kind}'))

    # Automatic distribution can attach this build before processing finishes.
    if attached():return
    try:
        asc.request(path,[relationship])
    except APIError as error:
        if kind=='betaTesters' and error.status==409:return
        if error.status not in (409,422):raise
    else:
        if kind=='betaTesters':return
    # A successful write or a concurrent attachment may take time to appear.
    # A 422 alone is never evidence of membership.
    for attempt in range(13):
        if attempt:time.sleep(5)
        if attached():return
    raise RuntimeError(f'{kind} member {item_id} missing from Internal after 60 seconds')


def internal_group(asc,app,build_id):
    groups=asc.rows(f'/v1/apps/{app}/betaGroups')
    group=next((g for g in groups if g['attributes']['isInternalGroup'] and
                g['attributes']['name'].casefold()=='internal'),None)
    if not group:
        group=asc.request('/v1/betaGroups',{
            'type':'betaGroups','attributes':{'name':'Internal','isInternalGroup':True},
            'relationships':{'app':{'data':{'type':'apps','id':app}}}})['data']
    gid=group['id']
    email=os.getenv('TESTFLIGHT_TESTER_EMAIL')
    if not email:
        email=next((u['attributes']['username'] for u in asc.rows('/v1/users')
                    if 'ACCOUNT_HOLDER' in u['attributes']['roles']),None)
    if not email:raise RuntimeError('No internal tester or account holder found')
    users=asc.rows('/v1/betaTesters',**{'filter[email]':email})
    tester=next((u for u in users if u['attributes']['email'].casefold()==email.casefold()),None)
    if tester:
        link(asc,gid,'betaTesters',tester['id'])
    else:
        asc.request('/v1/betaTesters',{'type':'betaTesters','attributes':{'email':email},
            'relationships':{'betaGroups':{'data':[{'type':'betaGroups','id':gid}]}}})
    link(asc,gid,'builds',build_id)
    return gid


def upload(asc,ipa):
    with tempfile.TemporaryDirectory() as tmp:
        folder=Path(tmp)/'private_keys'
        folder.mkdir(mode=0o700)
        secret=folder/f'AuthKey_{asc.key_id}.p8'
        secret.write_bytes(asc.pem)
        secret.chmod(0o600)
        subprocess.run(['xcrun','altool','--upload-app','-f',str(ipa.resolve()),'-t','ios',
                        '--apiKey',asc.key_id,'--apiIssuer',asc.issuer],check=True,cwd=tmp,
                       env=dict(os.environ,API_PRIVATE_KEYS_DIR=str(folder)),timeout=1200)


def distribute(asc,ipa):
    version,number=ipa_info(ipa)
    apps=asc.rows('/v1/apps',**{'filter[bundleId]':BUNDLE_ID})
    app=next((a['id'] for a in apps if a['attributes']['bundleId']==BUNDLE_ID),None)
    if not app:raise RuntimeError('Create or grant access to the PegBurst app record in App Store Connect')
    build=find_build(asc,app,version,number)
    if not build:upload(asc,ipa)
    bid=wait_for_build(asc,app,version,number,build)
    gid=internal_group(asc,app,bid)
    print(f'VALID build {bid} verified in Internal {gid}')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command',choices=['register','verify','distribute'])
    parser.add_argument('--ipa',type=Path)
    args=parser.parse_args()
    if args.command=='register':
        print('Registered',register(Connect())['id'])
    else:
        files=[args.ipa] if args.ipa else list((ROOT/'build/ipa').glob('*.ipa'))
        if len(files)!=1:parser.error('Supply one IPA file')
        if args.command=='verify':print('Verified',BUNDLE_ID,*verify(files[0]))
        else:distribute(Connect(),files[0])
