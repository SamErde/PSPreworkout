# Update-AllTheThings

[View the development script](Update-AllTheThings.ps1) or install the published version from the
[PowerShell Gallery](https://www.powershellgallery.com/packages/Update-AllTheThings).

## Run the standalone updater

Executing the file alone defines functions in script scope and performs no updates.
From the repository root, dot-source the file in a fresh PowerShell session and preview
one target. The leading dot and space load the functions into the current scope.

```powershell
. ./Scripts/Update-AllTheThings.ps1
Get-Help Update-AllTheThings -Examples
Update-AllTheThings -Only Help -WhatIf -PassThru
```

For a Gallery download, substitute the path to the saved script. Check that
`(Get-Command Update-AllTheThings).Parameters.Keys` includes `Only`, `NonInteractive`
and `PassThru` before using the new options. The standalone script has its own release
number. Review the [migration guide](../docs/upgrade-to-3.md) and
[target and consent rules](../docs/Update-AllTheThings.md) before scheduling a run.

## Regenerate the script

Change the module sources or the script metadata template, then run the following from the repository root.

```powershell
pwsh -File .github/release/Sync-Versions.ps1
```

Commit the generated script alongside its sources. Run `./Scripts/Update-AllTheThings_Build.ps1 -ListSourcePaths`
to see the ordered inputs. The builder supports local test versions and never publishes.

See [release instructions](../.github/RELEASING.md) and the [script changelog](CHANGELOG.md).
