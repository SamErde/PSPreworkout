BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    # Import the module or function under test
    $ModulePath = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
    $PublicPath = Join-Path -Path $ModulePath -ChildPath 'PSPreworkout\Public'
    . (Join-Path -Path $PublicPath -ChildPath 'Get-EnvironmentVariable.ps1')
}

Describe 'Get-EnvironmentVariable' {
    BeforeEach {
        $name = "PSPreworkout.$([guid]::NewGuid().ToString('N'))"
        $otherName = $name.Replace('.', '_')
        [Environment]::SetEnvironmentVariable($name, 'first', 'Process')
        [Environment]::SetEnvironmentVariable($otherName, 'second', 'Process')
    }

    AfterEach {
        foreach ($key in @($name, $otherName, $name.ToLowerInvariant(), "$name`n")) {
            [Environment]::SetEnvironmentVariable($key, [NullString]::Value, 'Process')
        }
    }

    Context 'Parameter Validation' {
        It 'Should have the correct parameter sets' {
            $Function = Get-Command Get-EnvironmentVariable
            $Function.ParameterSets.Count | Should -Be 2
            $Function.ParameterSets.Name | Should -Contain 'LookupByName'
            $Function.ParameterSets.Name | Should -Contain 'LookupByRegexPattern'
        }

        It 'Should have the correct alias' {
            $Function = Get-Command Get-EnvironmentVariable
            $Function.Definition | Should -Match '\[Alias\(''gev''\)\]'
        }

        It 'Should validate that Name parameter is not null or empty' {
            { Get-EnvironmentVariable -Name '' } | Should -Throw
            { Get-EnvironmentVariable -Name $null } | Should -Throw
        }

        It 'Should validate that Pattern parameter is not null or empty' {
            { Get-EnvironmentVariable -Pattern '' } | Should -Throw
            { Get-EnvironmentVariable -Pattern $null } | Should -Throw
        }
    }

    It 'reads each selected target once' {
        $records = @(Get-EnvironmentVariable -Name $name -Target Process, User, Process)
        $records.Count | Should -Be 1
        $records[0].Value | Should -BeExactly 'first'
    }

    It 'does not return records for an empty pipeline or rejected input' {
        @(@() | Get-EnvironmentVariable -Name $name -Target Process).Count | Should -Be 0
        $records = @(1, 2 | Get-EnvironmentVariable -Name $name -Target Process -ErrorAction Continue 2>&1)
        $records.Count | Should -Be 2
        foreach ($record in $records) {
            $record.FullyQualifiedErrorId | Should -Match '^InputObjectNotBound'
        }
    }

    It 'rejects an undefined enum before reading any target' {
        $invalid = [EnvironmentVariableTarget]::User -bor [EnvironmentVariableTarget]::Machine
        { Get-EnvironmentVariable -Name $name -Target Process, $invalid } |
            Should -Throw -ExceptionType ([System.Management.Automation.ParameterBindingException])
    }

    It 'returns every available target by default with process metadata only for Process' {
        $results = @(Get-EnvironmentVariable)
        $results.Target | Should -Contain 'Process'
        foreach ($target in [EnvironmentVariableTarget].GetEnumValues()) {
            $expected = [Environment]::GetEnvironmentVariables($target)
            $records = @($results | Where-Object Target -EQ $target)
            $records.Count | Should -Be $expected.PSBase.Count
            foreach ($record in $records) {
                $expected.Contains($record.Name) | Should -BeTrue
                if ($target -ne 'Process') {
                    $record.PID | Should -BeNullOrEmpty
                    $record.ProcessName | Should -BeNullOrEmpty
                }
            }
        }
    }

    It 'returns the typed process record with its stored spelling and metadata' {
        $records = @(Get-EnvironmentVariable $name -Target Process)
        $records.Count | Should -Be 1
        $record = $records[0]
        $record.PSObject.TypeNames[0] | Should -BeExactly 'PSPreworkout.EnvironmentVariable'
        $record.Name | Should -BeExactly $name
        $record.Value | Should -BeExactly 'first'
        $record.Target | Should -Be 'Process'
        $record.PID | Should -Be $PID
        $record.ProcessName | Should -BeExactly (Get-Process -Id $PID).Name
    }

    It 'matches a dot literally and excludes the same name with a trailing newline' {
        [Environment]::SetEnvironmentVariable("$name`n", 'newline', 'Process')
        $results = @(Get-EnvironmentVariable -Name $name -Target Process -All)
        $results.Count | Should -Be 1
        $results[0].Value | Should -BeExactly 'first'
    }

    It 'uses the platform name comparison and keeps regex searches case-insensitive' {
        $lower = $name.ToLowerInvariant()
        $windows = $PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows
        if ($windows) {
            $match = @(Get-EnvironmentVariable -Name $lower -Target Process)
            $match.Count | Should -Be 1
            $match[0].Name | Should -BeExactly $name
        } else {
            [Environment]::SetEnvironmentVariable($lower, 'lowercase', 'Process')
            (Get-EnvironmentVariable -Name $name -Target Process).Value | Should -BeExactly 'first'
            (Get-EnvironmentVariable -Name $lower -Target Process).Value | Should -BeExactly 'lowercase'
            Get-EnvironmentVariable -Name $name.ToUpperInvariant() -Target Process | Should -BeNullOrEmpty
        }

        $pattern = '\A' + [regex]::Escape($name.ToUpperInvariant()) + '\z'
        $matchesByPattern = @(Get-EnvironmentVariable -Pattern $pattern -Target User, Process, Machine -All)
        $matchesByPattern.Value | Should -Contain 'first'
        if ($windows) {
            $matchesByPattern.Count | Should -Be 1
        } else {
            $matchesByPattern.Count | Should -Be 2
            $matchesByPattern.Value | Should -Contain 'lowercase'
        }
    }

    It 'applies a pattern across multiple targets and allows pipeline filtering and sorting' {
        $pattern = '^(' + [regex]::Escape($name) + '|' + $otherName + ')$'
        $results = @(Get-EnvironmentVariable -Pattern $pattern -Target Machine, User, Process |
            Where-Object Target -EQ Process | Sort-Object Value)
        $results.Count | Should -Be 2
        $results[0].Name | Should -BeExactly $name
        $results[1].Name | Should -BeExactly $otherName
    }

    It 'limits enumeration to the selected targets with All set to <_>' -ForEach @($true, $false) {
        $all = $_
        $processRecords = @(Get-EnvironmentVariable -Target Process -All:$all)
        $processRecords.Count | Should -Be ([Environment]::GetEnvironmentVariables('Process').PSBase.Count)
        $processRecords.Target | Should -Not -Contain 'User'
        $processRecords.Target | Should -Not -Contain 'Machine'

        $persistent = @(Get-EnvironmentVariable -Target Machine, User -All:$all)
        $persistent.Count | Should -Be ([Environment]::GetEnvironmentVariables('Machine').PSBase.Count +
            [Environment]::GetEnvironmentVariables('User').PSBase.Count)
        $persistent.Target | Should -Not -Contain 'Process'
    }

    It 'returns only matches for mixed targets and no records for misses' {
        $records = @(Get-EnvironmentVariable -Name $name -Target Machine, User, Process)
        $records.Count | Should -Be 1
        $records[0].Target | Should -Be 'Process'
        Get-EnvironmentVariable -Name $name -Target User, Machine | Should -BeNullOrEmpty
        Get-EnvironmentVariable -Pattern ('^missing' + $otherName) | Should -BeNullOrEmpty
    }

    It 'rejects an invalid regex before returning any records from <_>' -ForEach @('Process', 'User', 'Machine') {
        $target = $_
        $received = [System.Collections.Generic.List[string]]::new()
        {
            $ErrorActionPreference = 'Continue'
            Get-EnvironmentVariable -Pattern '[' -Target $target | ForEach-Object { $received.Add($_.Name) }
        } | Should -Throw
        $received.Count | Should -Be 0
    }

    It 'describes the query with Verbose without including the variable value' {
        $messages = Get-EnvironmentVariable -Name $name -Verbose 4>&1 |
            Where-Object { $_ -is [System.Management.Automation.VerboseRecord] }
        $messages[0].Message | Should -Match 'Parameters:'
        $messages[0].Message | Should -Not -Match 'first'
    }
}
