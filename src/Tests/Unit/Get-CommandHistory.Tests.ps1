BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module (Join-Path $PSScriptRoot '../../PSPreworkout/PSPreworkout.psd1') -Force -ErrorAction Stop
}

Describe 'Get-CommandHistory' -Tag Unit {
    BeforeEach {
        Mock Get-History -ModuleName PSPreworkout {
            [pscustomobject]@{ Id = 7; CommandLine = 'Write-Output alpha'; ExecutionStatus = 'Completed' }
            [pscustomobject]@{ Id = 1; CommandLine = 'ls'; ExecutionStatus = 'Completed' }
            [pscustomobject]@{ Id = 2; CommandLine = "Write-Output O'Brien"; ExecutionStatus = 'Completed' }
            [pscustomobject]@{ Id = 3; CommandLine = "write-output o'brien"; ExecutionStatus = 'Completed' }
            [pscustomobject]@{ Id = 4; CommandLine = 'Get-History'; ExecutionStatus = 'Completed' }
            [pscustomobject]@{ Id = 8; CommandLine = 'Get-Item missing'; ExecutionStatus = 'Failed' }
            [pscustomobject]@{ Id = 6; CommandLine = 'Write-Output zeta'; ExecutionStatus = 'Completed' }
        }
    }

    It 'matches regex alternatives that include an apostrophe' {
        $result = @(Get-CommandHistory -Filter "^write-output O'Brien$", '^ls$', ' ' -ErrorAction Stop)

        ($result.CommandLine -join ',').ToLowerInvariant() | Should -BeExactly "ls,write-output o'brien"
    }

    It 'excludes regex alternatives that include an apostrophe' {
        $result = @(Get-CommandHistory -Filter '^write-output' -Exclude "O'Brien$", 'zeta$' -ErrorAction Stop)

        ($result.Id -join ',') | Should -BeExactly '7'
    }

    It 'returns completed commands in ID order and ignores whitespace-only include patterns' {
        $result = @(Get-CommandHistory -Filter ' ' -ErrorAction Stop)

        ($result.CommandLine -join ',').ToLowerInvariant() | Should -BeExactly "ls,write-output o'brien,write-output zeta,write-output alpha"
    }

    It 'bypasses both regexes and the completion filter with All while keeping results unique and ordered' {
        $result = @(Get-CommandHistory -All -Filter '[' -Exclude '[' -ErrorAction Stop)

        ($result.CommandLine -join ',').ToLowerInvariant() |
            Should -BeExactly "ls,write-output o'brien,get-history,write-output zeta,write-output alpha,get-item missing"
    }

    It 'reports an invalid regex when evaluating the filter' {
        { Get-CommandHistory -Filter '[' -ErrorAction Stop } | Should -Throw
    }
}
