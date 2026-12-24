# Run the public command with no access to installed tools or unrelated update stages.
param(
    [string[]]$Available = @(),
    [string]$TestPlatform = 'Linux',
    [int]$ProductType = 1,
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
$Variables = $ExecutionContext.SessionState.PSVariable
$Previous = $Variables.Get('global:LASTEXITCODE')
if ($null -ne $Previous) { $PreviousCode = $Previous.Value }
try {
    $env:PATH = ''
    $env:PSModulePath = [System.IO.Path]::Combine($PSHOME, 'Modules')
    Import-Module -Name Microsoft.PowerShell.Management, Microsoft.PowerShell.Utility
    $PSModuleAutoLoadingPreference = 'None'
    . (Join-Path -Path $PSScriptRoot -ChildPath 'Update-AllTheThings.TestHelpers.ps1')

    $script:Trace = [PSCustomObject]@{
        Calls           = @()
        HostOutput      = @()
        Output          = @()
        Verbose         = @()
        Warnings        = @()
        Information     = @()
        Progress        = @()
        Failure         = $null
        ProductChecks   = 0
        ServerPrompts   = 0
    }

    $Environment = @{
        TestPlatform = $TestPlatform
        Available    = $Available
        ProductType  = $ProductType
        ServerChoice = $ServerChoice
    }

    # Scope every fake to this script, even if a caller already defines that function.
    Set-Item -Path Function:local:Get-PSPreworkoutPlatform -Value { $Environment.TestPlatform }
    Set-Item -Path Function:local:Test-PSPreworkoutCommand -Value { param($Name) $Name -cin $Environment.Available }
    Set-Item -Path Function:local:Get-WindowsProductType -Value {
        $script:Trace.ProductChecks++
        $Environment.ProductType
    }
    Set-Item -Path Function:local:Read-WinGetServerChoice -Value {
        $script:Trace.ServerPrompts++
        $Environment.ServerChoice
    }
    Set-Item -Path Function:local:Invoke-UnattendedNativeCommand -Value {
        param($Name, $ArgumentList)
        $script:Trace.Calls += [PSCustomObject]@{ Name = $Name; Arguments = $ArgumentList }
        if ($Name -ceq $FailTool) { return 23 }
        return 0
    }
    Set-Item -Path Function:local:Invoke-UnattendedPowerShell -Value { throw 'Unexpected PowerShell command.' }
    if (-not $Options.ContainsKey('Only')) {
        $Options.SkipModules = $Options.SkipScripts = $Options.SkipHelp = $true
    }
    Set-Item -Path Function:local:Write-Progress -Value {
        param($CurrentOperation, $PercentComplete, [switch]$Completed)

        if ($Completed) {
            $script:Trace.Progress += 'Completed'
        } else {
            $script:Trace.Progress += "$CurrentOperation ($PercentComplete%)"
        }
    }
    Set-Item -Path Function:local:Out-Default -Value {
        param([Parameter(ValueFromPipeline)][psobject]$InputObject)
        process { $script:Trace.HostOutput += $InputObject }
    }

    # Record attempted tools even when discovery said they were absent.
    foreach ($Tool in 'gh', 'copilot', 'winget') {
        Set-Item -Path "Function:local:$Tool" -Value {
            $Name = $MyInvocation.MyCommand.Name
            $script:Trace.Calls += [PSCustomObject]@{ Name = $Name; Arguments = $args }
            $global:LASTEXITCODE = if ($Name -ceq $FailTool) { 23 } else { 0 }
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
                    $script:Trace.Verbose += $_.Message
                } elseif ($_ -is [System.Management.Automation.WarningRecord]) {
                    $script:Trace.Warnings += $_.Message
                } elseif ($_ -is [System.Management.Automation.InformationRecord]) {
                    $script:Trace.Information += [string]$_.MessageData
                } else {
                    $script:Trace.Output += $_
                }
            }
    } catch {
        if (-not $FailTool) { throw }
        $script:Trace.Failure = $_.Exception.Message
    }
    $script:Trace
} finally {
    $env:PATH = $OriginalPath
    $env:PSModulePath = $OriginalModulePath
    if ($null -eq $Previous) {
        $Variables.Remove('global:LASTEXITCODE')
    } else {
        $Previous.Value = $PreviousCode
    }
}
