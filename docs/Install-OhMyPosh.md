---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Install-OhMyPosh
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Install-OhMyPosh
---

# Install-OhMyPosh

## SYNOPSIS

Install Oh My Posh and display instructions for adding it to your profile.

## SYNTAX

### Font

```
Install-OhMyPosh [-WingetSource <string>] [-Method <string>] [-InstallNerdFont] [-Font <string>]
 [-WhatIf] [-Confirm] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

The default method downloads and runs the installer from `https://ohmyposh.dev/install.ps1`.
You can also use Chocolatey, Scoop or WinGet. This experimental command leaves your profile unchanged.

## EXAMPLES

### EXAMPLE 1

```powershell
Install-OhMyPosh
```

## PARAMETERS

### -Font

Use with -InstallNerdFont to install a font for the current user.

- Default or Meslo installs Meslo.
- 'Select One' invokes the font installer without specifying a font name.

```yaml
Type: System.String
DefaultValue: Default
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Font
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues:
- Default
- Select One
- Meslo
HelpMessage: ''
```

### -InstallNerdFont

Install a Nerd Font for prompt glyphs. Select it in your terminal settings afterward.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: Font
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Method

Specify which tool to install Oh My Posh with.

- chocolatey
- direct (default)
- scoop
- winget

```yaml
Type: System.String
DefaultValue: direct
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
AcceptedValues:
- chocolatey
- direct
- scoop
- winget
HelpMessage: ''
```

### -WingetSource

Use winget (the default) or msstore (Microsoft Store) with -Method winget.

```yaml
Type: System.String
DefaultValue: winget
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
AcceptedValues:
- winget
- msstore
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

None.

## OUTPUTS

Output depends on the installer. Profile instructions use the information stream.

## NOTES

After installation, follow the displayed instructions to choose a theme and update your PowerShell profile.

## RELATED LINKS
