"""Validate the merged release, attach tested assets, and reconcile a retry."""
import io
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import time
import zipfile

REPO = "SamErde/PSPreworkout"
BRANCH = "release-please--branches--main"
MANIFEST = ".release-please-manifest.json"
MODULE = "src/PSPreworkout"
SCRIPT = "Scripts"
VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
PACKAGES = {
    MODULE: ("PSPreworkout", "v", "CHANGELOG.md"),
    SCRIPT: ("Update-AllTheThings", "script-v", "Scripts/CHANGELOG.md"),
}


def output(key, value):
    with open(os.environ["GITHUB_OUTPUT"], "a") as stream:
        print(f"{key}={value}", file=stream)


def changes(previous, current):
    if previous.keys() != PACKAGES.keys() or current.keys() != PACKAGES.keys():
        raise ValueError("Unexpected release manifest paths")
    result = []
    for path, (name, _, _) in PACKAGES.items():
        old, new = previous[path], current[path]
        if not all(re.fullmatch(VERSION, v) for v in (old, new)):
            raise ValueError("Expected stable X.Y.Z versions")
        if new == old:
            continue
        if tuple(map(int, new.split("."))) <= tuple(map(int, old.split("."))):
            raise ValueError(f"{name} version must increase")
        result.append(package_info(name, new))
    return result


def notes(text, version):
    # Release Please emits either level 2 or level 3 headings, including linked versions.
    headings = re.split(r"(?m)(?=^#{2,3} v?\[?\d+\.\d+\.\d+)", text)
    matches = [s.strip() for s in headings if re.match(
        rf"^#{{2,3}} v?\[?{re.escape(version)}(?=\]|\s|$)", s)]
    if len(matches) != 1 or "\n" not in matches[0]:
        raise ValueError(f"Expected one nonempty changelog section for {version}")
    return matches[0]


def unique_fields(pairs):
    fields = dict(pairs)
    if len(fields) != len(pairs):
        raise ValueError("Duplicate release field")
    return fields


def git_file(revision, path):
    return subprocess.run(["git", "show", f"{revision}:{path}"], check=True,
                          text=True, stdout=subprocess.PIPE).stdout


def release_changes(sha):
    # The first parent of GitHub's synthetic merge is the target branch.
    if sha != "HEAD":
        commit_sha(sha)
    current = json.loads(git_file(sha, MANIFEST), object_pairs_hook=unique_fields)
    parent = subprocess.run(["git", "ls-tree", "--name-only", sha + "^", MANIFEST],
                            check=True, stdout=subprocess.PIPE).stdout
    if not parent:
        if current != {MODULE: "2.2.0", SCRIPT: "0.6.0"}:
            raise ValueError("Unexpected initial release versions")
        return []
    previous = json.loads(git_file(sha + "^", MANIFEST), object_pairs_hook=unique_fields)
    packages = changes(previous, current)
    for item in packages:
        notes(git_file(sha, item["log"]), item["version"])
    return packages


def release_identity(pull):
    return (pull["user"]["type"] == "Bot" and pull["title"] == "chore: release main"
            and pull["base"]["ref"] == "main" and pull["base"]["repo"]["full_name"] == REPO
            and (pull["head"]["repo"] or {}).get("full_name") == REPO)


def summaries(body):
    # The pinned Release Please merge plugin always uses component details, even for one package.
    parts = re.split(r"(?m)^---$", body.replace("\r\n", "\n"))
    if len(parts) != 3 or "This release is too large to preview" in body:
        raise ValueError("Expected one inline Release Please body")
    blocks = parts[1].strip().split("</details>")
    if blocks.pop():
        raise ValueError("Unexpected content outside release sections")
    entries = []
    for block in blocks:
        match = re.fullmatch(r"<details><summary>([^<]+)</summary>\s*(\S.*)", block.strip(), re.S)
        if not match or re.search(r"</?(details|summary|script|style)\b|<!--", match[2], re.I):
            raise ValueError("Malformed Release Please sections")
        entries.append(match[1])
    return sorted(entries)


