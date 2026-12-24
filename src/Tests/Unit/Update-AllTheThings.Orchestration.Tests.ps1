BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Update-AllTheThings.TestHelpers.ps1')
}

Describe 'Update-AllTheThings orchestration' {
    BeforeEach {
        Mock Test-PSPreworkoutCommand { $Name -ne 'Write-PSPreworkoutTelemetry' }
        Mock Get-PSPreworkoutPlatform { 'Windows' }
        Mock Get-WindowsProductType { 1 }
        Mock Invoke-UpdateNativeCommand
        Mock Invoke-PowerShellUpdate
        Mock Write-Host
        Mock Write-Information
        Mock Write-Progress
    }

    It 'defaults to common targets and the correct tools on <System>' -ForEach @(
        @{ System = 'Windows'; Expected = @('WinGet') }
        @{ System = 'Linux'; Expected = @('Apt', 'Dnf') }
        @{ System = 'macOS'; Expected = @('MacOS', 'Homebrew') }
    ) {
        Mock Get-PSPreworkoutPlatform { $System }
        $Results = Update-AllTheThings -WhatIf -PassThru
        $Results.Target | Should -Be (@('Modules', 'Scripts', 'Help') + $Expected + @('GitHubCLI', 'Copilot'))
        $Results | Where-Object Status -NE 'WhatIf' | Should -BeNullOrEmpty
        Should -Invoke Invoke-PowerShellUpdate -Exactly 0
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'honors the four skip switches and leaves optional CLIs independent' {
        $Results = Update-AllTheThings -SkipModules -SkipScripts -SkipHelp -SkipWinGet -PassThru
        $Results.Target | Should -Be @('GitHubCLI', 'Copilot')
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 2
        Should -Invoke Invoke-PowerShellUpdate -Exactly 0
        Should -Invoke Get-WindowsProductType -Exactly 0
    }

    It 'does not discover excluded tools or execute targets from a different platform' {
        $Results = Update-AllTheThings -Only Apt, Help -SkipHelp:$false -PassThru
        $Results.Target | Should -Be @('Help', 'Apt')
        $Results[1].Message | Should -Match 'Linux'
        Should -Invoke Test-PSPreworkoutCommand -Exactly 0 -ParameterFilter { $Name -notin 'Update-Help', 'Write-PSPreworkoutTelemetry' }
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'honors inherited WhatIf despite conflicting private defaults' {
        $PSDefaultParameterValues = @{ 'Invoke-UpdateTarget:WhatIf' = $false }
        $WhatIfPreference = $true
        $Results = Update-AllTheThings -Only WinGet, GitHubCLI -AcceptPrompts -PassThru
        $Results.Status | Should -Be @('WhatIf', 'WhatIf')
        Should -Invoke Get-WindowsProductType -Exactly 0
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'skips a function-only CLI in unattended mode' {
        Mock Test-PSPreworkoutCommand { $Name -eq 'gh' -and -not $ApplicationOnly }
        $results = Update-AllTheThings -Only GitHubCLI -PassThru -NonInteractive
        $results.Status | Should -Be 'Skipped'
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 0
    }

    It 'suppresses inherited confirmation only within the unattended run' {
        $ConfirmPreference = 'Low'
        $Results = Update-AllTheThings -Only GitHubCLI -NonInteractive -PassThru
        $Results.Status | Should -Be 'Completed'
        $ConfirmPreference | Should -Be 'Low'
        Should -Invoke Invoke-UpdateNativeCommand -Exactly 1 -ParameterFilter { $NonInteractive }
        Should -Invoke Write-Progress -Exactly 0
        Should -Invoke Write-Host -Exactly 0
    }
}

Describe 'Caller preferences across module scope' {
    BeforeAll {
        $source = Join-Path $PSScriptRoot '..\Helpers\Update-AllTheThings.TestHelpers.ps1'
        # Return the private command without exporting it over the real module during help generation.
        $command = New-Module -ReturnResult -ArgumentList $source -ScriptBlock {
            param($SourcePath)
            . $SourcePath
            function Test-PSPreworkoutCommand { param($Name) $Name -in 'gh', 'apt', 'Update-Help' }
            function Get-PSPreworkoutPlatform { 'Linux' }
            function Invoke-UpdateNativeCommand { throw 'Unexpected native call' }
            function Invoke-PowerShellUpdate { throw 'PowerShell failure' }
            Export-ModuleMember -Function @() -Alias @()
            Get-Command -Name Update-AllTheThings -CommandType Function
        }
        function Invoke-Wrapper {
            [CmdletBinding(SupportsShouldProcess)]
            [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Test the called command inheriting preference variables.')]
            param([string]$Target)
            & $command -Only $Target -PassThru 6>$null
        }
    }

    It 'inherits preview from a wrapping command' {
        (Invoke-Wrapper -Target GitHubCLI -WhatIf).Status | Should -Be 'WhatIf'
    }

    It 'inherits terminating error behavior from a wrapping command' {
        { Invoke-Wrapper -Target Help -ErrorAction Stop } | Should -Throw '*PowerShell failure*'
    }

    It 'avoids nested prompts even with wildcard defaults' {
        $PSDefaultParameterValues = @{ '*:WarningAction' = 'Inquire' }
        $result = & $command -Only Apt -PassThru -NonInteractive 3>$null
        $result.Status | Should -Be 'Skipped'
        $PSDefaultParameterValues['*:WarningAction'] | Should -Be 'Inquire'
    }
}
