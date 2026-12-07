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

BUNDLE_ID = 'com.laura.lathewise'
APP_NAME = 'Lathewise'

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
            {'code':e.get('code'),'title':e.get('title'),'detail':e.get('detail')}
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
    print('SPINDLE_APP_RECORD_PRESENT='+str(bool(found)).lower())

def app_record():
    rows=api('/v1/apps?'+urllib.parse.urlencode({'filter[bundleId]':BUNDLE_ID}))['data']
    if len(rows)!=1:
        raise RuntimeError('LATHEWISE_APP_RECORD_MISSING: App Store Connect has no app with bundle '+BUNDLE_ID+'. The signed IPA has already been preserved as a workflow artifact.')
    return rows[0]['id']

def create_internal_group(app_id):
    """First build: make an internal group that gets every build, with the account holder as tester.
    Emails are used only in the request and never printed."""
    group=api('/v1/betaGroups',{'data':{'type':'betaGroups',
        'attributes':{'name':'Internal','isInternalGroup':True,'hasAccessToAllBuilds':True},
        'relationships':{'app':{'data':{'type':'apps','id':app_id}}}}},'POST')['data']
    holders=[u for u in all_pages('/v1/users?limit=200') if 'ACCOUNT_HOLDER' in (u['attributes'].get('roles') or [])]
    for u in holders:
        a=u['attributes']
        try:
            api('/v1/betaTesters',{'data':{'type':'betaTesters',
                'attributes':{'email':a['username'],'firstName':a.get('firstName') or 'Owner','lastName':a.get('lastName') or 'Owner'},
                'relationships':{'betaGroups':{'data':[{'type':'betaGroups','id':group['id']}]}}}},'POST')
        except RuntimeError as e:
            print('Could not add the account holder as tester:',e)
    print('Created internal TestFlight group with',len(holders),'account holder(s).')
    return group

def distribute():
    import subprocess
    from pathlib import Path
    app_id=app_record()
    groups=all_pages('/v1/apps/'+app_id+'/betaGroups?limit=200')
    internal=[g for g in groups if g['attributes'].get('isInternalGroup')]
    group=internal[0] if internal else create_internal_group(app_id)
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
    gname='(no internal group yet: add one in TestFlight)'
    if group and group['attributes'].get('hasAccessToAllBuilds'):
        gname=group['attributes']['name']+' (gets every build automatically)'
    elif group:
        api('/v1/betaGroups/'+group['id']+'/relationships/builds',{'data':[{'type':'builds','id':build['id']}]},'POST')
        linked=all_pages('/v1/betaGroups/'+group['id']+'/builds?limit=200')
        if not any(b['id']==build['id'] for b in linked):raise RuntimeError('Group assignment could not be verified')
        gname=group['attributes']['name']
    print('TESTFLIGHT_UPLOADED:',json.dumps({'app_id':app_id,'build_id':build['id'],'build':build_number,'group':gname},ensure_ascii=False))
    summary=os.environ.get('GITHUB_STEP_SUMMARY')
    if summary:
        with open(summary,'a') as f:f.write(f"{APP_NAME} 1.0.0 ({build_number}) uploaded and processed; group: {gname}.\n")

if __name__=='__main__':
    import sys
    if sys.argv[1]=='inspect':inspect()
    elif sys.argv[1]=='distribute':distribute()
    else:raise SystemExit('Unknown command')
