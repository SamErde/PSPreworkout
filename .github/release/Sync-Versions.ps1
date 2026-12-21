# Run from the repository root. Regenerate all copies from the two reviewed versions.
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$Versions = Get-Content -Raw .release-please-manifest.json | ConvertFrom-Json -AsHashtable
$ModuleVersion = $Versions['src/PSPreworkout']
$ScriptVersion = $Versions['Scripts']
if ($Versions.Count -ne 2 -or $ModuleVersion -notmatch '^\d+\.\d+\.\d+$' -or $ScriptVersion -notmatch '^\d+\.\d+\.\d+$') {
    throw 'Expected a module and a script version in .release-please-manifest.json.'
}

function Set-VersionField {
    param([string]$Path, [string]$Pattern, [string]$Value)
    $Content = Get-Content -LiteralPath $Path -Raw
    $Field = [regex]::new($Pattern, 'Multiline')
    if ($Field.Matches($Content).Count -ne 1) {
        throw "Expected exactly one matching version field in $Path ($Pattern)."
    }
    $NewContent = $Field.Replace($Content, '${1}' + $Value)
    if ($Content -cne $NewContent) {
        Set-Content -LiteralPath $Path -Value $NewContent -Encoding utf8NoBOM -NoNewline
    }
}

$Manifest = 'src/PSPreworkout/PSPreworkout.psd1'
$Command = 'src/PSPreworkout/Public/Update-AllTheThings.ps1'
Set-VersionField $Manifest "^( +ModuleVersion += ')\d+\.\d+\.\d+(?=')" $ModuleVersion
Set-VersionField $Manifest "^( +ReleaseNotes += ')[^']+" "See https://github.com/SamErde/PSPreworkout/releases/tag/v$ModuleVersion for release notes."
Set-VersionField 'Scripts/Update-AllTheThings_ScriptInfo.ps1' '^(\.VERSION +)\d+\.\d+\.\d+(?=\r?$)' $ScriptVersion
Set-VersionField $Command '^( +Version: +)\d+\.\d+\.\d+(?=\r?$)' $ScriptVersion
Set-VersionField $Command '(\bv)\d+\.\d+\.\d+(?=\r?$)' $ScriptVersion
Set-VersionField 'docs/Update-AllTheThings.md' '^(Version: +)\d+\.\d+\.\d+(?=\r?$)' $ScriptVersion
& ./Scripts/Update-AllTheThings_Build.ps1
