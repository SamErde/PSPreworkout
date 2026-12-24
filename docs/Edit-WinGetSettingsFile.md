---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Edit-WinGetSettingsFile
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Edit-WinGetSettingsFile
---

# Edit-WinGetSettingsFile

## SYNOPSIS

Edit the WinGet settings file.

## SYNTAX

### __AllParameterSets

```
Edit-WinGetSettingsFile [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Runs `winget settings` to open the WinGet settings file. WinGet creates the file if it does not already exist.
WinGet must be available in the current session. The command reports a nonzero WinGet exit code as an error.

## EXAMPLES

### EXAMPLE 1

```powershell
Edit-WinGetSettingsFile
```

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
