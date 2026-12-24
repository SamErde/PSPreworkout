BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force
}

Describe 'Get-TypeAccelerator' -Tag Unit {
    It 'publishes the command help URI' {
        (Get-Command Get-TypeAccelerator).HelpUri | Should -BeExactly 'https://day3bits.com/PSPreworkout/Get-TypeAccelerator'
    }

    It 'returns one typed result for a case-insensitive exact name' {
        $rows = @(Get-TypeAccelerator -Name 'InT')
        $rows.Count | Should -Be 1
        $row = $rows[0]
        $row.PSObject.TypeNames[0] | Should -BeExactly 'PSTypeAccelerator'
        (Get-Command Get-TypeAccelerator).OutputType.Name | Should -BeExactly 'PSTypeAccelerator'
        $row.Name | Should -BeExactly 'int'
        $row.Type | Should -BeOfType [string]
        $row.Type | Should -BeExactly 'System.Int32'
        $row.PSVersion | Should -Be $PSVersionTable.PSVersion
    }

    It 'lists the session accelerators by default' {
        $registry = [PSObject].Assembly.GetType('System.Management.Automation.TypeAccelerators')::Get
        $expected = @($registry.Keys)
        Compare-Object $expected (Get-TypeAccelerator).Name -CaseSensitive | Should -BeNullOrEmpty
    }

    It 'returns all and only matching names for a positional wildcard' {
        $expected = (Get-TypeAccelerator).Name -like 'ps*'
        $actual = (Get-TypeAccelerator 'PS*').Name
        $actual | Should -Contain 'psobject'
        Compare-Object $expected $actual | Should -BeNullOrEmpty
    }

    It 'emits nothing for an unknown name' {
        @(Get-TypeAccelerator -Name 'NoSuchTypeAccelerator').Count | Should -Be 0
    }

    It 'reports an invalid wildcard pattern' {
        { Get-TypeAccelerator -Name '[bad' -ErrorAction Stop } | Should -Throw
    }
}
