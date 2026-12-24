BeforeDiscovery {
    $SwitchParameterCases = @(
        @{ Name = 'SkipModules' }
        @{ Name = 'SkipScripts' }
        @{ Name = 'SkipHelp' }
        @{ Name = 'SkipWinGet' }
        @{ Name = 'IncludeChocolatey' }
        @{ Name = 'AcceptPrompts' }
        @{ Name = 'NonInteractive' }
        @{ Name = 'PassThru' }
    )

    $SuppressionCases = @(
        @{ Category = 'PSUseSingularNouns' }
        @{ Category = 'PSAvoidUsingWriteHost' }
        @{ Category = 'PSShouldProcess' }
    )
}
BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Update-AllTheThings.TestHelpers.ps1')

    $Command = Get-Command -Name Update-AllTheThings
    $Help = Get-Help -Name Update-AllTheThings -Full
}

Describe 'Update-AllTheThings command contract' {
    It 'defines <Name> as an optional switch' -ForEach $SwitchParameterCases {
        $Parameter = $Command.Parameters[$Name]
        $ParameterAttribute = $Parameter.Attributes |
            Where-Object { $_ -is [System.Management.Automation.ParameterAttribute] }

        $Parameter.ParameterType | Should -Be ([switch])
        $ParameterAttribute.Mandatory | Should -Not -Contain $true
    }

    It 'exposes the uatt alias' {
        $Command.ScriptBlock.Attributes.AliasNames | Should -Contain 'uatt'
    }

    It 'supports ShouldProcess' {
        $Command.Parameters.Keys | Should -Contain 'WhatIf'
        $Command.Parameters.Keys | Should -Contain 'Confirm'
    }

    It 'defines SkipChoco as an alias for IncludeChocolatey' {
        $Command.Parameters['IncludeChocolatey'].Aliases | Should -Contain 'SkipChoco'
    }

    It 'declares the <Category> analyzer suppression' -ForEach $SuppressionCases {
        $Suppressions = $Command.ScriptBlock.Attributes |
            Where-Object { $_ -is [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute] }

        $Suppressions.Category | Should -Contain $Category
    }

    It 'documents the command synopsis and examples' {
        $Help.Synopsis | Should -Not -BeNullOrEmpty
        $Help.Examples.Example | Should -HaveCount 4
    }

    It 'documents cross-platform AcceptPrompts behavior' {
        $ParameterHelp = Get-Help -Name Update-AllTheThings -Parameter AcceptPrompts

        ($ParameterHelp.Description.Text -join " ") | Should -Match 'accept prompts.*Linux'
        ($ParameterHelp.Description.Text -join " ") | Should -Match 'WinGet.*Windows Server'
    }

    It 'documents GitHub CLI updates' {
        $Help.Description.Text | Should -Match 'GitHub CLI'
        $Help.Description.Text | Should -Match 'GitHub Copilot CLI'
    }
}

Describe 'Update-AllTheThings selection validation' {
    BeforeEach {
        Mock Get-PSPreworkoutPlatform { throw 'Unexpected platform check' }
        Mock Test-PSPreworkoutCommand { throw 'Unexpected command discovery' }
    }

    It 'rejects <Case> before discovery' -ForEach @(
        @{ Case = 'empty selection'; Options = @{ Only = @() } }
        @{ Case = 'null selection'; Options = @{ Only = $null } }
        @{ Case = 'unknown target'; Options = @{ Only = 'Everything' } }
        @{ Case = 'mixed selection'; Options = @{ Only = 'Help'; SkipModules = $true } }
        @{ Case = 'mixed opt-in'; Options = @{ Only = 'Modules'; IncludeChocolatey = $true } }
        @{ Case = 'unattended confirmation'; Options = @{ NonInteractive = $true; Confirm = $true } }
    ) {
        { Update-AllTheThings @Options } | Should -Throw
        Should -Invoke Get-PSPreworkoutPlatform -Exactly 0
        Should -Invoke Test-PSPreworkoutCommand -Exactly 0
    }
}
