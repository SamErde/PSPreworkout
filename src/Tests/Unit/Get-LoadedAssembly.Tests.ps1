BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -ErrorAction Stop
    $powerShellAssembly = [PSObject].Assembly
}

Describe 'Get-LoadedAssembly' -Tag Unit {
    It 'exports the command with its alias, help link and assembly output type' {
        $command = Get-Command -Name Get-LoadedAssembly
        (Get-Alias -Name Get-Assembly).Definition | Should -BeExactly $command.Name
        $command.HelpUri | Should -BeExactly 'https://day3bits.com/PSPreworkout/Get-LoadedAssembly'
        $command.OutputType.Type | Should -Be ([System.Reflection.Assembly])
    }

    It 'returns native assemblies with locations in full name order' {
        $assemblies = @(Get-LoadedAssembly)
        $assemblies | Should -Contain $powerShellAssembly
        $assemblies | Should -BeOfType ([System.Reflection.Assembly])
        $assemblies.Where({ -not $_.Location }) | Should -BeNullOrEmpty
        $assemblies.FullName | Should -BeExactly ($assemblies.FullName | Sort-Object)
    }

    It 'matches a simple name without regard to case' {
        $assemblies = @(Get-LoadedAssembly -Name 'system.management.automation')
        $assemblies | Should -Contain $powerShellAssembly
        $assemblies.Where({ $_.GetName().Name -ne 'System.Management.Automation' }) | Should -BeNullOrEmpty
    }

    It 'accepts a positional wildcard' {
        $assemblies = @(Get-LoadedAssembly 'System.*')
        $assemblies | Should -Contain $powerShellAssembly
        $assemblies.Count | Should -BeGreaterThan 1
        $assemblies.GetName().Name | Should -BeLike 'System.*'
        $assemblies.FullName | Should -BeExactly ($assemblies.FullName | Sort-Object)
    }

    It 'returns nothing for a missing name or a full display name' {
        @(Get-LoadedAssembly -Name 'PSPreworkout.MissingAssembly') | Should -HaveCount 0
        @(Get-LoadedAssembly -Name $powerShellAssembly.FullName) | Should -HaveCount 0
    }

    It 'treats a zero-width space after a wildcard as part of the pattern' {
        $pattern = '*' + [char]0x200B
        @(Get-LoadedAssembly -Name $pattern) | Should -HaveCount 0
    }

    It 'keeps distinct assemblies with the same name' -Skip:($PSVersionTable.PSVersion.Major -lt 7) {
        $context = [System.Runtime.Loader.AssemblyLoadContext]::new('AssemblyLookupTest', $true)
        try {
            $copy = $context.LoadFromAssemblyPath($powerShellAssembly.Location)
            $assemblies = @(Get-LoadedAssembly -Name $powerShellAssembly.GetName().Name)
            $assemblies | Should -Contain $powerShellAssembly
            $assemblies | Should -Contain $copy
        } finally {
            $context.Unload()
        }
    }

    It 'rejects an empty name or malformed wildcard' {
        { Get-LoadedAssembly -Name '' } | Should -Throw -ErrorId 'ParameterArgumentValidationError,Get-LoadedAssembly'
        { Get-LoadedAssembly -Name '[' } | Should -Throw -ErrorId 'ParameterArgumentValidationError,Get-LoadedAssembly'
    }
}
