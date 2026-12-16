import io
import os
import plistlib
from contextlib import redirect_stdout
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import call, patch
from urllib.error import HTTPError

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
import check_sim_launch as sim
import ios_testflight as tf
import verify_ios_bundle as bundle


def conflict(status=409):
    return HTTPError("https://example.invalid", status, "error", {}, None)


EMPTY = {"data": []}
LINKED = {"data": [{"type": "builds", "id": "42"}]}
NEXT = {"data": [], "links": {"next": tf.HOST + "/v1/next"}}
MEMBERS = "/v1/betaGroups/b/relationships/builds"
LOOKUP = "/v1/bundleIds?filter%5Bidentifier%5D=com.laura.cluegrid"
ATTRS = {"identifier": "com.laura.cluegrid", "name": "ClueGrid", "platform": "IOS"}
REGISTERED = {"data": [{"type": "bundleIds", "id": "xyz", "attributes": ATTRS}]}


class Registration(unittest.TestCase):
    @patch.object(tf, "request", return_value=REGISTERED)
    def test_already_registered(self, api):
        self.assertEqual(tf.register_bundle_id(), "already registered")
        api.assert_called_once_with("GET", LOOKUP)

    @patch.object(tf, "request", side_effect=[EMPTY, {}])
    def test_register_cli(self, api):
        with redirect_stdout(io.StringIO()) as output:
            tf.main(["--register"])
        self.assertIn("com.laura.cluegrid registered", output.getvalue())
        self.assertEqual(api.call_args_list, [
            call("GET", LOOKUP),
            call("POST", "/v1/bundleIds", {"data": {"type": "bundleIds", "attributes": ATTRS}}),
        ])

    @patch.object(tf, "request")
    def test_register_race(self, api):
        api.side_effect = [EMPTY, conflict(), REGISTERED]
        self.assertEqual(tf.register_bundle_id(), "already registered")
        api.assert_called_with("GET", LOOKUP)

    @patch.object(tf, "request")
    def test_unconfirmed_conflict(self, api):
        api.side_effect = [EMPTY, conflict(), EMPTY]
        with self.assertRaises(HTTPError):
            tf.register_bundle_id()

    @patch.object(tf, "request")
    def test_register_permission_failure(self, api):
        api.side_effect = [EMPTY, conflict(403)]
        with self.assertRaises(HTTPError):
            tf.register_bundle_id()
        self.assertEqual(api.call_count, 2)


