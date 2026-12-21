BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $InvokeCli = Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Invoke-UpdateAllTheThingsCli.ps1'
}

Describe 'Update-AllTheThings optional CLI updates' {
    It 'runs only the installed tool when <Tool> is available' -ForEach @(
        @{ Tool = 'gh'; Tokens = @('extension', 'upgrade', '--all') }
        @{ Tool = 'copilot'; Tokens = @('update') }
    ) {
        $Result = & $InvokeCli -Available $Tool -Options @{ Confirm = $false }

        $Result.Calls | Should -HaveCount 1
        $Result.Calls[0].Name | Should -BeExactly $Tool
        $Result.Calls[0].Arguments | Should -HaveCount $Tokens.Count
        $Result.Calls[0].Arguments | Should -BeExactly $Tokens
        $Result.HostOutput | Should -BeExactly "stdout from $Tool"
        $Result.Output | Should -HaveCount 0
    }

    It 'reports both missing tools without attempting an update' {
        $Result = & $InvokeCli

        $Result.Calls | Should -HaveCount 0
        $Result.Verbose | Should -Contain '[7] Updating GitHub CLI Extensions was skipped because gh was not found.'
        $Result.Verbose | Should -Contain '[8] Updating GitHub Copilot CLI was skipped because copilot was not found.'
        $Result.Output | Should -HaveCount 0
    }

    It 'updates GitHub extensions before Copilot and completes progress' {
        $Result = & $InvokeCli -Available 'copilot', 'gh'

        $Result.Calls | Should -HaveCount 2
        $Result.Calls.Name | Should -BeExactly @('gh', 'copilot')
        $Result.Calls[0].Arguments | Should -BeExactly @('extension', 'upgrade', '--all')
        $Result.Calls[1].Arguments | Should -BeExactly @('update')
        $Result.Information[1..3] | Should -BeExactly @(
            '[7] Updating GitHub CLI Extensions', '[8] Updating GitHub Copilot CLI', 'Done.'
        )
        $Result.Progress | Should -BeExactly @(
            'Updating GitHub CLI Extensions (90%)', 'Updating GitHub Copilot CLI (95%)', 'Finished (100%)', 'Completed'
        )
        $Result.Output | Should -HaveCount 0
    }

    It 'stops at <Tool> with the original error and no success output' -ForEach @(
        @{ Tool = 'winget'; Expected = @('winget'); Failure = 'WinGet package upgrade failed with exit code 23.' }
        @{ Tool = 'gh'; Expected = @('winget', 'gh'); Failure = 'GitHub CLI extension upgrade failed with exit code 23.' }
        @{ Tool = 'copilot'; Expected = @('winget', 'gh', 'copilot'); Failure = 'GitHub Copilot CLI update failed with exit code 23.' }
    ) {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'winget', 'gh', 'copilot' -FailTool $Tool

        $Result.Failure | Should -BeExactly $Failure
        $Result.Calls | Should -HaveCount $Expected.Count
        $Result.Calls.Name | Should -BeExactly $Expected
        $Result.HostOutput | Should -BeExactly @($Expected | ForEach-Object { "stdout from $_" })
        $Result.Output | Should -HaveCount 0
        $Result.ChocolateyCalls | Should -Be 0
        $Result.Information | Should -Not -Contain 'Done.'
        $Result.Progress | Should -Not -Contain 'Completed'
    }

    It 'previews all available updates without invoking tools or prompting for Server consent' {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'winget', 'gh', 'copilot' -Options @{ WhatIf = $true }

        $Result.Calls | Should -HaveCount 0
        $Result.CaptionChecks | Should -Be 0
        $Result.ServerPrompts | Should -Be 0
        $Result.Progress | Should -BeExactly @(
            'Updating WinGet Packages (80%)', 'Updating GitHub CLI Extensions (90%)'
            'Updating GitHub Copilot CLI (95%)', 'Finished (100%)', 'Completed'
        )
        $Result.Output | Should -HaveCount 0
    }
}
