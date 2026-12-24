BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    . (Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Update-AllTheThings.TestHelpers.ps1')
}

Describe 'Update-AllTheThings compatibility helpers' {
    Context 'Get-PSPreworkoutPlatform' {
        It 'returns the platform reported by the current PowerShell host' {
            $ExpectedPlatform = if ($PSVersionTable.PSEdition -eq 'Desktop') {
                'Windows'
            } elseif ($IsWindows) {
                'Windows'
            } elseif ($IsLinux) {
                'Linux'
            } elseif ($IsMacOS) {
                'macOS'
            } else {
                'Unknown'
            }

            Get-PSPreworkoutPlatform | Should -Be $ExpectedPlatform
        }
    }

    Context 'Test-PSPreworkoutCommand' {
        BeforeEach {
            Mock Get-Command
        }

        It 'returns true for an available command' {
            Mock Get-Command { @{ Name = 'Get-Command' } }

            Test-PSPreworkoutCommand -Name 'Get-Command' | Should -BeTrue
        }

        It 'returns false for an unavailable command' {
            Test-PSPreworkoutCommand -Name 'PSPreworkout.Command.That.Does.Not.Exist' | Should -BeFalse
        }
    }

    It 'requires a launchable executable for unattended native targets' {
        function Get-FunctionOnlyTool { throw 'Unexpected invocation' }
        Test-PSPreworkoutCommand -Name Get-FunctionOnlyTool | Should -BeTrue
        Test-PSPreworkoutCommand -Name Get-FunctionOnlyTool -ApplicationOnly | Should -BeFalse
    }

    Context 'Get-WindowsProductType' {
        BeforeEach {
            $script:AvailableCommands = @('Get-CimInstance', 'Get-WmiObject')
            Mock Test-PSPreworkoutCommand { $Name -in $script:AvailableCommands }
        }

        It 'prefers CIM to WMI' {
            Get-WindowsProductType -CimQuery { 1 } -WmiQuery { 3 } | Should -Be 1
        }

        It 'falls back to WMI when CIM fails' {
            Get-WindowsProductType -CimQuery { throw 'CIM failure' } -WmiQuery { 2 } | Should -Be 2
        }

        It 'ignores remote defaults when determining local Server consent' {
            function Get-TestProductType {
                [CmdletBinding()]
                [OutputType([int])]
                param([string]$ComputerName)
                if ($ComputerName) { return 1 }
                return 3
            }
            $PSDefaultParameterValues = @{ 'Get-TestProductType:ComputerName' = 'RemoteClient' }
            Get-TestProductType | Should -Be 1
            Get-WindowsProductType -CimQuery { Get-TestProductType } | Should -Be 3
            Get-WindowsProductType -CimQuery { throw 'No CIM' } -WmiQuery { Get-TestProductType } | Should -Be 3
            Get-TestProductType | Should -Be 1
        }

        It 'does not call implicit remoting proxies for local Windows identification' {
            $script:proxyCalls = 0
            function Get-TestRemoteClient {
                $script:proxyCalls++
                [PSCustomObject]@{ PSComputerName = 'RemoteClient'; ProductType = 1 }
            }
            Set-Alias -Scope Local -Name Get-CimInstance -Value Get-TestRemoteClient
            Set-Alias -Scope Local -Name Get-WmiObject -Value Get-TestRemoteClient
            $script:AvailableCommands = @('Get-CimInstance')
            $null = Get-WindowsProductType
            $script:AvailableCommands = @('Get-WmiObject')
            $null = Get-WindowsProductType
            $script:proxyCalls | Should -Be 0
        }

        It 'requires the local cmdlet even when a module exports a same-named function' {
            Mock Get-Command { throw 'Only a proxy function is available.' } -ParameterFilter {
                $CommandType -eq 'Cmdlet' -and [string]$Name -in 'CimCmdlets\Get-CimInstance', 'Microsoft.PowerShell.Management\Get-WmiObject'
            }
            Get-WindowsProductType | Should -BeNullOrEmpty
            Should -Invoke Get-Command -Exactly 2 -ParameterFilter {
                $CommandType -eq 'Cmdlet' -and [string]$Name -in 'CimCmdlets\Get-CimInstance', 'Microsoft.PowerShell.Management\Get-WmiObject'
            }
        }

        It 'returns no type when both queries fail' {
            Get-WindowsProductType -CimQuery { throw 'CIM failure' } -WmiQuery { throw 'WMI failure' } | Should -BeNullOrEmpty
        }

        It 'returns no type without CIM or WMI' {
            $script:AvailableCommands = @()
            Get-WindowsProductType -CimQuery { 1 } -WmiQuery { 1 } | Should -BeNullOrEmpty
        }
    }

    Context 'Read-WinGetServerChoice' {
        It 'defaults to declining the update' {
            $HostUserInterface = [PSCustomObject]@{}
            $HostUserInterface | Add-Member -MemberType ScriptMethod -Name PromptForChoice -Value {
                param($Title, $Message, $Options, $DefaultChoice)

                $Title | Should -Be 'Windows Server OS Found'
                $Message | Should -Match 'winget upgrade'
                $Options | Should -HaveCount 2
                return $DefaultChoice
            }

            Read-WinGetServerChoice -HostUserInterface $HostUserInterface | Should -Be 1
        }
    }

    Context 'Invoke-UpdateNativeCommand' {
        It 'passes the command name and arguments to the invocation seam' {
            $script:InvokedCommand = $null
            $script:InvokedArguments = $null
            $Command = {
                param($CommandName, $CommandArguments)

                $script:InvokedCommand = $CommandName
                $script:InvokedArguments = $CommandArguments
                return 0
            }

            Invoke-UpdateNativeCommand -Name 'package-manager' -ArgumentList 'update', '-y' `
                -FailureMessage 'Package update' -Command $Command

            $script:InvokedCommand | Should -Be 'package-manager'
            $script:InvokedArguments | Should -Be @('update', '-y')
        }

        It 'does not mistake a stale zero exit code for success when a shim reports an error' {
            function Invoke-TestShim { Write-Error 'Shim failed' }
            $LASTEXITCODE = 0
            { Invoke-UpdateNativeCommand -Name Invoke-TestShim -FailureMessage 'Shim' -ErrorAction Continue } | Should -Throw '*Shim failed*'
        }

        It 'throws with context when the native command fails' {
            {
                Invoke-UpdateNativeCommand -Name 'package-manager' -FailureMessage 'Package update' `
                    -Command { 17 }
            } | Should -Throw 'Package update failed with exit code 17.'
        }
    }

    Context 'Write-UpdateAllTheThingsProgress' {
        BeforeEach {
            Mock Write-Progress
        }

        It 'writes a parent progress record' {
            Write-UpdateAllTheThingsProgress -CurrentOperation 'Testing progress' -PercentComplete 42

            Should -Invoke Write-Progress -Exactly 1 -ParameterFilter {
                $Id -eq 0 -and
                $Activity -eq 'Update Everything' -and
                $CurrentOperation -eq 'Testing progress' -and
                $PercentComplete -eq 42
            }
        }

        It 'completes the parent progress record' {
            Write-UpdateAllTheThingsProgress -Completed

            Should -Invoke Write-Progress -Exactly 1 -ParameterFilter {
                $Id -eq 0 -and $Completed
            }
        }
    }
}

