BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force
}

Describe 'Show-LoadedAssembly' -Tag Unit {
    BeforeEach {
        $assemblies = @([string].Assembly, [PSObject].Assembly)
        Mock -ModuleName PSPreworkout Get-LoadedAssembly { $assemblies }
        Mock -ModuleName PSPreworkout Get-Command { } -ParameterFilter { $Name -like 'Out-*GridView' }
    }

    It 'returns the five typed fields in source order without looking for a grid' {
        $rows = @(Show-LoadedAssembly)

        $rows.Count | Should -Be 2
        $rows.Name | Should -Be @($assemblies[0].GetName().Name, $assemblies[1].GetName().Name)
        $row = $rows[0]
        $row.PSObject.Properties.Name | Should -Be 'Name', 'Version', 'Location', 'GlobalAssemblyCache', 'IsFullyTrusted'
        $row.Version | Should -BeOfType [version]
        $row.Version | Should -Be $assemblies[0].GetName().Version
        $row.Location | Should -BeExactly $assemblies[0].Location
        $row.GlobalAssemblyCache | Should -BeOfType [bool]
        $row.GlobalAssemblyCache | Should -Be $assemblies[0].GlobalAssemblyCache
        $row.IsFullyTrusted | Should -BeOfType [bool]
        $row.IsFullyTrusted | Should -Be $assemblies[0].IsFullyTrusted
        Should -Invoke Get-Command -ModuleName PSPreworkout -Times 0 -Exactly -ParameterFilter { $Name -like 'Out-*GridView' }
    }

    It 'preserves an escaped comma in an assembly name' {
        Mock -ModuleName PSPreworkout Get-LoadedAssembly {
            $assembly = [pscustomobject]@{
                FullName            = 'Tools\, West, Version=1.2.3.4, Culture=neutral, PublicKeyToken=null'
                Location            = 'Tools, West.dll'
                GlobalAssemblyCache = $false
                IsFullyTrusted      = $true
            }
            $assembly | Add-Member -MemberType ScriptMethod -Name GetName -Value { [Reflection.AssemblyName]::new($this.FullName) }
            $assembly
        }

        $row = Show-LoadedAssembly
        $row.Name | Should -BeExactly 'Tools, West'
        $row.Version | Should -Be ([version]'1.2.3.4')
    }

    It 'treats an explicitly false switch as omitted' {
        $rows = @(Show-LoadedAssembly -GridView:$false -WarningAction Stop)

        $rows.Count | Should -Be 2
        Should -Invoke Get-Command -ModuleName PSPreworkout -Times 0 -Exactly -ParameterFilter { $Name -like 'Out-*GridView' }
    }

    It 'skips the grid for empty input' {
        Mock -ModuleName PSPreworkout Get-LoadedAssembly { }

        @(Show-LoadedAssembly -GridView -WarningAction Stop).Count | Should -Be 0
        Should -Invoke Get-Command -ModuleName PSPreworkout -Times 0 -Exactly -ParameterFilter { $Name -like 'Out-*GridView' }
    }

    It 'warns without mixing messages or formatting data into the results when no viewer is available' {
        $rows = @(Show-LoadedAssembly -GridView -WarningVariable warnings -WarningAction SilentlyContinue)

        $warnings.Count | Should -Be 1
        $rows.Count | Should -Be 2
        $rows.Location | Should -Be $assemblies.Location
    }

    It 'uses Out-GridView only on Windows when it is the only viewer available' {
        $displayed = [System.Collections.Generic.List[object]]::new()
        $viewer = {
            [CmdletBinding()]
            param([Parameter(ValueFromPipeline)]$InputObject)
            process { $displayed.Add($InputObject) }
        }.GetNewClosure()
        Mock -ModuleName PSPreworkout Get-Command { $viewer } -ParameterFilter { $Name -eq 'Out-GridView' }

        $rows = @(Show-LoadedAssembly -GridView -WarningVariable warnings -WarningAction SilentlyContinue)

        $rows.Count | Should -Be 2
        if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
            $displayed.Location | Should -Be $assemblies.Location
            $warnings.Count | Should -Be 0
        } else {
            $displayed.Count | Should -Be 0
            $warnings.Count | Should -Be 1
        }
    }

    It 'displays every row in the preferred viewer and ignores selections' {
        $displayed = [System.Collections.Generic.List[object]]::new()
        $viewer = {
            [CmdletBinding()]
            param([Parameter(ValueFromPipeline)]$InputObject)
            process {
                $displayed.Add($InputObject)
                $InputObject
            }
        }.GetNewClosure()
        Mock -ModuleName PSPreworkout Get-Command { $viewer } -ParameterFilter { $Name -like 'Out-*GridView' }

        $rows = @(Show-LoadedAssembly -GridView -WarningAction Stop)

        $rows.Count | Should -Be 2
        $rows.Location | Should -Be $assemblies.Location
        $displayed.Location | Should -Be $rows.Location
        $preferred = if ($PSVersionTable.PSEdition -eq 'Core') { 'Out-ConsoleGridView' } else { 'Out-GridView' }
        Should -Invoke Get-Command -ModuleName PSPreworkout -Times 1 -Exactly -ParameterFilter { $Name -eq $preferred }
    }

    It 'warns and returns all rows once if the viewer fails after emitting a selection' {
        Mock -ModuleName PSPreworkout Get-Command {
            {
                [CmdletBinding()]
                param([Parameter(ValueFromPipeline)]$InputObject)
                process {
                    $InputObject
                    Write-Error 'Viewer failed'
                }
            }
        } -ParameterFilter { $Name -like 'Out-*GridView' }

        $rows = @(Show-LoadedAssembly -GridView -WarningVariable warnings -WarningAction SilentlyContinue)

        $warnings.Count | Should -Be 1
        $warnings[0].Message | Should -Match 'Viewer failed'
        $rows.Count | Should -Be 2
        $rows.Location | Should -Be $assemblies.Location
    }
}
