---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Initialize-PSEnvironmentConfiguration
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Initialize-PSEnvironmentConfiguration
---

# Initialize-PSEnvironmentConfiguration

## SYNOPSIS

Configure Git, install tools and customize your PowerShell session.

## SYNTAX

### __AllParameterSets

```
Initialize-PSEnvironmentConfiguration [-Name] <string> [-Email] <string> [[-Font] <string>]
 [[-Packages] <string[]>] [[-Modules] <string[]>] [-SkipPackages] [-SkipModules]
 [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `Init-PSEnvConfig`

## DESCRIPTION

Preview the changes with -WhatIf. This command sets your global Git identity, configures
PSReadLine and console encoding, and installs modules and WinGet packages by default.
Unless you specify -SkipModules, setup trusts PSGallery and installs Pester with -SkipPublisherCheck.
On Windows, setup sets Windows Terminal as the default terminal only if its packaged `wt.exe` is present.
If a write fails, setup attempts to restore the previous terminal preferences.

## EXAMPLES

### EXAMPLE 1

```powershell
Initialize-PSEnvironmentConfiguration -Name 'Sam Erde' -Email 'sam@example.local' -Font 'FiraCode Nerd Font' -WhatIf
```

Preview setup, including the global Git identity and Windows Console Host font changes.

### EXAMPLE 2

```powershell
Initialize-PSEnvironmentConfiguration -Name 'Sam Erde' -Email 'sam@example.local' -SkipModules -SkipPackages -WhatIf
```

Preview Git and session setup without changing Gallery trust or installing modules or packages.

## PARAMETERS

### -Email

The global Git email address to use for commits.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Font

The font family for the current user's Windows Console Host default and existing application
settings. This leaves Windows Terminal profiles unchanged. If a font update fails, earlier
changes remain in place and initialization continues with a warning.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 2
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Modules

Modules to install for the current user and import. This list replaces the defaults.

```yaml
Type: System.String[]
DefaultValue: "@('CompletionPredictor', 'Microsoft.PowerShell.ConsoleGuiTools', 'Microsoft.PowerShell.PSResourceGet', 'posh-git', 'PowerShellForGitHub', 'Terminal-Icons', 'PSReadLine', 'PowerShellGet')"
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 4
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Name

The global Git user name to use for commits.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Packages

WinGet package IDs to install for the current user. This list replaces the defaults.
Setup requests silent installation and accepts package and source agreements.

```yaml
Type: System.String[]
DefaultValue: "@('Microsoft.WindowsTerminal', 'git.git', 'JanDeDobbeleer.OhMyPosh')"
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 3
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -SkipModules

Skip installation and import of the default or custom module list. Leave PSGallery trust
unchanged and skip Pester installation. On Linux and macOS, also skip installation and
configuration of Microsoft.PowerShell.UnixTabCompletion. Git, PSReadLine and terminal
settings still apply. To skip WinGet packages too, add -SkipPackages.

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

### -SkipPackages

Skip the WinGet package list. Use this on Linux and macOS. On Windows, setup still checks
for an existing Windows Terminal installation.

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

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

None.

## OUTPUTS

Output depends on the installers and tools that run.

## NOTES

Git must already be on PATH to set your identity. Setup runs Git configuration before installing packages.
Use -Confirm to review individual changes.

## RELATED LINKS
