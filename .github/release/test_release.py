"""Offline checks for release selection and recovery. No GitHub or Gallery writes."""
from contextlib import chdir
import io
import json
from pathlib import Path
from subprocess import CompletedProcess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import Mock, patch
from zipfile import ZipFile

import release


class ReleaseTests(unittest.TestCase):
    baseline = {release.MODULE: "2.2.0", release.SCRIPT: "0.6.0"}
    script = {"name": "Update-AllTheThings", "version": "0.6.1"}
    payload = {"Update-AllTheThings.ps1": b"tested script"}

    sha = "a" * 40
    event = {"GITHUB_REPOSITORY": "SamErde/PSPreworkout", "GITHUB_EVENT_NAME": "push",
             "GITHUB_SHA": sha, "APP_SLUG": "release-app", "RETRY_TAG": ""}
    proposal = {"number": 7, "merged_at": "2026-12-01T00:00:00Z", "merge_commit_sha": sha,
                "head": {"ref": "release-please--branches--main",
                         "repo": {"full_name": "SamErde/PSPreworkout"}},
                "base": {"ref": "main", "repo": {"full_name": "SamErde/PSPreworkout"}},
                "title": "chore: release main", "user": {"login": "release-app[bot]", "type": "Bot"},
                "body": "Release\n---\n<details><summary>2.2.1</summary>\nFix\n</details>\n"
                        "<details><summary>script: 0.6.1</summary>\nFix\n</details>\n---\nFooter"}

    package = {**script, "tag": "script-v0.6.1", "log": "Scripts/CHANGELOG.md"}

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
        pr = self.proposal
        release.check_pr(pr, packages)
        hidden = pr["body"].replace("<details><summary>script", "<!--<details><summary>script")
        hidden = hidden.replace("</details>\n---", "</details>-->\n---")
        for changed in [{"body": ""}, {"body": hidden}, {"user": {"type": "User"}},
                        {"head": {"ref": "feature"}}]:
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

    @staticmethod
    def response(status, data=b"", location=None):
        return Mock(status=status, read=Mock(return_value=data), getheader=Mock(return_value=location))

    @staticmethod
    def archive(payload):
        buffer = io.BytesIO()
        with ZipFile(buffer, "w") as z:
            for name, data in payload.items():
                z.writestr(name, data)
        return buffer.getvalue()

    @patch("release.HTTPSConnection")
    def test_confirmed_absence_only(self, connect):
        fetch = connect.return_value.getresponse
        fetch.return_value = self.response(404)
        self.assertFalse(release.gallery_matches(self.script, self.payload))
        for code in (403, 429, 503):
            fetch.return_value = self.response(code)
            with self.assertRaises(RuntimeError):
                release.gallery_matches(self.script, self.payload)
        fetch.side_effect = [self.response(200), self.response(404)]
        with self.assertRaisesRegex(RuntimeError, "CDN returned HTTP 404"):
            release.gallery_matches(self.script, self.payload)
        fetch.side_effect = TimeoutError()
        with self.assertRaises(TimeoutError):
            release.gallery_matches(self.script, self.payload)

    @patch("release.HTTPSConnection")
    def test_verify_existing_payload(self, connect):
        archive = self.archive({**self.payload, "Update-AllTheThings.nuspec": b"package metadata"})
        response = self.response(200, archive)
        connect.return_value.getresponse.side_effect = [
            self.response(200), response, self.response(200), response]
        self.assertTrue(release.gallery_matches(self.script, self.payload))
        self.assertEqual([call.args[0] for call in connect.call_args_list],
                         ["www.powershellgallery.com", "cdn.powershellgallery.com"])
        with self.assertRaises(ValueError):
            release.gallery_matches(self.script, {"Update-AllTheThings.ps1": b"different"})

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.subprocess.run")
    def test_moved_tag_fails_before_upload(self, command, read):
        command.side_effect = [CompletedProcess([], 0, self.sha),
                               CompletedProcess([], 0, '{"object":{"type":"commit","sha":"moved"}}')]
        with self.assertRaisesRegex(ValueError, "tag"):
            release.deliver("prepare", self.package)

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.HTTPSConnection")
    @patch("release.subprocess.run")
    def test_existing_asset_and_package_skip_upload(self, command, connect, read):
        connect.return_value.getresponse.return_value = self.response(200, self.archive(self.payload))
        command.side_effect = self.release_results(b"tested script")
        with TemporaryDirectory() as tmp, patch.dict("os.environ", {"GITHUB_OUTPUT": tmp + "/output"}):
            release.deliver("prepare", self.package)
            self.assertEqual(Path(tmp, "output").read_text().strip(), "upload=false")

    @patch("release.subprocess.run")
    def test_plan_rejects_unexpected_inputs_without_running_commands(self, command):
        event = {"GITHUB_REPOSITORY": "SamErde/PSPreworkout", "GITHUB_EVENT_NAME": "push",
                 "GITHUB_SHA": "a" * 40, "RETRY_TAG": ""}
        for change in [{"GITHUB_REPOSITORY": "another/repo"}, {"GITHUB_SHA": "HEAD"},
                       {"GITHUB_EVENT_NAME": "pull_request"}, {"RETRY_TAG": "v2.2.0"},
                       {"GITHUB_EVENT_NAME": "workflow_dispatch", "RETRY_TAG": "script-v0.6.1^"}]:
            with self.subTest(change=change), patch.dict("os.environ", {**event, **change}):
                with self.assertRaises(ValueError):
                    release.plan()
                command.assert_not_called()

    @patch("release.subprocess.run")
    def test_only_the_reviewed_migration_can_introduce_the_manifest(self, command):
        for manifest in ['{"Scripts":"0.6.0"}', '{"Scripts":"0.6.1","src/PSPreworkout":"2.2.0"}',
                         '{"Scripts":"0.6.0","Scripts":"0.6.0","src/PSPreworkout":"2.2.0"}']:
            with self.subTest(manifest=manifest):
                command.side_effect = [CompletedProcess([], 0, manifest), CompletedProcess([], 0, "")]
                with self.assertRaises(ValueError):
                    release.release_changes("a" * 40)

    def plan_results(self, pull):
        return [CompletedProcess([], 0, value) for value in (
            "", '{"src/PSPreworkout":"2.2.1","Scripts":"0.6.1"}', ".release-please-manifest.json",
            '{"src/PSPreworkout":"2.2.0","Scripts":"0.6.0"}', "## 2.2.1\nFix", "## 0.6.1\nFix",
            json.dumps([pull]))]

    @patch.dict("os.environ", event)
    @patch("release.subprocess.run")
    def test_merged_proposal_must_still_match_the_commit(self, command):
        for change in [{"body": self.proposal["body"].replace("2.2.1", "2.2.2")},
                       {"body": self.proposal["body"] * 2}, {"merged_at": None},
                       {"merge_commit_sha": "b" * 40}, {"user": {"type": "Bot", "login": "other[bot]"}},
                       {"head": {**self.proposal["head"], "repo": {"full_name": "fork/repo"}}}]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                command.side_effect = self.plan_results({**self.proposal, **change})
                release.plan()

    @patch.dict("os.environ", {**event, "GITHUB_EVENT_NAME": "workflow_dispatch",
                               "RETRY_TAG": "script-v0.6.1"})
    @patch("release.subprocess.run")
    def test_recovery_validates_both_packages_but_outputs_only_the_requested_tag(self, command):
        with TemporaryDirectory() as tmp, patch.dict("os.environ", {"GITHUB_OUTPUT": tmp + "/output"}):
            command.side_effect = [CompletedProcess([], 0, self.sha)] + self.plan_results(self.proposal)
            release.plan()
            lines = Path(tmp, "output").read_text().splitlines()
            self.assertEqual(lines[0], "sha=" + self.sha)
            self.assertEqual(json.loads(lines[1].removeprefix("packages=")), [
                {**self.script, "tag": "script-v0.6.1", "log": "Scripts/CHANGELOG.md"}])
            for change in [{"body": self.proposal["body"].replace("2.2.1", "2.2.9")}, {}]:
                command.side_effect = [CompletedProcess([], 0, self.sha)] + self.plan_results(
                    {**self.proposal, **change})
                tag = "script-v0.6.1" if change else "script-v0.6.2"
                with patch.dict("os.environ", {"RETRY_TAG": tag}), self.assertRaises(ValueError):
                    release.plan()
            self.assertEqual(Path(tmp, "output").read_text().splitlines(), lines)

    @patch("release.HTTPSConnection")
    def test_unknown_gallery_packages_cannot_make_requests(self, fetch):
        for change in [{"name": "Other"}, {"version": "0.6.1/other"}, {"version": "0.6.01"}]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                release.gallery_matches({**self.script, **change}, self.payload)
        fetch.assert_not_called()

    @patch("release.HTTPSConnection")
    def test_gallery_rejects_additional_payload(self, fetch):
        archive = self.archive({**self.payload, "Other.ps1": b"unexpected"})
        fetch.return_value.getresponse.return_value = self.response(200, archive)
        with self.assertRaisesRegex(ValueError, "payload mismatch"):
            release.gallery_matches(self.script, self.payload)

    @patch("release.HTTPSConnection")
    def test_gallery_rejects_a_redirect_away_from_the_package(self, connect):
        for target in ("https://example.org/other", "https://cdn.powershellgallery.com/packages/update-allthethings.0.6.0.nupkg", "file:///local"):
            connect.return_value.getresponse.return_value = self.response(302, location=target)
            with self.assertRaisesRegex(RuntimeError, "HTTP 302"):
                release.gallery_matches(self.script, self.payload)

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.subprocess.run")
    def test_delivery_rejects_inconsistent_metadata_before_commands(self, command):
        for change in [{"name": "Other"}, {"log": "CHANGELOG.md"}, {"tag": "v0.6.1"},
                       {"tag": "--help"}, {"version": "0.6.1/other"}]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                release.deliver("prepare", {**self.package, **change})
        command.assert_not_called()

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.HTTPSConnection")
    @patch("release.subprocess.run")
    def test_finish_rechecks_the_asset_before_making_a_draft_public(self, command, connect, read):
        connect.return_value.getresponse.return_value = self.response(200, self.archive(self.payload))
        command.side_effect = self.release_results(b"changed")
        with self.assertRaisesRegex(ValueError, "existing release asset"):
            release.deliver("finish", self.package)

    def release_results(self, data):
        ref = json.dumps({"object": {"type": "commit", "sha": self.sha}})
        draft = '{"isDraft":true,"assets":[{"name":"Update-AllTheThings.ps1"}]}'
        return [CompletedProcess([], 0, value) for value in (self.sha, ref, draft, data)]

    def test_ambiguous_archive_entries_are_rejected(self):
        for path in ("../outside", "/absolute", "src\\other", "MODULE.psm1"):
            archive = self.archive({"module.psm1": b"tested", path: b"another"})
            with self.subTest(path=path), self.assertRaises(ValueError):
                release.files(io.BytesIO(archive))

    def test_single_product_proposals_use_the_same_release_branch(self):
        for path, version, summary in [(release.MODULE, "2.2.1", "2.2.1"),
                                       (release.SCRIPT, "0.6.1", "script: 0.6.1")]:
            packages = release.changes(self.baseline, {**self.baseline, path: version})
            body = f"Header\r\n---\r\n<details><summary>{summary}</summary>\r\nFix\r\n</details>\r\n---\r\n"
            release.check_pr({**self.proposal, "body": body}, packages)
            with self.assertRaises(ValueError):
                release.check_pr({**self.proposal, "body": body.replace("<details>", "")}, packages)

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.HTTPSConnection")
    @patch("release.subprocess.run")
    def test_public_release_without_a_gallery_package_stops(self, command, connect, read):
        results = self.release_results(b"tested script")
        results[2].stdout = '{"isDraft":false,"assets":[{"name":"Update-AllTheThings.ps1"}]}'
        command.side_effect = results
        connect.return_value.getresponse.return_value = self.response(404)
        with self.assertRaisesRegex(ValueError, "Public release"):
            release.deliver("prepare", self.package)

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.HTTPSConnection")
    @patch("release.subprocess.run")
    def test_missing_asset_on_a_draft_can_be_attached_once(self, command, connect, read):
        results = self.release_results(b"")
        results[2].stdout = '{"isDraft":true,"assets":[]}'
        command.side_effect = results
        connect.return_value.getresponse.return_value = self.response(404)
        with TemporaryDirectory() as tmp, patch.dict("os.environ", {"GITHUB_OUTPUT": tmp + "/output"}):
            release.deliver("prepare", self.package)
            self.assertEqual(Path(tmp, "output").read_text().strip(), "upload=true")
        self.assertEqual(command.call_args.args[0], [
            "gh", "release", "upload", "script-v0.6.1", "--repo", "SamErde/PSPreworkout",
            "Scripts/Update-AllTheThings.ps1"])

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.time.sleep")
    @patch("release.Path.read_text", return_value="## 0.6.1\nScript fix")
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.HTTPSConnection")
    @patch("release.subprocess.run")
    def test_finish_waits_for_indexing_then_publishes_the_verified_draft(self, command, connect,
                                                                        read, notes, sleep):
        command.side_effect = self.release_results(b"tested script") + [CompletedProcess([], 0)]
        connect.return_value.getresponse.side_effect = [
            self.response(404), self.response(200), self.response(200, self.archive(self.payload))]
        with TemporaryDirectory() as tmp, patch.dict("os.environ", {"GITHUB_STEP_SUMMARY": tmp + "/summary"}):
            release.deliver("finish", self.package)
            with open(tmp + "/summary") as stream:
                self.assertIn("releases/tag/script-v0.6.1", stream.read())
        self.assertIn("--latest=false", command.call_args.args[0])
        self.assertEqual(command.call_args.kwargs["input"], "## 0.6.1\nScript fix")

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.subprocess.run")
    def test_draft_check_blocks_another_pending_merge(self, command):
        packages = release.changes(self.baseline, {release.MODULE: "2.2.1", release.SCRIPT: "0.6.1"})
        with patch.dict("os.environ", {"PLANNED_PACKAGES": json.dumps(packages)}):
            for pending in ("7\n8\n", "8\n", "7\n", ""):
                with self.subTest(pending=pending):
                    results = self.draft_results(pending)
                    if not pending:
                        ref = json.dumps({"object": {"type": "commit", "sha": self.sha}})
                        results += [CompletedProcess([], 0, ref), CompletedProcess([], 0)] * 2
                    command.side_effect = results
                    if "8" in pending:
                        with self.assertRaisesRegex(ValueError, "pending"):
                            release.check_drafts()
                    else:
                        release.check_drafts()

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.subprocess.run")
    def test_drafts_stop_on_changed_checkout_plan_or_merged_body(self, command):
        packages = release.changes(self.baseline, {release.MODULE: "2.2.1", release.SCRIPT: "0.6.1"})
        for checkout, planned, pull in [
            ("b" * 40, packages, self.proposal), (self.sha, packages[:1], self.proposal),
            (self.sha, packages, {**self.proposal, "body": ""}),
        ]:
            with patch.dict("os.environ", {"PLANNED_PACKAGES": json.dumps(planned)}):
                command.side_effect = [CompletedProcess([], 0, checkout)] + self.plan_results(pull)[1:]
                with self.assertRaises(ValueError):
                    release.check_drafts()

    @patch("release.HTTPSConnection")
    def test_absence_uses_the_exact_version_metadata_endpoint(self, connect):
        # The download endpoint can redirect a missing version to the latest older package.
        connect.return_value.getresponse.return_value = self.response(404)
        self.assertFalse(release.gallery_matches(self.script, self.payload))
        connect.return_value.request.assert_called_once_with(
            "GET", "/api/v2/Packages(Id='Update-AllTheThings',Version='0.6.1')")

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.subprocess.run")
    def test_draft_check_rejects_changed_live_release_configuration(self, command):
        packages = release.changes(self.baseline, {release.MODULE: "2.2.1", release.SCRIPT: "0.6.1"})
        with patch.dict("os.environ", {"PLANNED_PACKAGES": json.dumps(packages)}):
            command.side_effect = [CompletedProcess([], 0, self.sha)] + self.plan_results(
                self.proposal)[1:] + [CompletedProcess([], 0, "7"), CompletedProcess([], 0, b'{"draft":false}')]
            with self.assertRaisesRegex(ValueError, "configuration"):
                release.check_drafts()

    def test_rejects_hidden_or_nested_proposals(self):
        packages = release.changes(self.baseline, {**self.baseline, release.MODULE: "2.2.1"})
        block = "<details><summary>2.2.1</summary>\nFix\n</details>"
        for content in [f"<!-- {block} -->", f"## 2.2.2\n<!-- {block} -->", f"<details>{block}</details>",
                        f"{block} extra", block.replace("Fix", ""), f"<script>{block}</script>"]:
            with self.subTest(content=content), self.assertRaises(ValueError):
                release.check_pr({**self.proposal, "body": f"Header\n---\n{content}\n---\nFooter"}, packages)

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.Path.read_bytes", return_value=b"tested script")
    @patch("release.HTTPSConnection")
    @patch("release.subprocess.run")
    def test_unexpected_draft_attachments_stop_delivery(self, command, connect, read):
        for names in [["other.ps1"], ["Update-AllTheThings.ps1", "other.ps1"]]:
            results = self.release_results(b"tested script")
            results[2].stdout = json.dumps({"isDraft": True, "assets": [{"name": n} for n in names]})
            command.side_effect = results
            with self.subTest(names=names), self.assertRaisesRegex(ValueError, "Unexpected release assets"):
                release.deliver("prepare", self.package)
        connect.assert_not_called()

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.subprocess.run")
    def test_cleared_label_requires_completed_tags(self, command):
        packages = release.changes(self.baseline, {release.MODULE: "2.2.1", release.SCRIPT: "0.6.1"})
        with patch.dict("os.environ", {"PLANNED_PACKAGES": json.dumps(packages)}):
            command.side_effect = self.draft_results("") + [
                CompletedProcess([], 0, '{"object":{"type":"commit","sha":"moved"}}')]
            with self.assertRaisesRegex(ValueError, "tag"):
                release.check_drafts()

    def draft_results(self, pending):
        return [CompletedProcess([], 0, self.sha)] + self.plan_results(
            self.proposal)[1:] + [CompletedProcess([], 0, pending)] + [
                CompletedProcess([], 0, Path(path).read_bytes())
                for path in ("release-please-config.json", ".release-please-manifest.json")]

    @patch.dict("os.environ", {**event, "RELEASE_SHA": sha})
    @patch("release.subprocess.run")
    def test_module_does_not_expand_into_existing_files(self, command):
        package = {"name": "PSPreworkout", "version": "2.2.1", "tag": "v2.2.1", "log": "CHANGELOG.md"}
        command.side_effect = self.release_results(b"")
        with TemporaryDirectory() as tmp, chdir(tmp):
            Path("dist/PSPreworkout").mkdir(parents=True)
            Path("dist/PSPreworkout/extra.ps1").write_bytes(b"unrelated")
            Path("dist/PSPreworkout-2.2.1.zip").write_bytes(self.archive({"PSPreworkout.psm1": b"module"}))
            with self.assertRaisesRegex(ValueError, "extraction"):
                release.deliver("prepare", package)
