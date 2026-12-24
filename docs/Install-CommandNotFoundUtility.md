---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Install-CommandNotFoundUtility
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Install-CommandNotFoundUtility
---

# Install-CommandNotFoundUtility

## SYNOPSIS

Set up WinGet suggestions for commands that PowerShell cannot find.

## SYNTAX

### __AllParameterSets

```
Install-CommandNotFoundUtility [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Requires Windows, PowerShell 7.4 or later and `winget.exe` on PATH.
Installs Microsoft.WinGet.CommandNotFound for the current user if missing.
Reuses an installed version without upgrading it.

Enables only the required experimental features that are still disabled.
If any need enabling, restart PowerShell and run this command again.
Otherwise, the command imports the module if needed.

To load suggestions in future sessions, add `Import-Module Microsoft.WinGet.CommandNotFound`
to your PowerShell profile. This command leaves your profile unchanged.

## EXAMPLES

### EXAMPLE 1

```powershell
Install-CommandNotFoundUtility -WhatIf
```

Preview setup without installing a module or changing PowerShell features.

### EXAMPLE 2

```powershell
Install-CommandNotFoundUtility -Confirm
```

Confirm setup once for the current user.

## PARAMETERS

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES

## RELATED LINKS
