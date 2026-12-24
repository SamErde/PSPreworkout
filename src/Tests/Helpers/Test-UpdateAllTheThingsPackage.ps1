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

# Advertise the tools for discovery, but record even attempts caught by the package.
$script:UpdateAttempts = @()
$UpdateCommands = @(
    'Set-PSRepository', 'Set-PSResourceRepository', 'Update-Module', 'Update-Script', 'Update-Help'
    'id', 'groups', 'winget', 'apt', 'dnf', 'sudo', 'softwareupdate', 'brew', 'gh', 'copilot', 'choco'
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
$global:LASTEXITCODE = 37
$Elevation = @(Test-IsElevated *>&1)
if ($Elevation.Count -ne 1 -or $Elevation[0] -isnot [bool] -or $global:LASTEXITCODE -ne 37) {
    throw 'The packaged elevation check must return one Boolean and preserve the native exit code.'
}

$Detail = & {
    $VerbosePreference = 'Inquire'
    Set-Item -Path Function:Write-Verbose -Value { throw 'Unexpected profile command lookup.' }
    Test-IsElevated -Detailed 4>$null
}
if ($Detail.Status -eq 'Unknown' -or $Detail.IsElevated -ne $Elevation[0]) {
    throw 'The packaged elevation check could not confirm the same result with an empty PATH.'
}

if ($PSVersionTable.PSEdition -ne 'Desktop' -and -not $IsWindows) {
    $ExpectedUid = & /usr/bin/id -u
    if ($LASTEXITCODE -ne 0 -or $ExpectedUid -notmatch '^[0-9]+$') {
        throw 'Cannot establish the expected effective UID.'
    }
    # Array matches do not update $Matches. A previous capture must never supply the UID.
    $WithProfile = & {
        $PSDefaultParameterValues = @{
            'Get-Content:ReadCount' = 0
            'Get-Content:Encoding'  = { $null = & /usr/bin/id -u; 'utf8' }
        }
        $global:LASTEXITCODE = 37
        $null = 'previous' -match 'previous'
        Test-IsElevated -Detailed
    }
    if ($global:LASTEXITCODE -ne 37) {
        throw 'An inherited parameter default changed the native exit code during elevation detection.'
    }
    if ($WithProfile.EffectiveUid -ne [uint32]$ExpectedUid -or $Detail.EffectiveUid -ne [uint32]$ExpectedUid) {
        throw 'The packaged elevation check returned the wrong effective UID.'
    }
}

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
