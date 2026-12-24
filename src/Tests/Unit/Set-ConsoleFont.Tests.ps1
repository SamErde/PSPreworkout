BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force
}

Describe 'Classic console font settings' {
    BeforeEach {
        Mock Get-PSPreworkoutPlatform -ModuleName PSPreworkout { 'Windows' }
        Mock Test-Path -ModuleName PSPreworkout { $true } -ParameterFilter { $LiteralPath -eq 'HKCU:\Console' }
        Mock Get-ChildItem -ModuleName PSPreworkout {
            foreach ($name in '%%Startup', 'App[1]', 'Other') {
                [pscustomobject]@{
                    PSChildName = $name
                    PSPath      = "Microsoft.PowerShell.Core\Registry::HKEY_CURRENT_USER\Console\$name"
                }
            }
        }
        Mock New-Item -ModuleName PSPreworkout {}
        Mock Set-ItemProperty -ModuleName PSPreworkout {}
    }

    It 'sets the default and literal application keys, excluding terminal delegation' {
        Set-ConsoleFont 'Custom Family' -Confirm:$false | Should -BeNullOrEmpty
        Should -Invoke Set-ItemProperty -ModuleName PSPreworkout -Exactly -Times 3
        foreach ($target in 'HKCU:\Console', 'Microsoft.PowerShell.Core\Registry::HKEY_CURRENT_USER\Console\App[1]', 'Microsoft.PowerShell.Core\Registry::HKEY_CURRENT_USER\Console\Other') {
            Should -Invoke Set-ItemProperty -ModuleName PSPreworkout -Exactly -Times 1 -ParameterFilter {
                $LiteralPath -eq $target -and $Name -eq 'FaceName' -and $Value -eq 'Custom Family'
            }
        }
        Should -Not -Invoke New-Item -ModuleName PSPreworkout
    }

    It 'previews the targets without writing' {
        Set-ConsoleFont Consolas -WhatIf | Should -BeNullOrEmpty
        Should -Invoke Get-ChildItem -ModuleName PSPreworkout -ParameterFilter { $LiteralPath -eq 'HKCU:\Console' }
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
    }

    It 'creates a missing default only when approved' {
        Mock Test-Path -ModuleName PSPreworkout { $false } -ParameterFilter { $LiteralPath -eq 'HKCU:\Console' }
        Set-ConsoleFont Consolas -WhatIf
        Should -Not -Invoke New-Item -ModuleName PSPreworkout
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
        Set-ConsoleFont Consolas
        Should -Not -Invoke Get-ChildItem -ModuleName PSPreworkout
        Should -Invoke New-Item -ModuleName PSPreworkout -Exactly -Times 1 -ParameterFilter { $Path -eq 'HKCU:\Console' }
        Should -Invoke Set-ItemProperty -ModuleName PSPreworkout -Exactly -Times 1 -ParameterFilter { $LiteralPath -eq 'HKCU:\Console' }
    }

    It 'stops before setting the font if the default cannot be created' {
        Mock Test-Path -ModuleName PSPreworkout { $false } -ParameterFilter { $LiteralPath -eq 'HKCU:\Console' }
        Mock New-Item -ModuleName PSPreworkout { throw 'Cannot create' }
        { Set-ConsoleFont Consolas } | Should -Throw '*Cannot create*'
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
    }

    It 'stops before writing if enumeration fails' {
        Mock Get-ChildItem -ModuleName PSPreworkout { throw 'Cannot enumerate' }
        { Set-ConsoleFont Consolas } | Should -Throw '*Cannot enumerate*'
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
    }

    It 'stops at the failed target and reports only completed writes' {
        Mock Set-ItemProperty -ModuleName PSPreworkout { throw 'Access denied' } -ParameterFilter {
            $LiteralPath -like '*App*'
        }
        $messages = [System.Collections.Generic.List[string]]::new()
        { Set-ConsoleFont Consolas -Verbose 4>&1 | ForEach-Object { $messages.Add($_) } } | Should -Throw '*Access denied*'
        $messages -match '^Set console font' | Should -BeExactly "Set console font to 'Consolas' on HKCU:\Console."
        Should -Invoke Set-ItemProperty -ModuleName PSPreworkout -Exactly -Times 2
    }

    It 'skips registry access and discovery outside Windows' {
        Mock Get-PSPreworkoutPlatform -ModuleName PSPreworkout { 'Linux' }
        Mock Get-InstalledFontName -ModuleName PSPreworkout {}
        Set-ConsoleFont Consolas 6>$null | Should -BeNullOrEmpty
        $line = 'Set-ConsoleFont -Font Con'
        $null = TabExpansion2 $line $line.Length
        Should -Not -Invoke Get-InstalledFontName -ModuleName PSPreworkout
        Should -Not -Invoke Get-ChildItem -ModuleName PSPreworkout
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
    }

    It 'uses the initializer confirmation state for font changes' {
        Mock Set-ClassicConsoleFont -ModuleName PSPreworkout { $Caller.MyInvocation.MyCommand.Name }
        $result = Initialize-PSEnvironmentConfiguration -Name Example -Email example@example.org -Font Consolas -SkipModules -SkipPackages -WhatIf
        $result | Should -Be 'Initialize-PSEnvironmentConfiguration'
    }

    It 'warns when the initializer cannot read font settings' {
        Mock Get-ChildItem -ModuleName PSPreworkout { throw 'Cannot enumerate' }
        Initialize-PSEnvironmentConfiguration -Name Example -Email example@example.org -Font Consolas -SkipModules -SkipPackages -WhatIf -WarningVariable warnings
        $warnings | Should -Match 'Failed to set console font: Cannot enumerate'
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
    }

    It 'honors initializer preview and skips font settings when omitted' {
        $options = @{ Name = 'Example'; Email = 'example@example.org'; WhatIf = $true; SkipPackages = $true; SkipModules = $true }
        Initialize-PSEnvironmentConfiguration @options
        Should -Not -Invoke Get-ChildItem -ModuleName PSPreworkout
        Initialize-PSEnvironmentConfiguration @options -Font Consolas
        Should -Invoke Get-ChildItem -ModuleName PSPreworkout -Exactly -Times 1
        Should -Not -Invoke Set-ItemProperty -ModuleName PSPreworkout
    }
}

