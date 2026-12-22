# Release PSPreworkout and Update-AllTheThings

**Merging the migration only enables proposals.** For a separately approved
release, verify the rollout checks below and squash-merge the green
`chore: release main` PR. Leave the
title, structured PR body, automation branch and `autorelease: pending` label intact.
Edit the versioned changelog sections for any final wording changes. Review them
again after new changes land on main, since Release Please may regenerate the PR.

## What gets proposed

The two versions in [the manifest](../.release-please-manifest.json) are independent.
Release Please reads squash commits under `src/PSPreworkout/` and `Scripts/`.
A shared change must include the regenerated script in that same squash.
Keep unrelated version bumps in separate development PRs.

| Title prefix | Module | Script before 1.0 |
| --- | --- | --- |
| `fix:`, `perf:` | Patch | Patch |
| `feat:` | Minor | Minor |
| Breaking marker such as `feat!:` | Major | Minor |
| Routine `docs:`, `ci:`, `chore:`, `style:`, `build:`, `test:`, `refactor:` | None | None |

Use `fix:` for security corrections. Treat 1.0 for the script as an intentional
promotion. The bot synchronizes the module manifest, script help version, script
metadata and generated script. Fork authors can run
`pwsh -File .github/release/Sync-Versions.ps1` locally.

## Publication

1. A merge to main without a version change asks Release Please to update
   the combined release PR if there are releasable changes.
2. When the App's release PR merges, the workflow compares versions with the
   first parent and verifies the App, commit, changelogs and all version
   summaries in the merged PR. Recovery checks the full proposal before
   selecting one tag.
   The shared build runs unit, integration and compatibility tests.
3. Before draft creation the workflow rechecks the tested commit, complete
   proposal, pending merged PRs and live configuration. Keep the release
   metadata and configuration unchanged throughout the run. Release Please reads live state after this
   check and creates lightweight tags and draft releases. Tags are visible
   before publication. Each package has its own publishing job.
4. GitHub gets the tested module ZIP or script. The Gallery gets the module
   extracted from that ZIP or the same PS1. The job downloads the exact Gallery
   version, verifies the payload and makes that draft public. Only the module
   can become Latest.

## Recovery

- Stop on a moved tag or conflicting payload. Investigate before continuing.
  Correct published code in a new patch release. Never move a published tag.
- Stop before retrying an older module draft if a newer module is public.
  Completing a module draft marks it Latest. Check the release order first.
- For a safe retry, use **Actions → Release → failed run → Re-run failed jobs**. This
  preserves successful builds. An upload may have succeeded before the Gallery
  indexed it. Allow indexing to finish before retrying.
- If a run expired, use **Actions → Release → Run workflow** on `main`. Enter
  one existing tag such as `v2.2.1` or `script-v0.6.1`. This rebuilds the
  verified release commit and reconciles that package only. Existing assets and
  packages must match, including every payload file. Only a 404 for the exact
  Gallery metadata key permits upload. Stop on network errors, unexpected
  redirects or a missing CDN object. The runner uses `curl` over HTTPS
  for metadata and downloads, with automatic redirects disabled.
- If tag or draft creation failed, retry the original release run first.
  Manual recovery expects both the tag and the GitHub Release to exist.
- To roll back the migration, leave the proposal unmerged and review a
  corrective PR. Check the old tag and release triggers before restoring
  any previous workflow. Preserve existing releases, tags and packages.

## Repository settings and first rollout

- The private App needs contents and pull requests write access for this
  repository, plus issues read access for preflight. Proposal and draft
  tokens request only contents and pull requests write access. The latter
  covers PR comments and labels. Manual planning requests pull requests
  read access only. Store its Client ID in `RELEASE_APP_CLIENT_ID`
  and PEM in `RELEASE_APP_PRIVATE_KEY`. Keep `POWERSHELLGALLERY_KEY` in the
  `psgallery` environment. Allow deployments from main. Required environment
  reviewers, if configured, will still be asked to approve.
- Enable squash only and select PR title as the default commit message. Require
  the title and generated files check, the build and the compatibility checks
  on the latest revision, including App-authored PRs. Confirm the App can
  create both tag families while tag updates and deletions remain restricted.
  Preflight checks reads only. Separately verify environment approvals and
  the presence of the Gallery key before the first release.
- On the migration PR, check the preflight summary against the starting
  versions 2.2.0 and 0.6.0. The first merge adds the baseline and can only
  propose releases. Inspect the actual bot PR before merging it.
- The historical module tag is outside main's ancestry. The temporary
  `last-release-sha` in [the config](../release-please-config.json) limits the
  initial scan to changes after the script release. Preserve historical tags.
  Review older emoji-first fixes in #306, #308, #310, #312 and #314 and the
  changes in #317 and #319 when editing the first notes. Remove the temporary
  cutoff once both products have releases on main.

## Local checks

Run from a clean, disposable checkout with Python 3.11+, PowerShell 7 and the build
dependencies installed. Check synchronized files first. The build uses legacy
platyPS 0.12.0 to stage Markdown for external XML help and removes that staging
directory before packaging. It leaves the site pages in `docs/` intact.

```powershell
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
./.github/release/Sync-Versions.ps1 -WhatIf
./.github/release/Sync-Versions.ps1
git diff --exit-code -- src/PSPreworkout Scripts docs/Update-AllTheThings.md
python3 -B -m unittest discover -s .github/release
Invoke-Build -File ./src/PSPreworkout.build.ps1
pwsh -NoProfile -File .github/release/Test-Archive.ps1
git diff --exit-code -- src/PSPreworkout Scripts
```
