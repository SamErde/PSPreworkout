"""Validate the merged release, attach tested assets, and reconcile a retry."""
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zipfile

MANIFEST = ".release-please-manifest.json"
MODULE = "src/PSPreworkout"
SCRIPT = "Scripts"
VERSION = r"(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)"
PACKAGES = {
    MODULE: ("PSPreworkout", "v", "CHANGELOG.md"),
    SCRIPT: ("Update-AllTheThings", "script-v", "Scripts/CHANGELOG.md"),
}


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def output(key, value):
    with open(os.environ["GITHUB_OUTPUT"], "a") as stream:
        print(f"{key}={value}", file=stream)


def changes(previous, current):
    if previous.keys() != PACKAGES.keys() or current.keys() != PACKAGES.keys():
        raise ValueError("Unexpected release manifest paths")
    result = []
    for path, (name, prefix, log) in PACKAGES.items():
        old, new = previous[path], current[path]
        if not all(re.fullmatch(VERSION, v) for v in (old, new)):
            raise ValueError("Expected stable X.Y.Z versions")
        if new == old:
            continue
        if tuple(map(int, new.split("."))) <= tuple(map(int, old.split("."))):
            raise ValueError(f"{name} version must increase")
        result.append(dict(name=name, version=new, tag=prefix + new, log=log))
    return result


def notes(text, version):
    # Release Please emits either level 2 or level 3 headings, including linked versions.
    headings = re.split(r"(?m)(?=^#{2,3} v?\[?\d+\.\d+\.\d+)", text)
    matches = [s.strip() for s in headings if re.match(
        rf"^#{{2,3}} v?\[?{re.escape(version)}(?=\]|\s|$)", s)]
    if len(matches) != 1 or "\n" not in matches[0]:
        raise ValueError(f"Expected one nonempty changelog section for {version}")
    return matches[0]


def release_changes(sha):
    current = json.loads(run("git", "show", f"{sha}:{MANIFEST}"))
    # The migration PR introduces the manifest and can only open a proposal.
    parent = run("git", "ls-tree", "--name-only", sha + "^", MANIFEST)
    packages = changes(json.loads(run("git", "show", f"{sha}^:{MANIFEST}")), current) if parent else []
    for item in packages:
        notes(run("git", "show", f"{sha}:{item['log']}"), item["version"])
    return packages


def check_pr(pull, packages):
    # The first parent of GitHub's synthetic merge is the target branch.
    release_branch = pull["head"]["ref"] == "release-please--branches--main"
    if not packages and not release_branch:
        return
    if not (packages and release_branch and pull["user"]["type"] == "Bot" and
            pull["title"] == "chore: release main"):
        raise ValueError("Only the Release Please PR may advance the version manifest")
    # Release Please reads versions from its structured PR body when creating tags.
    expected = sorted(("script: " if p["tag"].startswith("script-") else "") + p["version"]
                      for p in packages)
    summaries = re.findall(r"<summary>([^<]+)</summary>", pull.get("body") or "")
    if sorted(summaries) != expected:
        raise ValueError("Release Please PR summaries and version changes disagree")


def plan():
    tag = os.environ.get("RETRY_TAG", "")
    if os.environ["GITHUB_EVENT_NAME"] == "workflow_dispatch":
        if not re.fullmatch(rf"(?:script-)?v{VERSION}", tag):
            raise ValueError("Recovery requires an existing exact release tag")
        sha = run("git", "rev-parse", "--verify", f"refs/tags/{tag}^{{commit}}")
    else:
        sha = os.environ["GITHUB_SHA"]
    subprocess.run(["git", "merge-base", "--is-ancestor", sha, "origin/main"], check=True)
    packages = release_changes(sha)
    if tag:
        packages = [p for p in packages if p["tag"] == tag]
        if not packages:
            raise ValueError("The requested version was not released in this commit")
    if packages:
        repo = os.environ["GITHUB_REPOSITORY"]
        pulls = json.loads(run("gh", "api", f"repos/{repo}/commits/{sha}/pulls"))
        if not any(p["merged_at"] and p["merge_commit_sha"] == sha and
                   p["base"]["ref"] == "main" and p["head"]["repo"] and
                   p["head"]["repo"]["full_name"] == repo and
                   p["head"]["ref"] == "release-please--branches--main" and
                   p["user"]["login"] == os.environ["APP_SLUG"] + "[bot]" and
                   p["title"] == "chore: release main" for p in pulls):
            raise ValueError("Version changes must come from the App's merged release PR")
    output("sha", sha)
    output("packages", json.dumps(packages, separators=(",", ":")))
    print(f"Validated {sha}. Packages to publish: {packages}")


