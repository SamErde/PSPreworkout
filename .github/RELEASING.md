# Release PSPreworkout and Update-AllTheThings

**To ship, review and squash-merge the green `chore: release main` PR.** Leave the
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
promotion. The bot synchronizes the manifest, help, script metadata and generated
script. Fork authors can run `pwsh -File .github/release/Sync-Versions.ps1` locally.

## Publication

1. A merge to main without a version change updates the combined release PR.
2. When the App's release PR merges, the workflow compares versions with the
   first parent and verifies the PR, commit, changelog and package contents.
   The shared build runs unit, integration and compatibility tests.
3. Release Please creates lightweight tags and draft releases. Tags are visible
   before publication. Each package has its own publishing job.
4. GitHub gets the tested module ZIP or script. The Gallery gets the module
   extracted from that ZIP or the same PS1. The job downloads the exact Gallery
   version, verifies the payload and makes that draft public. Only the module
   can become Latest.

## Recovery

- Start with **Actions → Release → failed run → Re-run failed jobs**. This
  preserves successful builds. An upload may have succeeded before the Gallery
  indexed it. Allow indexing to finish before retrying.
- If a run expired, use **Actions → Release → Run workflow** on `main`. Enter
  one existing tag such as `v2.2.1` or `script-v0.6.1`. This rebuilds the
  verified release commit and reconciles that package only. Existing assets and
  packages must match. A network failure is not proof of an absent package.
- If tag or draft creation failed, retry the original release run first.
  Manual recovery expects both the tag and the GitHub Release to exist.
- Stop on a moved tag or conflicting payload. Investigate before continuing.
  Correct published code in a new patch release. Never move a published tag.

## Repository settings and first rollout

- Install the private App on this repository with contents, issues and pull
  requests write permissions. Store its Client ID in `RELEASE_APP_CLIENT_ID`
  and PEM in `RELEASE_APP_PRIVATE_KEY`. Keep `POWERSHELLGALLERY_KEY` in the
  `psgallery` environment. Allow deployments from main. Required environment
  reviewers, if configured, will still be asked to approve.
- Enable squash only and select PR title as the default commit message. Require
  the title and generated files check, the build and the compatibility checks
  on the latest revision. Ensure tag creation rules allow the App.
- On the migration PR, check the preflight summary against the starting
  versions 2.2.0 and 0.6.0. The first merge adds the baseline and can only
  propose releases. Inspect the actual bot PR before merging it.
- The historical module tag is outside main's ancestry. The temporary
  `last-release-sha` in [the config](../release-please-config.json) limits the
  initial scan to changes after the script release. Preserve historical tags.
  Review older emoji-first fixes in #306, #308, #310, #312 and #314 and the
  shared refactor in #317 when editing the first notes. Remove the temporary
  cutoff once both products have releases on main.

## Local checks

Run from the repository root in PowerShell 7 with the build dependencies installed.

```powershell
./.github/release/Sync-Versions.ps1
python3 -B -m unittest discover -s .github/release
Invoke-Build -File ./src/PSPreworkout.build.ps1
pwsh -NoProfile -File .github/release/Test-Archive.ps1
git diff --exit-code -- src/PSPreworkout Scripts
```
