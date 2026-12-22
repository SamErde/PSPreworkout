# PSPreworkout

Last reviewed 2026-12-22.

## Your role

Help maintain the PSPreworkout PowerShell module and the standalone
Update-AllTheThings script. Follow the [contributor guide](.github/CONTRIBUTING.md)
when changing public commands, examples or shared script sources.

## Tools and checks

From the repository root, use PowerShell 7 and InvokeBuild to run the
PSScriptAnalyzer checks before submitting a change.

```powershell
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
Invoke-Build -Task Analyze -File ./src/PSPreworkout.build.ps1
```

## Boundaries

Do not post vulnerability details in public issues. Follow the
[security policy](.github/SECURITY.md) for private reporting.
Leave version bumps and tags to the [release workflow](.github/RELEASING.md).

## Agent skills

- Track work in GitHub Issues for `SamErde/PSPreworkout`. See the
  [issue tracker guide](docs/agents/issue-tracker.md).
- Use the [five default triage labels](docs/agents/triage-labels.md).
- Follow the [single-context layout](docs/agents/domain.md) for domain docs.