class TestFlight(unittest.TestCase):
    @patch.object(tf, "request")
    def test_exact_link(self, api):
        api.side_effect = [EMPTY, {}]
        self.assertEqual(tf.link_groups("42", ["b", "b"]), "linked")
        self.assertEqual(api.call_args_list, [
            call("GET", MEMBERS),
            call("POST", "/v1/builds/42/relationships/betaGroups",
                 {"data": [{"type": "betaGroups", "id": "b"}]}),
        ])

    @patch.object(tf, "request")
    def test_automatic_internal_preflight(self, api):
        api.side_effect = [
            {"data": [{"id": "app"}]},
            {"data": [{"id": "b", "attributes": {"name": "Internal", "hasAccessToAllBuilds": True}}]},
            {"data": [{"id": "42", "attributes": {"processingState": "VALID"}}]},
            NEXT, LINKED,
        ]
        self.assertEqual(tf.publish("a.ipa", "7", "1", "Internal"), "already linked")
        self.assertTrue(all(c.args[0] == "GET" for c in api.call_args_list))
        self.assertEqual(api.call_args_list[-2:], [call("GET", MEMBERS), call("GET", "/v1/next")])

    @patch.object(tf, "request")
    def test_post_only_missing_groups(self, api):
        api.side_effect = [LINKED, EMPTY, {}]
        self.assertEqual(tf.link_groups("42", ["b", "c"]), "linked")
        api.assert_called_with("POST", "/v1/builds/42/relationships/betaGroups",
                               {"data": [{"type": "betaGroups", "id": "c"}]})

    @patch.object(tf, "request")
    def test_409_paginated_membership(self, api):
        api.side_effect = [EMPTY, EMPTY, conflict(), NEXT, LINKED, LINKED]
        self.assertEqual(tf.link_groups("42", ["b", "c"]), "already linked")
        api.assert_called_with("GET", "/v1/betaGroups/c/relationships/builds")

    @patch.object(tf, "request")
    def test_422_paginated_membership(self, api):
        api.side_effect = [EMPTY, conflict(422), NEXT, LINKED]
        self.assertEqual(tf.link_groups("42", ["b"]), "already linked")
        self.assertEqual(api.call_args_list[-2:], [call("GET", MEMBERS), call("GET", "/v1/next")])

    def test_unconfirmed_membership(self):
        for code in (409, 422):
            with self.subTest(code=code), patch.object(tf, "request") as api:
                api.side_effect = [EMPTY, EMPTY, conflict(code), LINKED, {"data": [{"id": "other"}]}]
                with self.assertRaises(HTTPError) as error:
                    tf.link_groups("42", ["b", "c"])
                self.assertEqual(error.exception.code, code)

    @patch.object(tf, "request")
    def test_forbidden(self, api):
        api.side_effect = [EMPTY, conflict(403)]
        with self.assertRaises(HTTPError):
            tf.link_groups("42", ["b"])
        self.assertEqual(api.call_count, 2)

    @patch.object(tf,"request")
    def test_pages(self,api):
        api.side_effect=[{"data":[{"id":"app"}]},{"data":[],"links":{"next":tf.HOST+"/v1/next"}},
                         {"data":[{"id":"beta","attributes":{"name":"Studio"}}]}]
        self.assertEqual(tf.locate("Studio"),("app","beta"))
        self.assertIn("com.laura.cluegrid",api.call_args_list[0].args[1])

    @patch.object(tf,"request",return_value={"data":[{"id":"1","attributes":{"processingState":"INVALID"}}]})
    def test_invalid(self,api):
        with self.assertRaises(RuntimeError):
            tf.build_for("a","23","1.0.0")

    @patch.object(tf,"locate",return_value=("app","g"))
    @patch.object(tf,"build_for",return_value={"id":"b","attributes":{"processingState":"VALID"}})
    @patch.object(tf,"link_groups",return_value="linked")
    @patch("subprocess.run")
    def test_skip_existing(self,run,link,*_):
        self.assertEqual(tf.publish("a.ipa","7","1","team"),"linked")
        run.assert_not_called()
        link.assert_called_once_with("b",["g"])

    @patch.dict(os.environ,ASC_KEY_ID="test",ASC_ISSUER_ID="issuer")
    @patch.object(tf,"locate",return_value=("app","g"))
    @patch.object(tf,"build_for",side_effect=[None,{"id":"b","attributes":{"processingState":"VALID"}}])
    @patch.object(tf,"link_groups",return_value="linked")
    @patch("time.sleep")
    @patch("subprocess.run")
    def test_upload_wait(self,run,sleep,link,*_):
        self.assertEqual(tf.publish("a.ipa","9","1","team",1),"linked")
        run.assert_called_once()
        sleep.assert_called_once()
        link.assert_called_once_with("b",["g"])

    def test_no_group(self):
        with self.assertRaises(ValueError):
            tf.link_groups("x",[])


