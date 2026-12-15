import os
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"tools"))
import ios_testflight as tf


def conflict(status=409):
    return HTTPError("https://example.invalid",status,"error",{},None)


class TestFlight(unittest.TestCase):
    @patch.object(tf,"request")
    def test_exact_link(self,api):
        self.assertEqual(tf.link_groups("42",["b","b"]),"linked")
        api.assert_called_once_with("POST","/v1/builds/42/relationships/betaGroups",
                                    {"data":[{"type":"betaGroups","id":"b"}]})

    @patch.object(tf,"request")
    def test_409_idempotent(self,api):
        api.side_effect=[conflict(),{"data":[{"id":"42"}]}]
        self.assertEqual(tf.link_groups("42",["b"]),"already linked")
        api.assert_called_with("GET","/v1/betaGroups/b/relationships/builds")

    @patch.object(tf,"request")
    def test_409_paginated_membership(self,api):
        api.side_effect=[conflict(),{"data":[],"links":{"next":tf.HOST+"/v1/next"}},
                         {"data":[{"id":"42"}]},{"data":[{"id":"42"}]}]
        self.assertEqual(tf.link_groups("42",["b","c"]),"already linked")
        api.assert_called_with("GET","/v1/betaGroups/c/relationships/builds")

    @patch.object(tf,"request")
    def test_409_other_error(self,api):
        api.side_effect=[conflict(),{"data":[{"id":"other"}]}]
        with self.assertRaises(HTTPError):
            tf.link_groups("42",["b"])

    @patch.object(tf,"request")
    def test_forbidden(self,api):
        api.side_effect=conflict(403)
        with self.assertRaises(HTTPError):
            tf.link_groups("42",["b"])
        self.assertEqual(api.call_count,1)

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


if __name__=="__main__":
    unittest.main(verbosity=2)
