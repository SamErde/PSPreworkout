---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Set-ConsoleFont
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/24/2026
PlatyPS schema version: 2024-05-01
title: Set-ConsoleFont
---

# Set-ConsoleFont

## SYNOPSIS

Set the default and per-application fonts for Windows Console Host.

## SYNTAX

### __AllParameterSets

```
Set-ConsoleFont [-Font] <string> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Set-ConsoleFont sets FaceName for the current user under `HKCU:\Console` and its existing
application subkeys. It skips `%%Startup` and leaves Windows Terminal profiles unchanged.
Reopen the console to see the change. Shortcut settings can override these values.

Use -WhatIf to preview the targets or -Confirm to approve each one. If a registry operation
fails, the command stops. Earlier changes remain in place. Use -Verbose to see completed writes.

## EXAMPLES

### EXAMPLE 1

```powershell
Set-ConsoleFont -Font 'FiraCode Nerd Font' -WhatIf
```

Preview the default and application settings that would change.

### EXAMPLE 2

```powershell
Set-ConsoleFont -Font 'FiraCode Nerd Font'
```

## PARAMETERS

### -Font

The font family name. Tab completion suggests installed fonts by name, including common
monospace and Nerd Fonts. You can also enter a name directly.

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

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES

## RELATED LINKS
