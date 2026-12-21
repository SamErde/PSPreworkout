# Update-AllTheThings

[View the development script](Update-AllTheThings.ps1) or install the published version from the
[PowerShell Gallery](https://www.powershellgallery.com/packages/Update-AllTheThings).

Change the module sources or the script metadata template, then run the following from the repository root.

```powershell
pwsh -File .github/release/Sync-Versions.ps1
```

Commit the generated script alongside its sources. Run `./Scripts/Update-AllTheThings_Build.ps1 -ListSourcePaths`
to see the ordered inputs. The builder supports local test versions and never publishes.

See [release instructions](../.github/RELEASING.md) and the [script changelog](CHANGELOG.md).
