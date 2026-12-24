---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: ''
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/24/2026
PlatyPS schema version: 2024-05-01
title: Set-DefaultTerminal
---

# Set-DefaultTerminal

## SYNOPSIS

Set Windows Terminal as the current user's default terminal.

## SYNTAX

### __AllParameterSets

```
Set-DefaultTerminal [[-Name] <string>] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Saves the Windows Terminal preference on Windows, even before Windows Terminal is installed.
This changes the terminal host for console applications. It leaves the shell and default profile unchanged.

## EXAMPLES

### EXAMPLE 1

```powershell
Set-DefaultTerminal -WhatIf
```

Preview the change without opening or creating the registry key.

### EXAMPLE 2

```powershell
Set-DefaultTerminal -Name 'WindowsTerminal'
```

Save the preference for the current user.

## PARAMETERS

### -Confirm

Prompts you for confirmation before running the cmdlet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- cf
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

### -Name

The only supported value is WindowsTerminal, which is also the default.

```yaml
Type: System.String
DefaultValue: WindowsTerminal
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
AcceptedValues:
- WindowsTerminal
HelpMessage: ''
```

### -WhatIf

Runs the command in a mode that only reports what would happen without performing the actions.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- wi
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

## NOTES

Windows must support terminal delegation and Windows Terminal must be installed to use the preference.
If a write fails, the command attempts to restore the previous values and leaves the key in place.
Avoid concurrent edits. If recovery fails, check the default terminal in Windows Settings before retrying.

## RELATED LINKS
