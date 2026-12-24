---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Show-LoadedAssembly
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/24/2026
PlatyPS schema version: 2024-05-01
title: Show-LoadedAssembly
---

# Show-LoadedAssembly

## SYNOPSIS

Show loaded PowerShell assemblies that have a file location.

## SYNTAX

### __AllParameterSets

```
Show-LoadedAssembly [-GridView] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `Show-LoadedAssemblies`

## DESCRIPTION

Returns one summary for each assembly from `Get-LoadedAssembly`, in the same order.
Each summary includes the assembly name, version, location, global assembly cache
status and trust status.

## EXAMPLES

### EXAMPLE 1

```powershell
Show-LoadedAssembly
```

Returns one summary per loaded assembly that has a file location.

### EXAMPLE 2

```powershell
Show-LoadedAssembly -GridView
```

Displays the summaries in a grid when available and returns every summary once.

## PARAMETERS

### -GridView

Also display the summaries in a grid. PowerShell 7 prefers `Out-ConsoleGridView`
and falls back to `Out-GridView` on Windows. Windows PowerShell 5.1 uses `Out-GridView`.
If the grid is unavailable or fails, the command warns and still returns the summaries.
Selecting rows in the grid does not filter the pipeline output.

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

## OUTPUTS

### System.Management.Automation.PSCustomObject

Each summary has five properties, `Name` (String), `Version` (Version), `Location` (String),
`GlobalAssemblyCache` (Boolean) and `IsFullyTrusted` (Boolean).

## NOTES

## RELATED LINKS
