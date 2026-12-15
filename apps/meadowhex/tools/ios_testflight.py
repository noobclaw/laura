"""Inspect ASC, prepare signing or distribute a verified MeadowHex IPA."""
import argparse
import base64
import json
import os
from pathlib import Path
import plistlib
import re
import subprocess
import sys
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from zipfile import ZipFile, BadZipFile

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, utils

BUNDLE_ID = 'com.laura.meadowhex'
APP_NAME = 'MeadowHex'
API = 'https://api.appstoreconnect.apple.com'
ROOT = Path(__file__).resolve().parents[1]
LANGUAGES = ('en', 'zh-Hant', 'zh-Hans', 'ja', 'ko', 'de', 'fr', 'es', 'pt-BR', 'it')


def encoded(value):
    return base64.urlsafe_b64encode(value).rstrip(b'=')


def token(key_id, issuer, key):
    now = int(time.time())
    header = {'alg': 'ES256', 'kid': key_id, 'typ': 'JWT'}
    payload = {'iss': issuer, 'iat': now - 10, 'exp': now + 900, 'aud': 'appstoreconnect-v1'}
    data = b'.'.join(encoded(json.dumps(v, separators=(',', ':')).encode()) for v in (header, payload))
    der = key.sign(data, ec.ECDSA(hashes.SHA256()))
    r, s = utils.decode_dss_signature(der)
    signature = r.to_bytes(32, 'big') + s.to_bytes(32, 'big')
    return (data + b'.' + encoded(signature)).decode('ascii')


class APIError(RuntimeError):
    def __init__(self, status, path, codes):
        self.status = status
        super().__init__(f'App Store Connect {path} returned HTTP {status} ({codes})')


class Connect:
    def __init__(self):
        self.key_id = os.getenv('ASC_KEY_ID') or os.getenv('ASC_API_KEY_ID', '')
        self.issuer = (os.getenv('ASC_ISSUER_ID') or os.getenv('ASC_API_KEY_ISSUER_ID')
                       or os.getenv('ASC_API_ISSUER_ID'))
        if not re.fullmatch('[A-Za-z0-9]+', self.key_id) or not self.issuer:
            raise RuntimeError('Set ASC_KEY_ID and ASC_ISSUER_ID for a team API key.')
        path = os.getenv('ASC_KEY_PATH')
        if path:
            self.pem = Path(path).read_bytes()
        else:
            raw = os.getenv('ASC_KEY_P8') or os.getenv('ASC_API_KEY_P8', '')
            self.pem = raw.replace('\\n', '\n').encode()
        if not self.pem:
            raise RuntimeError('Supply the ASC private key via ASC_KEY_PATH or ASC_KEY_P8.')
        self.key = serialization.load_pem_private_key(self.pem, password=None)
        if not isinstance(self.key, ec.EllipticCurvePrivateKey) or not isinstance(self.key.curve, ec.SECP256R1):
            raise RuntimeError('Expected an App Store Connect P-256 private key.')

    def request(self, path, data=None):
        url = API + path if path.startswith('/') else path
        if not url.startswith(API + '/v1/'):
            raise RuntimeError('Unexpected App Store Connect pagination URL')
        body = None if data is None else json.dumps({'data': data}).encode()
        # Only retry reads. A dropped response to a POST may still mean success.
        for attempt in range(4):
            auth = 'Bearer ' + token(self.key_id, self.issuer, self.key)
            req = Request(url, data=body, headers={'Authorization': auth, 'Content-Type': 'application/json'})
            try:
                with urlopen(req, timeout=45) as response:
                    return json.loads(response.read() or b'{}')
            except HTTPError as exc:
                if data is not None or attempt == 3 or exc.code not in (429, 500, 502, 503, 504):
                    try:
                        errors = json.loads(exc.read()).get('errors', [])
                        codes = ', '.join(e.get('code', 'unknown') for e in errors)
                    except (ValueError, AttributeError):
                        codes = 'unknown'
                    raise APIError(exc.code, url.split('?')[0], codes) from None
            except (URLError, TimeoutError):
                if data is not None or attempt == 3:
                    raise
            time.sleep(3 * 2**attempt)

    def rows(self, path, **params):
        url = path + '?' + urlencode({'limit': 200, **params})
        while url:
            page = self.request(url)
            yield from page['data']
            url = page.get('links', {}).get('next')


def bundle(asc):
    return next((r for r in asc.rows('/v1/bundleIds', **{'filter[identifier]': BUNDLE_ID})
                 if r['attributes']['identifier'] == BUNDLE_ID
                 and r['attributes']['platform'] in ('IOS', 'UNIVERSAL')), None)


