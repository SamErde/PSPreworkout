BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $root = Join-Path $PSScriptRoot '../../PSPreworkout'
    . "$root/Private/Write-PSPreworkoutTelemetry.ps1"
    . "$root/Private/Get-PSPreworkoutPlatform.ps1"
    . "$root/Private/Invoke-WindowsTerminalDelegation.ps1"
    . "$root/Public/Set-DefaultTerminal.ps1"
    . "$root/Public/Initialize-PSEnvironmentConfiguration.ps1"

    # Never load the real registry opener, even when running on Windows.
    function Open-TerminalStartupKey { throw 'Unexpected registry access' }

    class TestTerminalKey {
        [hashtable]$Values = @{}
        [hashtable]$Kinds = @{}
        [int]$Writes
        [int]$FailAt
        [bool]$Conflict
        [bool]$FailRecovery
        [bool]$Disposed

        [string[]] GetValueNames() { return $this.Values.Keys }
        [object] GetValue([string]$Name) { return $this.Values[$Name] }
        [string] GetValueKind([string]$Name) {
            if ($this.Kinds.ContainsKey($Name)) { return $this.Kinds[$Name] }
            return 'String'
        }
        [void] SetValue([string]$Name, [string]$Value, [string]$Kind) {
            $this.Writes++
            if ($this.Writes -eq $this.FailAt) {
                if ($this.Conflict) { $this.Values.DelegationConsole = 'external' }
                throw 'Write denied'
            }
            $this.Values[$Name] = $Value
            $this.Kinds[$Name] = $Kind
        }
        [void] DeleteValue([string]$Name) {
            if ($this.FailRecovery) { throw 'Delete denied' }
            $this.Values.Remove($Name)
        }
        [void] Dispose() { $this.Disposed = $true }
    }

    function Get-TestTerminalKey { [TestTerminalKey]::new() }
}

