---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Get-PowerShellPortable
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Get-PowerShellPortable
---

# Get-PowerShellPortable

## SYNOPSIS

Download a portable version of PowerShell to run anywhere on demand.

## SYNTAX

### __AllParameterSets

```
Get-PowerShellPortable [[-Path] <string>] [-Extract] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `Get-PSPortable`

## DESCRIPTION

Downloads the portable archive for the current operating system and architecture from the latest
stable PowerShell release. The archive can be extracted and run without installing PowerShell.
A successful download replaces an archive of the same name. A failed download keeps any existing archive.
Status messages use the information stream.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-PowerShellPortable -Path $HOME -Extract -InformationAction Continue
```

Download and extract the latest portable PowerShell release in your home directory and show
the download and extraction status.

## PARAMETERS

### -Extract

Extract the archive into a directory named after the archive, without its extension.
Omit this switch or pass `-Extract:$false` to download only. The archive is kept if extraction fails.
Extracting into an existing directory overwrites matching files and keeps unrelated files.
Before updating files, the command rejects symbolic links, junctions, other reparse points,
and file or directory conflicts at the destination.
If updating an existing directory fails, some files may have been updated.
On Linux and macOS, extraction requires `tar`.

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

### -Path

An existing file system directory for the downloaded archive. The default is `~/Downloads`,
which is created when needed.

```yaml
Type: System.String
DefaultValue: ''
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

None.

## NOTES

## RELATED LINKS