def proposal_summary(package):
    prefix = "script: " if package["tag"].startswith("script-") else ""
    return prefix + package["version"]


def check_pr(pull, packages):
    release_branch = pull["head"]["ref"] == BRANCH
    if not packages and not release_branch:
        return
    if not packages or not release_branch or not release_identity(pull):
        raise ValueError("Only the Release Please PR may advance the version manifest")
    if summaries(pull.get("body") or "") != sorted(map(proposal_summary, packages)):
        raise ValueError("Release Please PR summaries and version changes disagree")


def merged_proposal(sha, packages):
    endpoint = f"repos/{REPO}/commits/{sha}/pulls"
    response = subprocess.run(["gh", "api", endpoint], check=True, stdout=subprocess.PIPE)
    author = os.environ["APP_SLUG"] + "[bot]"
    for pull in json.loads(response.stdout):
        if pull["merged_at"] and pull["merge_commit_sha"] == sha and pull["user"]["login"] == author:
            check_pr(pull, packages)
            return pull["number"]
    raise ValueError("Version changes must come from the App's merged release PR")


def verify_repository():
    if os.environ["GITHUB_REPOSITORY"] != REPO:
        raise ValueError("Unexpected release repository")


def commit_sha(value):
    if not re.fullmatch("[0-9a-f]{40}", value):
        raise ValueError("Expected a full commit SHA")
    return value


def release_target():
    verify_repository()
    tag = os.environ.get("RETRY_TAG", "")
    event = os.environ["GITHUB_EVENT_NAME"]
    if event == "push" and not tag:
        return commit_sha(os.environ["GITHUB_SHA"]), ""
    if event != "workflow_dispatch" or not re.fullmatch(rf"(?:script-)?v{VERSION}", tag):
        raise ValueError("Recovery requires an existing exact release tag")
    ref = f"refs/tags/{tag}^{{commit}}"
    result = subprocess.run(["git", "rev-parse", "--verify", ref], check=True,
                            stdout=subprocess.PIPE, text=True)
    return commit_sha(result.stdout.strip()), tag


def plan():
    sha, tag = release_target()
    subprocess.run(["git", "merge-base", "--is-ancestor", sha, "origin/main"], check=True)
    packages = release_changes(sha)
    if packages:
        # Recovery selects one package only after checking the entire original proposal.
        merged_proposal(sha, packages)
    if tag:
        packages = [p for p in packages if p["tag"] == tag]
        if not packages:
            raise ValueError("The requested version was not released in this commit")
    output("sha", sha)
    output("packages", json.dumps(packages, separators=(",", ":")))
    print(f"Validated {sha}. Packages to publish: {packages}")


def verify_checkout(sha):
    checkout = subprocess.run(["git", "rev-parse", "HEAD"], check=True, text=True, stdout=subprocess.PIPE)
    if checkout.stdout.strip() != sha:
        raise ValueError("Incorrect checkout")


def check_live_configuration():
    # The draft action loads both files from main, even on a retried run.
    for path in ("release-please-config.json", MANIFEST):
        result = subprocess.run(["gh", "api", f"repos/{REPO}/contents/{path}?ref=main",
                                 "-H", "Accept: application/vnd.github.raw+json"],
                                check=True, stdout=subprocess.PIPE)
        if result.stdout != Path(path).read_bytes():
            raise ValueError("Release configuration on main differs from the tested commit")


def check_drafts():
    # Release Please scans pending merged PRs on live main, even when called for one push.
    sha, tag = release_target()
    verify_checkout(sha)
    if tag or sha != os.environ["RELEASE_SHA"]:
        raise ValueError("Draft creation requires the tested push commit")
    packages = release_changes(sha)
    if not packages or packages != json.loads(os.environ["PLANNED_PACKAGES"]):
        raise ValueError("Draft packages disagree with the tested plan")
    number = merged_proposal(sha, packages)
    check_pending_releases(number, packages, sha)


