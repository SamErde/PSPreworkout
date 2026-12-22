# Command navigation in Zensical

When you add, rename or remove an exported function, update its help page
and the site menu in the same pull request. Zensical reads the menu from
`mkdocs.yml`. A page can build successfully even when the menu omits it.

## Update the menu

Start in the repository root on your topic branch with PowerShell 7.
After editing the public functions, refresh the manifest and then the menu.

```powershell
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
Invoke-Build -Task UpdateManifest -File ./src/PSPreworkout.build.ps1
pwsh -NoProfile -File .github/cicd-scripts/Update-MkDocsNavigation.ps1
git diff -- src/PSPreworkout/PSPreworkout.psd1 mkdocs.yml
```

Review the diff and include the changed files in your PR. Check that each
command has a matching `docs/<FunctionName>.md` page. The generator updates
the menu only. Follow the
[command help instructions](https://github.com/SamErde/PSPreworkout/blob/main/.github/CONTRIBUTING.md#updating-command-help)
to maintain the pages and their examples.

## How commands are grouped

The generator reads `FunctionsToExport` in the module manifest. Aliases in
`AliasesToExport` have no separate entries. Home comes first, followed by
the nonempty groups. Commands use the same case-insensitive ordinal order
as the manifest on every machine.

- **Customize** includes commands in the explicit `$customizeFunctions` list,
  such as `Set-ConsoleFont`.
- **Develop** includes commands in `$developFunctions`, such as
  `New-ScriptFromTemplate`.
- **Daily Functions** contains every other export, including
  `Set-EnvironmentVariable`.

To change a category, edit the lists in `Get-FunctionCategory` in
`.github/cicd-scripts/Update-MkDocsNavigation.ps1`. Update the category
tests and regenerate the menu. Keep `mkdocs.yml` as a regular file with
simple top-level keys and indented values. Use one `nav:` line with its
entries below it. Regeneration replaces this block, including any manual
edits to its entries, and writes UTF-8 with LF line endings.

## Check your changes

Run the navigation tests with the project's Pester version. For a site
check, use a Python 3.12 virtual environment and the pinned dependencies.

```powershell
Import-Module Pester -RequiredVersion 5.9.1
Invoke-Pester -Path ./src/Tests/Unit/Update-MkDocsNavigation.Tests.ps1
python -m pip install --require-hashes -r docs/requirements.txt
zensical build
./src/Sync-CommandExamples.ps1 -SitePath site
```

For pull requests targeting `main`, **Run Tests and Build** regenerates the
menu in a temporary checkout of the proposed merge. **Check command
navigation** fails if generation fails or the result differs from the
committed menu. The job has read-only access and never pushes changes.
If the diff shows stale entries, update your branch with the latest
`main`, rerun the generator and commit `mkdocs.yml` on your branch.

**Validate Zensical Docs** separately builds the site and checks rendered
command help on PRs that touch its watched paths, including the manifest,
`docs/` and `mkdocs.yml`. After merge, changes to `docs/` or `mkdocs.yml`
trigger **Deploy Zensical Docs to GitHub Pages** on `main`. The deployment
checks that the build still matches the current branch head.