def register(asc):
    existing = bundle(asc)
    if existing:
        return existing
    try:
        return asc.request('/v1/bundleIds', {
            'type': 'bundleIds',
            'attributes': {'identifier': BUNDLE_ID, 'name': APP_NAME, 'platform': 'IOS'}
        })['data']
    except APIError as exc:
        # A concurrent provisioning run may have created it on this team.
        if exc.status in (409, 422):
            existing = bundle(asc)
            if existing:
                return existing
        raise


def inspect(asc):
    apps = []
    for item in asc.rows('/v1/apps'):
        attrs = item['attributes']
        apps.append({'id': item['id'], 'name': attrs['name'], 'bundleId': attrs['bundleId']})
    registered = bundle(asc)
    print(json.dumps({'apps': apps, 'target': BUNDLE_ID,
                      'registeredBundleId': registered and registered['id'],
                      'appRecordExists': any(a['bundleId'] == BUNDLE_ID for a in apps)}, indent=2))


def ipa_info(path):
    with ZipFile(path) as ipa:
        root = 'Payload/MeadowHex.app/'
        names = set(ipa.namelist())
        required = ['Info.plist', 'PrivacyInfo.xcprivacy', 'ios/index.html', 'ios/src/ui/app.js',
                    'ios/src/platform/config.js', '_CodeSignature/CodeResources']
        required.extend(lang + '.lproj/InfoPlist.strings' for lang in LANGUAGES)
        missing = [f for f in required if root + f not in names]
        if missing:
            raise RuntimeError('Incomplete IPA, missing ' + ', '.join(missing))
        info = plistlib.loads(ipa.read(root + 'Info.plist'))
        plistlib.loads(ipa.read(root + 'PrivacyInfo.xcprivacy'))
    if info.get('CFBundleIdentifier') != BUNDLE_ID or info.get('ITSAppUsesNonExemptEncryption') is not False:
        raise RuntimeError('Incorrect bundle identifier or encryption declaration')
    version = str(info['CFBundleShortVersionString'])
    number = str(info['CFBundleVersion'])
    expected = os.getenv('IOS_BUILD_NUMBER')
    if expected and expected != number:
        raise RuntimeError(f'Exported build {number} does not match requested build {expected}')
    return version, number


def upload(asc, ipa):
    # altool searches ./private_keys for AuthKey_<kid>.p8. Never touch login credentials.
    with tempfile.TemporaryDirectory(prefix='meadowhex-upload-') as work:
        keys = Path(work) / 'private_keys'
        keys.mkdir(mode=0o700)
        key = keys / f'AuthKey_{asc.key_id}.p8'
        key.write_bytes(asc.pem)
        key.chmod(0o600)
        subprocess.run(['xcrun', 'altool', '--upload-app', '-f', str(ipa.resolve()), '-t', 'ios',
                        '--apiKey', asc.key_id, '--apiIssuer', asc.issuer],
                       cwd=work, check=True, timeout=1200,
                       env={**os.environ, 'API_PRIVATE_KEYS_DIR': str(keys)})


def find_build(asc, app, version, number):
    params = {'filter[app]': app, 'filter[version]': number, 'include': 'preReleaseVersion'}
    page = asc.request('/v1/builds?' + urlencode(params))
    versions = {v['id']: v['attributes'] for v in page.get('included', [])
                if v['type'] == 'preReleaseVersions'}
    for row in page['data']:
        ref = row['relationships']['preReleaseVersion']['data']
        train = versions.get(ref['id'], {}) if ref else {}
        if (train.get('platform') == 'IOS' and train.get('version') == version
                and row['attributes']['version'] == number):
            return row
    return None


def wait_for_build(asc, app, version, number, current=None, timeout=2400):
    deadline = time.monotonic() + timeout
    while True:
        state = current['attributes']['processingState'] if current else 'AWAITING_INGESTION'
        print(f'{APP_NAME} {version} ({number}) {state}', flush=True)
        if state in ('INVALID', 'FAILED'):
            raise RuntimeError(f'Apple processing {state}. Check the delivery report in App Store Connect.')
        if state == 'VALID':
            if current['attributes'].get('expired'):
                raise RuntimeError('This TestFlight build has expired. Dispatch a new run.')
            return current['id']
        remaining = deadline - time.monotonic()
        if remaining <= 0:
            raise RuntimeError('Timed out waiting for this build in App Store Connect.')
        time.sleep(min(30, remaining))
        current = find_build(asc, app, version, number)