def check_pending_releases(number, packages, sha):
    endpoint = f"repos/{REPO}/pulls?state=closed&base=main&sort=updated&direction=desc&per_page=100"
    pending = subprocess.run([
        "gh", "api", "--paginate", endpoint, "--jq",
        '.[] | select(.merged_at and any(.labels[]; .name == "autorelease: pending")) | .number'
    ], check=True, text=True, stdout=subprocess.PIPE)
    if set(pending.stdout.split()) - {str(number)}:
        raise ValueError("Another merged release PR is still pending")
    check_live_configuration()
    # A completed run can already have cleared this PR's label.
    if not pending.stdout.strip():
        for package in packages:
            verify_tag(package["tag"], sha)
            subprocess.run(["gh", "release", "view", package["tag"], "--repo", REPO,
                            "--json", "tagName"], check=True)


def files(archive):
    payload = {}
    seen = set()
    with zipfile.ZipFile(archive) as z:
        for entry in z.infolist():
            name = entry.filename.rstrip("/")
            if (re.search(r"[\\:]|(?:^|/)\.{0,2}(?:/|$)", name) or name.casefold() in seen
                    or stat.S_ISLNK(entry.external_attr >> 16)):
                raise ValueError(f"Unsafe or duplicate archive path: {name}")
            seen.add(name.casefold())
            if not entry.is_dir():
                payload[name] = z.read(entry)
    return payload


def package_info(name, version):
    if not isinstance(version, str) or not re.fullmatch(VERSION, version):
        raise ValueError("Expected a stable X.Y.Z version")
    for product, prefix, log in PACKAGES.values():
        if name == product:
            return dict(name=product, version=version, tag=prefix + version, log=log)
    raise ValueError("Unexpected package name")


def gallery_download(name, version):
    # A download request for a missing version can redirect to the latest older
    # package. Only the exact Gallery metadata key can establish absence.
    package_info(name, version)
    metadata = f"https://www.powershellgallery.com/api/v2/Packages(Id='{name}',Version='{version}')"
    package = f"https://cdn.powershellgallery.com/packages/{name.lower()}.{version}.nupkg"
    for url in (metadata, package):
        # Use the runner's proxy and CA settings. Ignore curlrc and never follow redirects.
        response = subprocess.run(["curl", "--disable", "--proto", "=https", "--silent",
                                   "--show-error", "--max-time", "45", "--write-out",
                                   r"\n%{http_code}", "--url", url], check=True, stdout=subprocess.PIPE)
        data, separator, status = response.stdout.rpartition(b"\n")
        if not separator:
            raise RuntimeError("Missing Gallery response status")
        if url == metadata and status == b"404":
            return None
        if status != b"200":
            source = "Gallery" if url == metadata else "Gallery CDN"
            raise RuntimeError(f"{source} returned HTTP {status.decode('ascii')}")
    return data


def gallery_matches(package, expected):
    data = gallery_download(package["name"], package["version"])
    if data is None:
        return False
    published = files(io.BytesIO(data))
    # Only the NuGet envelope may differ from the staged files.
    for name in ("_rels/.rels", "[Content_Types].xml", package["name"] + ".nuspec",
                 "package/services/metadata/core-properties/nuget.psmdcp"):
        published.pop(name, None)
    if published != expected:
        raise ValueError("Gallery payload mismatch. Stop and investigate.")
    return True


def verify_tag(tag, sha):
    endpoint = f"repos/{REPO}/git/ref/tags/{tag}"
    result = subprocess.run(["gh", "api", endpoint], check=True, stdout=subprocess.PIPE)
    ref = json.loads(result.stdout)["object"]
    if ref["type"] != "commit" or ref["sha"] != sha:
        raise ValueError("Release tag does not point directly to the reviewed merge")