Describe 'Default terminal preference' {
    BeforeEach {
        $fakeKey = Get-TestTerminalKey
        Mock Get-PSPreworkoutPlatform { 'Windows' }
        Mock Open-TerminalStartupKey { $fakeKey }
        Mock Write-Information
    }

    It 'rejects unsupported or empty names before opening the key' {
        foreach ($invalid in 'PowerShell', 'CommandPrompt', '', $null) {
            { Set-DefaultTerminal -Name $invalid } | Should -Throw '*Name*'
        }
        Should -Invoke Open-TerminalStartupKey -Times 0 -Exactly
        Should -Invoke Write-Information -Times 0 -Exactly
    }

    It 'does not apply the default after a pipeline binding error' {
        $bindingError = 'PowerShell' | Set-DefaultTerminal -ErrorAction Continue 2>&1
        $bindingError | Should -BeOfType ([System.Management.Automation.ErrorRecord])
        Should -Invoke Open-TerminalStartupKey -Times 0 -Exactly
        Should -Invoke Write-Information -Times 0 -Exactly
    }

    It 'does not open the key or announce success during preview' {
        Set-DefaultTerminal -WhatIf
        Should -Invoke Open-TerminalStartupKey -Times 0 -Exactly
        Should -Invoke Write-Information -Times 0 -Exactly
    }

    It 'writes the Windows Terminal pair once and preserves unrelated values' {
        $fakeKey.Values.Other = 'keep'
        Set-DefaultTerminal | Should -BeNullOrEmpty
        $fakeKey.Values.DelegationConsole | Should -BeExactly '{2EACA947-7F5F-4CFA-BA87-8F7FBEEFBE69}'
        $fakeKey.Values.DelegationTerminal | Should -BeExactly '{E12CFF52-A866-4C77-9A90-F570A7AA2C6B}'
        $fakeKey.Kinds.DelegationConsole | Should -Be 'String'
        $fakeKey.Kinds.DelegationTerminal | Should -Be 'String'
        $fakeKey.Disposed | Should -BeTrue
        Should -Invoke Write-Information -Times 1 -Exactly
        Set-DefaultTerminal 'windowsterminal'
        $fakeKey.Writes | Should -Be 2
        $fakeKey.Values.Other | Should -Be 'keep'
    }

    It 'stops on a .NET error opening the key under the default error preference' {
        # An enclosing try/catch (including Should -Throw) changes how PowerShell handles method errors.
        $probe = Join-Path $TestDrive 'OpenFailure.ps1'
        @'
param($ModuleRoot)
$ErrorActionPreference = 'Continue'
. "$ModuleRoot/Private/Invoke-WindowsTerminalDelegation.ps1"
. "$ModuleRoot/Public/Set-DefaultTerminal.ps1"
function Write-PSPreworkoutTelemetry {}
function Get-PSPreworkoutPlatform { 'Windows' }
function Open-TerminalStartupKey { [int]::Parse('simulated-open-failure') }
Set-DefaultTerminal
'@ | Set-Content -LiteralPath $probe
        $result = & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -File $probe $root 2>&1
        $LASTEXITCODE | Should -Not -Be 0
        $result | Out-String | Should -Match 'simulated-open-failure'
        $result | Out-String | Should -Not -Match 'preference saved'
    }

    It 'checks both value kinds before changing either one' {
        $fakeKey.Values.DelegationTerminal = '%TEMP%'
        $fakeKey.Kinds.DelegationTerminal = 'ExpandString'
        { Set-DefaultTerminal } | Should -Throw '*REG_SZ*DelegationTerminal*'
        $fakeKey.Writes | Should -Be 0
        $fakeKey.Disposed | Should -BeTrue
    }

    It 'stops after the first write fails' {
        $fakeKey.FailAt = 1
        { Set-DefaultTerminal } | Should -Throw '*DelegationConsole*Write denied*'
        $fakeKey.Writes | Should -Be 1
        Should -Invoke Write-Information -Times 0 -Exactly
    }

    It 'restores a prior string including an empty string after a failed second write' {
        foreach ($old in 'previous', '') {
            $fakeKey = Get-TestTerminalKey
            $fakeKey.Values.DelegationConsole = $old
            $fakeKey.Values.DelegationTerminal = 'prior terminal'
            $fakeKey.FailAt = 2
            { Set-DefaultTerminal } | Should -Throw '*DelegationTerminal*Write denied*'
            $fakeKey.Values.DelegationConsole | Should -BeExactly $old
            $fakeKey.Values.DelegationTerminal | Should -BeExactly 'prior terminal'
            $fakeKey.Disposed | Should -BeTrue
        }
        Should -Invoke Write-Information -Times 0 -Exactly
    }

    It 'removes only the newly added value on failure and permits retry' {
        $fakeKey.Values.Other = 'keep'
        $fakeKey.FailAt = 2
        { Set-DefaultTerminal } | Should -Throw '*Write denied*'
        $fakeKey.Values.Count | Should -Be 1
        $fakeKey.Values.Other | Should -Be 'keep'
        Set-DefaultTerminal
        $fakeKey.Values.Count | Should -Be 3
    }

    It 'preserves both the original error and the recovery error' {
        $fakeKey.FailAt = 2
        $fakeKey.FailRecovery = $true
        { Set-DefaultTerminal } | Should -Throw '*Write denied*restore DelegationConsole*Delete denied*'
        Should -Invoke Write-Information -Times 0 -Exactly
    }

    It 'does not undo a conflicting edit' {
        $fakeKey.FailAt = 2
        $fakeKey.Conflict = $true
        { Set-DefaultTerminal } | Should -Throw '*Write denied*changed during the update*'
        $fakeKey.Values.DelegationConsole | Should -Be 'external'
    }

    It 'blocks overlapping updates before opening the key' {
        $mutex = [Threading.Mutex]::new($false, 'Local\PSPreworkout.DefaultTerminal')
        try {
            { Set-DefaultTerminal } | Should -Throw '*in progress*'
            Should -Invoke Open-TerminalStartupKey -Times 0 -Exactly
        } finally {
            $mutex.Dispose()
        }
    }
}

