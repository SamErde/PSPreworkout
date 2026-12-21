<#
.SYNOPSIS
    Compare the module manifest with declarations in Public and check for private name conflicts.
.DESCRIPTION
    Read source without running it. Check both export arrays and optionally update the manifest.
.PARAMETER ManifestPath
    Path to the module manifest beside the Public and Private folders.
.PARAMETER Apply
    Replace changed export arrays after validating the proposed manifest.
.OUTPUTS
    An object with NeedsUpdate for input drift, Applied for a completed write, Changes
    for diagnostics and FunctionsToExport for the build.
.NOTES
    Supports file-level declarations and checks for direct mutations with literal paths.
    Indirect calls and computed provider paths cannot be resolved statically.
    Comments inside a regenerated list are retained above its sorted entries.
.EXAMPLE
    ./src/Sync-ManifestExport.ps1 -ManifestPath ./src/PSPreworkout/PSPreworkout.psd1
#>
using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Management.Automation.Language
using namespace System.Text

[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Low')]
param(
    [Parameter(Mandatory)]
    [string]$ManifestPath,
    [switch]$Apply
)

$ErrorActionPreference = 'Stop'

function Read-ExportInput ([string]$Path) {
    # .SYNOPSIS
    # Read UTF-8 or BOM-marked text and refuse any lossy decoding.
    $bytes = [File]::ReadAllBytes($Path)
    $reader = [StreamReader]::new([MemoryStream]::new($bytes), [UTF8Encoding]::new($false), $true)
    try {
        $text = $reader.ReadToEnd()
        $encoding = $reader.CurrentEncoding
    } finally {
        $reader.Dispose()
    }
    $roundTrip = [byte[]]($encoding.GetPreamble() + $encoding.GetBytes($text))
    if (-not [System.Linq.Enumerable]::SequenceEqual($bytes, $roundTrip)) {
        throw "Unable to preserve the encoding of $Path."
    }
    [pscustomobject]@{ Text = $text; Encoding = $encoding }
}

function Test-ExportMutation ([CommandAst]$Command) {
    # .SYNOPSIS
    # Recognize direct alias changes and literal writes to the Alias or Function provider.
    $name = $Command.GetCommandName() -replace '^.*\\', ''
    $cmdlet = switch -Regex ($name) {
        '^((New|Set|Remove|Import)-Alias|nal|sal|ipal|Export-ModuleMember)$' { return $true }
        '^(Set-Item|si)$' { 'Set-Item' }
        '^(New-Item|ni)$' { 'New-Item' }
        '^(Remove-Item|ri|del|erase|rd|rm)$' { 'Remove-Item' }
        '^(Clear-Item|cli)$' { 'Clear-Item' }
        '^(Rename-Item|rni|ren)$' { 'Rename-Item' }
        '^(Copy-Item|copy|cpi|cp)$' { 'Copy-Item' }
        '^(Move-Item|move|mi|mv)$' { 'Move-Item' }
        '^(Set-Content|sc)$' { 'Set-Content' }
        '^(Add-Content|ac)$' { 'Add-Content' }
        '^(Clear-Content|clc)$' { 'Clear-Content' }
        default { return $false }
    }
    $provider = {
        param($Part)
        $Part -is [StringConstantExpressionAst] -and $Part.Value -match '^(Microsoft\.PowerShell\.Core\\)?(Alias|Function):'
    }
    # A literal can supply the path directly through the pipeline, unless a path was bound.
    $pipeline = $Command.Parent.PipelineElements
    $pipedPath = $false
    if ($pipeline.Count -ge 2 -and $pipeline[1] -eq $Command -and $pipeline[0] -is [CommandExpressionAst]) {
        $literal = $pipeline[0].Expression
        while ($literal -is [ParenExpressionAst]) { $literal = $literal.Pipeline.GetPureExpression() }
        if ($literal -is [StringConstantExpressionAst] -or $literal -is [ArrayLiteralAst] -or $literal -is [ArrayExpressionAst]) {
            $pipedPath = $null -ne $literal.Find($provider, $false)
        }
    }
    if (-not $pipedPath -and -not $Command.Find($provider, $false)) { return $false }

    # Binding a shadow function could run its dynamicparam block. Only bind a verified
    # built-in with the original arguments as syntax, never the source command name.
    $PSModuleAutoLoadingPreference = 'None'
    $canonical = "Microsoft.PowerShell.Management\$cmdlet"
    $info = $ExecutionContext.InvokeCommand.GetCommand($canonical, [System.Management.Automation.CommandTypes]::All)
    if ($info -isnot [System.Management.Automation.CmdletInfo] -or $info.ModuleName -ne 'Microsoft.PowerShell.Management' -or $info.Name -ne $cmdlet) {
        throw "Cannot verify the built-in $canonical for $($Command.Extent.File)."
    }
    $arguments = $Command.Extent.Text.Substring($Command.CommandElements[0].Extent.EndOffset - $Command.Extent.StartOffset)
    $ast = [Parser]::ParseInput("$canonical$arguments", [ref]$null, [ref]$null)
    try {
        $binding = [StaticParameterBinder]::BindCommand($ast.EndBlock.Statements[0].PipelineElements[0], $true)
    } catch {
        throw "Cannot bind $cmdlet in $($Command.Extent.File). $($_.Exception.Message)"
    }
    if ($binding.BindingExceptions.Count) { return $true }
    foreach ($key in 'Path', 'LiteralPath', 'Destination') {
        $argument = $binding.BoundParameters[$key].Value
        if ($argument -and $argument.Find($provider, $false)) { return $true }
    }
    $hasPath = $binding.BoundParameters.ContainsKey('Path') -or $binding.BoundParameters.ContainsKey('LiteralPath')
    return $pipedPath -and -not $hasPath
}

function Test-ProviderTarget ([ExpressionAst]$Target) {
    # .SYNOPSIS
    # Inspect only assignment targets, leaving reads in indexes or values alone.
    if ($Target -is [VariableExpressionAst]) { return $Target.VariablePath.DriveName -in 'Alias', 'Function' }
    if ($Target -is [AttributedExpressionAst]) { return Test-ProviderTarget $Target.Child }
    if ($Target -is [ParenExpressionAst]) { return Test-ProviderTarget $Target.Pipeline.GetPureExpression() }
    if ($Target -is [ArrayLiteralAst]) {
        foreach ($element in $Target.Elements) {
            if (Test-ProviderTarget $element) { return $true }
        }
    }
    return $false
}

function Get-FileDeclaration ([FileInfo]$File, [switch]$Public) {
    # .SYNOPSIS
    # Collect file-scope functions and their literal command aliases.
    $errors = $null
    $source = Read-ExportInput $File.FullName
    $ast = [Parser]::ParseInput($source.Text, $File.FullName, [ref]$null, [ref]$errors)
    if ($errors) {
        throw "Cannot parse $File. $($errors[0].Message)"
    }

    # Include declarations under conditionals, but never enter a function or script block.
    $definitions = $ast.FindAll({ param($Node) $Node -is [FunctionDefinitionAst] }, $false)
    if ($Public -and (-not $ast.EndBlock.Unnamed -or $definitions.Count -ne 1 -or $definitions[0].Parent -ne $ast.EndBlock -or
            -not [StringComparer]::OrdinalIgnoreCase.Equals($definitions[0].Name, $File.BaseName) -or $definitions[0].IsFilter -or $definitions[0].IsWorkflow)) {
        throw "Expected one top-level function named '$($File.BaseName)' in $File."
    }
    # Reject direct changes to the exported commands. Do not evaluate arbitrary expressions.
    $mutation = $ast.Find({
            param($Node)
            if ($Node -is [AssignmentStatementAst]) { return Test-ProviderTarget $Node.Left }
            $Node -is [CommandAst] -and (Test-ExportMutation $Node)
        }, $false)
    if ($mutation) {
        throw "Unsupported command mutation at $File line $($mutation.Extent.StartLineNumber). Declare aliases on the function."
    }

    $aliases = foreach ($definition in $definitions) {
        foreach ($attribute in $definition.Body.ParamBlock.Attributes) {
            if ($attribute.TypeName.FullName -notmatch '(^|\.)Alias(Attribute)?$') { continue }
            if ($attribute.TypeName.GetReflectionAttributeType() -ne [System.Management.Automation.AliasAttribute] -or
                $attribute.NamedArguments.Count -or -not $attribute.PositionalArguments.Count) {
                throw "Unsupported alias attribute '$($attribute.Extent.Text)' in $File."
            }
            foreach ($argument in $attribute.PositionalArguments) {
                if ($argument -isnot [StringConstantExpressionAst]) {
                    throw "Expected a literal alias in $File."
                }
                $argument.Value
            }
        }
    }
    @{
        FunctionsToExport = $definitions.Name
        AliasesToExport   = $aliases
    }
}

function Get-SourceExport ([string]$Root) {
    # .SYNOPSIS
    # Validate public names against one another and against private declarations.
    $names = [ordered]@{
        FunctionsToExport = [List[string]]::new()
        AliasesToExport   = [List[string]]::new()
    }
    $publicNames = [HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($folder in 'Public', 'Private') {
        $public = $folder -eq 'Public'
        $files = @(Get-ChildItem -LiteralPath "$Root/$folder" -Filter '*.ps1' -File -Recurse)
        if ($public -and -not $files.Count) {
            throw "No public functions found in $Root/Public."
        }
        foreach ($file in $files) {
            $declarations = Get-FileDeclaration -File $file -Public:$public
            foreach ($key in $names.Keys) {
                foreach ($name in $declarations[$key]) {
                    $unscoped = $name -replace '^(script|global|local|private):', ''
                    if ($publicNames.Contains($unscoped)) {
                        throw "Name conflict for '$name' in $file."
                    }
                    # Private files may contain multiple helpers. Only check for public name collisions.
                    if (-not $public) { continue }
                    if (-not $name -or $name -match '[\s:\[\]*?\x60]') {
                        throw "Unsupported export name '$name' in $file."
                    }
                    $null = $publicNames.Add($name)
                    $names[$key].Add($name)
                }
            }
        }
    }
    foreach ($list in $names.Values) {
        $list.Sort([StringComparer]::OrdinalIgnoreCase)
    }
    $names
}

function Get-ManifestLayout ([string]$Text, [string[]]$Keys) {
    # .SYNOPSIS
    # Locate and validate the top-level arrays and retain the original comment tokens.
    $errors = $null
    $tokens = $null
    $ast = [Parser]::ParseInput($Text, [ref]$tokens, [ref]$errors)
    if ($errors) {
        throw $errors[0].Message
    }
    if ($ast.EndBlock.Statements.Count -ne 1 -or -not $ast.EndBlock.Unnamed -or $ast.ParamBlock -or $ast.UsingStatements) {
        throw 'Expected a single manifest hashtable.'
    }
    $table = $ast.EndBlock.Statements[0].GetPureExpression()
    if ($table -isnot [HashtableAst]) {
        throw 'Expected a literal manifest hashtable.'
    }
    $values = $table.SafeGetValue()
    $extents = @{}
    foreach ($key in $Keys) {
        $pair = $table.KeyValuePairs | Where-Object { $_.Item1.Value -eq $key }
        if (-not $pair -or $pair.Item2.GetPureExpression() -isnot [ArrayExpressionAst]) {
            throw "Expected an explicit array for $key."
        }
        foreach ($name in $values[$key]) {
            if ($name -isnot [string] -or [string]::IsNullOrWhiteSpace($name)) {
                throw "Expected nonempty names in $key."
            }
        }
        $extents[$key] = $pair.Item2.GetPureExpression().Extent
    }
    [pscustomobject]@{
        Values   = $values
        Extents  = $extents
        Comments = $tokens | Where-Object Kind -EQ Comment
    }
}

$ManifestPath = (Get-Item -LiteralPath $ManifestPath).FullName
$root = [Path]::GetDirectoryName($ManifestPath)
$desired = Get-SourceExport $root

$inputFile = Read-ExportInput $ManifestPath
$text = $inputFile.Text
try {
    $layout = Get-ManifestLayout $text $desired.Keys
    $null = Test-ModuleManifest -Path $ManifestPath
} catch {
    throw "Invalid manifest $ManifestPath. $($_.Exception.Message)"
}
$manifest = $layout.Values
$newline = [regex]::Match($text, '\r?\n').Value
if (-not $newline) { $newline = [Environment]::NewLine }
$expected = @{}
foreach ($key in $desired.Keys) {
    $expected[$key] = [HashSet[string]]::new($desired[$key], [StringComparer]::OrdinalIgnoreCase)
}
$changes = [List[string]]::new()
$candidate = $text
# Edit later extents first so the original offsets remain valid.
foreach ($key in $desired.Keys | Sort-Object { $layout.Extents[$_].StartOffset } -Descending) {
    $initial = $changes.Count
    $seen = [HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $manifest[$key]) {
        if (-not $seen.Add($name)) {
            $changes.Add("Remove duplicate '$name' from $key")
        } elseif (-not $expected[$key].Contains($name)) {
            if ($expected.FunctionsToExport.Contains($name) -or $expected.AliasesToExport.Contains($name)) {
                $changes.Add("Remove misplaced '$name' from $key")
            } else {
                $changes.Add("Remove '$name' from $key")
            }
        }
    }
    foreach ($name in $desired[$key]) {
        if (-not $seen.Contains($name)) {
            $changes.Add("Add '$name' to $key")
        }
    }
    if ($changes.Count -eq $initial) { continue }
    $extent = $layout.Extents[$key]
    $lines = @(
        foreach ($comment in $layout.Comments) {
            if ($comment.Extent.StartOffset -ge $extent.StartOffset -and $comment.Extent.EndOffset -le $extent.EndOffset) {
                "        $($comment.Text)"
            }
        }
        if ($desired[$key].Count) {
            ($desired[$key] | ForEach-Object { "        '$([CodeGeneration]::EscapeSingleQuotedStringContent($_))'" }) -join ",$newline"
        }
    )
    $value = if ($lines.Count) { "@($newline$($lines -join $newline)$newline    )" } else { '@()' }
    $candidate = $candidate.Remove($extent.StartOffset, $extent.EndOffset - $extent.StartOffset).Insert($extent.StartOffset, $value)
}

if ($changes.Count) {
    $verified = Get-ManifestLayout $candidate $desired.Keys
    foreach ($key in $desired.Keys) {
        $actual = [string[]]$verified.Values[$key]
        if ($actual.Count -ne $expected[$key].Count -or -not $expected[$key].SetEquals($actual)) {
            throw "Failed to reconcile $key in $ManifestPath."
        }
    }
}

$applied = $false
if ($Apply -and $changes.Count -and $PSCmdlet.ShouldProcess($ManifestPath, 'Update manifest exports')) {
    $temp = Join-Path $root ([Path]::GetRandomFileName())
    try {
        [File]::WriteAllText($temp, $candidate, $inputFile.Encoding)
        [File]::Replace($temp, $ManifestPath, [NullString]::Value)
        $applied = $true
    } finally {
        [File]::Delete($temp)
    }
}

[pscustomobject]@{
    NeedsUpdate       = $changes.Count -gt 0
    Applied           = $applied
    Changes           = $changes.ToArray()
    FunctionsToExport = $desired.FunctionsToExport.ToArray()
}
