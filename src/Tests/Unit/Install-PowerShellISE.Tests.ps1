BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $modulePath = Join-Path $PSScriptRoot '../../PSPreworkout'
    . "$modulePath/Private/Get-PSPreworkoutPlatform.ps1"
    . "$modulePath/Private/Test-WindowsAdministrator.ps1"
    . "$modulePath/Private/Write-PSPreworkoutTelemetry.ps1"
    . "$modulePath/Public/Install-PowerShellISE.ps1"

    # Provide Windows command signatures even on Linux runners.
    $stubs = @{
        'Get-CimInstance'        = { [CmdletBinding()] param($ClassName) throw "Unexpected query for $ClassName" }
        'Get-WindowsCapability'  = { [CmdletBinding()] param($Name, [switch]$Online) throw "Unexpected query for $Name (Online=$Online)" }
        'Add-WindowsCapability'  = { [CmdletBinding()] param($Name, [switch]$Online) throw "Unexpected install of $Name (Online=$Online)" }
        'Get-WindowsFeature'     = { [CmdletBinding()] param($Name) throw "Unexpected query for $Name" }
        'Install-WindowsFeature' = { [CmdletBinding()] param($Name) throw "Unexpected install of $Name" }
        'Restart-Service'        = { param($Name) throw "Unexpected restart of $Name" }
    }
    foreach ($command in $stubs.Keys) {
        if (-not (Get-Command -Name $command -ErrorAction SilentlyContinue)) {
            Set-Item -Path "Function:$command" -Value $stubs[$command]
        }
    }

    $capabilityName = 'Microsoft.Windows.PowerShell.ISE~~~~0.0.1.0'
}

