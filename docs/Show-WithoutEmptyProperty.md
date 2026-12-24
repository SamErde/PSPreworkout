---
document type: cmdlet
external help file: PSPreworkout-Help.xml
HelpUri: https://day3bits.com/PSPreworkout/Show-WithoutEmptyProperty
Locale: en-US
Module Name: PSPreworkout
ms.date: 01/23/2026
PlatyPS schema version: 2024-05-01
title: Show-WithoutEmptyProperty
---

# Show-WithoutEmptyProperty

## SYNOPSIS

Show an object without its empty properties.

## SYNTAX

### __AllParameterSets

```
Show-WithoutEmptyProperty [-Object] <Object> [<CommonParameters>]
```

## ALIASES

This cmdlet has no aliases.

## DESCRIPTION

The command reads each property once and keeps its value if it evaluates to true in PowerShell.
It preserves property order and returns a new object for each input, even if no properties remain.

Empty properties include `$null`, `$false`, zero, empty strings and empty arrays.
An array containing just zero, `@(0)`, also evaluates to false. An array with two or more elements evaluates to true.

The filter leaves iterators at their current position. A `System.Collections.Queue` evaluates to true
even when the queue is empty.

## EXAMPLES

### EXAMPLE 1

```powershell
$Object = [PSCustomObject]@{ Name = 'Desk'; Width = $null; Stock = 0; Adjustable = $false }
Show-WithoutEmptyProperty -Object $Object
```

Only Name remains because $null, 0 and $false all evaluate to false.

### EXAMPLE 2

```powershell
$Desk = [PSCustomObject]@{
    Model = 'PSDesk'
    Height = $null
    Width = $null
    Colors = @('Black', 'Gray')
    Adjustable = $true
}
Show-WithoutEmptyProperty -Object $Desk
```

This example shows the Model, Colors and Adjustable properties and omits the two null dimensions.

### EXAMPLE 3

```powershell
Show-WithoutEmptyProperty -Object (Get-Item $HOME)
```

This example gets the home folder object while invoking the function.

### EXAMPLE 4

```powershell
Get-Item $HOME | Show-WithoutEmptyProperty
```

This example shows how an object can be piped to the function.

### EXAMPLE 5

```powershell
Get-ChildItem $HOME | Select-Object -First 1 | Show-WithoutEmptyProperty
```

This example pipes the first item in the home folder to Show-WithoutEmptyProperty.

## PARAMETERS

### -Object

The object to show.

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

Pipe the object whose properties you want to filter.

## OUTPUTS

### PSCustomObject

The returned object contains the properties whose values evaluate to true in PowerShell.

## NOTES

I am grateful to Jeffrey Hicks for guiding me towards an understanding of how to complete this function and for
providing even nicer code than I started with.
I encourage you to reach out to him for PowerShell training and
subscribe to his newsletter! 🙏

    https://jdhitsolutions.github.io/
    https://www.linkedin.com/in/jefferyhicks/
    https://twitter.com/JeffHicks

## RELATED LINKS
