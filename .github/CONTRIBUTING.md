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

## Contributing via pull requests

Open a PR against `main`. Its title becomes the squash commit. Use a Conventional Commit title
such as `fix(cmdlet): handle missing repositories` or `feat: ✨ add an updater`. Place a breaking
marker immediately before the colon, as in `feat!:`. Describe the migration in the PR.
Use `fix` for user-facing security fixes and `ci` for workflow changes.

When adding commands, run `Invoke-Build -Task UpdateManifest -File ./src/PSPreworkout.build.ps1`
and commit the updated function and alias exports. CI checks the committed manifest.

Run `pwsh -File .github/release/Sync-Versions.ps1` after editing shared script sources.
Commit generated changes in the same PR. Eligible branches in this repository receive an
automatic correction. Contributors working from forks should run the command locally.

Leave version bumps and tags to the [release workflow](RELEASING.md).

## Code of Conduct

This project has a [Code of Conduct](CODE_OF_CONDUCT.md).

## Licensing

See the [LICENSE](../LICENSE) file for our project's licensing.