Describe 'Console font completion' {
    It 'filters and quotes font names for <Command>' -ForEach @(
        @{ Command = 'Set-ConsoleFont' }
        @{ Command = 'Initialize-PSEnvironmentConfiguration' }
    ) {
        Mock Get-PSPreworkoutPlatform -ModuleName PSPreworkout { 'Windows' }
        Mock Get-InstalledFontName -ModuleName PSPreworkout {
            "O'Brien Mono", "O'Brien Mono", "O'Brien Serif", "O'Brien Sans NF", 'Other Mono', 'Consolas'
        }
        $line = "$Command -Font 'o''"
        $matchesFound = (TabExpansion2 $line $line.Length).CompletionMatches
        $matchesFound.CompletionText | Should -Be @("'O''Brien Mono'", "'O''Brien Sans NF'")
    }

    It 'round-trips a typographic apostrophe in a literal prefix match' {
        Mock Get-PSPreworkoutPlatform -ModuleName PSPreworkout { 'Windows' }
        Mock Get-InstalledFontName -ModuleName PSPreworkout { "A[1] O$([char]0x2019)Brien Mono", 'A1 Mono' }
        $line = "Set-ConsoleFont -Font 'A[1]"
        $completion = (TabExpansion2 $line $line.Length).CompletionMatches
        $completion | Should -HaveCount 1
        $tokens = $null
        $errors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseInput($completion.CompletionText, [ref]$tokens, [ref]$errors)
        $errors | Should -BeNullOrEmpty
        $tokens[0].Value | Should -BeExactly "A[1] O$([char]0x2019)Brien Mono"
    }
}