class AppResources(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(dir=ROOT)
        self.addCleanup(temp.cleanup)
        self.app = Path(temp.name)
        self.web = self.app / "web"
        self.web.mkdir()
        self.entry = self.web / "index.html"
        self.entry.write_text('<link rel="stylesheet" href="style.css"><script src="game.js"></script>')
        (self.web / "style.css").write_text("body{background:#F6EFE2}")
        (self.web / "game.js").write_text("void 0")

    def test_exported_resources(self):
        metadata = dict(CFBundleIdentifier=tf.BUNDLE, CFBundleVersion="42",
                        ITSAppUsesNonExemptEncryption=False,
                        NSPhotoLibraryAddUsageDescription=bundle.PHOTO_USAGE)
        (self.app / "Info.plist").write_bytes(plistlib.dumps(metadata))
        (self.app / "PrivacyInfo.xcprivacy").write_bytes(plistlib.dumps({}))
        for language in bundle.LANGUAGES:
            directory = self.app / f"{language}.lproj"
            directory.mkdir()
            (directory / "InfoPlist.strings").write_text('"CFBundleName" = "ClueGrid";')
        bundle.verify(self.app, "42")
        with self.assertRaisesRegex(ValueError, "build number"):
            bundle.verify(self.app, "43")
        (directory / "InfoPlist.strings").write_bytes(b"")
        with self.assertRaisesRegex(ValueError, "InfoPlist.strings"):
            bundle.verify(self.app)

    def test_reject_module_entry(self):
        self.entry.write_text('<script type="module" src="game.js"></script>')
        with self.assertRaisesRegex(ValueError, "classic"):
            bundle.verify_web(self.web)

    def test_reject_unbundled_import(self):
        (self.web / "game.js").write_text("import { puzzle } from './logic.js'")
        with self.assertRaisesRegex(ValueError, "classic"):
            bundle.verify_web(self.web)


class SimulatorLaunch(unittest.TestCase):
    def test_available_phone(self):
        phone = {"name": "iPhone 16", "isAvailable": True, "state": "Shutdown", "udid": "ios18"}
        devices = {
            "com.apple.CoreSimulator.SimRuntime.iOS-18-4": [phone],
            "com.apple.CoreSimulator.SimRuntime.iOS-26-1": [
                dict(phone, name="iPad Pro"), dict(phone, isAvailable=False),
                dict(phone, udid="booted", state="Booted"), dict(phone, udid="idle")
            ],
        }
        self.assertEqual(sim.choose_iphone(devices), "booted")

    def test_no_available_phone(self):
        with self.assertRaisesRegex(ValueError, "No available iPhone"):
            sim.choose_iphone({"com.apple.CoreSimulator.SimRuntime.iOS-26-1": []})

    def test_home_parchment(self):
        scores = sim.validate(ROOT/"qa/evidence/home_en.png")
        self.assertEqual(set(scores), {"full", "center"})
        for score in scores.values():
            self.assertLess(score.near_white, .80)
            self.assertGreater(score.stddev, 14)
            self.assertGreater(score.colors, 64)

    def test_fresh_install_practice(self):
        sim.validate(ROOT/"qa/evidence/onboarding_step1.png")

    def assert_blank(self, image, expected):
        with tempfile.TemporaryDirectory(dir=ROOT) as tmp:
            png = Path(tmp)/"sim-launch.png"
            image.save(png)
            with self.assertRaisesRegex(ValueError, expected):
                sim.validate(png)

    def test_blank_white(self):
        self.assert_blank(Image.new("RGB", (390, 844), "white"), "full: .*center:")

    def test_blank_parchment(self):
        paper = Image.new("RGB", (390, 844), "#F6EFE2")
        self.assertEqual(sim.measure(paper), sim.Metrics(0, 0, 1))
        self.assert_blank(paper, "full: .*center:")

    def test_decorated_edges_cannot_hide_empty_center(self):
        with Image.open(ROOT/"qa/evidence/home_en.png") as home:
            image = home.convert("RGB")
        image.paste("#F6EFE2", (38, 125, 352, 719))
        self.assertTrue(sim.measure(image).passes)
        self.assert_blank(image, "frame: center:")

    def test_detailed_center_cannot_hide_white_frame(self):
        image = Image.new("RGB", (390, 844), "white")
        with Image.open(ROOT/"qa/evidence/home_en.png") as home:
            image.paste(home.resize((180, 350)), (105, 247))
        self.assertTrue(sim.measure(image.crop((39, 126, 351, 718))).passes)
        self.assert_blank(image, "frame: full:")

    def test_near_white_requires_all_channels(self):
        image = Image.new("RGB", (5, 1))
        image.putdata([(250,250,250), (249,255,255), (255,249,255), (255,255,249), (246,239,226)])
        self.assertEqual(sim.measure(image).near_white, .2)

    def test_strict_thresholds(self):
        self.assertTrue(sim.Metrics(.799, 14.01, 65).passes)
        self.assertFalse(sim.Metrics(.8, 20, 100).passes)
        self.assertFalse(sim.Metrics(.2, 14, 100).passes)
        self.assertFalse(sim.Metrics(.2, 30, 64).passes)


if __name__=="__main__":
    unittest.main(verbosity=2)
