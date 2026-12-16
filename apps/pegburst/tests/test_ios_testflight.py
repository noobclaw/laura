"""Run with Python 3.12 on any host. All ASC interactions are in memory."""
import os
from pathlib import Path
import plistlib
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock,call,patch
from zipfile import ZipFile
from PIL import Image

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
import ios_testflight as tf
from build_platform import ios_web
from check_sim_launch import iphone,verify_screenshot


class Distribution(unittest.TestCase):
    def setUp(self):
        self.asc=Mock()
        self.asc.rows.return_value=[]

    def test_tester_conflict_is_success(self):
        self.asc.request.side_effect=tf.APIError(409,'tester')
        tf.link(self.asc,'G','betaTesters','T')
        self.asc.request.assert_called_once_with('/v1/betaGroups/G/relationships/betaTesters',
                                                 [{'type':'betaTesters','id':'T'}])

    def test_tester_forbidden_fails(self):
        self.asc.request.side_effect=tf.APIError(403,'tester')
        with self.assertRaises(tf.APIError):tf.link(self.asc,'G','betaTesters','T')

    def test_build_path_and_verification(self):
        self.asc.rows.side_effect=[[],[{'id':'B'}]]
        tf.link(self.asc,'G','builds','B')
        self.asc.request.assert_called_once_with('/v1/builds/B/relationships/betaGroups',
                                                 [{'type':'betaGroups','id':'G'}])
        self.assertEqual(self.asc.rows.call_args_list,[call('/v1/betaGroups/G/builds')]*2)

    @patch.dict(os.environ,{'TESTFLIGHT_TESTER_EMAIL':'tester@example.org'})
    def test_automatic_internal_group_skips_both_posts(self):
        self.asc.rows.side_effect=[
            [{'id':'G','attributes':{'name':'Internal','isInternalGroup':True,'hasAccessToAllBuilds':True}}],
            [{'id':'T','attributes':{'email':'tester@example.org'}}],[{'id':'T'}],[{'id':'B'}]]
        self.assertEqual(tf.internal_group(self.asc,'A','B'),'G')
        self.asc.request.assert_not_called()
        self.asc.rows.assert_called_with('/v1/betaGroups/G/builds')

    @patch.dict(os.environ,{'TESTFLIGHT_TESTER_EMAIL':'tester@example.org'})
    def test_internal_422_race_is_verified(self):
        self.asc.rows.side_effect=[
            [{'id':'G','attributes':{'name':'Internal','isInternalGroup':True,'hasAccessToAllBuilds':True}}],
            [{'id':'T','attributes':{'email':'tester@example.org'}}],[{'id':'T'}],[],[{'id':'B'}]]
        self.asc.request.side_effect=tf.APIError(422,'auto-attached')
        self.assertEqual(tf.internal_group(self.asc,'A','B'),'G')
        self.asc.request.assert_called_once_with('/v1/builds/B/relationships/betaGroups',
                                                 [{'type':'betaGroups','id':'G'}])
        self.asc.rows.assert_called_with('/v1/betaGroups/G/builds')

    @patch('ios_testflight.time.sleep')
    def test_422_cannot_hide_a_missing_build(self,_):
        self.asc.request.side_effect=tf.APIError(422,'invalid')
        with self.assertRaisesRegex(RuntimeError,'missing from Internal'):
            tf.link(self.asc,'G','builds','B')

    @patch('ios_testflight.time.sleep')
    def test_conflicting_build_eventually_visible(self,sleep):
        self.asc.request.side_effect=tf.APIError(409,'build')
        self.asc.rows.side_effect=[[],[],[{'id':'unrelated'}],[{'id':'B'}]]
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
            [{'id':'T','attributes':{'email':'tester@example.org'}}],[],[],[{'id':'B'}]]
        self.asc.request.side_effect=[tf.APIError(409,'tester'),{}]
        tf.distribute(self.asc,Path('example.ipa'))
        upload.assert_not_called()
        self.assertEqual(self.asc.request.call_args.args[0],'/v1/builds/B/relationships/betaGroups')

    def test_reject_external_pagination(self):
        with self.assertRaises(ValueError):
            tf.Connect.__new__(tf.Connect).request('https://example.org/v1/apps')


