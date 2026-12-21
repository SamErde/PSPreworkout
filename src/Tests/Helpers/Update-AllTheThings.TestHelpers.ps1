$BuildScriptPath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\..\Scripts\Update-AllTheThings_Build.ps1'
foreach ($SourcePath in (& $BuildScriptPath -ListSourcePaths)) {
    . $SourcePath
}

# Only the module tests load telemetry. The standalone package must work without it.
. (Join-Path -Path $PSScriptRoot -ChildPath '..\..\PSPreworkout\Private\Write-PSPreworkoutTelemetry.ps1')