Describe 'Environment setup' {
    BeforeAll {
        # Local stubs also bypass PowerShellGet's dynamic parameter discovery.
        foreach ($command in 'git', 'Set-PSRepository', 'Install-Module', 'Install-PSUnixTabCompletion', 'Set-PSReadLineOption') {
            Set-Item -Path "Function:local:$command" -Value {}
        }
        Set-Item -Path Function:local:Get-PSReadLineOption -Value { @{ AddToHistoryHandler = $null } }
        $setup = @{ Name = 'Test'; Email = 'test@example.org'; SkipModules = $true; SkipPackages = $true }
        $inputEncoding = [Console]::InputEncoding
        $outputEncodingBefore = [Console]::OutputEncoding
        $history = Get-Variable -Name __DefaultHistoryHandler -Scope Global -ErrorAction SilentlyContinue
        $previousHandler = $history.Value
    }

    AfterAll {
        [Console]::InputEncoding = $inputEncoding
        [Console]::OutputEncoding = $outputEncodingBefore
        if ($history) {
            Set-Variable -Name __DefaultHistoryHandler -Scope Global -Value $previousHandler
        } else {
            Remove-Variable -Name __DefaultHistoryHandler -Scope Global -ErrorAction SilentlyContinue
        }
    }

    It 'handles module setup with SkipModules=<Skip> and a custom list=<Custom>' -ForEach @(
        @{ Skip = $true; Custom = $false }
        @{ Skip = $true; Custom = $true }
        @{ Skip = $false; Custom = $true }
        @{ Skip = $false; Custom = $false }
    ) {
        $actions = [System.Collections.Generic.List[string]]::new()
        $options = $setup.Clone()
        $options.SkipModules = $Skip
        if ($Custom) { $options.Modules = @('ExampleModule') }
        Mock Get-PSPreworkoutPlatform { 'Linux' }

        # Scope stubs to setup so module management in Pester remains available.
        & {
            Set-Item -Path Function:local:git -Value { $actions.Add('git') }
            Set-Item -Path Function:local:Set-PSRepository -Value { $actions.Add('trust') }
            Set-Item -Path Function:local:Install-Module -Value { param($Name) $actions.Add("install $Name") }
            Set-Item -Path Function:local:Import-Module -Value { param($Name) $actions.Add("import $Name") }
            Set-Item -Path Function:local:Remove-Module -Value { param($Name) $actions.Add("remove $Name") }
            Set-Item -Path Function:local:Install-PSUnixTabCompletion -Value { $actions.Add('completion') }
            Initialize-PSEnvironmentConfiguration @options
        }

        if ($Skip) {
            $actions | Should -Be @('git', 'git')
        } else {
            $expected = if ($Custom) { 'ExampleModule' } else { 'CompletionPredictor' }
            $actions | Should -Contain 'trust'
            $actions | Should -Contain "install $expected"
            $actions | Should -Contain "import $expected"
            $actions | Should -Contain 'install Pester'
            if ($IsLinux -or $IsMacOS) {
                $actions | Should -Contain 'install Microsoft.PowerShell.UnixTabCompletion'
                $actions | Should -Contain 'completion'
            }
        }
    }

    It 'opens the preference key <Count> times on <Platform> with installed=<Installed> and preview=<Preview>' -ForEach @(
        @{ Platform = 'Windows'; Installed = $true; Preview = $false; Count = 1 }
        @{ Platform = 'Windows'; Installed = $false; Preview = $false; Count = 0 }
        @{ Platform = 'Windows'; Installed = $true; Preview = $true; Count = 0 }
        @{ Platform = 'Linux'; Installed = $true; Preview = $false; Count = 0 }
    ) {
        Mock Get-PSPreworkoutPlatform { $Platform }
        Mock Test-Path { $Installed } -ParameterFilter {
            $LiteralPath -like '*\Microsoft.WindowsTerminal_8wekyb3d8bbwe\wt.exe' -and $PathType -eq 'Leaf'
        }
        Mock Open-TerminalStartupKey { Get-TestTerminalKey }
        Initialize-PSEnvironmentConfiguration @setup -WhatIf:$Preview
        Should -Invoke Open-TerminalStartupKey -Times $Count -Exactly
    }
}
