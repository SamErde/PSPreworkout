function Install-CommandNotFoundUtility {
    <#
    .SYNOPSIS
    Set up WinGet suggestions for commands that PowerShell cannot find.

    .DESCRIPTION
    Requires Windows, PowerShell 7.4 or later and winget.exe on PATH.
    Installs Microsoft.WinGet.CommandNotFound for the current user if missing.
    Reuses an installed version without upgrading it.

    Enables only the required experimental features that are still disabled.
    If any need enabling, restart PowerShell and run this command again.
    Otherwise, the command imports the module if needed.

    To load suggestions in future sessions, add Import-Module Microsoft.WinGet.CommandNotFound
    to your PowerShell profile. This command leaves your profile unchanged.

    .EXAMPLE
    Install-CommandNotFoundUtility -WhatIf

    Preview setup without installing a module or changing PowerShell features.

    .EXAMPLE
    Install-CommandNotFoundUtility -Confirm

    Confirm setup once for the current user.
    #>
    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/Install-CommandNotFoundUtility')]
    param ()

    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    $moduleName = 'Microsoft.WinGet.CommandNotFound'
    if ($PSVersionTable.PSVersion -lt [version]'7.4.0') {
        throw "$moduleName requires PowerShell 7.4 or later."
    }
    if (-not $IsWindows) {
        throw "$moduleName requires Windows."
    }
    if (-not (Get-Command -Name winget.exe -CommandType Application -ErrorAction SilentlyContinue)) {
        throw 'Install WinGet and make sure winget.exe is on PATH before running this command.'
    }

    if (-not $PSCmdlet.ShouldProcess($moduleName, 'Install if missing, enable required features and import when ready for the current user')) {
        return
    }

    # Stop even if a setup command itself cannot be resolved.
    $ErrorActionPreference = 'Stop'

    # Features disappear from the experimental list when they become mainstream.
    $requiredFeatures = 'PSFeedbackProvider', 'PSCommandNotFoundSuggestion'
    $disabledFeatures = @(Get-ExperimentalFeature -ErrorAction Stop | Where-Object {
            $_.Name -in $requiredFeatures -and -not $_.Enabled
        })

    $loadedModule = Get-Module -Name $moduleName -ErrorAction Stop
    if (-not $loadedModule -and -not (Get-Module -Name $moduleName -ListAvailable -ErrorAction Stop)) {
        Install-Module -Name $moduleName -Scope CurrentUser -Force -Confirm:$false -ErrorAction Stop
    }

    if ($disabledFeatures.Count -gt 0) {
        Enable-ExperimentalFeature -Name $disabledFeatures.Name -Scope CurrentUser -Confirm:$false -ErrorAction Stop
        Write-Information -MessageData 'Restart PowerShell and run Install-CommandNotFoundUtility again to load suggestions.' -InformationAction Continue
        return
    }

    if (-not $loadedModule) {
        Import-Module -Name $moduleName -Global -ErrorAction Stop
    }
    Write-Information -MessageData "$moduleName is loaded. To load it in future sessions, add 'Import-Module $moduleName' to your PowerShell profile." -InformationAction Continue
}
