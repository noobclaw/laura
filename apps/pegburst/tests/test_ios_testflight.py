"""Run with Python 3.12 on any host. All ASC interactions are in memory."""
import os
from pathlib import Path
import plistlib
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock,patch
from zipfile import ZipFile

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import ios_testflight as tf


class Distribution(unittest.TestCase):
    def setUp(self):
        self.asc=Mock()
        self.asc.rows.return_value=[{'id':'B'}]

    def test_tester_conflict_is_success(self):
        self.asc.request.side_effect=tf.APIError(409,'tester')
        tf.link(self.asc,'G','betaTesters','T')
        self.asc.request.assert_called_once_with('/v1/betaGroups/G/relationships/betaTesters',
                                                 [{'type':'betaTesters','id':'T'}])

    def test_tester_forbidden_fails(self):
        self.asc.request.side_effect=tf.APIError(403,'tester')
        with self.assertRaises(tf.APIError):tf.link(self.asc,'G','betaTesters','T')

    def test_build_path_and_verification(self):
        tf.link(self.asc,'G','builds','B')
        self.asc.request.assert_called_once_with('/v1/builds/B/relationships/betaGroups',
                                                 [{'type':'betaGroups','id':'G'}])
        self.asc.rows.assert_called_once_with('/v1/betaGroups/G/builds')

    @patch('ios_testflight.time.sleep')
    def test_conflicting_build_eventually_visible(self,sleep):
        self.asc.request.side_effect=tf.APIError(409,'build')
        self.asc.rows.side_effect=[[],[{'id':'unrelated'}],[{'id':'B'}]]
        tf.link(self.asc,'G','builds','B')
        self.assertEqual(sleep.call_count,2)

    @patch('ios_testflight.time.sleep')
    def test_conflict_without_membership_times_out(self,_):
        self.asc.request.side_effect=tf.APIError(409,'build')
        with self.assertRaises(RuntimeError):tf.link(self.asc,'G','builds','wrong')

    def test_other_relationship_errors_fail(self):
        self.asc.request.side_effect=tf.APIError(404,'build')
        with self.assertRaises(tf.APIError):tf.link(self.asc,'G','builds','B')

    def test_register_new(self):
        self.asc.rows.return_value=[]
        self.asc.request.return_value={'data':{'id':'bundle'}}
        self.assertEqual(tf.register(self.asc)['id'],'bundle')
        self.assertEqual(self.asc.request.call_args.args[1]['attributes']['identifier'],'com.laura.pegburst')

    def test_registration_race(self):
        self.asc.rows.side_effect=[[],[{'id':'bundle','attributes':{'identifier':tf.BUNDLE_ID,'platform':'IOS'}}]]
        self.asc.request.side_effect=tf.APIError(409,'bundle')
        self.assertEqual(tf.register(self.asc)['id'],'bundle')

    def test_exact_train(self):
        row={'id':'B','attributes':{'version':'22'},
             'relationships':{'preReleaseVersion':{'data':{'id':'train'}}}}
        self.asc.request.return_value={'data':[row],'included':[{'id':'train','type':'preReleaseVersions',
                                                               'attributes':{'version':'1.2.0','platform':'IOS'}}]}
        self.assertIsNone(tf.find_build(self.asc,'A','1.0.0','22'))
        self.assertIsNone(tf.find_build(self.asc,'A','1.2.0','23'))
        self.assertEqual(tf.find_build(self.asc,'A','1.2.0','22')['id'],'B')

    def test_only_valid_builds(self):
        for state in ['FAILED','INVALID','VALID']:
            row={'id':'B','attributes':{'processingState':state,'expired':state=='VALID'}}
            with self.assertRaises(RuntimeError):tf.wait_for_build(self.asc,'A','1','2',row)

    @patch.dict(os.environ,{'TESTFLIGHT_TESTER_EMAIL':'tester@example.org'})
    @patch('ios_testflight.ipa_info',return_value=('1.2.0','22'))
    @patch('ios_testflight.find_build',return_value={'id':'B','attributes':{'processingState':'VALID'}})
    @patch('ios_testflight.upload')
    def test_distribute_reuses_valid_build(self,upload,*_):
        self.asc.rows.side_effect=[
            [{'id':'A','attributes':{'bundleId':tf.BUNDLE_ID}}],
            [{'id':'G','attributes':{'name':'Internal','isInternalGroup':True}}],
            [{'id':'T','attributes':{'email':'tester@example.org'}}],[{'id':'B'}]]
        self.asc.request.side_effect=[tf.APIError(409,'tester'),{}]
        tf.distribute(self.asc,Path('example.ipa'))
        upload.assert_not_called()
        self.assertEqual(self.asc.request.call_args.args[0],'/v1/builds/B/relationships/betaGroups')

    def test_reject_external_pagination(self):
        with self.assertRaises(ValueError):
            tf.Connect.__new__(tf.Connect).request('https://example.org/v1/apps')


@patch.dict(os.environ,{'IOS_BUILD_NUMBER':'22'})
class Package(unittest.TestCase):
    def check(self,skip='',**overrides):
        info=dict(CFBundleIdentifier=tf.BUNDLE_ID,CFBundleVersion='22',
                  CFBundleShortVersionString='1.2.0',ITSAppUsesNonExemptEncryption=False)
        info.update(overrides)
        with TemporaryDirectory() as tmp:
            path=Path(tmp)/'test.ipa'
            prefix='Payload/PegBurst.app/'
            with ZipFile(path,'w') as archive:
                archive.writestr(prefix+'Info.plist',plistlib.dumps(info))
                for entry in ['PrivacyInfo.xcprivacy','_CodeSignature/CodeResources','web/index.html',
                              'web/ui/main.js','web/ui/strings.txt','web/config.js']+[
                                  f'{loc}.lproj/InfoPlist.strings' for loc in tf.LANGS]:
                    if entry!=skip:archive.writestr(prefix+entry,plistlib.dumps({}))
            return tf.ipa_info(path)

    def test_complete(self):
        self.assertEqual(self.check(),('1.2.0','22'))

    def test_encryption(self):
        for v in (True,'NO',0):
            with self.assertRaises(ValueError):self.check(ITSAppUsesNonExemptEncryption=v)

    def test_resources(self):
        for name in ['PrivacyInfo.xcprivacy','ja.lproj/InfoPlist.strings','web/index.html']:
            with self.assertRaises(ValueError):self.check(skip=name)

    def test_bundle_and_number(self):
        with self.assertRaises(ValueError):self.check(CFBundleIdentifier='example.wrong')
        with self.assertRaises(ValueError):self.check(CFBundleVersion='21')


if __name__=='__main__':unittest.main(verbosity=2)
