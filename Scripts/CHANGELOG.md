# Update-AllTheThings changelog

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
