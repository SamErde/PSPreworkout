BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    . (Join-Path $PSScriptRoot '../Helpers/Update-AllTheThings.TestHelpers.ps1')
}

Describe 'Write-PSPreworkoutTelemetry' {
    BeforeEach {
        $OriginalTelemetrySetting = $env:PSPREWORKOUT_DISABLE_TELEMETRY
        # Mock the transport before enabling telemetry for payload/failure tests.
        Mock Invoke-RestMethod
        [System.Environment]::SetEnvironmentVariable('PSPREWORKOUT_DISABLE_TELEMETRY', $null, 'Process')
    }

    AfterEach {
        [System.Environment]::SetEnvironmentVariable('PSPREWORKOUT_DISABLE_TELEMETRY', $OriginalTelemetrySetting, 'Process')
    }

    It 'Does not send telemetry when disabled by <Value>' -ForEach @(
        @{ Value = '1' }
        @{ Value = 'true' }
        @{ Value = 'yes' }
        @{ Value = 'TRUE' }
        @{ Value = 'YES' }
    ) {
        [System.Environment]::SetEnvironmentVariable('PSPREWORKOUT_DISABLE_TELEMETRY', $Value, 'Process')

        Write-PSPreworkoutTelemetry -EventName 'Test-Command'

        Should -Invoke Invoke-RestMethod -Times 0 -Exactly
    }

    It 'Posts telemetry with a short timeout and parameter names only' {
        Write-PSPreworkoutTelemetry -EventName 'Test-Command' -ParameterNamesOnly 'Name', 'Target'

        Should -Invoke Invoke-RestMethod -Times 1 -Exactly -ParameterFilter {
            $Uri -eq 'https://us.i.posthog.com/capture/' -and
            $Method -eq 'Post' -and
            $TimeoutSec -eq 2 -and
            ($Body | ConvertFrom-Json).properties.parameters_used[0] -eq 'Name'
        }
    }

    It 'Does not throw when telemetry submission fails' {
        Mock Invoke-RestMethod { throw 'offline' }

        { Write-PSPreworkoutTelemetry -EventName 'Test-Command' } | Should -Not -Throw
    }

    It 'preserves the unattended preview when <Stage> fails' -ForEach @(
        @{ Stage = 'Get-TimeZone'; Requests = 0 }
        @{ Stage = 'ConvertTo-Json'; Requests = 0 }
        @{ Stage = 'Invoke-RestMethod'; Requests = 1 }
    ) {
        Mock $Stage { throw 'telemetry unavailable' }
        $ErrorActionPreference = 'Stop'
        $result = @(Update-AllTheThings -Only Help -NonInteractive -WhatIf -PassThru)
        $result | Should -HaveCount 1
        $result[0].Target | Should -Be Help
        $result[0].Status | Should -Be WhatIf
        Should -Invoke $Stage -Exactly 1
        Should -Invoke Invoke-RestMethod -Exactly $Requests
        $ErrorActionPreference | Should -Be Stop
    }

    It 'does not swallow an actual update failure when metadata is unavailable' {
        Mock Get-TimeZone { throw 'telemetry unavailable' }
        Mock Invoke-UnattendedPowerShell { throw 'update failed' }
        { Update-AllTheThings -Only Help -NonInteractive } | Should -Throw '*update failed*'
        Should -Invoke Invoke-UnattendedPowerShell -Exactly 1
        Should -Invoke Invoke-RestMethod -Exactly 0
    }

    It 'keeps opt-out silent under stopping diagnostic preferences' {
        $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
        $VerbosePreference = 'Stop'
        $DebugPreference = 'Stop'
        Write-PSPreworkoutTelemetry -EventName Example
        $VerbosePreference | Should -Be Stop
        $DebugPreference | Should -Be Stop
        Should -Invoke Invoke-RestMethod -Exactly 0
    }
}
