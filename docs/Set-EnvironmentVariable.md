---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Set-EnvironmentVariable
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Set-EnvironmentVariable
---

# Set-EnvironmentVariable

## SYNOPSIS

Sets an environment variable in one target.

## SYNTAX

### __AllParameterSets

```
Set-EnvironmentVariable [-Name] <string> [-Value] <string> [-Target] <EnvironmentVariableTarget>
 [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `sev`

## DESCRIPTION

Creates or replaces a variable in the current process or, on Windows, in persistent
user or machine settings. Persistent changes do not update the current process.

## EXAMPLES

### EXAMPLE 1

```powershell
Set-EnvironmentVariable -Name 'FavoriteDrink' -Value 'Coffee' -Target Process
```

Set FavoriteDrink for this process and any child processes it starts afterward.

### EXAMPLE 2

```powershell
Set-EnvironmentVariable -Name 'FavoriteDrink' -Value 'Coffee' -Target User -WhatIf
```

Preview a persistent change for the current user on Windows without writing the value.

## PARAMETERS

### -Name

The literal variable name. Names cannot contain an equals sign or a NUL character.
Names are case-sensitive on Linux and macOS and case-insensitive on Windows.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Target

Process changes the current process on any platform. User and Machine require Windows.
Machine changes normally require an elevated shell. Unsupported targets raise an error
before confirmation, including when using `-WhatIf`.

```yaml
Type: System.EnvironmentVariableTarget
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 2
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Value

The nonempty value to store. It cannot contain a NUL character.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: true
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

This command returns no output.

## NOTES

## RELATED LINKS