def reconcile_asset(tag, asset, expected, allow_upload):
    result = subprocess.run(["gh", "release", "view", tag, "--repo", REPO, "--json", "isDraft,assets"],
                            check=True, stdout=subprocess.PIPE)
    release = json.loads(result.stdout)
    draft = release["isDraft"]
    attachments = [entry["name"] for entry in release["assets"]]
    if attachments not in ([], [asset.name]):
        raise ValueError("Unexpected release assets")
    if attachments:
        # Compare the files, since timestamps may change on a recovery build.
        previous = subprocess.run(["gh", "release", "download", tag, "--repo", REPO,
                                   "-p", asset.name, "-O", "-"], check=True, stdout=subprocess.PIPE)
        data = previous.stdout
        actual = files(io.BytesIO(data)) if asset.suffix == ".zip" else {asset.name: data}
        if actual != expected:
            raise ValueError("An existing release asset differs from this build")
    elif draft and allow_upload:
        subprocess.run(["gh", "release", "upload", tag, "--repo", REPO, str(asset)], check=True)
    else:
        raise ValueError("Missing release asset")
    return draft


def wait_for_gallery(package, expected):
    for delay in (0, 5, 10, 20, 30, 60, 90):
        time.sleep(delay)
        if gallery_matches(package, expected):
            return
    raise RuntimeError("Gallery has not confirmed publication. Retry failed jobs later.")


def tested_asset(package):
    if package["name"] == "Update-AllTheThings":
        asset = Path("Scripts/Update-AllTheThings.ps1")
        expected = {asset.name: asset.read_bytes()}
    else:
        asset = Path(f"dist/PSPreworkout-{package['version']}.zip")
        expected = files(asset)
    if not any(expected.values()):
        raise ValueError("Empty asset")
    return asset, expected


def finish_release(package, sha, draft):
    name, tag, version = (package[k] for k in ("name", "tag", "version"))
    if draft:
        body = notes(Path(package["log"]).read_text(), version)
        latest = "--latest=true" if name == "PSPreworkout" else "--latest=false"
        subprocess.run(["gh", "release", "edit", tag, "--repo", REPO, "--draft=false",
                        latest, "--notes-file", "-"], input=body, text=True, check=True)
    with open(os.environ["GITHUB_STEP_SUMMARY"], "a") as stream:
        url = f"https://github.com/{REPO}/releases/tag/{tag}"
        print(f"[{tag}]({url}) · [Gallery](https://www.powershellgallery.com/packages/"
              f"{name}/{version}) · `{sha}`", file=stream)


def prepare_gallery(package, expected, draft):
    confirmed = gallery_matches(package, expected)
    if not draft and not confirmed:
        raise ValueError("Public release is missing its Gallery package")
    output("upload", "false" if confirmed else "true")


def deliver(mode, package):
    verify_repository()
    if mode not in ("prepare", "finish") or package != package_info(package["name"], package["version"]):
        raise ValueError("Inconsistent release inputs")
    sha = commit_sha(os.environ["RELEASE_SHA"])
    verify_checkout(sha)
    if mode == "prepare" and package["name"] == "PSPreworkout" and os.path.lexists("dist/PSPreworkout"):
        raise ValueError("Module extraction directory already exists")
    asset, expected = tested_asset(package)
    if mode == "finish":
        wait_for_gallery(package, expected)
    # Re-read both tag and asset after the indexing wait, immediately before finalization.
    verify_tag(package["tag"], sha)
    draft = reconcile_asset(package["tag"], asset, expected, allow_upload=mode == "prepare")
    if mode == "prepare":
        prepare_gallery(package, expected, draft)
    else:
        finish_release(package, sha, draft)


if __name__ == "__main__":
    if sys.argv[1] == "check-pr":
        event = json.loads(Path(os.environ["GITHUB_EVENT_PATH"]).read_text())
        check_pr(event["pull_request"], release_changes("HEAD"))
    elif sys.argv[1] == "check-drafts":
        check_drafts()
    elif sys.argv[1] == "plan":
        plan()
    elif sys.argv[1] in ("prepare", "finish"):
        deliver(sys.argv[1], json.loads(os.environ["PACKAGE"], object_pairs_hook=unique_fields))
    else:
        raise ValueError("Unknown release step")
