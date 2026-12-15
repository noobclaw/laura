"""Exercise the Apple API contract locally without Apple credentials or network I/O."""
import base64
import contextlib
import io
import json
import os
from pathlib import Path
import plistlib
import sys
import tempfile
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit
from zipfile import ZipFile

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import ec, utils

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT/'tools'))
import ios_testflight as tf


def decode(segment):
    return base64.urlsafe_b64decode(segment + '=' * (-len(segment) % 4))


class TestFlight(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.ipa = Path(folder.name)/'MeadowHex.ipa'
        self.fixture()
        self.key = ec.generate_private_key(ec.SECP256R1())
        pem = self.key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                     serialization.NoEncryption())
        self.enterContext(patch.dict(os.environ, {'ASC_KEY_ID': 'DEMO', 'ASC_ISSUER_ID': 'issuer',
                                                  'ASC_KEY_PATH': '', 'ASC_KEY_P8': pem.decode(),
                                                  'IOS_BUILD_NUMBER': '18'}))
        self.api = tf.Connect()
        self.posts = []
        self.app_exists = True
        self.registered = False
        self.group_exists = False
        self.joined = False
        self.assigned = False
        self.conflict = False
        self.hidden_reads = 0
        self.auto = False
        self.states = [None, 'PROCESSING', 'VALID']
        self.enterContext(patch.object(tf, 'urlopen', side_effect=self.request))
        self.enterContext(patch.object(tf.time, 'sleep'))
        self.upload = self.enterContext(patch.object(tf.subprocess, 'run', side_effect=self.altool))
        self.output = self.enterContext(contextlib.redirect_stdout(io.StringIO()))

    def fixture(self, exclude=None):
        root = ROOT/'platforms/ios'
        info = plistlib.loads((root/'Info.plist').read_bytes())
        info.update(CFBundleIdentifier=tf.BUNDLE_ID, CFBundleVersion='18', CFBundleShortVersionString='1.0.0')
        base = 'Payload/MeadowHex.app/'
        with ZipFile(self.ipa, 'w') as ipa:
            ipa.writestr(base+'Info.plist', plistlib.dumps(info))
            ipa.write(root/'PrivacyInfo.xcprivacy', base+'PrivacyInfo.xcprivacy')
            for lang in tf.LANGUAGES:
                path = lang+'.lproj/InfoPlist.strings'
                if lang != exclude:
                    ipa.write(root/path, base+path)
            for path in ['ios/index.html', 'ios/src/ui/app.js', 'ios/src/platform/config.js',
                         '_CodeSignature/CodeResources']:
                ipa.writestr(base+path, 'fixture')

    def altool(self, args, **kwargs):
        self.assertEqual(args, ['xcrun', 'altool', '--upload-app', '-f', str(self.ipa.resolve()),
                                '-t', 'ios', '--apiKey', 'DEMO', '--apiIssuer', 'issuer'])
        self.assertTrue(kwargs['check'])
        self.temp_key = Path(kwargs['cwd'])/'private_keys/AuthKey_DEMO.p8'
        self.assertEqual(self.temp_key.read_bytes(), self.api.pem)

    def request(self, req, timeout):
        header, payload, sig = req.get_header('Authorization').removeprefix('Bearer ').split('.')
        signature = decode(sig)
        self.assertEqual(len(signature), 64)
        der = utils.encode_dss_signature(int.from_bytes(signature[:32], 'big'),
                                         int.from_bytes(signature[32:], 'big'))
        self.key.public_key().verify(der, (header+'.'+payload).encode(), ec.ECDSA(hashes.SHA256()))
        self.assertEqual(json.loads(decode(header))['kid'], 'DEMO')
        claims = json.loads(decode(payload))
        self.assertEqual(claims['aud'], 'appstoreconnect-v1')
        self.assertEqual(claims['iss'], 'issuer')
        self.assertLessEqual(claims['exp']-claims['iat'], 1200)
        url = urlsplit(req.full_url)
        self.assertEqual(url.netloc, 'api.appstoreconnect.apple.com')
        path = url.path
        values = parse_qs(url.query)
        extra = {}
        data = json.loads(req.data)['data'] if req.data else None
        if data:
            self.posts.append(path)
        if self.conflict and path.startswith('/v1/betaGroups/internal/relationships/'):
            kind = path.split('/')[-1]
            self.assertEqual(data, [{'type':kind, 'id':'tester' if kind=='betaTesters' else 'build-current'}])
            if kind == 'builds':
                self.assigned = True
            raise HTTPError(req.full_url, 409, 'Conflict', {},
                            io.BytesIO(b'{"errors":[{"code":"STATE_ERROR"}]}'))
        if path == '/v1/bundleIds':
            if data:
                self.assertEqual(data['attributes']['identifier'], tf.BUNDLE_ID)
                self.registered = True
                result = data
            else:
                result = [{'id':'bundle', 'attributes':{'platform':'IOS','identifier':tf.BUNDLE_ID}}] if self.registered else []
        elif path == '/v1/apps':
            result = [{'id':'app','attributes':{'name':tf.APP_NAME,'bundleId':tf.BUNDLE_ID}}] if self.app_exists else []
        elif path == '/v1/builds':
            self.assertEqual(values['filter[version]'], ['18'])
            self.assertEqual(values['filter[app]'], ['app'])
            state = self.states.pop(0)
            result = []
            if state:
                for train in ['old', 'current']:
                    result.append({'id':'build-'+train, 'attributes':{'version':'18','processingState':state},
                                   'relationships':{'preReleaseVersion':{'data':{'id':train}}}})
                extra['included'] = [{'type':'preReleaseVersions','id':name,
                                      'attributes':{'platform':'IOS','version':version}}
                                     for name, version in [('old','0.9.0'),('current','1.0.0')]]
        elif path == '/v1/users':
            result = [{'attributes':{'roles':['ACCOUNT_HOLDER'], 'username':'holder@example.invalid'}}]
        elif path == '/v1/apps/app/betaGroups':
            result = [{'id':'internal','attributes':{'name':'Internal','isInternalGroup':True,'hasAccessToAllBuilds':self.auto}}] if self.group_exists else []
        elif path == '/v1/betaGroups':
            self.assertTrue(data['attributes']['isInternalGroup'])
            self.group_exists = True
            result = dict(data, id='internal')
        elif path == '/v1/betaTesters':
            if data:
                self.assertEqual(data['relationships']['betaGroups']['data'][0]['id'], 'internal')
                self.joined = True
                result = data
            else:
                result = [{'id':'tester','attributes':{'email':'holder@example.invalid'}}] if self.joined else []
        elif path == '/v1/betaGroups/internal/betaTesters':
            result = [{'id':'tester'}] if self.joined and not self.conflict else []
        elif path == '/v1/betaGroups/internal/builds':
            result = [{'id':'build-current'}] if self.assigned and not self.hidden_reads else []
            if self.assigned and self.hidden_reads:
                self.hidden_reads -= 1
        elif path == '/v1/betaGroups/internal/relationships/builds':
            self.assertEqual(data, [{'type':'builds','id':'build-current'}])
            self.assigned = True
            return io.BytesIO()
        else:
            self.fail(path)
        return io.BytesIO(json.dumps({'data':result, **extra}).encode())

    def test_inspect_is_read_only(self):
        tf.inspect(self.api)
        self.assertTrue(json.loads(self.output.getvalue())['appRecordExists'])
        self.assertFalse(self.posts)

    def test_distribute_and_resume(self):
        tf.distribute(self.api, self.ipa)
        self.assertTrue(self.joined and self.assigned)
        self.assertFalse(self.temp_key.exists())
        self.assertIn('TESTFLIGHT_UPLOADED ', self.output.getvalue())
        self.posts.clear()
        self.states = ['VALID']
        tf.distribute(self.api, self.ipa)
        self.assertFalse(self.posts)
        self.upload.assert_called_once()

    def test_relationship_409s_and_delayed_membership(self):
        self.conflict = self.auto = self.joined = self.group_exists = True
        self.hidden_reads = 2
        tf.distribute(self.api, self.ipa)
        self.assertEqual(self.posts[-2:], ['/v1/betaGroups/internal/relationships/' + kind
                                         for kind in ('betaTesters', 'builds')])
        self.assertEqual(self.hidden_reads, 0)
        self.assertEqual(self.output.getvalue().count('409'), 2)
        self.assertIn('TESTFLIGHT_UPLOADED ', self.output.getvalue())

    def test_unverified_build_never_reports_success(self):
        self.conflict = True
        self.hidden_reads = 20
        with self.assertRaisesRegex(RuntimeError, 'missing from Internal'):
            tf.distribute(self.api, self.ipa)
        self.assertNotIn('TESTFLIGHT_UPLOADED', self.output.getvalue())

    def test_missing_record_keeps_ipa(self):
        self.app_exists = False
        with self.assertRaisesRegex(RuntimeError, 'New App'):
            tf.distribute(self.api, self.ipa)
        self.assertTrue(self.ipa.is_file())
        self.assertTrue(self.registered)
        self.upload.assert_not_called()

    def test_bundle_creation_race(self):
        conflict = HTTPError(tf.API+'/v1/bundleIds', 409, 'conflict', {}, io.BytesIO(b'{}'))
        self.registered = True
        with patch.object(tf, 'urlopen', side_effect=[io.BytesIO(b'{"data":[]}'), conflict,
                io.BytesIO(b'{"data":[{"id":"ours","attributes":{"identifier":"com.laura.meadowhex","platform":"IOS"}}]}')]):
            self.assertEqual(tf.register(self.api)['id'], 'ours')

    def test_terminal_failures(self):
        for state in ['INVALID', 'FAILED']:
            self.states = [state]
            with self.assertRaisesRegex(RuntimeError, state):
                tf.distribute(self.api, self.ipa)
        self.upload.assert_not_called()
        self.assertFalse(self.group_exists)

    def test_incomplete_or_wrong_build_rejected(self):
        with patch.dict(os.environ, IOS_BUILD_NUMBER='99'):
            with self.assertRaisesRegex(RuntimeError, 'does not match'):
                tf.ipa_info(self.ipa)
        self.fixture(exclude='zh-Hant')
        with self.assertRaisesRegex(RuntimeError, 'zh-Hant'):
            tf.ipa_info(self.ipa)


if __name__ == '__main__':
    unittest.main()
