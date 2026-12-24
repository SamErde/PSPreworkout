[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseLiteralInitializerForHashtable', '',
    Justification = 'The key comparer test requires a case-sensitive hashtable.')]
param()

BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -ErrorAction Stop
}

Describe 'Get-HashtableValueType' -Tag Unit {
    It 'returns sorted TypeInfo results with independent key and format metadata' {
        $table = @{ Second = [System.Text.StringBuilder]::new(); First = [System.Text.StringBuilder]::new() }

        $results = @(Get-HashtableValueType $table)
        $results.Count | Should -Be 2
        $results[0].ItemKey | Should -BeExactly 'First'
        $results[1].ItemKey | Should -BeExactly 'Second'
        foreach ($result in $results) {
            ($result -is [System.Reflection.TypeInfo]) | Should -BeTrue
            $result.FullName | Should -BeExactly 'System.Text.StringBuilder'
            $result.PSTypeNames[0] | Should -BeExactly 'PSPreworkout.HashtableValueType'
            @($result.PSTypeNames -eq 'PSPreworkout.HashtableValueType').Count | Should -Be 1
        }

        $rawType = $table.First.GetType()
        [object]::ReferenceEquals($results[0].PSObject.BaseObject, $rawType) | Should -BeTrue
        $rawType.PSObject.Properties['ItemKey'] | Should -BeNullOrEmpty
        $rawType.PSTypeNames | Should -Not -Contain 'PSPreworkout.HashtableValueType'
    }

    It 'preserves earlier item keys across pipeline records and later calls' {
        $results = @(@{ First = [datetime]::MinValue }, @{ Second = [datetime]::MaxValue } | Get-HashtableValueType)
        $null = Get-HashtableValueType @{ Third = [datetime]::Today }

        $results.Count | Should -Be 2
        $results[0].ItemKey | Should -BeExactly 'First'
        $results[1].ItemKey | Should -BeExactly 'Second'
    }

    It 'applies the registered table view' {
        $display = Get-HashtableValueType @{ FormatKey = 42 } | Out-String

        $display | Should -Match '(?m)^\s*FormatKey\s+Int32\s+System\.Int32\s*$'
    }

    It 'uses the table comparer for literal lookup and preserves the supplied key spelling' {
        $result = Get-HashtableValueType @{ 'Name[1]' = 42; Name1 = 'decoy' } -Key 'name[1]'
        $result.ItemKey | Should -BeExactly 'name[1]'
        $result.FullName | Should -BeExactly 'System.Int32'

        $table = [hashtable]::new([StringComparer]::Ordinal)
        $table.Add('Name', 42)
        $results = @(Get-HashtableValueType $table -Key 'name' -WarningAction SilentlyContinue -WarningVariable warnings)
        $results.Count | Should -Be 0
        "$warnings" | Should -BeExactly 'Key [name] not found in hashtable.'
    }

    It 'skips missing and null entries and continues with later pipeline records' {
        $results = @(
            @{ Other = 0 }, @{ Target = $null }, @{ Target = 42 } |
                Get-HashtableValueType -Key Target -WarningAction SilentlyContinue -WarningVariable warnings
        )

        $results.Count | Should -Be 1
        $results[0].FullName | Should -BeExactly 'System.Int32'
        @($warnings).Count | Should -Be 1
        "$warnings" | Should -BeExactly 'Key [Target] not found in hashtable.'
        @(Get-HashtableValueType @{ Target = $null }).Count | Should -Be 0
    }

    It 'completes a literal key from <Word> and accepts the completed token' -ForEach @(
        @{ Word = 'o'; ExpectedKey = "O'Brien" }
        @{ Word = '['; ExpectedKey = '[name]' }
        @{ Word = 'star*'; ExpectedKey = 'star*name' }
        @{ Word = '0x'; ExpectedKey = '0x10' }
        @{ Word = "'O''B"; ExpectedKey = "O'Brien" }
        @{ Word = '`''Al`'''; ExpectedKey = "'Al'pha" }
        @{ Word = 'smart'; ExpectedKey = "smart$([char]0x2019)quote" }
        @{ Word = "'key,"; ExpectedKey = 'key,comma' }
    ) {
        $table = @{ Keys = 0; $ExpectedKey = 42; 'star-name' = 'decoy'; Alpha = 'decoy'; '' = 1; 7 = 2 }
        $command = 'Get-HashtableValueType -Hashtable $table -Key '
        $line = $command + $Word
        $completion = TabExpansion2 $line $line.Length
        $completions = $completion.CompletionMatches

        $completions.Count | Should -Be 1
        $completions[0].ResultType | Should -Be 'ParameterValue'
        $completions[0].ListItemText | Should -BeExactly $ExpectedKey
        $completedLine = $line.Remove($completion.ReplacementIndex, $completion.ReplacementLength).Insert(
            $completion.ReplacementIndex, $completions[0].CompletionText
        )
        $result = & ([scriptblock]::Create($completedLine))
        $result.ItemKey | Should -BeExactly $ExpectedKey
        $result.FullName | Should -BeExactly ($table[$ExpectedKey].GetType().FullName)
    }
}
