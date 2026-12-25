---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Update-AllTheThings
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Update-AllTheThings
---

# Update-AllTheThings

## SYNOPSIS

Update selected PowerShell resources, packages and command-line tools.

## SYNTAX

### __AllParameterSets

```
Update-AllTheThings [[-Only] <string[]>] [-SkipModules] [-SkipScripts] [-SkipHelp] [-SkipWinGet]
 [-IncludeChocolatey] [-AcceptPrompts] [-NonInteractive] [-PassThru] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `uatt`

## DESCRIPTION

**Check your installed command before scheduling updates.**
Run `(Get-Command Update-AllTheThings).Parameters.Keys` in the session that will run the job.
The safeguards on this page apply to commands with `Only`, `NonInteractive` and `PassThru`.
Earlier releases, including script 0.6.1, can run WinGet on Windows Server with
`-Confirm:$false` and can change Gallery trust or global Chocolatey settings.

Run `Update-AllTheThings -WhatIf` first to see which targets apply.
By default the command checks stable PowerShell modules, scripts and help, the platform tools
listed below, GitHub CLI extensions and GitHub Copilot CLI. Chocolatey is opt-in.

Use `-Only` to limit a run. For example, `-Only Help` leaves every other target alone.
The four skip switches exclude just their named targets. They still allow Linux and macOS tools
and both optional CLIs to run.

| Target | Operation | Unattended behavior |
| --- | --- | --- |
| Modules | Update installed PowerShellGet modules, skipping prereleases | Use a separate session without a prompting host |
| Scripts | Update installed PowerShellGet scripts | Use a separate session without a prompting host |
| Help | Update PowerShell help | Use a separate session without a prompting host |
| WinGet | Upgrade user-scoped Windows packages | On Server, require `-AcceptPrompts` |
| Apt, Dnf | Refresh the apt index and upgrade packages, or run dnf update | Require `-AcceptPrompts` and root or non-prompting sudo |
| MacOS | List available macOS system updates | List only |
| Homebrew | Update Homebrew and upgrade packages | Skip because the tool can prompt |
| GitHubCLI | Upgrade GitHub CLI extensions | Disable GitHub CLI and Git terminal prompts |
| Copilot | Update GitHub Copilot CLI | Skip because the tool can prompt |
| Chocolatey | Upgrade Chocolatey and all its packages | Require explicit selection and elevation |

WinGet accepts source and package agreements. Chocolatey accepts licenses for each upgrade.
These flags apply whenever those updates run, independently of `-AcceptPrompts`.

## EXAMPLES

### EXAMPLE 1

```powershell
Update-AllTheThings -WhatIf
```

Preview the default targets without running updates or changing persistent settings.

### EXAMPLE 2

```powershell
Update-AllTheThings -Only Modules, Scripts, Help -Confirm
```

Review PowerShell updates interactively without invoking package managers or optional tools.

### EXAMPLE 3

```powershell
Update-AllTheThings -Only Apt, Dnf -NonInteractive -AcceptPrompts -PassThru
```

Approve Linux upgrades for a scheduled job. Run as root or configure non-interactive sudo first.

### EXAMPLE 4

```powershell
Update-AllTheThings -Only WinGet, GitHubCLI -NonInteractive -PassThru
```

Update Windows client packages and GitHub CLI extensions. Without AcceptPrompts, Windows Server skips WinGet.

## PARAMETERS

### -AcceptPrompts

Pass `-y` to apt upgrade and dnf update, and approve WinGet on Windows Server.
This does not grant elevation or suppress PowerShell confirmation. Without this switch,
an unattended run skips these operations when they require consent.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Confirm

Ask for confirmation before each operation, including each eligible PowerShell module.
On Windows Server, `-Confirm` or a Low or Medium `$ConfirmPreference` uses the standard
PowerShell confirmation. It identifies the server and may default to Yes.
Otherwise, the dedicated Server prompt defaults to No unless consent was already given.
Explicit `-Confirm:$false` skips WinGet on Windows Server unless
`-AcceptPrompts` is also present. An unidentified Windows product type always skips WinGet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- cf
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -IncludeChocolatey

Include Chocolatey package updates. The legacy alias `-SkipChoco` **enables** Chocolatey.
Omit both switches to leave Chocolatey alone in a default run.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases:
- SkipChoco
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -NonInteractive

Run without asking for input. Suppress the banner, progress, native standard output and summary.
Warnings and errors remain visible. Do not combine with `-Confirm`.
Use `-AcceptPrompts` separately to authorize Linux upgrades and Windows Server WinGet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Only

Select one or more targets from the table above. Each runs once in the listed order.
Selecting Chocolatey opts in. Do not combine this parameter with skip switches or `-IncludeChocolatey`.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues:
- Modules
- Scripts
- Help
- WinGet
- Apt
- Dnf
- MacOS
- Homebrew
- GitHubCLI
- Copilot
- Chocolatey
HelpMessage: ''
```

### -PassThru

Write a result object for each selected target, including targets skipped after a failure.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SkipHelp

Skip the step that updates PowerShell help.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SkipModules

Skip the step that updates PowerShell modules.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SkipScripts

Skip the step that updates PowerShell scripts.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SkipWinGet

Skip the step that updates WinGet packages.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -WhatIf

Preview selected targets without running updates, prompting or enumerating installed modules.
Preview does not check the Windows product type, so a subsequent run may skip WinGet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- wi
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

None.

## OUTPUTS

The default success stream is empty. With `-PassThru`, each object has `Target`, `Status` and `Message`.
`Completed` means the command succeeded, including when no update was available.
`Skipped` gives a reason. `WhatIf` indicates a preview. `Failed` describes an error.

Native failures and unattended PowerShell failures stop the run with a terminating error.
To retain partial results, process them as they arrive in the pipeline.
Interactive PowerShell failures issue warnings and allow independent updates to continue
unless `-ErrorAction Stop`, `-WarningAction Stop` or an inherited stopping preference applies.

## NOTES

For the standalone script, dot-source the file and then call the function.
Executing the file by itself only defines functions in script scope.

```powershell
. ./Update-AllTheThings.ps1
Update-AllTheThings -Only Help -WhatIf
```

**Migration.** The updater leaves Gallery trust and global Chocolatey settings unchanged.
Before scheduling a job, install any required providers and review repository trust and licenses
under the account that will run it. Previously changed settings are left in place.
Use `-AcceptPrompts` for approved WinGet upgrades on Windows Server that previously used only `-Confirm:$false`.

Use a non-interactive PowerShell host for scheduled jobs as well as the function switch.
Unattended PowerShell updates cannot answer provider or license prompts and may fail.
For apt, sudo must permit setting `DEBIAN_FRONTEND=noninteractive`. Native tools receive closed
standard input. Third-party installers can still display their own UI, so select known unattended
packages and configure a job timeout.

Author: Sam Erde
Version: 1.0.0

## RELATED LINKS

- [Upgrading to PSPreworkout 3.0](upgrade-to-3.md)
- [Get-ModulesWithUpdate](Get-ModulesWithUpdate.md)
- [Standalone script](https://github.com/SamErde/PSPreworkout/tree/main/Scripts)
