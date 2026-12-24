---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Get-LoadedAssembly
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/24/2026
PlatyPS schema version: 2024-05-01
title: Get-LoadedAssembly
---

# Get-LoadedAssembly

## SYNOPSIS

Get loaded assemblies that have a file location.

## SYNTAX

### __AllParameterSets

```
Get-LoadedAssembly [[-Name] <string>] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `Get-Assembly`

## DESCRIPTION

Get assemblies in the current PowerShell application domain that have a nonempty `Location`.
Results are sorted by `FullName`. Assemblies loaded from memory without a file location are excluded.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-LoadedAssembly
```

List loaded assemblies that have a file location, sorted by full name.

### EXAMPLE 2

```powershell
Get-LoadedAssembly -Name System.Management.Automation
```

Get all loaded versions of System.Management.Automation that have a file location.

### EXAMPLE 3

```powershell
Get-LoadedAssembly 'System.*'
```

Match the 'System.' prefix in simple assembly names.

## PARAMETERS

### -Name

Match the simple assembly name, such as `System.Management.Automation`. Matching is case-insensitive
and supports PowerShell wildcards. All matching versions are returned. A name that matches nothing
produces no output.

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
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction (PowerShell 7.4 and later), -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

### System.Reflection.Assembly

Each result is a loaded assembly with a file location.

## NOTES

Use the simple name without a file extension, version, culture or public key token.

## RELATED LINKS