Describe 'Unattended process isolation' {
    It 'rejects input in a hostless PowerShell session' {
        { Invoke-UnattendedPowerShell -Name Read-Host } | Should -Throw
        { Invoke-UnattendedPowerShell -Name Write-Error -Parameters @{ Message = 'test error' } } | Should -Throw '*test error*'
        Invoke-UnattendedPowerShell -Name Write-Output -Parameters @{ InputObject = 'test result' } | Should -Be 'test result'
    }

    It 'retains warnings from a PowerShell command that terminates' {
        $fixture = Join-Path $TestDrive 'warning.ps1'
        Set-Content -LiteralPath $fixture -Value "Write-Warning 'before failure'; throw 'failure'"
        $warnings = @()
        try {
            Invoke-UnattendedPowerShell -Name $fixture -WarningVariable warnings -WarningAction SilentlyContinue
        } catch {
            $_.Exception.Message | Should -Match 'failure'
        }
        $warnings | Should -Match 'before failure'
    }

    It 'closes stdin, scopes prompt controls to the child and returns only its exit code' {
        $script:ChildPath = (Get-Process -Id $PID).Path
        $original = $env:GH_PROMPT_DISABLED
        Mock Get-Command { [PSCustomObject]@{ Source = $script:ChildPath } } -ParameterFilter { $Name -eq 'gh' }
        $probe = @'
Write-Output noise;
$byte = [Console]::OpenStandardInput().ReadByte();
if ($byte -ne -1) { [Console]::Error.WriteLine($byte); exit 11 };
if ($env:GH_PROMPT_DISABLED -ne 1) { exit 12 };
if ($env:GIT_TERMINAL_PROMPT -ne 0) { exit 13 };
exit 23
'@
        $arguments = @('-NoProfile', '-NonInteractive', '-Command') + ($probe -split '\s+')
        $encoding = [Console]::InputEncoding
        $reader = [Console]::In
        try {
            if ($PSVersionTable.PSEdition -eq 'Desktop' -and -not [Console]::IsInputRedirected) {
                [Console]::InputEncoding = [System.Text.UTF8Encoding]::new($true)
            }
            $expectedEncoding = [Console]::InputEncoding
            $expectedReader = [Console]::In
            $code = @(Invoke-UnattendedNativeCommand -Name gh -ArgumentList $arguments)
            $code | Should -HaveCount 1
            $code[0] | Should -Be 23 -Because '11 indicates input, 12 and 13 indicate missing GitHub or Git prompt controls'
            $env:GH_PROMPT_DISABLED | Should -BeExactly $original
            [Console]::InputEncoding.Equals($expectedEncoding) | Should -BeTrue
            [object]::ReferenceEquals([Console]::In, $expectedReader) | Should -BeTrue

            $script:ChildPath = Join-Path $TestDrive 'missing.exe'
            { Invoke-UnattendedNativeCommand -Name gh -ArgumentList $arguments } | Should -Throw
            [Console]::InputEncoding.Equals($expectedEncoding) | Should -BeTrue
            [object]::ReferenceEquals([Console]::In, $expectedReader) | Should -BeTrue
        } finally {
            if ($PSVersionTable.PSEdition -eq 'Desktop' -and -not [Console]::IsInputRedirected) {
                [Console]::InputEncoding = $encoding
                [Console]::SetIn($reader)
            }
        }
    }
}
