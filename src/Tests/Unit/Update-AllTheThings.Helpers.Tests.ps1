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

        It 'avoids auto-importing PowerShellGet during unattended discovery' {
            Mock Get-Command { throw "Unexpected exact lookup for $Name" }
            Mock Get-Command { [PSCustomObject]@{ Name = 'Get-InstalledModule'; ModuleName = 'PowerShellGet' } } -ParameterFilter { $Name -eq 'Get-InstalledModule*' }
            Mock Get-Command { [PSCustomObject]@{ Name = 'Update-Module'; ModuleName = 'PowerShellGet' } } -ParameterFilter { $Name -eq 'Update-Module*' }
            Mock Get-Command { [PSCustomObject]@{ Name = 'Update-ScriptFileInfo'; ModuleName = 'PowerShellGet' } } -ParameterFilter { $Name -eq 'Update-Script*' }

            Test-PSPreworkoutCommand -Name Get-InstalledModule -NonInteractive | Should -BeTrue
            Test-PSPreworkoutCommand -Name Update-Module -NonInteractive | Should -BeTrue
            Test-PSPreworkoutCommand -Name Update-Script -NonInteractive | Should -BeFalse
            Should -Invoke Get-Command -Exactly 3 -ParameterFilter {
                $CommandType -eq [System.Management.Automation.CommandTypes]'Function, Cmdlet'
            }
        }

        It 'matches preview to execution when <FileName> shadows an unloaded provider' -ForEach @(
            @{ FileName = 'Update-Script'; ToolType = 'Application' }
            @{ FileName = 'Update-Script.exe'; ToolType = 'Application' }
            @{ FileName = 'Update-Script.cmd'; ToolType = 'Application' }
            @{ FileName = 'Update-Script.ps1'; ToolType = 'ExternalScript' }
        ) {
            Mock Get-Command { [PSCustomObject]@{ Name = $FileName; CommandType = $ToolType } } -ParameterFilter { $ListImported }
            Mock Get-Command { [PSCustomObject]@{ Name = 'Update-Script'; ModuleName = 'PowerShellGet' } } -ParameterFilter { $All }

            Test-PSPreworkoutCommand -Name Update-Script | Should -BeFalse
            Test-PSPreworkoutCommand -Name Update-Script -NonInteractive | Should -BeTrue
            $WhatIfPreference = $true
            Test-PSPreworkoutCommand -Name Update-Script | Should -BeFalse
        }

        It 'ignores caller discovery filters without modifying the caller profile' {
            Mock Get-Command {
                if ($ListImported) {
                    if (-not $PesterBoundParameters.ContainsKey('CommandType')) {
                        [PSCustomObject]@{ Name = 'Update-Script.ps1'; CommandType = 'ExternalScript' }
                    }
                } else {
                    [PSCustomObject]@{ Name = 'Update-Script'; ModuleName = 'PowerShellGet' }
                }
            }
            $PSDefaultParameterValues = @{ 'Get-Command:CommandType' = 'Function,Cmdlet' }
            Test-PSPreworkoutCommand -Name Update-Script | Should -BeFalse
            $PSDefaultParameterValues['Get-Command:CommandType'] | Should -Be 'Function,Cmdlet'
        }

        It 'does not rely on a local function in the unattended runspace' {
            Mock Get-Command { [PSCustomObject]@{ Name = 'Update-Script'; ModuleName = ''; CommandType = 'Function' } }
            Test-PSPreworkoutCommand -Name Update-Script -NonInteractive | Should -BeFalse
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
        BeforeEach {
            $Variables = $ExecutionContext.SessionState.PSVariable
            $Previous = $Variables.Get('global:LASTEXITCODE')
            if ($null -ne $Previous) { $PreviousCode = $Previous.Value }
        }

        AfterEach {
            if ($null -eq $Previous) {
                $Variables.Remove('global:LASTEXITCODE')
            } else {
                $global:LASTEXITCODE = $PreviousCode
            }
        }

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
            $global:LASTEXITCODE = 0
            { Invoke-UpdateNativeCommand -Name Invoke-TestShim -FailureMessage 'Shim' -ErrorAction Continue } | Should -Throw '*Shim failed*'
        }

        It 'detects errors emitted across a module boundary without counting handled errors' {
            $Shim = New-Module -ScriptBlock {
                $ErrorActionPreference = 'Continue'
                function Invoke-ExternalShim {
                    try { throw 'Handled' } catch { $global:LASTEXITCODE = 0 }
                    if ($args[0] -eq 'fail') {
                        'Starting'
                        Write-Error 'External shim failed' -ErrorAction Continue
                    }
                }
            }
            try {
                { Invoke-UpdateNativeCommand -Name Invoke-ExternalShim -ArgumentList 'fail' -FailureMessage 'Shim' } |
                    Should -Throw '*External shim failed*'
                { Invoke-UpdateNativeCommand -Name Invoke-ExternalShim -ArgumentList 'ok' -FailureMessage 'Shim' } |
                    Should -Not -Throw
            } finally {
                Remove-Module -ModuleInfo $Shim -Force
            }
        }

        It 'ignores a previous exit code when a successful function never launches a process' {
            function Invoke-TestShim { 'Done' }
            $global:LASTEXITCODE = 23
            Invoke-UpdateNativeCommand -Name Invoke-TestShim -FailureMessage 'Shim'
            $global:LASTEXITCODE | Should -Be 23

            $Variables.Remove('global:LASTEXITCODE')
            Invoke-UpdateNativeCommand -Name Invoke-TestShim -FailureMessage 'Shim'
            $Variables.Get('global:LASTEXITCODE') | Should -BeNullOrEmpty
        }

        It 'lets a script shim forward a child failure despite a caller-local exit code' {
            $Shim = Join-Path $TestDrive 'wrapper.ps1'
            Set-Content -LiteralPath $Shim -Value @'
'Starting child'
& (Get-Process -Id $PID).Path -NoProfile -NonInteractive -Command 'exit 23'
exit $LASTEXITCODE
'@
            $LASTEXITCODE = 0
            $PSNativeCommandUseErrorActionPreference = $false
            { Invoke-UpdateNativeCommand -Name $Shim -FailureMessage 'Shim' } |
                Should -Throw 'Shim failed with exit code 23.'
            $LASTEXITCODE | Should -Be 0
        }

        It 'displays shim records in order and preserves a native prompt without a newline (<Source>)' -ForEach @(
            @{ Source = 'Module' }
            @{ Source = 'Standalone' }
        ) {
            $Helper = (Get-Command Invoke-UpdateNativeCommand).ScriptBlock.File
            if ($Source -eq 'Standalone') {
                $Helper = Join-Path -Path $PSScriptRoot -ChildPath '..\..\..\Scripts\Update-AllTheThings.ps1'
            }
            $Probe = @'
# Windows PowerShell can serialize module-loading progress as CLIXML on stderr.
$ProgressPreference = 'SilentlyContinue'
. $env:TEST_UPDATE_HELPER
function Invoke-TestShim {
    'First'
    & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -Command "[Console]::Error.Write('prompt>')"
    'Second'
}
$Output = @(Invoke-UpdateNativeCommand -Name Invoke-TestShim -FailureMessage 'Shim')
if ($Output.Count -ne 0) { throw 'Shim output leaked into the success stream.' }
'@
            $Encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($Probe))
            $Start = [System.Diagnostics.ProcessStartInfo]::new()
            $Start.FileName = (Get-Process -Id $PID).Path
            $Start.Arguments = "-NoProfile -NonInteractive -OutputFormat Text -EncodedCommand $Encoded"
            $Start.UseShellExecute = $false
            $Start.EnvironmentVariables['TEST_UPDATE_HELPER'] = $Helper
            $Start.RedirectStandardOutput = $true
            $Start.RedirectStandardError = $true
            $Child = [System.Diagnostics.Process]::Start($Start)
            try {
                $Display = $Child.StandardOutput.ReadToEndAsync()
                $Prompt = $Child.StandardError.ReadToEnd()
                $Child.WaitForExit()
                $Child.ExitCode | Should -Be 0
                $NewLine = [Environment]::NewLine
                $Display.Result | Should -BeExactly "First${NewLine}Second${NewLine}"
                $Prompt | Should -BeExactly 'prompt>'
            } finally {
                $Child.Dispose()
            }
        }

        It 'uses the child exit code <ChildCode> even when the caller has <CallerCode>' -ForEach @(
            @{ ChildCode = 23; CallerCode = 0 }
            @{ ChildCode = 0; CallerCode = 9 }
        ) {
            $Child = (Get-Process -Id $PID).Path
            $Arguments = '-NoProfile', '-NonInteractive', '-Command', "exit $ChildCode"
            $LASTEXITCODE = $CallerCode
            $PSNativeCommandUseErrorActionPreference = $false
            $Run = { Invoke-UpdateNativeCommand -Name $Child -ArgumentList $Arguments -FailureMessage 'Child' }
            if ($ChildCode) {
                $Run | Should -Throw "Child failed with exit code $ChildCode."
            } else {
                $Run | Should -Not -Throw
            }
            $LASTEXITCODE | Should -Be $CallerCode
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

    It 'distinguishes a suppressed lookup miss from an emitted provider error' {
        $Fixture = Join-Path $TestDrive 'lookup.ps1'
        Set-Content -LiteralPath $Fixture -Value @'
[CmdletBinding()]
param()
Get-Item -LiteralPath "$PSScriptRoot/missing" -ErrorAction SilentlyContinue
'Completed'
'@
        Invoke-UnattendedPowerShell -Name $Fixture -Parameters @{ ErrorAction = 'Stop' } | Should -Be 'Completed'
        Set-Content -LiteralPath $Fixture -Value "Write-Error 'Provider failure' -ErrorAction Continue"
        { Invoke-UnattendedPowerShell -Name $Fixture } | Should -Throw '*Provider failure*'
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
