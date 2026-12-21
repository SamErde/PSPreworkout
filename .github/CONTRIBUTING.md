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
Pull request builds do not commit changes. Maintainers can manually run
**Validate Module Manifest** in GitHub Actions to check the selected branch
and commit just the manifest if needed.

## Contributing via Pull Requests

Please do not submit changes directly to the main branch. Create a fork of the project and use the
`prerelease` branch as your target when submitting a pull request. If you have questions about how to
do that, I would be more than happy to walk you through the steps over in the
[discussions](https://github.com/SamErde/PSPreworkout/discussions)!

## Code of Conduct

This project has a [Code of Conduct](CODE_OF_CONDUCT.md).

## Licensing

See the [LICENSE](LICENSE) file for our project's licensing.
