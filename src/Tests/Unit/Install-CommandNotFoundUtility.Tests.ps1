BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    . "$PSScriptRoot/../../PSPreworkout/Public/Install-CommandNotFoundUtility.ps1"
    function Write-PSPreworkoutTelemetry {
        param ($EventName, $ParameterNamesOnly)
        $EventName, $ParameterNamesOnly | Out-Null
    }
}

Describe 'Install-CommandNotFoundUtility' {
    It 'Rejects PowerShell versions below 7.4' -Skip:($PSVersionTable.PSVersion -ge [version]'7.4.0') {
        { Install-CommandNotFoundUtility } | Should -Throw '*requires PowerShell 7.4*'
    }

    It 'Rejects non-Windows sessions before installation' -Skip:($IsWindows -or $PSVersionTable.PSVersion -lt [version]'7.4.0') {
        { Install-CommandNotFoundUtility } | Should -Throw '*requires Windows*'
    }

    It 'Stops before changing features when the installer is unavailable' -Skip:($PSVersionTable.PSVersion -lt [version]'7.4.0') {
        # Use a fresh runspace so a caller's try/catch cannot change error propagation.
        $shell = [powershell]::Create()
        try {
            $null = $shell.AddScript(@'
                param($Path)
                . $Path
                function Write-PSPreworkoutTelemetry {}
                function Get-Command { 'winget.exe' }
                function Get-Module {}
                function Get-ExperimentalFeature { [pscustomobject]@{ Name = 'PSFeedbackProvider'; Enabled = $false } }
                function Enable-ExperimentalFeature { 'unexpected feature change' }
                Set-Variable -Name IsWindows -Value $true -Force
                $PSModuleAutoLoadingPreference = 'None'
                Install-CommandNotFoundUtility
'@
            ).AddArgument("$PSScriptRoot/../../PSPreworkout/Public/Install-CommandNotFoundUtility.ps1")
            $shell.Invoke() | Should -BeNullOrEmpty
            $shell.Streams.Error.Count | Should -Be 1
            $shell.Streams.Error[0].ToString() | Should -Match 'Install-Module'
            $shell.Streams.Information | Should -BeNullOrEmpty
        } finally {
            $shell.Dispose()
        }
    }

    Context 'Windows with PowerShell 7.4 or later' -Skip:($PSVersionTable.PSVersion -lt [version]'7.4.0') {
        BeforeAll {
            # Pester needs command metadata even on runners without PowerShellGet.
            if (-not (Get-Command -Name Install-Module -ErrorAction SilentlyContinue)) {
                Set-Item -Path Function:Install-Module -Value {
                    [CmdletBinding(SupportsShouldProcess)]
                    param ([string]$Name, [string]$Scope, [switch]$Force)
                    throw "Unexpected installation of $Name (Scope=$Scope, Force=$Force)."
                }
            }
        }

        BeforeEach {
            $originalPlatform = $IsWindows
            Set-Variable -Name IsWindows -Value $true -Force
            Mock Get-Command { 'winget.exe' } -ParameterFilter { $Name -eq 'winget.exe' }
            Mock Get-ExperimentalFeature {}
            Mock Get-Module {} -ParameterFilter { $Name -eq 'Microsoft.WinGet.CommandNotFound' }
            Mock Install-Module {}
            Mock Import-Module {} -ParameterFilter { $Name -eq 'Microsoft.WinGet.CommandNotFound' }
            Mock Enable-ExperimentalFeature {}
            Mock Write-Information {}
        }

        AfterEach {
            Set-Variable -Name IsWindows -Value $originalPlatform -Force
        }

        It 'Leaves setup untouched and reports no success during preview' {
            Install-CommandNotFoundUtility -WhatIf
            Should -Invoke Install-Module -Times 0
            Should -Invoke Enable-ExperimentalFeature -Times 0
            Should -Invoke Import-Module -Times 0
            Should -Invoke Write-Information -Times 0
        }

        It 'Rejects missing WinGet before installing anything' {
            Mock Get-Command {} -ParameterFilter { $Name -eq 'winget.exe' }
            { Install-CommandNotFoundUtility } | Should -Throw '*winget.exe*'
            Should -Invoke Install-Module -Times 0
        }

        It 'Installs and imports when the features are mainstream' {
            Install-CommandNotFoundUtility
            Should -Invoke Install-Module -Exactly -Times 1 -ParameterFilter {
                $Name -eq 'Microsoft.WinGet.CommandNotFound' -and $Scope -eq 'CurrentUser'
            }
            Should -Invoke Enable-ExperimentalFeature -Times 0
            Should -Invoke Import-Module -Exactly -Times 1 -ParameterFilter { $Global }
            Should -Invoke Write-Information -ParameterFilter { $MessageData -like '*profile*' }
        }

        It 'Reuses an installed module after restart' {
            Mock Get-Module { 'installed' } -ParameterFilter { $ListAvailable -and $Name -eq 'Microsoft.WinGet.CommandNotFound' }
            Mock Get-ExperimentalFeature { [pscustomobject]@{ Name = 'PSFeedbackProvider'; Enabled = $true } }
            Install-CommandNotFoundUtility
            Should -Invoke Install-Module -Times 0
            Should -Invoke Enable-ExperimentalFeature -Times 0
            Should -Invoke Import-Module -Exactly -Times 1
        }

        It 'Leaves an already loaded module alone' {
            Mock Get-Module { 'loaded' } -ParameterFilter { $Name -eq 'Microsoft.WinGet.CommandNotFound' }
            Install-CommandNotFoundUtility
            Should -Invoke Install-Module -Times 0
            Should -Invoke Import-Module -Times 0
        }

        It 'Enables only disabled prerequisites and defers import for <Version>' -ForEach @(
            @{ Version = '7.4'; Features = @('PSFeedbackProvider', 'PSCommandNotFoundSuggestion') }
            @{ Version = '7.5'; Features = @('PSFeedbackProvider') }
        ) {
            Mock Get-ExperimentalFeature {
                foreach ($feature in $Features + 'Unrelated') {
                    [pscustomobject]@{ Name = $feature; Enabled = $false }
                }
            }
            Install-CommandNotFoundUtility -Confirm:$false
            Should -Invoke Enable-ExperimentalFeature -Times 1 -Exactly -ParameterFilter {
                $Scope -eq 'CurrentUser' -and ($Name -join ',') -eq ($Features -join ',')
            }
            Should -Invoke Import-Module -Times 0
            Should -Invoke Write-Information -ParameterFilter { $MessageData -like 'Restart*' }
        }

        It 'Defers import on a retry before restart without reinstalling' {
            Mock Get-Module { 'installed' } -ParameterFilter { $ListAvailable -and $Name -eq 'Microsoft.WinGet.CommandNotFound' }
            Mock Get-ExperimentalFeature {
                [pscustomobject]@{ Name = 'PSCommandNotFoundSuggestion'; Enabled = $true }
                [pscustomobject]@{ Name = 'PSFeedbackProvider'; Enabled = $false }
            }
            Install-CommandNotFoundUtility
            Should -Invoke Install-Module -Times 0
            Should -Invoke Enable-ExperimentalFeature -Exactly -Times 1 -ParameterFilter {
                $Name.Count -eq 1 -and $Name[0] -eq 'PSFeedbackProvider'
            }
            Should -Invoke Import-Module -Times 0
        }

        It 'Stops on an installation error before feature changes' {
            Mock Get-ExperimentalFeature { [pscustomobject]@{ Name = 'PSFeedbackProvider'; Enabled = $false } }
            Mock Install-Module { Write-Error 'install failed' }
            { Install-CommandNotFoundUtility } | Should -Throw '*install failed*'
            Should -Invoke Enable-ExperimentalFeature -Times 0
            Should -Invoke Import-Module -Times 0
            Should -Invoke Write-Information -Times 0
        }

        It 'Propagates feature errors without claiming setup succeeded' {
            Mock Get-ExperimentalFeature { [pscustomobject]@{ Name = 'PSFeedbackProvider'; Enabled = $false } }
            Mock Enable-ExperimentalFeature { Write-Error 'enable failed' }
            { Install-CommandNotFoundUtility } | Should -Throw '*enable failed*'
            Should -Invoke Import-Module -Times 0
            Should -Invoke Write-Information -Times 0
        }

        It 'Propagates import errors without claiming success' {
            Mock Import-Module { Write-Error 'import failed' } -ParameterFilter { $Name -eq 'Microsoft.WinGet.CommandNotFound' }
            { Install-CommandNotFoundUtility } | Should -Throw '*import failed*'
            Should -Invoke Write-Information -Times 0
        }
    }
}
