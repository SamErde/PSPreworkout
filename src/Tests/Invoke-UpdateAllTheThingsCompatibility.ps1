<#
.SYNOPSIS
Runs the focused cross-platform compatibility tests for PSPreworkout commands and Update-AllTheThings.

.DESCRIPTION
Installs the supported Pester version when necessary and runs the focused test
files used by the cross-platform GitHub Actions matrix.
#>

[CmdletBinding()]
param()

# Keep focused local and CI compatibility runs out of usage analytics.
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

$PesterVersion = [version]'5.9.1'
if ($PSVersionTable.PSEdition -eq 'Desktop') {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
}

$InstalledPester = Get-Module -ListAvailable -Name Pester |
    Where-Object Version -EQ $PesterVersion |
    Select-Object -First 1

if (-not $InstalledPester) {
    Install-Module -Name Pester -RequiredVersion $PesterVersion -Scope CurrentUser -Force -SkipPublisherCheck -ErrorAction Stop
}

Import-Module -Name Pester -RequiredVersion $PesterVersion -Force -ErrorAction Stop

$Configuration = New-PesterConfiguration
$Configuration.Run.Path = @(
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\EditorCommands.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Get-EnvironmentVariable.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Get-HashtableValueType.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Get-PowerShellPortable.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Get-PSProfile.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Install-WinGet.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Set-EnvironmentVariable.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Test-IsElevated.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.Contract.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.Cli.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.WinGet.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.Orchestration.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.PackageManagers.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.PowerShell.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.Helpers.Tests.ps1')
    (Join-Path -Path $PSScriptRoot -ChildPath 'Unit\Update-AllTheThings.Package.Tests.ps1')
)
$Configuration.Run.Exit = $true
$Configuration.Output.Verbosity = 'Detailed'

Invoke-Pester -Configuration $Configuration
