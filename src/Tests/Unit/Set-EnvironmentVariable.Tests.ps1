BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    $ModulePath = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
    $PublicPath = Join-Path -Path $ModulePath -ChildPath 'PSPreworkout\Public'

    function Write-PSPreworkoutTelemetry {
        [CmdletBinding()]
        param(
            [Parameter()]
            [string]$EventName,

            [Parameter()]
            [string[]]$ParameterNamesOnly
        )

        $EventName, $ParameterNamesOnly | Out-Null
    }

    . (Join-Path -Path $PublicPath -ChildPath 'Get-EnvironmentVariable.ps1')
    . (Join-Path -Path $PublicPath -ChildPath 'Set-EnvironmentVariable.ps1')
}

Describe 'Set-EnvironmentVariable' {
    BeforeEach {
        $name = "PSPreworkout_$([guid]::NewGuid().ToString('N'))"
    }

    AfterEach {
        [Environment]::SetEnvironmentVariable($name, [NullString]::Value, 'Process')
    }

    It 'Supports ShouldProcess common parameters' {
        $functionInfo = Get-Command Set-EnvironmentVariable
        $functionInfo.Parameters.Keys | Should -Contain 'WhatIf'
        $functionInfo.Parameters.Keys | Should -Contain 'Confirm'
    }

    It 'sets a process value that Get can read and returns no output' {
        Set-EnvironmentVariable -Name $name -Value 'Coffee=hot' -Target Process -Confirm:$false | Should -BeNullOrEmpty

        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeExactly 'Coffee=hot'
        (Get-EnvironmentVariable -Name $name -Target Process).Value | Should -BeExactly 'Coffee=hot'
    }

    It 'preserves an existing value with WhatIf' {
        [Environment]::SetEnvironmentVariable($name, 'original', 'Process')
        Set-EnvironmentVariable $name 'replacement' Process -WhatIf

        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeExactly 'original'
    }

    It 'does not write for an empty pipeline or rejected input' {
        [Environment]::SetEnvironmentVariable($name, 'original', 'Process')
        @() | Set-EnvironmentVariable $name 'empty' Process
        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeExactly 'original'

        $records = @(1, 2 | Set-EnvironmentVariable $name 'unbound' Process -ErrorAction Continue 2>&1)
        $records.Count | Should -Be 2
        foreach ($record in $records) {
            $record.FullyQualifiedErrorId | Should -Match '^InputObjectNotBound'
        }
        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeExactly 'original'
    }

    It 'rejects an undefined enum before confirmation' {
        $invalid = [EnvironmentVariableTarget]::User -bor [EnvironmentVariableTarget]::Machine
        { Set-EnvironmentVariable $name 'test' $invalid -WhatIf } |
            Should -Throw -ExceptionType ([System.Management.Automation.ParameterBindingException])
    }

    It 'rejects an invalid name before it can overwrite another variable' {
        [Environment]::SetEnvironmentVariable($name, 'original', 'Process')
        { Set-EnvironmentVariable "$name`0suffix" 'replacement' Process -WhatIf } | Should -Throw '*name*NUL*'
        { Set-EnvironmentVariable "$name`0suffix" 'replacement' Process } | Should -Throw '*name*NUL*'
        { Set-EnvironmentVariable "$name=bad" 'replacement' Process -WhatIf } | Should -Throw '*name*=*'
        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeExactly 'original'
    }

    It 'rejects a NUL in a value without disclosing it or writing a prefix' {
        $value = "privatePrefix`0privateSuffix"
        { Set-EnvironmentVariable $name $value Process -WhatIf } | Should -Throw '*value*NUL*'
        $failure = { Set-EnvironmentVariable $name $value Process } | Should -Throw '*value*NUL*' -PassThru
        $failure.Exception.Message | Should -Not -Match 'privatePrefix|privateSuffix'
        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeNullOrEmpty
    }

    It 'validates <_> before confirmation' -ForEach @('User', 'Machine') {
        $target = $_
        if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
            { Set-EnvironmentVariable $name 'test' $target -WhatIf } | Should -Not -Throw
        } else {
            { Set-EnvironmentVariable $name 'test' $target -WhatIf } | Should -Throw "*$target*Windows*"
            { Set-EnvironmentVariable $name 'test' $target } | Should -Throw "*$target*Windows*"
        }
        [Environment]::GetEnvironmentVariable($name, 'Process') | Should -BeNullOrEmpty
    }
}