@patch.dict(os.environ,{'IOS_BUILD_NUMBER':'22'})
class Package(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        with TemporaryDirectory() as tmp:
            out=Path(tmp)/'web'
            ios_web(out,'window.platform={"id":"ios","listing":"","adUnit":""}')
            cls.web={p.relative_to(tmp).as_posix():p.read_bytes() for p in out.rglob('*') if p.is_file()}

    def check(self,skip='',replace=None,**overrides):
        info=dict(CFBundleIdentifier=tf.BUNDLE_ID,CFBundleVersion='22',
                  NSAppTransportSecurity={'NSAllowsLocalNetworking':True},
                  CFBundleShortVersionString='1.2.0',ITSAppUsesNonExemptEncryption=False)
        info.update(overrides)
        if skip=='NSAppTransportSecurity':del info[skip]
        with TemporaryDirectory() as tmp:
            path=Path(tmp)/'test.ipa'
            prefix='Payload/PegBurst.app/'
            with ZipFile(path,'w') as archive:
                archive.writestr(prefix+'Info.plist',plistlib.dumps(info))
                for entry,data in (self.web | (replace or {})).items():
                    if entry!=skip:archive.writestr(prefix+entry,data)
                for entry in ['PrivacyInfo.xcprivacy','_CodeSignature/CodeResources']+[
                                  f'{loc}.lproj/InfoPlist.strings' for loc in tf.LANGS]:
                    if entry!=skip:archive.writestr(prefix+entry,plistlib.dumps({}))
            return tf.verify(path)

    def test_complete(self):
        self.assertEqual(self.check(),('1.2.0','22'))

    def test_classic_entry_point(self):
        self.assertEqual(set(self.web),{'web/index.html','web/bundle.js','web/ui/game.css',
                                       'web/ui/strings.txt','web/favicon.png'})
        script=self.web['web/bundle.js']
        self.assertIn(b'window.platform={"id":"ios"',script)
        self.assertIn(b'window.platform.inlineStrings=',script)
        self.assertNotIn(b'fetch(',script)
        self.assertNotIn(b'type="module"',self.web['web/index.html'])

    def test_missing_bundle(self):
        with self.assertRaisesRegex(ValueError,'web/bundle.js'):
            self.check(skip='web/bundle.js')

    def test_module_entry_rejected(self):
        html=self.web['web/index.html'].replace(b'<script ',b'<script type="module" ')
        with self.assertRaisesRegex(ValueError,'classic'):
            self.check(replace={'web/index.html':html})

    def test_unbundled_script_rejected(self):
        with self.assertRaisesRegex(ValueError,'self-contained'):
            self.check(replace={'web/bundle.js':self.web['web/bundle.js']+b"\nfetch('./ui/strings.txt')"})

    def test_encryption(self):
        for v in (True,'NO',0):
            with self.assertRaises(ValueError):self.check(ITSAppUsesNonExemptEncryption=v)

    def test_missing_local_networking(self):
        with self.assertRaisesRegex(ValueError,'NSAllowsLocalNetworking'):
            self.check(skip='NSAppTransportSecurity')
        for ats in [{},False,*({'NSAllowsLocalNetworking':v} for v in (False,'YES',1))]:
            with self.subTest(ats=ats),self.assertRaisesRegex(ValueError,'NSAllowsLocalNetworking'):
                self.check(NSAppTransportSecurity=ats)

    def test_missing_web_strings(self):
        with self.assertRaisesRegex(ValueError,'web/ui/strings.txt'):
            self.check(skip='web/ui/strings.txt')

    def test_resources(self):
        for name in ['PrivacyInfo.xcprivacy','ja.lproj/InfoPlist.strings','web/index.html',
                     'web/ui/game.css','web/favicon.png']:
            with self.assertRaises(ValueError):self.check(skip=name)

    def test_bundle_and_number(self):
        with self.assertRaises(ValueError):self.check(CFBundleIdentifier='example.wrong')
        with self.assertRaises(ValueError):self.check(CFBundleVersion='21')


class NativeSource(unittest.TestCase):
    def test_asset_handler_registered_before_view(self):
        app=tf.ROOT/'platforms/ios/App'
        shell=(app/'PegBurst.swift').read_text('utf8')
        handler=(app/'LocalServer.swift').read_text('utf8')
        self.assertIn('WKURLSchemeHandler',handler)
        self.assertLess(shell.index('config.setURLSchemeHandler(handler, forURLScheme: "pegburst")'),
                        shell.index('WKWebView(frame:'))
        self.assertIn('pegburst://app/index.html',shell)
        self.assertIn('origin.protocol == "pegburst"',shell)
        self.assertIn('origin.host == "app"',shell)
        self.assertNotRegex(shell+handler,r'NWListener|127\.0\.0\.1|48723|import Network|watchdog')

    def test_launch_diagnostics(self):
        app=tf.ROOT/'platforms/ios/App'
        shell=(app/'PegBurst.swift').read_text('utf8')
        for item in ('.atDocumentStart','window.onerror','unhandledrejection','console.error',
                     'action == "diag"','pegburst-ready','didFinish','didFailProvisionalNavigation'):
            self.assertIn(item,shell)
        self.assertIn('pegburst-diag.log',(app/'LocalServer.swift').read_text('utf8'))


class SimulatorGate(unittest.TestCase):
    def test_choose_available_iphone(self):
        devices={'com.apple.CoreSimulator.SimRuntime.iOS-18-5':[
            dict(name='iPad',isAvailable=True,udid='P',state='Shutdown'),
            dict(name='iPhone 16',isAvailable=True,udid='A',state='Booted')],
            'com.apple.CoreSimulator.SimRuntime.iOS-26-1':[
            dict(name='iPhone 17',isAvailable=False,udid='B',state='Shutdown')]}
        self.assertEqual(iphone(devices),('A','Booted'))
        with self.assertRaises(ValueError):iphone({})

    def test_blank_screens_fail(self):
        with TemporaryDirectory() as temp:
            path=Path(temp)/'frame.png'
            for color in ['white','#241208','red']:
                Image.new('RGB',(320,640),color).save(path)
                with self.subTest(color=color),self.assertRaises(ValueError):verify_screenshot(path)

    def test_system_chrome_alone_is_insufficient(self):
        with TemporaryDirectory() as temp:
            path=Path(temp)/'frame.png'
            image=Image.new('RGB',(320,640),'#241208')
            for y in range(72):image.paste((y*3,255,255),(0,y,320,y+1))
            image.save(path)
            with self.assertRaisesRegex(ValueError,'content'):verify_screenshot(path)

    def test_reject_nearly_white_or_low_color(self):
        with TemporaryDirectory() as temp:
            path=Path(temp)/'frame.png'
            image=Image.new('RGB',(320,640),'white')
            for x in range(320):image.paste((x%256,0,0),(x,0,x+1,90))
            image.save(path)
            with self.assertRaises(ValueError):verify_screenshot(path)
            image.paste('black',(0,0,320,320))
            image.save(path)
            with self.assertRaises(ValueError):verify_screenshot(path)

    def test_varied_frame_passes_pixel_check(self):
        with TemporaryDirectory() as temp:
            path=Path(temp)/'frame.png'
            Image.linear_gradient('L').resize((320,640)).convert('RGB').save(path)
            verify_screenshot(path)


if __name__=='__main__':unittest.main(verbosity=2)
