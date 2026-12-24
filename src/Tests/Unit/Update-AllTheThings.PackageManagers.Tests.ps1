BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Update-AllTheThings.TestHelpers.ps1')
}

Describe 'Update-AllTheThings package managers' {
    BeforeEach {
        $script:AvailableCommands = @('apt', 'dnf', 'choco', 'softwareupdate', 'brew')
        Mock Test-PSPreworkoutCommand { $Name -in $script:AvailableCommands }
        Mock Get-PSPreworkoutPlatform { 'Linux' }
        Mock Test-IsElevated { $true }
        Mock Invoke-UpdateNativeCommand
        Mock Write-Host
        Mock Write-Information
        Mock Write-Warning
        Mock Write-Progress
    }

    It 'requests Booleans even when a profile defaults elevation checks to detailed output' {
        $PSDefaultParameterValues = @{ 'Test-IsElevated:Detailed' = $true }
        Mock Test-IsElevated {
            if ($Detailed) { return [PSCustomObject]@{ IsElevated = $false } }
            return $false
        }

        Update-AllTheThings -Only Apt -Confirm:$false
        $Result = Update-AllTheThings -Only Chocolatey -NonInteractive -PassThru

        Should -Invoke Invoke-UpdateNativeCommand -Exactly 2 -ParameterFilter { $Name -eq 'sudo' }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0 -ParameterFilter { $Name -eq 'choco' }
        $Result.Status | Should -Be 'Skipped'
        $Result.Message | Should -Match 'elevation'
    }

    It 'runs only apt as root with acceptance' {
        Update-AllTheThings -Only Apt -AcceptPrompts -NonInteractive
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 2
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            $Name -eq 'apt' -and $NonInteractive -and ($ArgumentList -join ' ') -eq 'update'
        }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            $Name -eq 'apt' -and $NonInteractive -and ($ArgumentList -join ' ') -eq 'upgrade -y'
        }
    }

    It 'keeps interactive sudo for dnf and does not assume consent' {
        Mock Test-IsElevated { $false }
        Update-AllTheThings -Only Dnf -Confirm:$false
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            $Name -eq 'sudo' -and ($ArgumentList -join ' ') -eq 'dnf update'
        }
    }

    It 'requires consent before running either Linux updater unattended' {
        $Results = Update-AllTheThings -Only Apt, Dnf -NonInteractive -PassThru
        $Results.Status | Should -Be @('Skipped', 'Skipped')
        $Results[0].Message | Should -Match 'AcceptPrompts'
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
        Should -Invoke Test-IsElevated -Exactly 0
    }

    It 'prevents sudo and debconf prompts on an approved Linux run' {
        Mock Test-IsElevated { $false }
        Update-AllTheThings -Only Apt, Dnf -AcceptPrompts -NonInteractive
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 3 -ParameterFilter { $Name -eq 'sudo' -and $NonInteractive }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            ($ArgumentList -join ' ') -eq '-n DEBIAN_FRONTEND=noninteractive apt update'
        }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            ($ArgumentList -join ' ') -eq '-n DEBIAN_FRONTEND=noninteractive apt upgrade -y'
        }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            ($ArgumentList -join ' ') -eq '-n dnf update -y'
        }
    }

    It 'does not invoke package managers during WhatIf' {
        $Results = Update-AllTheThings -Only Apt, Dnf -WhatIf -PassThru
        $Results.Status | Should -Be @('WhatIf', 'WhatIf')
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'does not inspect elevation for unavailable tools' {
        $script:AvailableCommands = @()
        Update-AllTheThings -Only Apt, Dnf
        Should -Invoke Test-IsElevated -Exactly 0
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'lists system updates and upgrades Homebrew on macOS' {
        Mock Get-PSPreworkoutPlatform { 'macOS' }
        Update-AllTheThings -Only MacOS, Homebrew -Confirm:$false
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 3
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter { $Name -eq 'softwareupdate' -and $ArgumentList[0] -eq '-l' }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter { $Name -eq 'brew' -and $ArgumentList[0] -eq 'update' }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter { $Name -eq 'brew' -and $ArgumentList[0] -eq 'upgrade' }
    }

    It 'skips Homebrew and unelevated Chocolatey unattended' {
        Mock Get-PSPreworkoutPlatform { 'macOS' }
        Mock Test-IsElevated { $false }
        $Results = Update-AllTheThings -Only Homebrew, Chocolatey -PassThru -NonInteractive
        $Results.Status | Should -Be @('Skipped', 'Skipped')
        $Results[1].Message | Should -Match 'elevation'
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'opts in to Chocolatey without writing global settings using <Mode>' -ForEach @(
        @{ Mode = 'Only'; Options = @{ Only = 'Chocolatey'; NonInteractive = $true } }
        @{ Mode = 'IncludeChocolatey'; Options = @{ IncludeChocolatey = $true; SkipModules = $true; SkipScripts = $true; SkipHelp = $true } }
    ) {
        $script:AvailableCommands = @('choco')
        Update-AllTheThings @Options
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 2
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            ($ArgumentList -join ' ') -eq 'upgrade chocolatey -y --limit-output --accept-license --no-color'
        }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter {
            ($ArgumentList -join ' ') -eq 'upgrade all -y --limit-output --accept-license --no-color'
        }
    }

    It 'keeps Chocolatey opt-in' {
        $script:AvailableCommands = @('choco')
        Update-AllTheThings -SkipModules -SkipScripts -SkipHelp
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }
}
