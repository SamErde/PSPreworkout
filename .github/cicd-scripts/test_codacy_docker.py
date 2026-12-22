"""Offline regression checks for the Codacy Trivy output adapter."""
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

import codacy_docker as adapter


BOM = {"bomFormat": "CycloneDX", "specVersion": "1.7", "components": [{"name": "sample"}]}
ENVELOPE = {"bomFormat": "CycloneDXJSON", "specVersion": "1.7", "sbom": json.dumps(BOM, indent=2)}
ISSUE = b'{"filename":"test.py","message":"sample","patternId":"example","line":2,"level":"Warning"}\n'
FILE_ERROR = b'{"filename":"test.py", "message":"could not read file"}\n'
IMAGE = "codacy/codacy-trivy:2.0.51"


def line(value):
    return json.dumps(value).encode() + b"\n"


class AdapterTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.state = Path(directory.name)

    def test_unwrap_only_the_inventory(self):
        result = io.BytesIO()
        adapter.forward([ISSUE, line(ENVELOPE), FILE_ERROR], result, self.state)
        first, second, third = result.getvalue().splitlines(keepends=True)
        self.assertEqual((first, third), (ISSUE, FILE_ERROR))
        self.assertEqual(json.loads(second), BOM)
        self.assertTrue((self.state / "inventory").exists())
        self.assertFalse((self.state / "invalid").exists())

    def test_invalid_record_does_not_lose_surrounding_findings(self):
        for bad in (b'{"broken"\n', b'{"sbom":"a","sbom":"b"}\n', line(dict(ENVELOPE, sbom="{")),
                    line(dict(ENVELOPE, filename="file")), line(dict(ENVELOPE, specVersion="1.6")),
                    line(dict(ENVELOPE, sbom=json.dumps(dict(BOM, patternId="issue"))))):
            with self.subTest(bad=bad):
                result = io.BytesIO()
                adapter.forward([ISSUE, bad, FILE_ERROR, line(ENVELOPE)], result, self.state)
                self.assertTrue(result.getvalue().startswith(ISSUE + FILE_ERROR))
                (self.state / "invalid").unlink()

    def test_missing_inventory_fails(self):
        adapter.forward([], io.BytesIO(), self.state)
        self.assertTrue((self.state / "invalid").exists())

    def test_docker_delegation(self):
        docker = self.state / "docker"
        docker.write_text('#!/bin/sh\ntest -z "$CODACY_PROJECT_TOKEN" || exit 1\ncat\nexit 23\n')
        docker.chmod(0o700)
        env = dict(os.environ, PATH=f"{self.state}:/usr/bin", CODACY_SCAN_STATE=str(self.state),
                   CODACY_PROJECT_TOKEN="test-only")
        for args, targeted in [(["pull", IMAGE], False), (["inspect", IMAGE], False),
                               (["run", "other:1", IMAGE], False), (["run", IMAGE + "-extra/tool"], False),
                               (["run", "--net=none", "-v", "/tmp:/src", "-m", "1g", IMAGE], True)]:
            with self.subTest(args=args):
                result = subprocess.run(
                    ["./codacy_docker.py", *args], cwd=Path(__file__).parent, env=env,
                    input=line(ENVELOPE), capture_output=True, check=False,
                )
                self.assertEqual(result.returncode, 23)
                self.assertEqual(json.loads(result.stdout), BOM if targeted else ENVELOPE)
