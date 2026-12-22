#!/usr/bin/python3 -I
"""Bridge codacy-trivy's CycloneDXJSON envelope to the Codacy CLI's SBOM reader.

Remove this CODACY_DOCKER_BIN adapter when the CLI accepts both the wrapped
inventory and ordinary findings in one run. No container or scan flags change.
"""
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys


def is_trivy_run(args):
    """Match the image position in Codacy's BinaryDockerRunner, never a pull or inspect."""
    if args[:1] != ["run"]:
        return False
    options = iter(args[1:])
    for arg in options:
        if arg in ("-v", "-m", "-e"):
            next(options, None)
        elif not arg.startswith("-"):
            return bool(re.fullmatch(r"(?:docker\.io/)?codacy/codacy-trivy:[\w.-]+", arg))
    return False


def unique_keys(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate key")
    return result


def inventory(record):
    if set(record) != {"bomFormat", "specVersion", "sbom"} or record["bomFormat"] != "CycloneDXJSON":
        raise ValueError("Unexpected inventory envelope")
    bom = json.loads(record["sbom"], object_pairs_hook=unique_keys)
    if (not isinstance(bom, dict) or bom.get("bomFormat") != "CycloneDX"
            or not isinstance(record["specVersion"], str) or bom.get("specVersion") != record["specVersion"]
            or {"filename", "patternId", "sbom"} & bom.keys()):
        raise ValueError("Invalid CycloneDX document")
    return json.dumps(bom, allow_nan=False, separators=(",", ":")).encode() + b"\n"


def forward(source, output, state):
    # A nonzero Docker exit makes Codacy discard the entire stream. Flag record
    # errors separately so the workflow can fail after processing valid findings.
    seen = False
    for line in source:
        try:
            row = json.loads(line, object_pairs_hook=unique_keys)
            if not isinstance(row, dict):
                raise ValueError("Expected a tool result")
            if "bomFormat" in row or "sbom" in row:
                line = inventory(row)
                seen = True
        except (ValueError, TypeError, RecursionError):
            (state / "invalid").touch()
            continue
        output.write(line)
    (state / ("inventory" if seen else "invalid")).touch()


def main(args):
    os.environ.pop("CODACY_PROJECT_TOKEN", None)
    if not is_trivy_run(args):
        os.execvp("docker", ["docker", *args])
    with subprocess.Popen(["docker", *args], stdout=subprocess.PIPE) as child:
        # The CLI terminates its direct child on timeout. Pass that on to Docker.
        terminated = False

        def stop(_signum, _frame):
            nonlocal terminated
            terminated = True
            child.terminate()

        signal.signal(signal.SIGTERM, stop)
        forward(child.stdout, sys.stdout.buffer, Path(os.environ["CODACY_SCAN_STATE"]))
    if child.returncode < 0:
        return 128 - child.returncode
    if terminated and child.returncode == 0:
        return 128 + signal.SIGTERM
    return child.returncode


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
