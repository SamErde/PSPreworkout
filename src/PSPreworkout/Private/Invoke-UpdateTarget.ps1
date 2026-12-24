function Invoke-UpdateTarget {
    <#
    .SYNOPSIS
    Check eligibility and obtain consent for one selected target, recording its outcome.
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [psobject]$Result,

        [Parameter(Mandatory)]
        [string]$Platform,

        [switch]$NonInteractive,
        [switch]$ForwardWhatIf,
        [switch]$AcceptPrompts
    )

    # Each invocation has its own ShouldProcess state. Yes to All for modules cannot approve WinGet.
    $name = $Result.Target
    $native = @{ NonInteractive = $NonInteractive }
    $requiredPlatform = $null
    switch ($name) {
        'Modules' {
            $tool = 'Get-InstalledModule'
            $operation = 'Updating PowerShell Modules'
            $percent = 1
        }
        'Scripts' {
            $tool = 'Update-Script'
            $operation = 'Updating PowerShell Scripts'
            $percent = 65
        }
        'Help' {
            $tool = 'Update-Help'
            $operation = 'Updating PowerShell Help'
            $percent = 70
        }
        'WinGet' {
            $requiredPlatform = 'Windows'
            $tool = 'winget'
            $operation = 'Updating WinGet Packages'
            $percent = 80
            $run = {
                $arguments = @('upgrade', '--silent', '--scope', 'user', '--accept-package-agreements', '--accept-source-agreements', '--all')
                if ($NonInteractive) { $arguments += '--disable-interactivity' }
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList $arguments -FailureMessage 'WinGet package upgrade' @native
            }
        }
        { $_ -in 'Apt', 'Dnf' } {
            $requiredPlatform = 'Linux'
            $tool = $name.ToLowerInvariant()
            $operation = "Updating $tool packages"
            $percent = 80
            $run = {
                Invoke-LinuxPackageUpdate -Name $tool -AcceptPrompts:$AcceptPrompts @native
            }
        }
        'MacOS' {
            $requiredPlatform = 'macOS'
            $tool = 'softwareupdate'
            $operation = 'Listing macOS software updates'
            $percent = 80
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList '-l' -FailureMessage 'macOS software update query' @native
            }
        }
        'Homebrew' {
            $requiredPlatform = 'macOS'
            $tool = 'brew'
            $operation = 'Updating Homebrew packages'
            $percent = 85
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'update' -FailureMessage 'Homebrew update' @native
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'upgrade' -FailureMessage 'Homebrew upgrade' @native
            }
        }
        'GitHubCLI' {
            $tool = 'gh'
            $operation = 'Updating GitHub CLI Extensions'
            $percent = 90
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'extension', 'upgrade', '--all' -FailureMessage 'GitHub CLI extension upgrade' @native
            }
        }
        'Copilot' {
            $tool = 'copilot'
            $operation = 'Updating GitHub Copilot CLI'
            $percent = 95
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'update' -FailureMessage 'GitHub Copilot CLI update' @native
            }
        }
        'Chocolatey' {
            $tool = 'choco'
            $operation = 'Updating Chocolatey Packages'
            $percent = 98
            $run = {
                $flags = @('-y', '--limit-output', '--accept-license', '--no-color')
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList (@('upgrade', 'chocolatey') + $flags) -FailureMessage 'Chocolatey self-update' @native
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList (@('upgrade', 'all') + $flags) -FailureMessage 'Chocolatey package update' @native
            }
        }
        default { throw "Unknown update target '$name'." }
    }

    $isPowerShell = $name -in 'Modules', 'Scripts', 'Help'
    if ($requiredPlatform -and $Platform -ne $requiredPlatform) {
        $Result.Message = "Requires $requiredPlatform."
    } elseif (-not (Test-PSPreworkoutCommand -Name $tool -ApplicationOnly:($NonInteractive -and -not $isPowerShell) -NonInteractive:$NonInteractive)) {
        $Result.Message = "$tool was not found."
    } elseif ($name -eq 'Modules' -and -not (Test-PSPreworkoutCommand -Name 'Update-Module' -NonInteractive:$NonInteractive)) {
        $Result.Message = 'Update-Module was not found.'
    }
    if ($Result.Message) {
        if ($isPowerShell) {
            Write-Warning "Skipping $name. $($Result.Message)"
        } else {
            Write-Verbose "$operation was skipped because $($Result.Message)"
        }
        return
    }

    if ($NonInteractive) {
        if ($name -in 'Apt', 'Dnf' -and -not $AcceptPrompts) {
            $Result.Message = 'Linux upgrades require -AcceptPrompts in unattended mode.'
        } elseif ($name -in 'Homebrew', 'Copilot') {
            $Result.Message = 'This tool may prompt for input. Run it interactively.'
        } elseif ($name -eq 'Chocolatey' -and -not (Test-IsElevated -Detailed:$false)) {
            $Result.Message = 'Unattended Chocolatey updates require elevation.'
        }
    }

    if ($name -eq 'WinGet' -and -not $WhatIfPreference) {
        $productType = Get-WindowsProductType
        if ("$productType" -notin '1', '2', '3') {
            $Result.Message = 'Unable to identify the Windows product type.'
        } elseif ($productType -ne 1) {
            $operation += ' on Windows Server'
            $noPrompt = $NonInteractive -or ($PSBoundParameters.ContainsKey('Confirm') -and -not $PSBoundParameters['Confirm'])
            if (-not $AcceptPrompts -and $noPrompt) {
                $Result.Message = 'Windows Server requires -AcceptPrompts when prompting is disabled.'
            } elseif (-not $AcceptPrompts -and $ConfirmPreference -notin 'Low', 'Medium') {
                Write-Warning 'This is a server and updates could affect production systems.'
                if ((Read-WinGetServerChoice) -ne 0) {
                    $Result.Message = 'Server update declined.'
                    return
                }
            }
        }
    }
    if ($Result.Message) {
        Write-Warning "Skipping $name. $($Result.Message)"
        return
    }

    if (-not $NonInteractive) {
        Write-UpdateAllTheThingsProgress -CurrentOperation $operation -PercentComplete $percent
    }

    # Preview the whole module stage without starting PowerShellGet provider discovery.
    if ($name -ne 'Modules' -or $WhatIfPreference) {
        if (-not $PSCmdlet.ShouldProcess($name, $operation)) {
            if ($WhatIfPreference) {
                $Result.Status = 'WhatIf'
                $Result.Message = $operation
            } else {
                $Result.Message = 'Declined.'
            }
            return
        }
    }
    if (-not $NonInteractive) { Write-Information $operation -InformationAction Continue }
    if ($isPowerShell) {
        $confirmModules = $name -eq 'Modules' -and $ConfirmPreference -in 'Low', 'Medium'
        Invoke-PowerShellUpdate -Result $Result -NonInteractive:$NonInteractive -Confirm:$confirmModules `
            -WhatIf:$WhatIfPreference -ForwardWhatIf:$ForwardWhatIf -ErrorAction $ErrorActionPreference
    } else {
        & $run
        $Result.Status = 'Completed'
        $Result.Message = $operation
    }
}
