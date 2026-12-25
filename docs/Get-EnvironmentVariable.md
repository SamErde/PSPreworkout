---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Get-EnvironmentVariable
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Get-EnvironmentVariable
---

# Get-EnvironmentVariable

## SYNOPSIS

Gets environment variables by name, pattern or target.

## SYNTAX

### LookupByName (Default)

```
Get-EnvironmentVariable [[-Name] <string>] [-Target <EnvironmentVariableTarget[]>] [-All]
 [<CommonParameters>]
```

### LookupByRegexPattern

```
Get-EnvironmentVariable [[-Pattern] <string>] [-Target <EnvironmentVariableTarget[]>] [-All]
 [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `gev`

## DESCRIPTION

Returns one record per matching environment variable in each selected target.
With no arguments, returns all variables from all available targets.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-EnvironmentVariable -Name 'PATH' -Target Process
```

Get PATH from the current process, including its process ID and name.

### EXAMPLE 2

```powershell
Get-EnvironmentVariable -Target User, Machine
```

List persistent user and machine variables on Windows.

### EXAMPLE 3

```powershell
Get-EnvironmentVariable -Pattern '^u'
```

Find names beginning with U or u across all available targets.

### EXAMPLE 4

```powershell
Get-EnvironmentVariable -Pattern ('\A' + [regex]::Escape('Path') + '\z')
```

Match every spelling of Path, including PATH, on any platform. Use this form for
case-insensitive literal searches when migrating from earlier versions on Linux or macOS.

## PARAMETERS

### -All

Explicitly requests the default listing. Name, Pattern and Target filters still apply.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: LookupByRegexPattern
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: LookupByName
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

The literal variable name. Matching is case-sensitive on Linux and macOS and
case-insensitive on Windows. A different spelling on Linux or macOS returns no match.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: LookupByName
  Position: 0
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Pattern

A regular expression for variable names. Matching is case-insensitive by default.
An invalid pattern stops the command even when a target has no variables.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: LookupByRegexPattern
  Position: 0
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Target

Each selected target is read once. Process is available on every platform.
User and Machine read persistent settings on Windows and return no records elsewhere.

```yaml
Type: System.EnvironmentVariableTarget[]
DefaultValue: '[System.EnvironmentVariableTarget].GetEnumValues()'
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: LookupByRegexPattern
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
- Name: LookupByName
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

### PSPreworkout.EnvironmentVariable

Each record contains `Name`, `Value`, `Target`, `PID` and `ProcessName`.
Only Process records have a process ID and name. The other targets return null for both fields.

## NOTES

Targets are independent. The same name can have different values in different targets.
Values can contain sensitive data. Review the output before sharing it.

On Windows, User reads `HKEY_CURRENT_USER\Environment` and Machine reads
`HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Session Manager\Environment`.

## RELATED LINKS

[About environment variables](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_environment_variables)
