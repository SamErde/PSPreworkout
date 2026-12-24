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

if ($Messages[-1] -notmatch '^Completed 0, skipped 0, previewed [1-9][0-9]*, failed 0\.$') {
    throw "Unexpected preview summary. $($Messages[-1])"
}

$WhatIfPreference = $true
$PSDefaultParameterValues = @{ 'Invoke-UpdateTarget:WhatIf' = $false }
$Preview = @(Update-AllTheThings -Only Modules, GitHubCLI, Copilot, Chocolatey -PassThru 6>$null)
$WhatIfPreference = $false
if (($Preview.Target -join ',') -ne 'Modules,GitHubCLI,Copilot,Chocolatey' -or
    ($Preview.Status -join ',') -ne 'WhatIf,WhatIf,WhatIf,WhatIf' -or $script:UpdateAttempts.Count) {
    throw 'Unexpected package behavior under inherited WhatIf.'
}

# WhatIf and platform checks skip some calls, including native updates.
# Use source filenames only to identify private commands referenced by the package.
$PackageFile = (Get-Item -LiteralPath $PackagePath).FullName
$PackageAst = [System.Management.Automation.Language.Parser]::ParseFile($PackageFile, [ref]$null, [ref]$null)
$CommandNames = $PackageAst.FindAll({
    param($Node)
    $Node -is [System.Management.Automation.Language.CommandAst]
}, $true) | ForEach-Object { $_.GetCommandName() }

$PrivatePath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\PSPreworkout\Private'
$Helpers = Get-ChildItem -LiteralPath $PrivatePath -File -Filter '*.ps1' -ErrorAction Stop |
    Where-Object { $_.BaseName -ne 'Write-PSPreworkoutTelemetry' -and $_.BaseName -in $CommandNames }
if (-not $Helpers) {
    throw "No referenced private helpers found in '$PrivatePath'."
}
foreach ($Helper in $Helpers) {
    $Command = Get-Command -Name $Helper.BaseName -CommandType Function -ErrorAction Stop
    if ($Command.ScriptBlock.File -ne $PackageFile) {
        throw "Expected '$($Helper.BaseName)' to come from '$PackageFile'."
    }
}

'Verified Update-AllTheThings package'
