---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Out-JsonFile
Locale: en-US
Module Name: PSPreworkout
ms.date: 12/25/2026
PlatyPS schema version: 2024-05-01
title: Out-JsonFile
---

# Out-JsonFile

## SYNOPSIS

Convert an object to JSON and write it to a file.

## SYNTAX

### __AllParameterSets

```
Out-JsonFile [-Object] <Object> [[-FilePath] <string>] [-Depth <int>] [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

Writes one JSON document to a literal file path.
A single input keeps its shape, including an array passed to `-Object`.
Multiple pipeline records become an array in input order.
An empty pipeline leaves the destination untouched.

Without `-FilePath`, a simple variable passed directly to the command supplies the file name.
Pipeline input and ambiguous expressions use `Object.json` in the current FileSystem location.

## EXAMPLES

### EXAMPLE 1

```powershell
$TestObject = [pscustomobject]@{ Name = 'Desk'; Stock = 3 }
Out-JsonFile -Object $TestObject -FilePath (Join-Path $HOME 'TestObject.json')
```

Writes $TestObject as JSON to "$HOME/TestObject.json".

### EXAMPLE 2

```powershell
1, 2, 3 | Out-JsonFile -FilePath 'report[1].json'
```

Writes the JSON array [1, 2, 3] to a file named report[1].json.

### EXAMPLE 3

```powershell
$TestObject = @{ Order = @{ Item = @{ Name = 'Desk'; Stock = 3 } } }
Out-JsonFile -Object $TestObject -Depth 4
```

Writes $TestObject as JSON to TestObject.json in the current FileSystem location.

## PARAMETERS

### -Depth

Depth of the entire JSON document, including the outer array for multiple records.
Accepts 0 through 100. The default is 2.

```yaml
Type: System.Int32
DefaultValue: 2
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

### -FilePath

Literal file path in an existing directory. Any extension is allowed.
Relative paths use the current FileSystem location, even from another provider.
Existing files are overwritten after successful conversion.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 1
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Object

The object to convert to JSON.
Pass an array directly to preserve empty and single-element arrays.

```yaml
Type: System.Object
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

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

### System.Object

Pipe one or more objects to serialize to JSON.

## OUTPUTS

The command writes to a file and returns no output.

## NOTES

The command buffers pipeline input in memory.
Emit distinct objects when values change between records.

## RELATED LINKS
