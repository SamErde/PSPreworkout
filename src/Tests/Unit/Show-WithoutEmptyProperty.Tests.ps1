BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force
}

Describe 'Show-WithoutEmptyProperty' -Tag Unit {
    It 'keeps values that evaluate to true in their original order without changing the input' {
        $source = [PSCustomObject]@{
            Name = 'Desk'
            Width = $null
            Label = ''
            Space = ' '
            Stock = 0
            Adjustable = $false
            Empty = @()
            Single = @(0)
            Pair = @(0, 0)
        }

        $result = Show-WithoutEmptyProperty -Object $source

        $result.PSObject.Properties.Name | Should -BeExactly @('Name', 'Space', 'Pair')
        $result.Name | Should -BeExactly 'Desk'
        $result.Space | Should -BeExactly ' '
        [object]::ReferenceEquals($source.Pair, $result.Pair) | Should -BeTrue
        $source.PSObject.Properties.Name | Should -Contain 'Width'
    }

    It 'copies the value that passed the filter without reading the getter again' {
        $state = @{ Reads = 0 }
        $source = [PSCustomObject]@{}
        $source | Add-Member -MemberType ScriptProperty -Name Computed -Value {
            $state.Reads++
            if ($state.Reads -eq 1) { 'first' }
        }.GetNewClosure()

        $result = $source | Show-WithoutEmptyProperty

        $state.Reads | Should -Be 1
        $result.Computed | Should -BeExactly 'first'
    }

    It 'keeps an iterator at its original position' {
        $items = @('A', 'B').GetEnumerator()
        $source = [PSCustomObject]@{ Items = $items }

        $result = Show-WithoutEmptyProperty $source

        [object]::ReferenceEquals($items, $result.Items) | Should -BeTrue
        $items.MoveNext() | Should -BeTrue
        $items.Current | Should -BeExactly 'A'
    }

    It 'keeps an empty queue because the queue itself evaluates to true' {
        $queue = [System.Collections.Queue]::new()
        $result = [PSCustomObject]@{ Queue = $queue } | Show-WithoutEmptyProperty

        [object]::ReferenceEquals($queue, $result.Queue) | Should -BeTrue
    }

    It 'returns a separate object for each input even when every property is empty' {
        $objects = @(
            [PSCustomObject]@{ Name = 'Desk' }
            [PSCustomObject]@{ Width = $null }
            [PSCustomObject]@{ Height = 42 }
        )

        $results = @($objects | Show-WithoutEmptyProperty)

        $results.Count | Should -Be 3
        [object]::ReferenceEquals($objects[0], $results[0]) | Should -BeFalse
        $results[0].Name | Should -BeExactly 'Desk'
        $results[1].GetType().FullName | Should -BeExactly 'System.Management.Automation.PSCustomObject'
        @($results[1].PSObject.Properties).Count | Should -Be 0
        [object]::ReferenceEquals($objects[2], $results[2]) | Should -BeFalse
        $results[2].PSObject.Properties.Name | Should -BeExactly 'Height'
        $results[2].Height | Should -Be 42
    }
}
