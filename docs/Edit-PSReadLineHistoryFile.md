---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Edit-PSReadLineHistoryFile
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Edit-PSReadLineHistoryFile
---

# Edit-PSReadLineHistoryFile

## SYNOPSIS

Edit the PSReadLine history file.

## SYNTAX

### __AllParameterSets

```
Edit-PSReadLineHistoryFile [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `Edit-HistoryFile`

## DESCRIPTION

Opens the history file configured in PSReadLine. This can be useful for removing commands from future history-based
suggestions. The command uses the VS Code launcher when the `code` command is available. Otherwise, it uses the
system's default file handler. If the configured history file does not exist, the command reports an error before
launching an editor.

## EXAMPLES

### EXAMPLE 1

```powershell
Edit-PSReadLineHistoryFile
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

The filesystem may report that a symbolic link exists even when its target is missing. In that case, the editor
handles the missing target.

## RELATED LINKS
