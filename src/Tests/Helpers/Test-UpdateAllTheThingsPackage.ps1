[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$PackagePath,

    [Parameter(Mandatory)]
    [version]$ExpectedVersion
)

$ErrorActionPreference = 'Stop'
$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

# Keep installed modules and native commands out of this child process.
$env:PSModulePath = [System.IO.Path]::Combine($PSHOME, 'Modules')
Import-Module -Name Microsoft.PowerShell.Management, Microsoft.PowerShell.Utility
$PSModuleAutoLoadingPreference = 'None'
$env:PATH = ''

Set-Item -Path Function:Get-InstalledModule -Value {
    [PSCustomObject]@{ Name = 'PackageTest'; Version = [version]'1.0.0' }
}

# Test-IsElevated checks the exit code of id on Unix.
Set-Item -Path Function:id -Value { '1001' }
$LASTEXITCODE = 0

# Advertise the tools for discovery, but record even attempts caught by the package.
$script:UpdateAttempts = @()
$UpdateCommands = @(
    'Set-PSRepository', 'Set-PSResourceRepository', 'Update-Module', 'Update-Script', 'Update-Help'
    'winget', 'apt', 'dnf', 'sudo', 'softwareupdate', 'brew', 'gh', 'copilot', 'choco'
)
foreach ($Name in $UpdateCommands) {
    Set-Item -Path "Function:$Name" -Value {
        $script:UpdateAttempts += $MyInvocation.MyCommand.Name
        throw "Unexpected call to $($MyInvocation.MyCommand.Name) under WhatIf."
    }
}

. $PackagePath
if (Get-Command -Name Write-PSPreworkoutTelemetry -ErrorAction SilentlyContinue) {
    throw 'The standalone package must not load the telemetry helper.'
}
Get-Command -Name Update-AllTheThings -CommandType Function | Out-Null
Test-IsElevated | Out-Null

$Notes = (Get-Help -Name Update-AllTheThings -Full).AlertSet.Alert.Text -join "`n"
$Messages = @(
    Update-AllTheThings -WhatIf -IncludeChocolatey -ErrorAction Stop 6>&1 |
        ForEach-Object { [string]$_ }
)
if ($script:UpdateAttempts.Count) {
    throw "Attempted updates under WhatIf via $($script:UpdateAttempts -join ', ')."
}

$VersionPattern = [regex]::Escape($ExpectedVersion.ToString())
if ($Notes -notmatch "(?m)^[ \t]*Version:[ \t]+$VersionPattern[ \t]*\r?$") {
    throw "Expected version $ExpectedVersion in command help. Got $Notes"
}
if ($Messages[0] -notmatch "(?m)\bv$VersionPattern[ \t]*\r?$") {
    throw "Expected version $ExpectedVersion in the runtime banner. Got $($Messages[0])"
}

foreach ($Message in @(
    '[2] Updating 1 PowerShell Modules'
    '[7] Updating GitHub CLI Extensions'
    '[8] Updating GitHub Copilot CLI'
    '[9] Updating Chocolatey Packages'
    'Done.'
)) {
    if ($Messages -notcontains $Message) {
        throw "Missing package output '$Message'."
    }
}

'Verified Update-AllTheThings package'
