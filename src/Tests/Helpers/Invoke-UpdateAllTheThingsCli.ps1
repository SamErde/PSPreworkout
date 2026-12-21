# Run the public command with no access to installed tools or unrelated update stages.
param(
    [string[]]$Available = @(),
    [string]$TestPlatform = 'Linux',
    [string]$Caption = 'Microsoft Windows 11 Pro',
    [int]$ServerChoice = 1,
    [string]$FailTool,
    [hashtable]$Options = @{}
)

$env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
$ErrorActionPreference = 'Stop'
$ConfirmPreference = 'High'
$WhatIfPreference = $false
$OriginalPath = $env:PATH
$OriginalModulePath = $env:PSModulePath
try {
    $env:PATH = ''
    $env:PSModulePath = [System.IO.Path]::Combine($PSHOME, 'Modules')
    Import-Module -Name Microsoft.PowerShell.Management, Microsoft.PowerShell.Utility
    $PSModuleAutoLoadingPreference = 'None'
    . (Join-Path -Path $PSScriptRoot -ChildPath 'Update-AllTheThings.TestHelpers.ps1')

    $Result = [PSCustomObject]@{
        Calls           = @()
        HostOutput      = @()
        Output          = @()
        Verbose         = @()
        Warnings        = @()
        Information     = @()
        Progress        = @()
        Failure         = $null
        ChocolateyCalls = 0
        CaptionChecks   = 0
        ServerPrompts   = 0
    }

    $Environment = @{
        TestPlatform = $TestPlatform
        Available    = $Available
        Caption      = $Caption
        ServerChoice = $ServerChoice
    }

    # Scope every fake to this script, even if a caller already defines that function.
    Set-Item -Path Function:local:Get-PSPreworkoutPlatform -Value { $Environment.TestPlatform }
    Set-Item -Path Function:local:Test-PSPreworkoutCommand -Value { param($Name) $Name -cin $Environment.Available }
    Set-Item -Path Function:local:Get-WindowsOperatingSystemCaption -Value {
        $Result.CaptionChecks++
        $Environment.Caption
    }
    Set-Item -Path Function:local:Read-WinGetServerChoice -Value {
        $Result.ServerPrompts++
        $Environment.ServerChoice
    }
    foreach ($Stage in 'Set-UpdateRepositoryTrust', 'Update-PowerShellArtifact', 'Update-LinuxPackage', 'Update-MacOSPackage') {
        Set-Item -Path "Function:local:$Stage" -Value {}
    }
    Set-Item -Path Function:local:Update-ChocolateyPackage -Value { $Result.ChocolateyCalls++ }
    Set-Item -Path Function:local:Write-Progress -Value {
        param($CurrentOperation, $PercentComplete, [switch]$Completed)

        if ($Completed) {
            $Result.Progress += 'Completed'
        } else {
            $Result.Progress += "$CurrentOperation ($PercentComplete%)"
        }
    }
    Set-Item -Path Function:local:Out-Host -Value { process { $Result.HostOutput += $_ } }

    # Record attempted tools even when discovery said they were absent.
    foreach ($Tool in 'gh', 'copilot', 'winget') {
        Set-Item -Path "Function:local:$Tool" -Value {
            $Name = $MyInvocation.MyCommand.Name
            $Result.Calls += [PSCustomObject]@{ Name = $Name; Arguments = $args }
            $Code = if ($Name -ceq $FailTool) { 23 } else { 0 }
            Set-Variable -Scope 1 -Name LASTEXITCODE -Value $Code -WhatIf:$false -Confirm:$false
            "stdout from $Name"
        }
        if ((Get-Command -Name $Tool).CommandType -ne 'Function') {
            throw "Refusing to run with a command shadowing the $Tool test function."
        }
    }

    # Capture output as it arrives, including anything written before a terminating error.
    try {
        Update-AllTheThings @Options -ErrorAction Continue -Verbose 2>&1 3>&1 4>&1 6>&1 |
            ForEach-Object {
                if ($_ -is [System.Management.Automation.VerboseRecord]) {
                    $Result.Verbose += $_.Message
                } elseif ($_ -is [System.Management.Automation.WarningRecord]) {
                    $Result.Warnings += $_.Message
                } elseif ($_ -is [System.Management.Automation.InformationRecord]) {
                    $Result.Information += [string]$_.MessageData
                } else {
                    $Result.Output += $_
                }
            }
    } catch {
        if (-not $FailTool) { throw }
        $Result.Failure = $_.Exception.Message
    }
    $Result
} finally {
    $env:PATH = $OriginalPath
    $env:PSModulePath = $OriginalModulePath
}
