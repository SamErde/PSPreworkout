---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: ''
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Get-ModulesWithUpdate
---

# Get-ModulesWithUpdate

## SYNOPSIS

Find newer versions of installed PowerShell modules in their original repositories.

## SYNTAX

### __AllParameterSets

```
Get-ModulesWithUpdate [[-Name] <List`1[string]>] [-Provider <String>] [-PassThru] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Checks the newest CurrentUser installation of each module, falling back to AllUsers only when
there is no user copy. Stable installations receive stable updates. Prereleases also qualify
for later prereleases and the stable release of the same version.

The command batches lookups for the public PowerShell Gallery. Other repositories and missing
batch results use the selected package manager. The command warns and skips a module when its
saved repository location is missing or differs from the registered source at the start of the check.
PSResourceGet also checks the recorded name. PowerShellGet resolves the repository name from current
registrations, so a renamed repository can still match the same saved location. If PowerShellGet supplies
no name, exactly one registration must match that location.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-ModulesWithUpdate -PassThru
```

Show available updates and return one object per module.

### EXAMPLE 2

```powershell
Get-ModulesWithUpdate -Name Pester, PSScriptAnalyzer -Provider PSResourceGet | Update-PSResource -WhatIf
```

Preview updates by name with PSResourceGet.

### EXAMPLE 3

```powershell
Get-ModulesWithUpdate -Name 'Az.*' -Provider PowerShellGet | Update-Module -WhatIf
```

Preview updates by name with PowerShellGet.

### EXAMPLE 4

```powershell
Get-ModulesWithUpdate -Provider PSResourceGet | ForEach-Object {
    Update-PSResource -Name $_.Name -Repository $_.Repository -Scope $_.Scope -Prerelease:$_.IsOnlinePrerelease -WhatIf
}
```

Preview each update with its selected scope, repository and release channel.

### EXAMPLE 5

```powershell
Get-ModulesWithUpdate -Provider PowerShellGet | Where-Object Scope -NE Unknown | ForEach-Object {
    Update-Module -Name $_.Name -Scope $_.Scope -AllowPrerelease:$_.IsOnlinePrerelease -WhatIf
}
```

Preview updates with explicit scope and prerelease options in PowerShellGet 2.x.

After a successful update, run Update-Help with the module name if the module supports updatable help.

## PARAMETERS

### -Name

The module name or list of module names to check for updates.
Wildcards and arrays are allowed.
All modules ('*') are checked by default.

```yaml
Type: System.Collections.Generic.List`1[System.String]
DefaultValue: "@('*')"
SupportsWildcards: true
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: false
  ValueFromPipeline: true
  ValueFromPipelineByPropertyName: true
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Provider

Choose the package manager for discovery and repository lookup. Auto prefers PSResourceGet
and falls back to PowerShellGet when the required PSResourceGet commands are unavailable.
The command does not install a package manager. If a lookup fails after Auto selects
a provider, the command does not switch to the other provider.

```yaml
Type: System.String
DefaultValue: Auto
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
AcceptedValues:
- Auto
- PSResourceGet
- PowerShellGet
HelpMessage: ''
```

### -PassThru

Show version changes and one reminder about Update-Help when updates are found.
The objects returned to the pipeline are the same with or without this switch.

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

### System.Collections.Generic.List[String]

Pipe module names or objects with a Name property. To check several modules in one
batch, pass the names together to `-Name`.

## OUTPUTS

### PSPreworkout.ModuleInfo

Each object includes Name, Provider, Scope, InstalledLocation, Repository, Version, OnlineVersion,
FullVersion, OnlineFullVersion, IsInstalledPrerelease, IsOnlinePrerelease and UpdateAvailable.
Use FullVersion and OnlineFullVersion for display, including prerelease labels.
Description, Author, CompanyName, Copyright, PublishedDate and InstalledDate describe the installation
when the provider supplies them.

## NOTES

Both update commands bind Name. A direct pipeline uses the updater's defaults for scope, repository
and release channel. It does not pin the reported version. Review the preview before removing
`-WhatIf`. The updater can ask you to confirm repository trust even during a preview.

Update-Module selects its own source and accepts no repository parameter. When copies come from
different repositories, even an explicit `-Scope` controls the destination only. Verify the source
before updating or use Update-PSResource with a repository registered in PSResourceGet.

The command queries each scope separately with PSResourceGet. PowerShellGet uses the standard module roots
for the current platform. When PowerShellGet omits the path, the command looks for a unique matching
version directory. If Scope is Unknown, verify the installation manually before choosing a scope. Updating AllUsers
may require elevated permissions. PowerShellGet needs NuGet provider 2.8.5.201 or later
for Find-Module. Prerelease lookups with Find-Module require PowerShellGet 2.x with `-AllowPrerelease`.

After successfully updating a module that supports updatable help, you can run
`Update-Help -Module <name>` separately. Checking for updates never runs Update-Help.

The Modules target in Update-AllTheThings uses PowerShellGet and skips prereleases.
It runs its own discovery.

## RELATED LINKS

- [Update-AllTheThings](Update-AllTheThings.md)
