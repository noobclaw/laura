#!/usr/bin/env python3
"""Narrow App Store Connect transport; keys only come from runner environment."""
import base64
import json
import os
import time
import urllib.request
import urllib.parse
import urllib.error
from cryptography.hazmat.primitives.serialization import load_pem_private_key
from cryptography.hazmat.primitives.asymmetric import ec, utils
from cryptography.hazmat.primitives import hashes

BUNDLE_ID = 'com.laura.lanternbay'

def b64(raw):
    return base64.urlsafe_b64encode(raw).rstrip(b'=')

def token():
    now = int(time.time())
    header = {'alg':'ES256','kid':os.environ['ASC_KEY_ID'],'typ':'JWT'}
    payload = {'iss':os.environ['ASC_ISSUER_ID'],'iat':now,'exp':now+900,'aud':'appstoreconnect-v1'}
    data = b'.'.join(b64(json.dumps(x,separators=(',',':')).encode()) for x in (header,payload))
    key = load_pem_private_key(os.environ['ASC_KEY_P8'].encode(), password=None)
    r,s = utils.decode_dss_signature(key.sign(data,ec.ECDSA(hashes.SHA256())))
    return (data+b'.'+b64(r.to_bytes(32,'big')+s.to_bytes(32,'big'))).decode()

def api(path, body=None, method=None):
    req = urllib.request.Request('https://api.appstoreconnect.apple.com'+path,
        data=json.dumps(body).encode() if body is not None else None, method=method)
    req.add_header('Authorization','Bearer '+token())
    req.add_header('Content-Type','application/json')
    try:
        with urllib.request.urlopen(req, timeout=60) as response:
            data=response.read()
            return json.loads(data) if data else {}
    except urllib.error.HTTPError as error:
        # Only ASC error codes/titles are logged, never request headers or keys.
        info=json.loads(error.read())
        raise RuntimeError(f'ASC HTTP {error.code}: '+json.dumps([
            {'code':e.get('code'),'title':e.get('title'),'detail':e.get('detail'),
             'associated':[{'code':a.get('code'),'detail':a.get('detail')}
                           for errs in ((e.get('meta') or {}).get('associatedErrors') or {}).values() for a in errs]}
            for e in info.get('errors',[])])) from None

def all_pages(path):
    rows=[]
    while path:
        data=api(path); rows.extend(data.get('data',[]))
        next_url=data.get('links',{}).get('next')
        path=next_url.removeprefix('https://api.appstoreconnect.apple.com') if next_url else None
    return rows

def inspect():
    apps=all_pages('/v1/apps?limit=200&fields[apps]=name,bundleId')
    print('Apple app records:',json.dumps([{'id':a['id'],**a['attributes']} for a in apps],ensure_ascii=False))
    for app in apps:
        # Report group metadata only, not tester emails or personal records.
        groups=all_pages('/v1/apps/'+app['id']+'/betaGroups?limit=200')
        print('TestFlight groups:',json.dumps({'app':app['attributes']['name'],'app_id':app['id'],
            'groups':[{'id':g['id'],'name':g['attributes']['name'],
            'internal':g['attributes'].get('isInternalGroup'),
            'public_link':g['attributes'].get('publicLink') if g['attributes'].get('publicLinkEnabled') else None} for g in groups]},ensure_ascii=False))
    found=[a for a in apps if a['attributes']['bundleId']==BUNDLE_ID]
    print('LANTERN_APP_RECORD_PRESENT='+str(bool(found)).lower())

def app_record():
    rows=api('/v1/apps?'+urllib.parse.urlencode({'filter[bundleId]':BUNDLE_ID}))['data']
    if len(rows)!=1:
        raise RuntimeError('LANTERN_APP_RECORD_MISSING: Create Lantern Bay in App Store Connect, iOS, bundle '+BUNDLE_ID+', SKU lantern-bay-ios. The signed IPA has already been preserved as a workflow artifact.')
    return rows[0]['id']

def distribute():
    import subprocess
    from pathlib import Path
    app_id=app_record()
    groups=all_pages('/v1/apps/'+app_id+'/betaGroups?limit=200')
    selected=os.environ.get('TESTFLIGHT_GROUP_ID','')
    matching=[g for g in groups if g['id']==selected] if selected else [g for g in groups if g['attributes'].get('isInternalGroup')]
    if len(matching)!=1:
        raise RuntimeError('TESTFLIGHT_GROUP_REQUIRED: Select a testing group belonging to Lantern Bay. No unrelated app group was used.')
    group=matching[0]
    if not group['attributes'].get('isInternalGroup'):
        raise RuntimeError('External testing needs a separate beta-review check; this workflow distributes internal builds only.')
    ipa=next((Path(__file__).resolve().parents[1]/'build/ipa').glob('*.ipa'))
    key_dir=Path.home()/'.appstoreconnect/private_keys'
    key_dir.mkdir(parents=True,exist_ok=True)
    key_path=key_dir/('AuthKey_'+os.environ['ASC_KEY_ID']+'.p8')
    key_path.write_text(os.environ['ASC_KEY_P8']);key_path.chmod(0o600)
    result=subprocess.run(['xcrun','altool','--upload-app','-f',str(ipa),'-t','ios',
        '--apiKey',os.environ['ASC_KEY_ID'],'--apiIssuer',os.environ['ASC_ISSUER_ID']],capture_output=True,text=True)
    print(result.stdout);print(result.stderr)
    if result.returncode or 'ERROR:' in result.stdout+result.stderr:
        raise RuntimeError('Apple upload failed; IPA is retained for retry.')
    build_number=os.environ['IOS_BUILD_NUMBER']
    for attempt in range(50):
        builds=api('/v1/builds?'+urllib.parse.urlencode({'filter[app]':app_id,'filter[version]':build_number,'limit':10}))['data']
        if builds:
            build=builds[0];state=build['attributes']['processingState']
            print('Apple build processing:',state,flush=True)
            if state=='VALID':break
            if state in ['FAILED','INVALID']:raise RuntimeError('Apple rejected the uploaded build: '+state)
        time.sleep(30)
    else:raise RuntimeError('Upload completed but Apple processing is still pending; distribution was not claimed.')
    try:
        api('/v1/betaGroups/'+group['id']+'/relationships/builds',{'data':[{'type':'builds','id':build['id']}]},'POST')
    except RuntimeError as error:
        # Internal groups with automatic distribution receive every build themselves and
        # reject manual assignment with 422; the read-back below is the real proof.
        if 'ASC HTTP 422' not in str(error) or 'Cannot add internal group' not in str(error):raise
        print('Group uses automatic distribution; verifying by read-back.',flush=True)
    for attempt in range(10):
        linked=all_pages('/v1/betaGroups/'+group['id']+'/builds?limit=200')
        if any(b['id']==build['id'] for b in linked):break
        time.sleep(30)
    else:raise RuntimeError('Group assignment could not be verified')
    print('TESTFLIGHT_DISTRIBUTED:',json.dumps({'app_id':app_id,'build_id':build['id'],'build':build_number,'group':group['attributes']['name']},ensure_ascii=False))
    summary=os.environ.get('GITHUB_STEP_SUMMARY')
    if summary:
        with open(summary,'a') as f:f.write(f"Lantern Bay 1.0.0 ({build_number}) uploaded, processed, assigned to {group['attributes']['name']}.\n")

if __name__=='__main__':
    import sys
    if sys.argv[1]=='inspect':inspect()
    elif sys.argv[1]=='distribute':distribute()
    else:raise SystemExit('Unknown command')
