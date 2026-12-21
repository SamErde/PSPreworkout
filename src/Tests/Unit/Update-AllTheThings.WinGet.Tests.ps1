BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $InvokeCli = Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Invoke-UpdateAllTheThingsCli.ps1'
}

Describe 'Update-AllTheThings WinGet behavior' {
    It 'upgrades user packages before optional tools on a Windows client without a Server prompt' {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'gh', 'copilot', 'winget'

        $Result.CaptionChecks | Should -Be 1
        $Result.ServerPrompts | Should -Be 0
        $Result.Calls | Should -HaveCount 3
        $Result.Calls.Name | Should -BeExactly @('winget', 'gh', 'copilot')
        $Result.Calls[0].Arguments | Should -HaveCount 7
        $Result.Calls[0].Arguments | Should -BeExactly @(
            'upgrade', '--silent', '--scope', 'user', '--accept-package-agreements', '--accept-source-agreements', '--all'
        )
        $Result.Information[1] | Should -BeExactly '[4] Updating WinGet Packages'
        $Result.Progress[0] | Should -BeExactly 'Updating WinGet Packages (80%)'
        $Result.HostOutput | Should -BeExactly @('stdout from winget', 'stdout from gh', 'stdout from copilot')
        $Result.Output | Should -HaveCount 0
    }

    It 'honors a Windows Server <Decision> and continues to the next available tool' -ForEach @(
        @{ Decision = 'acceptance'; Choice = 0; Expected = @('winget', 'gh') }
        @{ Decision = 'refusal'; Choice = 1; Expected = @('gh') }
    ) {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'winget', 'gh' `
            -Caption 'Windows Server 2025 Datacenter' -ServerChoice $Choice

        $Result.CaptionChecks | Should -Be 1
        $Result.ServerPrompts | Should -Be 1
        $Result.Calls | Should -HaveCount $Expected.Count
        $Result.Calls.Name | Should -BeExactly $Expected
        $Result.Warnings | Should -Match 'This is a server'
        $Result.Output | Should -HaveCount 0
    }

    It 'warns and skips WinGet when Windows cannot be identified' {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'winget' -Caption ''

        $Result.CaptionChecks | Should -Be 1
        $Result.ServerPrompts | Should -Be 0
        $Result.Calls | Should -HaveCount 0
        $Result.Warnings | Should -BeExactly 'Unable to determine the Windows operating system caption. Skipping WinGet updates as a safety precaution.'
        $Result.Output | Should -HaveCount 0
    }

    It 'continues without Windows inspection when <Reason>' -ForEach @(
        @{ Reason = 'explicitly skipped'; Platform = 'Windows'; Tools = @('winget', 'gh'); Options = @{ SkipWinGet = $true } }
        @{ Reason = 'WinGet is missing'; Platform = 'Windows'; Tools = @('gh'); Options = @{} }
        @{ Reason = 'running on Linux'; Platform = 'Linux'; Tools = @('winget', 'gh'); Options = @{} }
        @{ Reason = 'running on macOS'; Platform = 'macOS'; Tools = @('winget', 'gh'); Options = @{} }
    ) {
        $Result = & $InvokeCli -TestPlatform $Platform -Available $Tools -Options $Options

        $Result.CaptionChecks | Should -Be 0
        $Result.ServerPrompts | Should -Be 0
        $Result.Calls | Should -HaveCount 1
        $Result.Calls[0].Name | Should -BeExactly 'gh'
        $Result.Output | Should -HaveCount 0
    }

    It 'bypasses the additional Server prompt with <Option>' -ForEach @(
        @{ Option = '-AcceptPrompts'; Options = @{ AcceptPrompts = $true } }
        @{ Option = '-Confirm:$false'; Options = @{ Confirm = $false } }
    ) {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'winget' -Caption 'Windows Server 2025' -Options $Options

        $Result.CaptionChecks | Should -Be 0
        $Result.ServerPrompts | Should -Be 0
        $Result.Calls | Should -HaveCount 1
        $Result.Calls[0].Name | Should -BeExactly 'winget'
        $Result.Output | Should -HaveCount 0
    }
}
