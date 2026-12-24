---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: ''
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Get-HashtableValueType
---

# Get-HashtableValueType

## SYNOPSIS

Get the object type of each value in a hashtable.

## SYNTAX

### __AllParameterSets

```
Get-HashtableValueType [-Hashtable] <hashtable> [-Key <string>] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

This function retrieves the object type information of each value in a hashtable and returns
System.Reflection.TypeInfo objects with additional ItemKey properties for identification.
Results are sorted by key for each input hashtable. Entries with null values are skipped.
Use the Key parameter to look up one entry.

## EXAMPLES

### EXAMPLE 1

```powershell
Get-HashtableValueType -Hashtable @{ Key1 = 123; Key2 = "Hello"; Key3 = @(1, 2, 3) }
```

Returns type information for all keys in the hashtable, sorted by key name.

### EXAMPLE 2

```powershell
Get-HashtableValueType -Hashtable @{ Key1 = 123; Key2 = "Hello"; Key3 = @(1, 2, 3) } -Key "Key2"
```

Returns type information only for the "Key2" entry (System.String).

### EXAMPLE 3

```powershell
@{ Name = "John"; Age = 30; Active = $true } | Get-HashtableValueType
```

Demonstrates pipeline input usage to analyze hashtable value types.

### EXAMPLE 4

```powershell
$config = @{ "Server Name" = "web01"; Port = 8080; SSL = $true }
Get-HashtableValueType $config -Key 'Server Name'
```

To try key completion, type a space after -Key and press Tab. Keys with spaces are quoted.

## PARAMETERS

### -Hashtable

The hashtable to inspect.

```yaml
Type: System.Collections.Hashtable
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: true
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Key

A nonempty string key to look up using the hashtable's own key comparer. `ItemKey` uses the
supplied spelling for a filtered result. A missing key produces a warning. Tab completion
suggests nonempty string keys when PowerShell can resolve the Hashtable argument.

```yaml
Type: System.String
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

### System.Collections.Hashtable

Pipe a hashtable to inspect the types of its values.

## OUTPUTS

### System.Reflection.TypeInfo

Each non-null value produces type information with an ItemKey property identifying its key.

## NOTES

This function is useful for debugging hashtables and understanding the data types of their values.
The output includes custom formatting via PSPreworkout.Format.ps1xml for improved readability.

## RELATED LINKS

- [about_Hash_Tables](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_hash_tables)