Describe 'Install-PowerShellISE' {
    BeforeEach {
        Mock Get-PSPreworkoutPlatform { 'Windows' }
        Mock Test-WindowsAdministrator { $true }
        Mock Get-CimInstance { [pscustomobject]@{ ProductType = 1 } }
        Mock Get-WindowsCapability { [pscustomobject]@{ Name = $capabilityName; State = 'NotPresent' } }
        Mock Get-WindowsFeature { [pscustomobject]@{ Name = 'PowerShell-ISE'; InstallState = 'Available' } }
        Mock Add-WindowsCapability { [pscustomobject]@{ RestartNeeded = $false } }
        Mock Install-WindowsFeature { [pscustomobject]@{ Success = $true } }
        Mock Get-ItemProperty
        Mock Set-ItemProperty
        Mock Restart-Service
    }

    AfterEach {
        Should -Invoke Get-ItemProperty -Exactly -Times 0
        Should -Invoke Set-ItemProperty -Exactly -Times 0
        Should -Invoke Restart-Service -Exactly -Times 0
    }

    It 'requires elevation before querying Windows' {
        Mock Test-WindowsAdministrator { $false }
        { Install-PowerShellISE -ErrorAction Stop } | Should -Throw '*administrator*'
        Should -Invoke Get-CimInstance -Exactly -Times 0
    }

    It 'adds the exact online capability once and returns the DISM result' {
        (Install-PowerShellISE -Confirm:$false).RestartNeeded | Should -BeFalse
        Should -Invoke Get-CimInstance -Exactly -Times 1 -ParameterFilter { $ClassName -eq 'Win32_OperatingSystem' }
        Should -Invoke Get-WindowsCapability -Exactly -Times 1 -ParameterFilter { $Online -and $Name -eq $capabilityName }
        Should -Invoke Add-WindowsCapability -Exactly -Times 1 -ParameterFilter { $Online -and $Name -eq $capabilityName }
        Should -Invoke Get-WindowsFeature -Exactly -Times 0
    }

    It 'installs the <State> server feature on product type <Type>' -ForEach @(
        @{ Type = 2; State = 'Available' }
        @{ Type = 3; State = 'Removed' }
    ) {
        Mock Get-CimInstance { [pscustomobject]@{ ProductType = $Type } }
        Mock Get-WindowsFeature { [pscustomobject]@{ Name = 'PowerShell-ISE'; InstallState = $State } }
        (Install-PowerShellISE -Confirm:$false).Success | Should -BeTrue
        Should -Invoke Get-WindowsFeature -Exactly -Times 1 -ParameterFilter { $Name -eq 'PowerShell-ISE' }
        Should -Invoke Install-WindowsFeature -Exactly -Times 1 -ParameterFilter { $Name -eq 'PowerShell-ISE' }
        Should -Invoke Get-WindowsCapability -Exactly -Times 0
    }

    Context 'Safe exits for product type <Type>' -ForEach @(@{ Type = 1 }, @{ Type = 3 }) {
        BeforeEach {
            Mock Get-CimInstance { [pscustomobject]@{ ProductType = $Type } }
        }

        AfterEach {
            Should -Invoke Install-WindowsFeature -Exactly -Times 0
            Should -Invoke Add-WindowsCapability -Exactly -Times 0
        }

        It 'previews without installing' {
            Install-PowerShellISE -WhatIf
        }

        It 'reports an existing installation' {
            Mock Get-WindowsFeature { [pscustomobject]@{ Name = 'PowerShell-ISE'; InstallState = 'Installed' } }
            Mock Get-WindowsCapability { [pscustomobject]@{ Name = $capabilityName; State = 'Installed' } }
            Install-PowerShellISE | Should -BeLike '*already installed*'
        }

        It 'rejects missing results' {
            Mock Get-WindowsFeature {}
            Mock Get-WindowsCapability {}
            { Install-PowerShellISE } | Should -Throw '*Cannot identify*'
        }

        It 'rejects a different item even when it is available' {
            Mock Get-WindowsFeature { [pscustomobject]@{ Name = 'OtherFeature'; InstallState = 'Available' } }
            Mock Get-WindowsCapability { [pscustomobject]@{ Name = 'OtherCapability'; State = 'NotPresent' } }
            { Install-PowerShellISE } | Should -Throw '*Cannot identify*'
        }

        It 'rejects ambiguous results' {
            Mock Get-WindowsFeature { @([pscustomobject]@{ Name = 'PowerShell-ISE'; InstallState = 'Available' }) * 2 }
            Mock Get-WindowsCapability { @([pscustomobject]@{ Name = $capabilityName; State = 'NotPresent' }) * 2 }
            { Install-PowerShellISE } | Should -Throw '*Cannot identify*'
        }

        It 'rejects unexpected states' {
            Mock Get-WindowsFeature { [pscustomobject]@{ Name = 'PowerShell-ISE'; InstallState = 'Unknown' } }
            Mock Get-WindowsCapability { [pscustomobject]@{ Name = $capabilityName; State = 'InstallPending' } }
            { Install-PowerShellISE } | Should -Throw '*state*'
        }

        It 'propagates query failures' {
            Mock Get-WindowsFeature { throw 'Lookup failed' }
            Mock Get-WindowsCapability { throw 'Lookup failed' }
            { Install-PowerShellISE } | Should -Throw '*Lookup failed*'
        }
    }

    It 'rejects unknown or ambiguous product types' {
        Mock Get-CimInstance { [pscustomobject]@{ ProductType = 4 } }
        { Install-PowerShellISE } | Should -Throw '*product type*'
        Mock Get-CimInstance { [pscustomobject]@{ ProductType = 1 }, [pscustomobject]@{ ProductType = 3 } }
        { Install-PowerShellISE } | Should -Throw '*product type*'
        Should -Invoke Get-WindowsCapability -Exactly -Times 0
        Should -Invoke Get-WindowsFeature -Exactly -Times 0
    }

    It 'surfaces a client installation error without retrying' {
        Mock Add-WindowsCapability { throw 'Source unavailable' }
        { Install-PowerShellISE } | Should -Throw '*Source unavailable*'
        Should -Invoke Add-WindowsCapability -Exactly -Times 1
    }

    It 'reports unsuccessful ServerManager results' {
        Mock Get-CimInstance { [pscustomobject]@{ ProductType = 3 } }
        Mock Install-WindowsFeature { [pscustomobject]@{ Success = $false; ExitCode = 'Failed' } }
        { Install-PowerShellISE } | Should -Throw '*Exit code Failed*'
    }
}
