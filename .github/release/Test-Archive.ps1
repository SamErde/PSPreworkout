# Smoke test the exact ZIP in a fresh process. The publisher extracts this same ZIP.
[CmdletBinding()]
param([string]$Directory = './src/Archive')

$ErrorActionPreference = 'Stop'
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
$Versions = Get-Content -Raw .release-please-manifest.json | ConvertFrom-Json -AsHashtable
$Version = $Versions['src/PSPreworkout']
$Zip = Join-Path $Directory "PSPreworkout-$Version.zip"
$Destination = Join-Path $Directory 'extracted/PSPreworkout'
Expand-Archive -LiteralPath $Zip -DestinationPath $Destination -ErrorAction Stop
$Manifest = Join-Path $Destination 'PSPreworkout.psd1'
$Data = Import-PowerShellDataFile -LiteralPath $Manifest
if ($Data.ModuleVersion -cne $Version -or !(Test-Path "$Destination/en-US/PSPreworkout-help.xml")) {
    throw 'Incorrect packaged module version or missing external help.'
}
$Module = Import-Module $Manifest -Force -PassThru
if ((Compare-Object $Data.FunctionsToExport @($Module.ExportedFunctions.Keys)) -or
    (Compare-Object $Data.AliasesToExport @($Module.ExportedAliases.Keys))) {
    throw 'The built module does not export the declared functions and aliases.'
}
# An exported command can silently lose its external help if a test shadows it during generation.
$UpdateHelp = Get-Help -Name 'PSPreworkout\Update-AllTheThings' -Full
if (-not $UpdateHelp.Synopsis -or -not $UpdateHelp.Examples.Example) {
    throw 'The packaged module is missing Update-AllTheThings help or examples.'
}
$Info = Test-ScriptFileInfo -Path ./Scripts/Update-AllTheThings.ps1 -ErrorAction Stop
if ([string]$Info.Version -cne $Versions.Scripts) {
    throw 'The standalone script metadata disagrees with the release manifest.'
}
