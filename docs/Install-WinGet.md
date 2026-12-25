---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Install-WinGet
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Install-WinGet
---

# Install-WinGet

## SYNOPSIS

Download WinGet and its x64 dependencies on Windows and optionally install them.

## SYNTAX

### __AllParameterSets

```
Install-WinGet [[-DownloadPath] <string>] [-DownloadOnly] [-KeepDownload] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Download the App Installer bundle and the x64 VCLibs and XAML packages.
The command downloads into a temporary folder under the destination and installs
the packages with Add-AppxPackage. It attempts to remove temporary downloads even if installation
fails. With -KeepDownload or -DownloadOnly, choose a directory where the package names
are available. Existing files are never overwritten.

## EXAMPLES

### EXAMPLE 1

```powershell
Install-WinGet -WhatIf
```

Preview the download and installation without changing files.

### EXAMPLE 2

```powershell
Install-WinGet -DownloadPath $HOME -DownloadOnly
```

Save the packages in the home directory without installing them or running WinGet.

### EXAMPLE 3

```powershell
Install-WinGet -KeepDownload
```

Installs WinGet and keeps the downloaded AppX packages.

## PARAMETERS

### -DownloadOnly

Download and keep the packages without installing them.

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

### -DownloadPath

An existing directory for the packages. The default is the current directory.

```yaml
Type: System.String
DefaultValue: '.'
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
AcceptedValues: []
HelpMessage: ''
```

### -KeepDownload

Keep the completed downloads even if installation is declined or fails.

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

### System.String

The command reports retained downloads and completion of the Add-AppxPackage commands.
A preview with `Install-WinGet -WhatIf` returns no success output.

## NOTES

Run this experimental command on Windows. Use -WhatIf to preview the steps.
With -Confirm, declining the download also skips installation. After a successful
installation, run winget -v in a new shell to check the installed version.

## RELATED LINKS
