---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Get-PSProfile
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Get-PSProfile
---

# Get-PSProfile

## SYNOPSIS

List PowerShell profile scripts across hosts and editions.

## SYNTAX

### Discover (Default)

```
Get-PSProfile [-All] [-Scope <string[]>] [-Edition <string[]>] [-HostName <string[]>]
 [<CommonParameters>]
```

### Current

```
Get-PSProfile -CurrentHost [-All] [-Scope <string[]>] [<CommonParameters>]
```

## ALIASES

`Get-PSProfiles`

## DESCRIPTION

`Get-PSProfile` lists existing profile scripts and broken profile links for the current user
and all users. It searches across hosts and editions. The command never runs these scripts
and cannot tell whether a script ran at startup.

By default, results are grouped by PowerShell edition. A shared path appears once, even
when PowerShell 7 and Preview both use it. Two paths that point to the same script through
symbolic links remain separate. A profile can still appear after its host was uninstalled.

Use `-CurrentHost` to limit discovery to the four paths in the running session's `$PROFILE`.
PowerShell loads these profiles in the following order.

1. `AllUsersAllHosts`
2. `AllUsersCurrentHost`
3. `CurrentUserAllHosts`
4. `CurrentUserCurrentHost`

When you start PowerShell in Windows Terminal, it uses the same console profiles as
in other terminals. The all-hosts script is `profile.ps1` and the console-specific
script is `Microsoft.PowerShell_profile.ps1`. Windows Terminal launch settings do
not add a separate PowerShell profile.

A broken symbolic link appears by default with `IsBrokenLink` set to `$true` and `Exists`
set to `$false`. If a path or link target is inaccessible, or a directory occupies the
script path, the command reports an error and continues. Use `-ErrorAction Stop` to stop
at the first error.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-PSProfile
```

List existing profiles and broken profile links across hosts and editions.

### EXAMPLE 2

```powershell
Get-PSProfile -CurrentHost -All
```

Show all four profile locations for this session, including optional paths without files.

### EXAMPLE 3

```powershell
Get-PSProfile -Scope CurrentUser -HostName Console, VSCode -Edition Core
```

Find the current user's PowerShell 7 console and VS Code host scripts.

### EXAMPLE 4

```powershell
Get-PSProfile | Where-Object IsBrokenLink | Select-Object Path, LinkTarget
```

Find profile links whose targets no longer exist.

### EXAMPLE 5

```powershell
Get-PSProfile | Where-Object Exists | Select-Object -ExpandProperty File | Sort-Object LastWriteTime -Descending
```

Show the most recently edited profile files first.

## PARAMETERS

### -All

Include all standard profile locations for detected editions, even when a profile
script has not been created.
PowerShell profiles are optional.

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

### -CurrentHost

Limit results to the four paths in the current session's `$PROFILE`, in load order.
These include all-hosts profiles. You can combine this switch with `-Scope` and `-All`.
It cannot be used with `-HostName` or `-Edition`.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Current
  Position: Named
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Edition

Select `Core` (PowerShell 7), `Desktop` (Windows PowerShell) or both.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Discover
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues:
- Core
- Desktop
HelpMessage: ''
```

### -HostName

Select one or more of `AllHosts`, `Console`, `VSCode` and `ISE`. Include `AllHosts` explicitly
to select shared scripts along with host-specific scripts. `VSCode` refers to the PowerShell
extension host. `ISE` applies only to Windows PowerShell.

```yaml
Type: System.String[]
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Discover
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues:
- AllHosts
- Console
- VSCode
- ISE
HelpMessage: ''
```

### -Scope

Select `CurrentUser`, `AllUsers` or both. Values within a filter are alternatives. Results must match every filter you supply.

```yaml
Type: System.String[]
DefaultValue: ''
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
- CurrentUser
- AllUsers
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

The `-ProgressAction` parameter requires PowerShell 7.4 or later.

## INPUTS

This command accepts no pipeline input.

## OUTPUTS

### PSPreworkout.PSProfile

| Property | Type | Description |
| --- | --- | --- |
| Name | String | Corresponding scope name in `$PROFILE`, such as `CurrentUserCurrentHost`. |
| PSEdition | String | `Core` or `Desktop`. |
| HostName | String | All hosts, a standard host, or the current host's name for other hosts. |
| Scope | String | `CurrentUser` or `AllUsers`. |
| Path | String | Profile location, preserved even when it points to a link. |
| InstallationPath | String | Installation directory for all-users profiles. Empty for shared current-user profiles. |
| Exists | Boolean | Whether a profile file exists at this location and any symbolic link resolves to a file. |
| IsCurrentHost | Boolean | Whether this path applies to the current session, even with `-NoProfile`. |
| IsSymbolicLink | Boolean | Whether the profile script itself is a symbolic link. |
| IsBrokenLink | Boolean | Whether the symbolic link points to a target that no longer exists. |
| LinkTarget | String | Immediate target of the profile link, which can be relative. |
| DirectoryLinkType | String | `Junction` or `SymbolicLink` when the immediate parent directory is linked. |
| DirectoryLinkTarget | String | Immediate target of the linked profile directory. |
| File | System.IO.FileInfo | File or link metadata. Empty for an uncreated profile. |

## NOTES

The command checks the running installation, standard installation directories and Windows
registration records without starting other shells. Unregistered portable installations
outside those locations may be missed. Only the script and its immediate parent are
inspected for links. Discovery does not enumerate hard links or search ancestor folders.

Try the [Personas extension for VS Code](https://marketplace.visualstudio.com/items?itemName=SamErde.personas)
to view and edit PowerShell profiles across hosts and editions in the PowerShell Profiles view.

## RELATED LINKS

- [about_Profiles](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_profiles)
- [Personas for VS Code](https://marketplace.visualstudio.com/items?itemName=SamErde.personas)
