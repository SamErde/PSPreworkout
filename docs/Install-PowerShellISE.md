---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Install-PowerShellISE
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Install-PowerShellISE
---

# Install-PowerShellISE

## SYNOPSIS

Install the Windows PowerShell ISE

## SYNTAX

### __AllParameterSets

```
Install-PowerShellISE [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Run this command as an administrator on Windows. It installs the ISE capability on Windows clients
or the ISE feature on Windows Server. If ISE is already installed, the command reports that and exits.

The command uses the configured installation source. It does not change Windows Update policy or
restart the Windows Update service. If the source lacks the required files, ask your administrator
to make them available.

## EXAMPLES

### EXAMPLE 1

```powershell
Install-PowerShellISE -WhatIf
```

Preview the installation without making changes.

### EXAMPLE 2

```powershell
Install-PowerShellISE
```

Install ISE if it is missing.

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
