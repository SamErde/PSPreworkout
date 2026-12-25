# Contributing

Thanks for your interest in contributing to the **PSPreworkout** module!

Whether it's a bug report, new feature, correction, or additional documentation, your feedback and
contributions are appreciated.

Please read through this document before submitting any issues or pull requests to ensure all the
necessary information is provided to effectively respond to your bug report or contribution.

Please note there is a code of conduct, please follow it in all your interactions with the project.

## Code Style and Standards Conventions

This repository follows best practices and style guidelines that are commonly accepted by the core
PowerShell project and by the community at large. We follow the "One True Brace Style" (OTBS) and
other practices that are spelled out in detail in
[The PowerShell Best Practices and Style Guide](https://github.com/PoshCode/PowerShellPracticeAndStyle).
You may also refer to the PowerShell team's
[guide to contributing](https://learn.microsoft.com/en-us/powershell/scripting/community/contributing/overview).

Additional details are described well in this project's
[PowerShell instructions](instructions/powershell.instructions.md) file.

## Telemetry during development

Build tasks, compatibility tests, VS Code tasks, and PowerShell CI workflows set
`PSPREWORKOUT_DISABLE_TELEMETRY=1` for their process and child processes. Each Pester
test file also opts out before importing or invoking module commands, so direct
`Invoke-Pester` runs do not contribute to usage analytics.

Telemetry unit tests temporarily clear the opt-out only with `Invoke-RestMethod`
mocked, then restore the inherited setting after every test. New test files should
set `$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'` in `BeforeAll` before importing the
module. For other manual development sessions, set this variable before invoking
PSPreworkout commands.

## Checking PowerShell automation

From the repository root, run the same analysis as the default build with
`Invoke-Build -Task Analyze -File ./src/PSPreworkout.build.ps1`. In addition to
the module and tests, this checks top-level `.ps1` files in `src` and scripts
under `Scripts`, `.github/release` and `.github/cicd-scripts`. The check skips
generated files in `Archive` and `Artifacts` directories. Keep experimental
scripts in `src/Draft` separate from maintained automation.

## Updating command help

Keep the PlatyPS 2024-05-01 command pages in `docs/` under review alongside the
public functions. The module build creates XML help from the functions' comment-based
help in a separate staging directory. Update both sources when behavior changes.
Check the [command index](../docs/PSPreworkout.md) when adding or renaming a command
or changing its synopsis. The navigation generator only updates the menu in `mkdocs.yml`.

Check the [README](../README.md), [site home page](../docs/index.md) and
[upgrade guide](../docs/upgrade-to-3.md) when changing installation or migration steps.
For updater changes, also check the [standalone instructions](../Scripts/README.md).

For a new command, use `New-MarkdownCommandHelp` from Microsoft.PowerShell.PlatyPS
in a temporary folder. Review the syntax, aliases, types, descriptions and links
before copying the page. Keep the required headings, including an empty
`## RELATED LINKS` when there are no links. Do not replace curated pages with a
raw export. Release automation maintains the script version in `Update-AllTheThings.md`.

Start each comment-based `.EXAMPLE` with the complete command, then use a blank
line before the explanation. The following commands refresh just the examples and
check the rendered pages from the repository root with PowerShell 7 and Python 3.12.

```powershell
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
./src/Sync-CommandExamples.ps1 -Update
python -m pip install --require-hashes -r docs/requirements.txt
zensical build
./src/Sync-CommandExamples.ps1 -SitePath site
```

To check the XML help locally with platyPS 0.12.0 and InvokeBuild installed, run
`Invoke-Build -Task HelpLocal -File ./src/PSPreworkout.build.ps1`. This cleans the build
output first. Leave generated files under `site/` and `src/Artifacts/` out of the PR.

## Updating module exports

Put each public function in its own file under `src/PSPreworkout/Public`.
Subfolders are supported. This example shows the exports for
`Get-MyNewFunction.ps1`. Include comment-based help with a synopsis, description
and examples in your real function.

```powershell
function Get-MyNewFunction {
    [CmdletBinding()]
    [Alias('gmf', 'Get-MyFunc')]
    param()
}
```

The development loader exports public file basenames. Each file must declare
one matching top-level function. Declare command aliases on that function.
Parameter aliases and nested or private helpers stay out of the manifest.

The check reads declarations without running your code. Conflicting names,
conditional definitions and direct alias commands fail validation. Avoid
changing exports at runtime. The check cannot resolve indirect calls or
computed paths.

After adding, renaming or removing a function or command alias, run these
commands from the repository root. The first script reports any differences.
The Invoke-Build task applies the changes.

```powershell
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
./src/Sync-ManifestExport.ps1 -ManifestPath ./src/PSPreworkout/PSPreworkout.psd1
Invoke-Build -Task UpdateManifest -File ./src/PSPreworkout.build.ps1
```

Review the diff and commit `PSPreworkout.psd1` with your source changes. In the
example, `Get-MyNewFunction` belongs in `FunctionsToExport`. The aliases `gmf`
and `Get-MyFunc` belong in `AliasesToExport`.

The default build and standalone `Build` task also update the local manifest.
Pull request builds fail if exports need repair. Maintainers can manually run
**Validate Module Manifest** in GitHub Actions to check the selected branch
and commit just the manifest on a writable topic branch.

After changing exported functions, run the [navigation generator](../docs/MKDOCS-NAVIGATION-AUTOMATION.md)
from the repository root after updating the manifest.

```powershell
pwsh -NoProfile -File .github/cicd-scripts/Update-MkDocsNavigation.ps1
git diff -- mkdocs.yml
```

Include the updated command pages and any navigation changes in the same PR.
The required build checks the menu on the PR merge candidate.

## Contributing via pull requests

Open a PR against `main`. Its title becomes the squash commit and supplies the subject for generated
release notes. Use a Conventional Commit title in the form `type(scope): describe the change`.
Use the exact PowerShell function or script name as the scope when one command is the focus, such as
`fix(Get-ModulesWithUpdate): handle missing repositories`. When several commands share a change, use
a specific feature scope and name the affected commands in the subject. For changes outside PowerShell
commands, use the affected component as the scope, such as `ci(release): validate the module archive`.
Place a breaking marker immediately before the colon, as in `feat(Update-AllTheThings)!: require explicit update consent`.
Describe the migration in the PR. Use `fix` for user-facing security fixes and `ci` for workflow changes.

Run `pwsh -File .github/release/Sync-Versions.ps1` after editing shared script sources.
Use `-WhatIf` to preview the update. Restore any deleted generated files first.
Commit generated changes in the same PR. For a same-repository contribution,
automation can correct the standalone script if the branch has not moved.
Run the command locally for forks and changes to other synchronized files.

Leave version bumps and tags to the [release workflow](RELEASING.md).

## Code of Conduct

This project has a [Code of Conduct](CODE_OF_CONDUCT.md).

## Licensing

See the [LICENSE](../LICENSE) file for our project's licensing.
