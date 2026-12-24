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
        $Result.Verbose | Should -Contain 'Updating GitHub CLI Extensions was skipped because gh was not found.'
        $Result.Verbose | Should -Contain 'Updating GitHub Copilot CLI was skipped because copilot was not found.'
        $Result.Output | Should -HaveCount 0
    }

    It 'updates GitHub extensions before Copilot and completes progress' {
        $Result = & $InvokeCli -Available 'copilot', 'gh'

        $Result.Calls | Should -HaveCount 2
        $Result.Calls.Name | Should -BeExactly @('gh', 'copilot')
        $Result.Calls[0].Arguments | Should -BeExactly @('extension', 'upgrade', '--all')
        $Result.Calls[1].Arguments | Should -BeExactly @('update')
        $Result.Information[1..3] | Should -BeExactly @(
            'Updating GitHub CLI Extensions', 'Updating GitHub Copilot CLI', 'Completed 2, skipped 2, previewed 0, failed 0.'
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
        $Result.Information[-1] | Should -Not -Match '^Completed'
        $Result.Progress[-1] | Should -Be 'Completed'
        $Result.Progress | Should -Not -Contain 'Finished (100%)'
    }

    It 'previews all available updates without invoking tools or prompting for Server consent' {
        $Result = & $InvokeCli -TestPlatform Windows -Available 'winget', 'gh', 'copilot' -Options @{ WhatIf = $true }

        $Result.Calls | Should -HaveCount 0
        $Result.ProductChecks | Should -Be 0
        $Result.ServerPrompts | Should -Be 0
        $Result.Progress | Should -BeExactly @(
            'Updating WinGet Packages (80%)', 'Updating GitHub CLI Extensions (90%)'
            'Updating GitHub Copilot CLI (95%)', 'Finished (100%)', 'Completed'
        )
        $Result.Output | Should -HaveCount 0
    }

    It 'streams the failed target and skips later work before propagating a native error' {
        $Options = @{ Only = 'GitHubCLI', 'Copilot'; PassThru = $true }
        $Result = & $InvokeCli -Available 'gh', 'copilot' -FailTool gh -Options $Options
        $Result.Calls.Name | Should -BeExactly 'gh'
        $Result.Output.Target | Should -BeExactly @('GitHubCLI', 'Copilot')
        $Result.Output.Status | Should -BeExactly @('Failed', 'Skipped')
        $Result.Output[0].Message | Should -BeExactly $Result.Failure
        $Result.Failure | Should -Match 'exit code 23'
    }

    It 'runs quietly, selects each requested target once and reports unsafe tools' {
        $Options = @{ Only = 'Copilot', 'GitHubCLI', 'githubcli'; PassThru = $true; NonInteractive = $true }
        $Result = & $InvokeCli -Available 'gh', 'copilot', 'winget' -TestPlatform Windows -Options $Options
        $Result.Calls.Name | Should -BeExactly 'gh'
        $Result.Calls[0].Arguments | Should -BeExactly @('extension', 'upgrade', '--all')
        $Result.ProductChecks | Should -Be 0
        $Result.Output.Target | Should -BeExactly @('GitHubCLI', 'Copilot')
        $Result.Output.Status | Should -BeExactly @('Completed', 'Skipped')
        $Result.Output[1].Message | Should -Match 'interactively'
        $Result.Progress | Should -HaveCount 0
        $Result.HostOutput | Should -HaveCount 0
        $Result.Information | Should -HaveCount 0
        $Result.Warnings | Should -HaveCount 1
    }
}