def link(asc, group, kind, item_id):
    path = '/v1/betaGroups/' + group
    def present():
        return any(r['id'] == item_id for r in asc.rows(path + '/' + kind))
    if present():
        return
    try:
        asc.request(path + '/relationships/' + kind, [{'type': kind, 'id': item_id}])
    except APIError as exc:
        if exc.status != 409:
            raise
        print(f'Internal group {kind} relationship returned 409. Continuing as already linked.')

    # Group membership may lag the relationship write, even after a 204.
    if kind == 'builds':
        for attempt in range(13):
            if attempt:
                time.sleep(5)
            if present():
                return
        raise RuntimeError(f'VALID build {item_id} is missing from Internal group {group} after 60s.')


def internal_group(asc, app, build_id):
    holder = next((r['attributes'] for r in asc.rows('/v1/users')
                   if 'ACCOUNT_HOLDER' in r['attributes']['roles']), None)
    if not holder or not holder.get('username'):
        raise RuntimeError('Account Holder not found. Check team API key access to Users and Access.')
    groups = asc.rows('/v1/apps/' + app + '/betaGroups')
    group = next((g for g in groups if g['attributes']['isInternalGroup']
                  and g['attributes']['name'].casefold() == 'internal'), None)
    if not group:
        group = asc.request('/v1/betaGroups', {
            'type': 'betaGroups',
            'attributes': {'name': 'Internal', 'isInternalGroup': True},
            'relationships': {'app': {'data': {'type': 'apps', 'id': app}}}
        })['data']
    gid = group['id']
    email = holder['username']
    testers = asc.rows('/v1/betaTesters', **{'filter[email]': email})
    tester = next((r for r in testers if (r['attributes'].get('email') or '').casefold()
                   == email.casefold()), None)
    if tester:
        link(asc, gid, 'betaTesters', tester['id'])
    else:
        attrs = {k: holder[k] for k in ('firstName', 'lastName') if holder.get(k)}
        asc.request('/v1/betaTesters', {
            'type': 'betaTesters', 'attributes': {'email': email, **attrs},
            'relationships': {'betaGroups': {'data': [{'type': 'betaGroups', 'id': gid}]}}
        })
    # Automatic distribution alone does not establish membership.
    link(asc, gid, 'builds', build_id)
    return gid


def distribute(asc, ipa):
    version, number = ipa_info(ipa)
    register(asc)
    app = next((r['id'] for r in asc.rows('/v1/apps', **{'filter[bundleId]': BUNDLE_ID})
                if r['attributes']['bundleId'] == BUNDLE_ID), None)
    if not app:
        raise RuntimeError(
            f'No visible ASC app for {BUNDLE_ID}. Open https://appstoreconnect.apple.com/apps '
            f'and choose + > New App > iOS. Enter {APP_NAME}, choose the primary language, '
            f'select {BUNDLE_ID}, enter a unique SKU and click Create. If the app exists, '
            'grant this API key access. The signed IPA is preserved. Retry distribution after setup.')
    existing = find_build(asc, app, version, number)
    if existing is None:
        upload(asc, ipa)
    build_id = wait_for_build(asc, app, version, number, existing)
    group = internal_group(asc, app, build_id)
    print('TESTFLIGHT_UPLOADED ' + json.dumps({
        'appId': app, 'bundleId': BUNDLE_ID, 'version': version, 'buildNumber': number,
        'buildId': build_id, 'processingState': 'VALID', 'internalGroupId': group,
        'reusedExistingBuild': existing is not None
    }))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=('inspect', 'register', 'verify', 'distribute'))
    parser.add_argument('--ipa', type=Path)
    args = parser.parse_args()
    if args.command == 'inspect':
        inspect(Connect())
    elif args.command == 'register':
        print('Registered bundle identifier', register(Connect())['attributes']['identifier'])
    else:
        paths = [args.ipa] if args.ipa else list((ROOT/'build/ipa').glob('*.ipa'))
        if len(paths) != 1:
            parser.error('Expected one build/ipa/*.ipa or an explicit --ipa path')
        if args.command == 'verify':
            version, number = ipa_info(paths[0])
            print(f'Package OK {BUNDLE_ID} {version} ({number})')
        else:
            distribute(Connect(), paths[0])


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, OSError, ValueError, BadZipFile, subprocess.SubprocessError) as exc:
        sys.exit(f'TestFlight error: {exc}')
