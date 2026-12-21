# Run from the repository root. Regenerate all copies from the two reviewed versions.
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'
$Versions = Get-Content -Raw -LiteralPath .release-please-manifest.json | ConvertFrom-Json -AsHashtable
$ModuleVersion = $Versions['src/PSPreworkout']
$ScriptVersion = $Versions['Scripts']
$StableVersion = '\A(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}\z'
if ($Versions.Count -ne 2 -or $ModuleVersion -isnot [string] -or $ScriptVersion -isnot [string] -or
    $ModuleVersion -cnotmatch $StableVersion -or $ScriptVersion -cnotmatch $StableVersion) {
    throw 'Expected a module and a script version in .release-please-manifest.json.'
}

function Set-VersionField {
    # .SYNOPSIS
    # Replace one unambiguous version field, preserving the file's line endings.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Pattern,
        [Parameter(Mandatory)][string]$Value
    )

    $Content = Get-Content -LiteralPath $Path -Raw
    $Field = [regex]::new($Pattern, 'Multiline')
    if ($Field.Matches($Content).Count -ne 1) {
        throw "Expected exactly one matching version field in $Path ($Pattern)."
    }
    $NewContent = $Field.Replace($Content, '${1}' + $Value)
    if ($Content -cne $NewContent -and $PSCmdlet.ShouldProcess($Path, 'Synchronize version field')) {
        Set-Content -LiteralPath $Path -Value $NewContent -Encoding utf8NoBOM -NoNewline
    }
}

$Manifest = 'src/PSPreworkout/PSPreworkout.psd1'
$Command = 'src/PSPreworkout/Public/Update-AllTheThings.ps1'
$ScriptInfo = 'Scripts/Update-AllTheThings_ScriptInfo.ps1'
$Standalone = 'Scripts/Update-AllTheThings.ps1'
$Help = 'docs/Update-AllTheThings.md'

# A deleted output would be recreated as untracked and escape the workflow's diff.
foreach ($Path in $Manifest, $Command, $ScriptInfo, $Standalone, $Help) {
    $File = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    if ($File -isnot [System.IO.FileInfo] -or $File.LinkType) {
        throw "Expected a regular release file at $Path."
    }
}

Set-VersionField -Path $Manifest -Pattern "^( +ModuleVersion += ')\d+\.\d+\.\d+(?=')" -Value $ModuleVersion
Set-VersionField -Path $Manifest -Pattern "^( +ReleaseNotes += ')[^']+" -Value "See https://github.com/SamErde/PSPreworkout/releases/tag/v$ModuleVersion for release notes."
Set-VersionField -Path $ScriptInfo -Pattern '^(\.VERSION +)\d+\.\d+\.\d+(?=\r?$)' -Value $ScriptVersion
Set-VersionField -Path $Command -Pattern '^( +Version: +)\d+\.\d+\.\d+(?=\r?$)' -Value $ScriptVersion
Set-VersionField -Path $Command -Pattern '(\bv)\d+\.\d+\.\d+(?=\r?$)' -Value $ScriptVersion
Set-VersionField -Path $Help -Pattern '^(Version: +)\d+\.\d+\.\d+(?=\r?$)' -Value $ScriptVersion
if ($PSCmdlet.ShouldProcess($Standalone, 'Regenerate standalone script')) {
    & ./Scripts/Update-AllTheThings_Build.ps1
}
