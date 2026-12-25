# Update-AllTheThings changelog

## [1.0.0](https://github.com/SamErde/PSPreworkout/compare/script-v0.6.1...script-v1.0.0) (2026-12-25)


### ⚠ BREAKING CHANGES

* **setup:** honor Initialize-PSEnvironmentConfiguration -SkipModules, correct Install-WinGet previews and protect Update-AllTheThings results ([#393](https://github.com/SamErde/PSPreworkout/issues/393))
* **Update-AllTheThings:** Unattended execution and update consent are separate. Windows Server WinGet requires explicit consent when prompts are disabled. Updates leave Gallery trust and global Chocolatey settings unchanged.

### Features

* **Update-AllTheThings:** select targets and report interactive and unattended updates ([#361](https://github.com/SamErde/PSPreworkout/issues/361)) ([56454f3](https://github.com/SamErde/PSPreworkout/commit/56454f3250f6a128408f0d9df374470471c289b7)), refs [#351](https://github.com/SamErde/PSPreworkout/issues/351)


### Bug Fixes

* **setup:** honor Initialize-PSEnvironmentConfiguration -SkipModules, correct Install-WinGet previews and protect Update-AllTheThings results ([#393](https://github.com/SamErde/PSPreworkout/issues/393)) ([4bad1fa](https://github.com/SamErde/PSPreworkout/commit/4bad1fa9956364207b278988377be4a08109bd1f))
* **Test-IsElevated:** check effective shell privileges and preserve native exit status in Update-AllTheThings ([#365](https://github.com/SamErde/PSPreworkout/issues/365)) ([1540e84](https://github.com/SamErde/PSPreworkout/commit/1540e84d383f1e21b3fb0ec8d0d348f0524da5b4))

## [0.6.1](https://github.com/SamErde/PSPreworkout/compare/script-v0.6.0...script-v0.6.1) (2026-12-21)

### Changed

- `Update-AllTheThings` uses the same command runner for WinGet, GitHub CLI extensions and GitHub Copilot CLI.
  [#317](https://github.com/SamErde/PSPreworkout/pull/317)
- The script builder keeps the version in the metadata, help and startup banner in sync when you rebuild the script.
  [#314](https://github.com/SamErde/PSPreworkout/pull/314)
- `Update-AllTheThings_Build.ps1` no longer accepts `-Publish`. The release workflow now uses the same tested script
  for GitHub and the PowerShell Gallery. [#318](https://github.com/SamErde/PSPreworkout/pull/318)

## [0.6.0](https://github.com/SamErde/PSPreworkout/tree/script-v0.6.0)

Standalone script baseline for automated releases.
