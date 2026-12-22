---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Get-LoadedAssembly
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Get-LoadedAssembly
---

# Get-LoadedAssembly

## SYNOPSIS

Get all assemblies loaded in PowerShell.

## SYNTAX

### __AllParameterSets

```
Get-LoadedAssembly [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `Get-Assembly`

## DESCRIPTION

Get all assemblies loaded in PowerShell.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-LoadedAssembly
```

Returns a list of all loaded assemblies.

## PARAMETERS

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### Object

Each result is a loaded assembly with a file location.

## NOTES

To Do: Add -Name parameter to get a specific one.

## RELATED LINKS
