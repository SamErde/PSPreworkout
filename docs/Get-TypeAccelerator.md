---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Get-TypeAccelerator
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Get-TypeAccelerator
---

# Get-TypeAccelerator

## SYNOPSIS

Get available type accelerators.

## SYNTAX

### __AllParameterSets

```
Get-TypeAccelerator [[-Name] <string>] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

A type accelerator is a short name for a .NET type. By default, this command lists all type accelerators
available in the current PowerShell session. If no names match, the command returns no results.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-TypeAccelerator -Name int
```

Get the accelerator for System.Int32.

### EXAMPLE 2

```powershell
Get-TypeAccelerator -Name ps*
```

Get all type accelerators that begin with the string "ps".

## PARAMETERS

### -Name

The accelerator name or wildcard pattern to match. Matching is case-insensitive.

```yaml
Type: System.String
DefaultValue: '*'
SupportsWildcards: true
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
HelpMessage: Enter an accelerator name or wildcard pattern, such as int or ps*.
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### PSTypeAccelerator

Each result includes the accelerator name (Name), the full .NET type name as a string (Type), and the PowerShell version (PSVersion).

## NOTES

Thanks to Jeff Hicks (@JDHITSolutions) for helpful suggestions and improvements on this output!

## RELATED LINKS
