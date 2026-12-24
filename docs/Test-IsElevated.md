---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Test-IsElevated
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/24/2026
PlatyPS schema version: 2024-05-01
title: Test-IsElevated
---

# Test-IsElevated

## SYNOPSIS

Tests whether the current shell has administrator or root privileges.

## SYNTAX

### __AllParameterSets

```
Test-IsElevated [-Detailed] [<CommonParameters>]
```

## ALIASES

This cmdlet has the following aliases:

- `isadmin`
- `isroot`

## DESCRIPTION

On Windows, the current access token must have the Administrators role enabled. An administrator
running a shell with a filtered token gets `$false`. On macOS and Linux, the effective user ID
must be zero. Membership in the admin or wheel group and permission to use `sudo` do not count.

The check runs without prompting or requesting elevation and preserves `$LASTEXITCODE`.
Use `-Verbose` to see how the command reached its conclusion.

## EXAMPLES

### EXAMPLE 1

```powershell
Test-IsElevated
```

Returns a Boolean suitable for use in an if statement.

### EXAMPLE 2

```powershell
Test-IsElevated -Verbose
```

Explains the check on the verbose stream and returns the same Boolean.

### EXAMPLE 3

```powershell
$check = Test-IsElevated -Detailed
if ($check.Status -eq 'Unknown') { throw $check.Reason }
if (-not $check.IsElevated) { throw 'An elevated shell is required.' }
```

Stops a script with a distinct message when the check fails or the shell lacks privileges.

## PARAMETERS

### -Detailed

Returns one object with the elevation status and the evidence used to determine it.
In a condition, test the object's `IsElevated` property. The object itself evaluates to true
even when the shell has no administrator or root privileges.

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

### System.Boolean

Only a confirmed elevated shell returns `$true`. The command returns `$false` for both a
non-elevated shell and a failed check. Use `-Detailed` to distinguish these cases.

### System.Management.Automation.PSCustomObject

With `-Detailed`, the command returns one object with these properties.

| Property | Meaning |
| --- | --- |
| `IsElevated` | The Boolean result of the check. |
| `Status` | `Elevated`, `NotElevated` or `Unknown`. |
| `Platform` | `Windows`, `macOS`, `Linux` or `Unknown`. |
| `Method` | The check used to determine elevation. |
| `Reason` | A human-readable explanation. Use `Status` for branching. |
| `EffectiveUid` | The effective user ID as a UInt32 on macOS and Linux, or `$null` on Windows or when unavailable. |

## NOTES

## RELATED LINKS
