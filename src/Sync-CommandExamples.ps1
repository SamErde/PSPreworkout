# Refresh only the EXAMPLES section of curated PlatyPS command pages, or check the built site.
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory, ParameterSetName = 'Update')]
    [switch]$Update,

    [Parameter(Mandatory, ParameterSetName = 'Check')]
    [string]$SitePath
)

$ErrorActionPreference = 'Stop'
$Module = Join-Path $PSScriptRoot 'PSPreworkout'
$Commands = (Import-PowerShellDataFile "$Module/PSPreworkout.psd1").FunctionsToExport
$Sources = Get-ChildItem "$Module/Public" -Recurse -Filter '*.ps1' -File
$Section = [regex]::new('(?ms)^## EXAMPLES\n(?:(?!^## ).)*?(?=^## PARAMETERS$)')
foreach ($Name in $Commands) {
    $Source = @($Sources | Where-Object BaseName -CEQ $Name)
    if ($Source.Count -ne 1) { throw "Expected one source file for $Name." }

    # Read the comment-based help without importing the module or running examples.
    $Errors = $null
    $Ast = [System.Management.Automation.Language.Parser]::ParseFile($Source[0].FullName, [ref]$null, [ref]$Errors)
    if ($Errors) { throw "Cannot parse $Name. $Errors" }
    $Function = $Ast.Find({
        param($Node)
        $Node -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $Node.Name -ceq $Name
    }, $false)
    $Examples = $Function.GetHelpContent().Examples
    if (!$Examples.Count) { throw "No examples in $Name." }

    $Page = Join-Path $PSScriptRoot "../docs/$Name.md"
    $Text = (Get-Content -LiteralPath $Page -Raw).Replace("`r`n", "`n")
    if ($Section.Matches($Text).Count -ne 1) { throw "Expected an EXAMPLES section before PARAMETERS in $Page." }
    $Blocks = @()
    $Lines = @('## EXAMPLES', '')
    foreach ($Example in $Examples) {
        # A blank line separates the complete command (possibly multiline) from its explanation.
        $Parts = $Example.Trim().Replace("`r`n", "`n") -split '\n[ \t]*\n', 2
        $Code = $Parts[0]
        $Parsed = [System.Management.Automation.Language.Parser]::ParseInput($Code, [ref]$null, [ref]$Errors)
        $Invocation = $Parsed.Find({
            param($Node)
            $Node -is [System.Management.Automation.Language.CommandAst] -and $Node.GetCommandName() -eq $Name
        }, $true)
        if ($Errors -or !$Invocation) { throw "Check the example in $Name. $Code" }
        $Blocks += $Code
        $Lines += "### EXAMPLE $($Blocks.Count)", '', '```powershell', $Code, '```', ''
        if ($Parts.Count -eq 2) {
            foreach ($Line in $Parts[1] -split "`n") {
                while ($Line.Length -gt 120) {
                    $BreakAt = $Line.LastIndexOf(' ', 120)
                    if ($BreakAt -le 0) { break }
                    $Lines += $Line.Substring(0, $BreakAt)
                    $Line = $Line.Substring($BreakAt + 1)
                }
                $Lines += $Line
            }
            $Lines += ''
        }
    }
    $Expected = $Section.Replace($Text, { ($Lines -join "`n") + "`n" })
    if ($Update) {
        if ($Text -cne $Expected -and $PSCmdlet.ShouldProcess($Page, 'Update examples')) {
            Set-Content -LiteralPath $Page -Value $Expected -NoNewline -Encoding utf8NoBOM
        }
        continue
    }

    if ($Text -cne $Expected) { throw "Stale examples in $Page. Run ./src/Sync-CommandExamples.ps1 -Update." }
    if ($Text -match '(?m)\{\{[^}]*\}\}|\]\(\s*\)|^\[Validate(?:Pattern|Script)\(') {
        throw "Placeholder, empty link or validator in $Page."
    }
    if ($Text -cnotmatch "(?m)^title: $Name$" -or $Text -cnotmatch "(?m)^# $Name$" -or
        [regex]::Matches($Text, '(?m)^# ').Count -ne 1) {
        throw "Expected matching title and single H1 in $Page."
    }

    # Zensical inserts highlighting spans and escapes code. Check the text a reader can copy.
    $Html = Get-Content -LiteralPath (Join-Path $SitePath "$Name/index.html") -Raw
    $Html = $Html -replace '(?s)<!--.*?-->', ''
    if ([regex]::Matches($Html, '(?i)<h1\b').Count -ne 1) { throw "Expected a single rendered H1 for $Name." }
    if ($Html -match '\{\{[^}]*\}\}|href="\s*"') { throw "Placeholder or empty link on the $Name site page." }
    $SectionHtml = [regex]::Match($Html, '(?is)<h2\b[^>]* id="examples"[^>]*>.*?(?=<h2\b)').Value
    $Rendered = [regex]::Matches($SectionHtml, '(?s)<pre\b[^>]*>(.*?)</pre>')
    if ($Rendered.Count -ne $Blocks.Count) { throw "Unexpected rendered example count in $Name." }
    for ($Index = 0; $Index -lt $Blocks.Count; $Index++) {
        $CodeText = $Rendered[$Index].Groups[1].Value -replace '<[^>]+>', ''
        if ([Net.WebUtility]::HtmlDecode($CodeText).Trim().Replace("`r`n", "`n") -cne $Blocks[$Index]) {
            throw "Incorrect rendered example $($Index + 1) in $Name."
        }
    }
}