def files(archive):
    with zipfile.ZipFile(archive) as z:
        return {n: z.read(n) for n in z.namelist() if not n.endswith("/")}


def gallery_matches(package, expected):
    url = "https://www.powershellgallery.com/api/v2/package/{name}/{version}".format(**package)
    try:
        with urllib.request.urlopen(url, timeout=45) as response:
            published = files(io.BytesIO(response.read()))
    except urllib.error.HTTPError as exc:
        # A failed redirect, rate limit or server error is not evidence of absence.
        if exc.code == 404 and exc.url == url:
            return False
        raise
    for name, data in expected.items():
        if published.get(name) != data:
            raise ValueError(f"Gallery payload mismatch for {name}. Stop and investigate.")
    return True


def deliver(mode, package):
    name, tag, version = (package[k] for k in ("name", "tag", "version"))
    sha = os.environ["RELEASE_SHA"]
    if run("git", "rev-parse", "HEAD") != sha:
        raise ValueError("Incorrect checkout")
    ref = json.loads(run("gh", "api", f"repos/{{owner}}/{{repo}}/git/ref/tags/{tag}"))
    if ref["object"]["type"] != "commit" or ref["object"]["sha"] != sha:
        raise ValueError("Release tag does not point directly to the reviewed merge")
    script = name == "Update-AllTheThings"
    asset = Path("Scripts/Update-AllTheThings.ps1" if script else f"dist/{name}-{version}.zip")
    expected = {asset.name: asset.read_bytes()} if script else files(asset)
    if not expected:
        raise ValueError("Empty asset")
    release = json.loads(run("gh", "release", "view", tag, "--json", "isDraft,assets,url"))
    draft = release["isDraft"]
    if mode == "prepare":
        if any(entry["name"] == asset.name for entry in release["assets"]):
            # Archive timestamps can differ on a recovery build. Compare the payload.
            previous = subprocess.check_output(
                ["gh", "release", "download", tag, "-p", asset.name, "-O", "-"])
            actual = {asset.name: previous} if script else files(io.BytesIO(previous))
            if actual != expected:
                raise ValueError("An existing release asset differs from this build")
        elif draft:
            run("gh", "release", "upload", tag, str(asset))
        else:
            raise ValueError("Missing asset on an already public release")
        confirmed = gallery_matches(package, expected)
        if not draft and not confirmed:
            raise ValueError("Public release is missing its Gallery package")
        output("upload", "false" if confirmed else "true")
        return

    for delay in [0, 5, 10, 20, 30, 60, 90]:
        time.sleep(delay)
        if gallery_matches(package, expected):
            break
    else:
        raise RuntimeError("Gallery has not confirmed publication. Retry failed jobs later.")
    if draft:
        body = notes(Path(package["log"]).read_text(), version)
        subprocess.run(["gh", "release", "edit", tag, "--draft=false",
                        "--latest=false" if script else "--latest=true",
                        "--notes-file", "-"], input=body, text=True, check=True)
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as stream:
        url = f"https://github.com/{os.environ['GITHUB_REPOSITORY']}/releases/tag/{tag}"
        print(f"[{tag}]({url}) · [Gallery](https://www.powershellgallery.com/packages/"
              f"{name}/{version}) · `{sha}`", file=stream)


if __name__ == "__main__":
    if sys.argv[1] == "check-pr":
        event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
        check_pr(event["pull_request"], release_changes("HEAD"))
    elif sys.argv[1] == "plan":
        plan()
    elif sys.argv[1] in ("prepare", "finish"):
        deliver(sys.argv[1], json.loads(os.environ["PACKAGE"]))
    else:
        raise ValueError("Unknown release step")
