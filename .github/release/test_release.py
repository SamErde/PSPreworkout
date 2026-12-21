"""Offline checks for release selection and recovery. No GitHub or Gallery writes."""
import io
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from zipfile import ZipFile

import release


class ReleaseTests(unittest.TestCase):
    baseline = {release.MODULE: "2.2.0", release.SCRIPT: "0.6.0"}
    script = {"name": "Update-AllTheThings", "version": "0.6.1"}
    payload = {"Update-AllTheThings.ps1": b"tested script"}

    def test_no_change(self):
        self.assertEqual(release.changes(self.baseline, self.baseline), [])

    def test_independent_packages(self):
        for module, script, expected in [
            ("2.2.1", "0.6.0", ["v2.2.1"]),
            ("2.2.0", "0.6.1", ["script-v0.6.1"]),
            ("3.0.0", "0.7.0", ["v3.0.0", "script-v0.7.0"]),
        ]:
            new = {release.MODULE: module, release.SCRIPT: script}
            self.assertEqual([p["tag"] for p in release.changes(self.baseline, new)], expected)

    def test_release_pr_has_matching_versions(self):
        packages = release.changes(self.baseline, {release.MODULE: "2.2.1", release.SCRIPT: "0.6.1"})
        pr = {"head": {"ref": "release-please--branches--main"}, "user": {"type": "Bot"},
              "title": "chore: release main",
              "body": "<summary>2.2.1</summary>\n<summary>script: 0.6.1</summary>"}
        release.check_pr(pr, packages)
        for changed in [{"body": ""}, {"user": {"type": "User"}}, {"head": {"ref": "feature"}}]:
            with self.assertRaises(ValueError):
                release.check_pr({**pr, **changed}, packages)

    def test_invalid_versions(self):
        for version in ["2.1.9", "2.2.01", "v2.2.1", "2.2.1-preview", "2.2.1.0"]:
            with self.assertRaises(ValueError):
                release.changes(self.baseline, {**self.baseline, release.MODULE: version})

    def test_exact_notes(self):
        header = "### [2.2.1](link) (date)\n\n### Bug Fixes\n\n* Example"
        text = header + "\n\n## [2.2.0] - date\n\nOld"
        self.assertEqual(release.notes(text, "2.2.1"), header)
        for invalid in [text + "\n" + header, text.replace("2.2.1", "2.2.10"), "## [2.2.1]\n"]:
            with self.assertRaises(ValueError):
                release.notes(invalid, "2.2.1")

    @patch("release.urllib.request.urlopen")
    def test_confirmed_absence_only(self, fetch):
        url = "https://www.powershellgallery.com/api/v2/package/Update-AllTheThings/0.6.1"
        fetch.side_effect = HTTPError(url, 404, "missing", {}, None)
        self.assertFalse(release.gallery_matches(self.script, self.payload))
        for address, code in [(url, 403), (url, 429), (url, 503), (url + "/redirect", 404)]:
            fetch.side_effect = HTTPError(address, code, "unknown", {}, None)
            with self.assertRaises(HTTPError):
                release.gallery_matches(self.script, self.payload)

    @patch("release.urllib.request.urlopen")
    def test_verify_existing_payload(self, fetch):
        buffer = io.BytesIO()
        with ZipFile(buffer, "w") as z:
            z.writestr("Update-AllTheThings.ps1", b"tested script")
            z.writestr("Update-AllTheThings.nuspec", "package metadata")
        fetch.side_effect = lambda *_args, **_kwargs: io.BytesIO(buffer.getvalue())
        self.assertTrue(release.gallery_matches(self.script, self.payload))
        with self.assertRaises(ValueError):
            release.gallery_matches(self.script, {"Update-AllTheThings.ps1": b"different"})

    @patch.dict("os.environ", {"RELEASE_SHA": "reviewed"})
    @patch("release.run", side_effect=["reviewed", '{"object":{"type":"commit","sha":"moved"}}'])
    def test_moved_tag_fails_before_upload(self, command):
        with self.assertRaisesRegex(ValueError, "tag"):
            release.deliver("prepare", dict(self.script, tag="script-v0.6.1"))
        self.assertEqual(command.call_count, 2)

    @patch.dict("os.environ", {"RELEASE_SHA": "reviewed"})
    @patch("release.output")
    @patch("release.gallery_matches", return_value=True)
    @patch("release.subprocess.check_output", return_value=b"tested script")
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.run", side_effect=[
        "reviewed", '{"object":{"type":"commit","sha":"reviewed"}}',
        '{"isDraft":true,"assets":[{"name":"Update-AllTheThings.ps1"}]}'])
    def test_existing_asset_and_package_skip_upload(self, command, read, download, gallery, output):
        release.deliver("prepare", dict(self.script, tag="script-v0.6.1"))
        self.assertEqual(command.call_count, 3)
        output.assert_called_once_with("upload", "false")
