---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: ''
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Get-CommandHistory
---

# Get-CommandHistory

## SYNOPSIS

Get a filtered and de-duplicated list of commands from your history.

## SYNTAX

### BasicFilter (Default)

```
Get-CommandHistory [-Exclude <string[]>] [-Filter <string[]>] [<CommonParameters>]
```

### NoFilter

```
Get-CommandHistory [-All] [-Exclude <string[]>] [-Filter <string[]>] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `gch`

## DESCRIPTION

This function searches the current PowerShell session history from `Get-History`. By default, it includes
completed entries and applies the default exclusions. It returns one entry per command line, ordered by
history ID.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-CommandHistory -Filter 'Disk'
```

Find completed commands containing 'Disk' that pass the default exclusions.

### EXAMPLE 2

```powershell
Get-CommandHistory -Exclude 'Get-Service', 'Get-Process'
```

Omit completed commands containing 'Get-Service' or 'Get-Process' in addition to the default exclusions.

### EXAMPLE 3

```powershell
Get-CommandHistory -All
```

List the unique command lines in the current session history, including entries of any execution status.

## PARAMETERS

### -All

Include entries of any execution status and bypass the default exclusions, `-Exclude`, and `-Filter`.
Results are still deduplicated by command line and ordered by history ID.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: NoFilter
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Exclude

One or more regular expression patterns to exclude. The default alternatives match `Get-History`,
`Invoke-CommandHistory`, `Get-CommandHistory`, and `clear` anywhere in the command line. The supplied patterns
are joined to the default alternatives with `|` and matched case-insensitively against the full command line.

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
AcceptedValues: []
HelpMessage: ''
```

### -Filter

One or more regular expression patterns to include. Whitespace-only patterns are ignored, and the remaining
patterns are joined with `|`. The combined expression is trimmed and matched case-insensitively against the
full command line. The other filters also apply.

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

### Microsoft.PowerShell.Commands.HistoryInfo

Each result is a matching entry from the current PowerShell session history.

## NOTES

Author: Sam Erde
Version: 2.0.0
Modified: 2025-09-08

## RELATED LINKS
