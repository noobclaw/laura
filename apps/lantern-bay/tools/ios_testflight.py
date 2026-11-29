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

BUNDLE_ID = 'com.noobclaw.lanternbay'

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
    print('LANTERN_APP_RECORD_PRESENT='+str(bool(found)).lower())

if __name__=='__main__':
    inspect()
