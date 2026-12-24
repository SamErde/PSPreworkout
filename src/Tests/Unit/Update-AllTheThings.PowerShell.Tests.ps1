BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Update-AllTheThings.TestHelpers.ps1')
}

Describe 'Update-AllTheThings PowerShell updates' {
    BeforeEach {
        $script:AvailableCommands = @('Get-InstalledModule', 'Update-Module', 'Update-Script', 'Update-Help')
        Mock Test-PSPreworkoutCommand { $Name -in $script:AvailableCommands }
        Mock Get-InstalledModule {
            @(
                [PSCustomObject]@{ Name = 'StableModule'; Version = [version]'1.2.3' }
                [PSCustomObject]@{ Name = 'PreviewModule'; Version = '2.0.0-preview1' }
            )
        }
        Mock Update-Module
        Mock Update-Script
        Mock Update-Help
        Mock Get-Culture { [cultureinfo]'en-US' }
        Mock Write-Information
        Mock Write-Host
        Mock Write-Warning
        Mock Write-Progress
        Mock Invoke-UnattendedPowerShell { throw 'Unexpected unattended command.' }
    }

    It 'updates stable modules, scripts and help without changing trust' {
        $Results = Update-AllTheThings -Only Modules, Scripts, Help -PassThru -Confirm:$false
        $Results.Status | Should -Be @('Completed', 'Completed', 'Completed')
        $Results[0].Message | Should -Match 'skipped 1'
        Should -Invoke Update-Module -Exactly 1 -ParameterFilter { $Name -eq 'StableModule' }
        Should -Invoke Update-Module -Exactly 0 -ParameterFilter { $Name -eq 'PreviewModule' }
        Should -Invoke Update-Script -Exactly 1
        Should -Invoke Update-Help -Exactly 1
        Should -Invoke Test-PSPreworkoutCommand -Exactly 0 -ParameterFilter { $Name -like 'Set-PS*' }
    }

    It 'passes an explicit preview override to providers without tripping wildcard defaults' {
        $PSDefaultParameterValues = @{ '*:Confirm' = $true; '*:WhatIf' = $true }
        try {
            $Results = Update-AllTheThings -Only Modules, Scripts, Help -PassThru -WhatIf:$false -Confirm:$false
        } finally {
            $PSDefaultParameterValues = @{}
        }
        $Results.Status | Should -Be @('Completed', 'Completed', 'Completed')
        Should -Invoke Update-Module -Exactly 1 -ParameterFilter { $PesterBoundParameters.ContainsKey('WhatIf') -and -not $WhatIf }
        Should -Invoke Update-Script -Exactly 1 -ParameterFilter { $PesterBoundParameters.ContainsKey('WhatIf') -and -not $WhatIf }
        Should -Invoke Update-Help -Exactly 1 -ParameterFilter { $PesterBoundParameters.ContainsKey('WhatIf') -and -not $WhatIf }
    }

    It 'passes a wrapper preview override across the provider boundary' {
        function Invoke-Wrapper {
            [CmdletBinding(SupportsShouldProcess)]
            [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Verify inherited preview preferences.')]
            param()
            Update-AllTheThings -Only Scripts -PassThru -Confirm:$false
        }

        $PreviousPreference = $global:WhatIfPreference
        try {
            $global:WhatIfPreference = $true
            $Result = Invoke-Wrapper -WhatIf:$false
        } finally {
            $global:WhatIfPreference = $PreviousPreference
        }
        $Result.Status | Should -Be 'Completed'
        Should -Invoke Update-Script -Exactly 1 -ParameterFilter { $PesterBoundParameters.ContainsKey('WhatIf') -and -not $WhatIf }
    }

    It 'does not start PowerShellGet during preview' {
        Update-AllTheThings -Only Modules, Scripts, Help -WhatIf
        Should -Invoke Get-InstalledModule -Exactly 0
        Should -Invoke Update-Module -Exactly 0
        Should -Invoke Update-Script -Exactly 0
        Should -Invoke Update-Help -Exactly 0
    }

    It 'skips unavailable module and script tooling with explicit warnings' {
        $script:AvailableCommands = @()
        $Results = Update-AllTheThings -Only Modules, Scripts -PassThru
        $Results.Status | Should -Be @('Skipped', 'Skipped')
        Should -Invoke Write-Warning -Exactly 2
        Should -Invoke Update-Module -Exactly 0
        Should -Invoke Update-Script -Exactly 0
    }

    It 'surfaces non-terminating help errors as failures without a false success summary' {
        Mock Update-Help { Write-Error 'Broken help' }
        $Results = Update-AllTheThings -Only Help -PassThru -ErrorAction Continue
        $Results.Status | Should -Be 'Failed'
        $Results.Message | Should -Match 'Broken help'
        Should -Invoke Write-Host -Exactly 1 -ParameterFilter { "$Object" -match 'failed 1' }
    }

    It 'stops on errors emitted by <Command> despite a provider overriding ErrorAction' -ForEach @(
        @{ Command = 'Update-Script'; Target = 'Scripts' }
        @{ Command = 'Get-InstalledModule'; Target = 'Modules' }
        @{ Command = 'Update-Module'; Target = 'Modules' }
    ) {
        Mock $Command { Write-Error 'Provider failure' -ErrorAction Continue }
        $script:statuses = @()
        {
            Update-AllTheThings -Only $Target, Help -PassThru -Confirm:$false -ErrorAction Stop |
                ForEach-Object { $script:statuses += $_.Status }
        } | Should -Throw '*Provider failure*'
        $script:statuses | Should -Be @('Failed', 'Skipped')
        Should -Invoke Update-Help -Exactly 0

        $Results = Update-AllTheThings -Only $Target, Help -PassThru -Confirm:$false -ErrorAction Continue
        $Results.Status | Should -Be @('Failed', 'Completed')
    }

    It 'streams failures and cleans both progress records under <Policy> Stop' -ForEach @(
        @{ Policy = 'ErrorAction' }
        @{ Policy = 'WarningAction' }
    ) {
        $options = @{ $Policy = 'Stop' }
        Mock Update-Module { throw 'Broken module' }
        $PSDefaultParameterValues = @{ '*:ErrorAction' = 'Continue' }
        $script:statuses = @()
        {
            Update-AllTheThings -Only Modules, Help @options -PassThru |
                ForEach-Object { $script:statuses += $_.Status }
        } | Should -Throw '*Broken module*'
        $script:statuses | Should -Be @('Failed', 'Skipped')
        Should -Invoke Update-Help -Exactly 0
        Should -Invoke Write-Progress -Exactly 1 -ParameterFilter { $Completed -and $Id -eq 1 }
        Should -Invoke Write-Progress -Exactly 1 -ParameterFilter { $Completed -and $Id -eq 0 }
    }

    It 'uses a hostless session for discovery and each approved command unattended' {
        Mock Invoke-UnattendedPowerShell {
            if ($Name -eq 'Get-InstalledModule') { [PSCustomObject]@{ Name = 'TestModule'; Version = '2.1.0' } }
        }
        Mock Get-Culture { [cultureinfo]::InvariantCulture }
        $Results = Update-AllTheThings -Only Modules, Scripts, Help -NonInteractive -PassThru
        $Results.Status | Should -Be @('Completed', 'Completed', 'Completed')
        Should -Invoke Invoke-UnattendedPowerShell -Exactly 4
        Should -Invoke Invoke-UnattendedPowerShell -Exactly 1 -ParameterFilter {
            $Name -eq 'Update-Module' -and $Parameters.Name -eq 'TestModule' -and -not $Parameters.Force -and -not $Parameters.AcceptLicense
        }
        Should -Invoke Invoke-UnattendedPowerShell -Exactly 1 -ParameterFilter { $Name -eq 'Update-Help' -and $Parameters.UICulture -eq 'en-US' }
        Should -Invoke Get-InstalledModule -Exactly 0
        Should -Invoke Write-Progress -Exactly 0
    }

    It 'terminates on an unattended failure even with ErrorAction Continue' {
        { Update-AllTheThings -Only Scripts, Help -NonInteractive -ErrorAction Continue } | Should -Throw '*Unexpected unattended*'
        Should -Invoke Invoke-UnattendedPowerShell -Exactly 1
    }
}

Describe 'Prerelease detection with PowerShellGet metadata' {
    It 'handles object, dictionary and absent metadata under strict mode' {
        Set-StrictMode -Version Latest
        Mock Get-InstalledModule {
            [PSCustomObject]@{ Name = 'Alpha'; Version = '1.0.0'; AdditionalMetadata = [PSCustomObject]@{ IsPrerelease = 'true' } }
            [PSCustomObject]@{ Name = 'Beta'; Version = '1.1.0'; AdditionalMetadata = @{ IsPrerelease = $true } }
            [PSCustomObject]@{ Name = 'Candidate'; Version = '2.0.0-rc1' }
            [PSCustomObject]@{ Name = 'Stable'; Version = '2.0.0'; AdditionalMetadata = $null }
            [PSCustomObject]@{ Name = 'Other'; Version = '2.0.0'; AdditionalMetadata = [PSCustomObject]@{} }
        }
        Mock Update-Module
        Mock Test-PSPreworkoutCommand { $Name -ne 'Write-PSPreworkoutTelemetry' }
        $Results = Update-AllTheThings -Only Modules -PassThru -ErrorAction Stop 6>$null
        $Results.Message | Should -Match 'completed 2, skipped 3'
        Should -Invoke Update-Module -Exactly 2
        Should -Invoke Update-Module -Exactly 0 -ParameterFilter { $Name -in 'Alpha', 'Beta', 'Candidate' }
    }
}

Describe 'Command-specific warning policy' {
    It 'emits the failure and later skips before propagating a terminating warning' {
        Mock Test-PSPreworkoutCommand { $Name -in 'Update-Script', 'Update-Help' }
        Mock Update-Script { throw 'Script failed' }
        Mock Update-Help
        $PSDefaultParameterValues = @{ 'Write-Warning:WarningAction' = 'Stop' }
        $script:statuses = @()
        {
            Update-AllTheThings -Only Scripts, Help -PassThru -ErrorAction Continue 6>$null |
                ForEach-Object { $script:statuses += $_.Status }
        } | Should -Throw '*Script failed*'
        $script:statuses | Should -Be @('Failed', 'Skipped')
        Should -Invoke Update-Help -Exactly 0
    }
}
