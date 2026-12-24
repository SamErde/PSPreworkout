BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    Import-Module PowerShellGet -ErrorAction Stop

    # Import the module under test
    $ModuleRoot = Split-Path -Path (Split-Path -Path $PSScriptRoot -Parent) -Parent
    $ModulePath = Join-Path -Path $ModuleRoot -ChildPath 'PSPreworkout'
    Import-Module -Name $ModulePath -Force

    # Mock the required dependencies
    Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
        # Return test data based on the Name parameter
        $TestModules = @(
            [PSCustomObject]@{
                Name = 'TestModule'
                Version = [version]'1.0.0'
                Type = 'Module'
                Repository = 'PSGallery'
                RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                Description = 'Test module description'
                Author = 'Test Author'
                CompanyName = 'Test Company'
                Copyright = '(c) Test'
                PublishedDate = [datetime]'2024-01-01'
                InstalledDate = [datetime]'2024-01-01'
                InstalledLocation = 'C:\Users\Test\Documents\PowerShell\Modules\TestModule\1.0.0'
                IsPrerelease = $false
                Prerelease = $null
            },
            [PSCustomObject]@{
                Name = 'PreReleaseModule'
                Version = [version]'2.0.0'
                Type = 'Module'
                Repository = 'PSGallery'
                RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                Description = 'Prerelease test module'
                Author = 'Test Author'
                CompanyName = 'Test Company'
                Copyright = '(c) Test'
                PublishedDate = [datetime]'2024-01-01'
                InstalledDate = [datetime]'2024-01-01'
                InstalledLocation = 'C:\Users\Test\Documents\PowerShell\Modules\PreReleaseModule\2.0.0'
                IsPrerelease = $true
                Prerelease = 'beta1'
            },
            [PSCustomObject]@{
                Name = 'ThreePartVersion'
                Version = [version]'1.2.3'
                Type = 'Module'
                Repository = 'PSGallery'
                RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                Description = 'Module with 3-part version'
                Author = 'Test Author'
                CompanyName = 'Test Company'
                Copyright = '(c) Test'
                PublishedDate = [datetime]'2024-01-01'
                InstalledDate = [datetime]'2024-01-01'
                InstalledLocation = 'C:\Users\Test\Documents\PowerShell\Modules\ThreePartVersion\1.2.3'
                IsPrerelease = $false
                Prerelease = $null
            },
            [PSCustomObject]@{
                Name = 'FourPartVersion'
                Version = [version]'1.2.3.4'
                Type = 'Module'
                Repository = 'PSGallery'
                RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                Description = 'Module with 4-part version'
                Author = 'Test Author'
                CompanyName = 'Test Company'
                Copyright = '(c) Test'
                PublishedDate = [datetime]'2024-01-01'
                InstalledDate = [datetime]'2024-01-01'
                InstalledLocation = 'C:\Users\Test\Documents\PowerShell\Modules\FourPartVersion\1.2.3.4'
                IsPrerelease = $false
                Prerelease = $null
            }
        )

        # Handle different Name parameter scenarios
        if ($Name -and $Name -ne '*') {
            # Check if it's a wildcard pattern
            if ($Name -like '*Module') {
                return $TestModules | Where-Object { $_.Name -like $Name }
            } else {
                # Direct name match
                return $TestModules | Where-Object { $_.Name -in $Name }
            }
        }
        return $TestModules
    }

    Mock -ModuleName PSPreworkout -CommandName Find-PSResource {
        # Return online versions based on module name
        switch ($Name) {
            'TestModule' {
                return [PSCustomObject]@{
                    Name = 'TestModule'
                    Version = [version]'1.1.0'
                    Repository = 'PSGallery'
                    Description = 'Test module description'
                    Author = 'Test Author'
                    IsPrerelease = $false
                    Prerelease = $null
                    ReleaseNotes = 'Updated version'
                }
            }
            'PreReleaseModule' {
                return [PSCustomObject]@{
                    Name = 'PreReleaseModule'
                    Version = [version]'2.1.0'
                    Repository = 'PSGallery'
                    Description = 'Prerelease test module'
                    Author = 'Test Author'
                    IsPrerelease = $true
                    Prerelease = 'beta2'
                    ReleaseNotes = 'Updated prerelease'
                }
            }
            'ThreePartVersion' {
                return [PSCustomObject]@{
                    Name = 'ThreePartVersion'
                    Version = [version]'1.2'
                    Repository = 'PSGallery'
                    Description = 'Module with 3-part version'
                    Author = 'Test Author'
                    IsPrerelease = $false
                    Prerelease = $null
                    ReleaseNotes = 'No updates'
                }
            }
            'FourPartVersion' {
                return [PSCustomObject]@{
                    Name = 'FourPartVersion'
                    Version = [version]'1.2.3.4'
                    Repository = 'PSGallery'
                    Description = 'Module with 4-part version'
                    Author = 'Test Author'
                    IsPrerelease = $false
                    Prerelease = $null
                    ReleaseNotes = 'No updates'
                }
            }
            default {
                throw "Module '$Name' was not found"
            }
        }
    }

    # Keep the provider tests offline. Gallery transport has separate feed fixtures.
    Mock -ModuleName PSPreworkout Get-PSResourceRepository {
        [PSCustomObject]@{ Name = 'PSGallery'; Uri = 'https://www.powershellgallery.com/api/v2' }
        foreach ($repo in 'TestRepo', 'UserRepo', 'MachineRepo', 'First', 'Second', 'Stable') {
            [PSCustomObject]@{ Name = $repo; Uri = "https://example.test/$repo" }
        }
    }

    Mock -ModuleName PSPreworkout Test-PSPreworkoutCommand { $true }
}

Describe 'Get-ModulesWithUpdate' {
    BeforeAll {
        Mock -ModuleName PSPreworkout Get-GalleryModuleVersion { @{} }
    }

    Context 'Basic Functionality' {
        It 'Should return modules with updates available' {
            $Result = Get-ModulesWithUpdate -Name 'TestModule'

            $Result | Should -Not -BeNullOrEmpty
            $Result.Name | Should -Be 'TestModule'
            $Result.Version | Should -Be ([version]'1.0.0')
            $Result.OnlineVersion | Should -Be ([version]'1.1.0')
            $Result.UpdateAvailable | Should -Be $true
        }

        It 'Should handle prerelease modules correctly' {
            $Result = Get-ModulesWithUpdate -Name 'PreReleaseModule'

            $Result | Should -Not -BeNullOrEmpty
            $Result.Name | Should -Be 'PreReleaseModule'
            $Result.Version | Should -Be ([version]'2.0.0')
            $Result.OnlineVersion | Should -Be ([version]'2.1.0')
            $Result.UpdateAvailable | Should -Be $true
        }

        It 'Should return custom PSPreworkout.ModuleInfo objects' {
            $Result = Get-ModulesWithUpdate -Name 'TestModule'

            $Result.PSTypeNames[0] | Should -Be 'PSPreworkout.ModuleInfo'
        }

        It 'Should include all required properties' {
            $Result = Get-ModulesWithUpdate -Name 'TestModule'

            $Result.Name | Should -Not -BeNullOrEmpty
            $Result.Version | Should -Not -BeNullOrEmpty
            $Result.OnlineVersion | Should -Not -BeNullOrEmpty
            $Result.UpdateAvailable | Should -Be $true
            $Result.Repository | Should -Not -BeNullOrEmpty
            $Result.Description | Should -Not -BeNullOrEmpty
            $Result.Author | Should -Not -BeNullOrEmpty
        }

        It 'Should include prerelease status properties' {
            $Result = Get-ModulesWithUpdate -Name 'TestModule'

            $Result.PSObject.Properties['IsInstalledPrerelease'] | Should -Not -BeNullOrEmpty
            $Result.PSObject.Properties['IsOnlinePrerelease'] | Should -Not -BeNullOrEmpty
            $Result.IsInstalledPrerelease | Should -BeOfType [bool]
            $Result.IsOnlinePrerelease | Should -BeOfType [bool]
        }
    }

    Context 'Version Normalization' {
        It 'Should normalize 3-part versions correctly' {
            # ThreePartVersion: Installed 1.2.3, Online 1.2 -> should normalize to 1.2.3.0 and 1.2.0.0
            $Result = Get-ModulesWithUpdate -Name 'ThreePartVersion'

            # Since 1.2.3.0 > 1.2.0.0, no update should be found
            $Result | Should -BeNullOrEmpty
        }

        It 'Should normalize 4-part versions correctly' {
            # FourPartVersion: Both 1.2.3.4, should be equal after normalization
            $Result = Get-ModulesWithUpdate -Name 'FourPartVersion'

            # Since versions are equal, no update should be found
            $Result | Should -BeNullOrEmpty
        }

        It 'Should handle versions with Build/Revision of -1' {
            # This tests the core issue we fixed with .NET Version normalization
            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                return [PSCustomObject]@{
                    Name = 'BuildRevisionTest'
                    Version = [version]'1.0'  # This creates Build=-1, Revision=-1
                    Type = 'Module'
                    Repository = 'PSGallery'
                    RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                    Description = 'Test module'
                    Author = 'Test'
                    CompanyName = 'Test'
                    Copyright = '(c) Test'
                    PublishedDate = [datetime]'2024-01-01'
                    InstalledDate = [datetime]'2024-01-01'
                    InstalledLocation = 'C:\Test'
                    IsPrerelease = $false
                    Prerelease = $null
                }
            } -ParameterFilter { $Name -eq 'BuildRevisionTest' }

            Mock -ModuleName PSPreworkout -CommandName Find-PSResource {
                return [PSCustomObject]@{
                    Name = 'BuildRevisionTest'
                    Version = [version]'1.0.0'  # This creates Build=0, Revision=-1
                    Repository = 'PSGallery'
                    Description = 'Test module'
                    Author = 'Test'
                    IsPrerelease = $false
                    Prerelease = $null
                    ReleaseNotes = 'Test'
                }
            } -ParameterFilter { $Name -eq 'BuildRevisionTest' }

            # This should not throw an error about Build/Revision being -1
            { Get-ModulesWithUpdate -Name 'BuildRevisionTest' } | Should -Not -Throw
        }
    }

    Context 'Prerelease Detection' {
        It 'Should detect prerelease from IsPrerelease property' {
            # This is tested implicitly in the PreReleaseModule test above
            $Result = Get-ModulesWithUpdate -Name 'PreReleaseModule'
            $Result | Should -Not -BeNullOrEmpty
        }

        It 'Should handle modules with unreliable IsPrerelease property' {
            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                return [PSCustomObject]@{
                    Name = 'UnreliablePrerelease'
                    Version = [version]'1.0.0'
                    Type = 'Module'
                    Repository = 'PSGallery'
                    RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                    Description = 'Test module'
                    Author = 'Test'
                    CompanyName = 'Test'
                    Copyright = '(c) Test'
                    PublishedDate = [datetime]'2024-01-01'
                    InstalledDate = [datetime]'2024-01-01'
                    InstalledLocation = 'C:\Test'
                    IsPrerelease = $false  # This is unreliable
                    Prerelease = 'beta1'   # But this indicates it's prerelease
                }
            } -ParameterFilter { $Name -eq 'UnreliablePrerelease' }

            Mock -ModuleName PSPreworkout -CommandName Find-PSResource {
                return [PSCustomObject]@{
                    Name = 'UnreliablePrerelease'
                    Version = [version]'1.1.0'
                    Repository = 'PSGallery'
                    Description = 'Test module'
                    Author = 'Test'
                    IsPrerelease = $true
                    Prerelease = 'beta2'
                    ReleaseNotes = 'Test'
                }
            } -ParameterFilter { $Name -eq 'UnreliablePrerelease' -and $Prerelease -eq $true }

            $Result = Get-ModulesWithUpdate -Name 'UnreliablePrerelease'
            $Result | Should -Not -BeNullOrEmpty
        }
    }

    Context 'Package version ordering' {
        It 'compares PSResourceGet labels <From> and <To> on the same numeric version' -ForEach @(
            @{ From = 'beta1'; To = 'beta2'; Updates = 1 }
            @{ From = 'beta2'; To = 'beta1'; Updates = 0 }
            @{ From = 'beta1'; To = 'beta1'; Updates = 0 }
            @{ From = 'beta.2'; To = 'beta.10'; Updates = 1 }
            @{ From = 'beta.10'; To = 'beta.2'; Updates = 0 }
            @{ From = 'beta2'; To = 'beta10'; Updates = 0 }
            @{ From = 'beta'; To = 'BETA'; Updates = 0 }
            @{ From = 'beta'; To = 'beta.0'; Updates = 1 }
            @{ From = 'rc.2'; To = 'rc.alpha'; Updates = 1 }
            @{ From = 'beta1'; To = $null; Updates = 0 }
            @{ From = $null; To = 'beta2'; Updates = 0 }
        ) {
            Mock -ModuleName PSPreworkout Get-InstalledPSResource {
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Repository = 'TestRepo'; RepositorySourceLocation = 'https://example.test/TestRepo'; Version = [version]'1.0.0'; IsPrerelease = $true; Prerelease = $From }
            }
            Mock -ModuleName PSPreworkout Find-PSResource {
                [PSCustomObject]@{ Name = 'Package'; Version = [version]'1.0.0'; IsPrerelease = $true; Prerelease = $To }
            }

            $Result = @(Get-ModulesWithUpdate -Name Package -PassThru -InformationVariable Messages -WarningAction Stop)
            $Result.Count | Should -Be $Updates
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Prerelease }
            if ($Updates) {
                $Result[0].Version | Should -BeOfType [version]
                $Result[0].OnlineVersion | Should -BeOfType [version]
                $Result[0].IsInstalledPrerelease | Should -BeTrue
                $Result[0].IsOnlinePrerelease | Should -BeTrue
                $Messages -join ' ' | Should -BeLike "*1.0.0-$From*1.0.0-$To*"
            }
        }

        It 'checks <From> against <To> without relying on prerelease metadata' -ForEach @(
            @{ From = '1.0.0-nightly-x.2+sha.01'; To = '1.0.0-nightly-x.10'; Preview = $true; Updates = 1 }
            @{ From = '1.0.0-rc.10'; To = '1.0.0-rc.2'; Preview = $true; Updates = 0 }
            @{ From = '1.0.0-rc+one'; To = '1.0.0-rc+two'; Preview = $true; Updates = 0 }
            @{ From = '1.0.0.0-rc'; To = '1.0.0+build'; Preview = $true; Updates = 1 }
            @{ From = '1.0.0.1-rc'; To = '1.0.0'; Preview = $true; Updates = 0 }
            @{ From = '1.0.0+beta'; To = '2.0.0-beta'; Preview = $false; Updates = 0 }
            @{ From = '1.0.0'; To = '1.0.0.0'; Preview = $false; Updates = 0 }
            @{ From = '1.0'; To = '1.0.0.1'; Preview = $false; Updates = 1 }
            @{ From = '1.9.0'; To = '1.10.0'; Preview = $false; Updates = 1 }
        ) {
            Mock -ModuleName PSPreworkout Get-InstalledPSResource {
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Repository = 'TestRepo'; RepositorySourceLocation = 'https://example.test/TestRepo'; Version = $From }
            }
            Mock -ModuleName PSPreworkout Find-PSResource { [PSCustomObject]@{ Name = 'Package'; Version = $To } }

            $Result = @(Get-ModulesWithUpdate -Name Package -WarningAction Stop)
            $Result.Count | Should -Be $Updates
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Prerelease -eq $Preview }
            if ($Updates) {
                $Result[0].Version | Should -BeExactly $From
                $Result[0].OnlineVersion | Should -BeExactly $To
                $Result[0].IsInstalledPrerelease | Should -Be $Preview
                $Result[0].IsOnlinePrerelease | Should -Be ($To -like '*-*')
            }
        }

        It 'offers <To> for a flag-only prerelease' -ForEach @(
            @{ To = '1.0.0' }
            @{ To = '1.0.1-alpha' }
        ) {
            Mock -ModuleName PSPreworkout Get-InstalledPSResource {
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Repository = 'TestRepo'; RepositorySourceLocation = 'https://example.test/TestRepo'; Version = [version]'1.0.0'; IsPrerelease = $true }
            }
            Mock -ModuleName PSPreworkout Find-PSResource { [PSCustomObject]@{ Name = 'Package'; Version = $To } }

            $Result = Get-ModulesWithUpdate -Name Package -WarningAction Stop
            $Result.OnlineVersion | Should -BeExactly $To
            $Result.IsInstalledPrerelease | Should -BeTrue
        }

        It 'selects the <Winner> repository for installed labels <First> and <Second>' -ForEach @(
            @{ First = 'beta.2'; Second = 'beta.10'; Winner = 'Second'; Updates = 1 }
            @{ First = 'beta.10'; Second = 'beta.2'; Winner = 'First'; Updates = 1 }
            @{ First = 'beta.2'; Second = $null; Winner = 'Second'; Updates = 0 }
            @{ First = $null; Second = 'beta.2'; Winner = 'First'; Updates = 0 }
        ) {
            Mock -ModuleName PSPreworkout Get-InstalledPSResource {
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Version = [version]'1.0.0'; IsPrerelease = $true; Prerelease = $First; Repository = 'First'; RepositorySourceLocation = 'https://example.test/First' }
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Version = [version]'1.0.0.0'; IsPrerelease = $true; Prerelease = $Second; Repository = 'Second'; RepositorySourceLocation = 'https://example.test/Second' }
            }
            Mock -ModuleName PSPreworkout Find-PSResource { [PSCustomObject]@{ Name = 'Package'; Version = '1.0.0-beta.11' } }

            @(Get-ModulesWithUpdate -Name Package -WarningAction Stop).Count | Should -Be $Updates
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Repository -eq $Winner -and $Prerelease }
        }

        It 'prefers an installed stable release over a flag-only prerelease with the same numeric version' {
            Mock -ModuleName PSPreworkout Get-InstalledPSResource {
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Repository = 'TestRepo'; RepositorySourceLocation = 'https://example.test/TestRepo'; Version = [version]'1.0.0.0'; IsPrerelease = $true }
                [PSCustomObject]@{ Name = 'Package'; Type = 'Module'; Version = [version]'1.0.0'; Repository = 'Stable'; RepositorySourceLocation = 'https://example.test/Stable' }
            }
            Mock -ModuleName PSPreworkout Find-PSResource { [PSCustomObject]@{ Name = 'Package'; Version = '1.0.0' } }

            Get-ModulesWithUpdate -Name Package -WarningAction Stop | Should -BeNullOrEmpty
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Repository -eq 'Stable' -and -not $Prerelease }
        }

        It 'skips an invalid user version without falling back to AllUsers or losing other updates' {
            Mock -ModuleName PSPreworkout Get-InstalledPSResource {
                $Installed = if ($Scope -eq 'CurrentUser') { 'invalid' } else { '1.0.0' }
                [PSCustomObject]@{ Name = 'Broken'; Type = 'Module'; Version = $Installed }
            } -ParameterFilter { $Name -contains 'Broken' }

            $Result = Get-ModulesWithUpdate -Name Broken, TestModule -WarningVariable Warnings -WarningAction SilentlyContinue
            $Result.Name | Should -Be 'TestModule'
            $Warnings -join ' ' | Should -Match 'Broken'
            Should -Invoke Get-InstalledPSResource -ModuleName PSPreworkout -Exactly 0 -ParameterFilter { $Scope -eq 'AllUsers' }
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0 -ParameterFilter { $Name -eq 'Broken' }
        }

        It 'uses the separate prerelease label when both labels are valid and retains the original version' {
            Mock -ModuleName PSPreworkout Find-PSResource {
                [PSCustomObject]@{ Name = 'PreReleaseModule'; Version = '2.0.0-alpha'; Prerelease = 'beta2' }
            }

            $Result = Get-ModulesWithUpdate -Name PreReleaseModule -WarningAction Stop
            $Result.OnlineVersion | Should -BeExactly '2.0.0-alpha'
        }

        It 'warns and skips malformed version <Invalid> with label <Label> while keeping other updates' -ForEach @(
            @{ Invalid = '2.0.0+'; Label = $null }
            @{ Invalid = '2.0.0+bad..build'; Label = $null }
            @{ Invalid = '2.0.0-rc.01'; Label = $null }
            @{ Invalid = '2.0.0-rc..1'; Label = $null }
            @{ Invalid = '2.0.0-rc..1'; Label = 'beta2' }
            @{ Invalid = '2.0.0-beta2'; Label = 'rc..1' }
        ) {
            Mock -ModuleName PSPreworkout Find-PSResource {
                [PSCustomObject]@{ Name = 'PreReleaseModule'; Version = $Invalid; Prerelease = $Label }
            } -ParameterFilter { $Name -eq 'PreReleaseModule' }

            $Result = Get-ModulesWithUpdate -Name PreReleaseModule, TestModule -WarningVariable Warnings -WarningAction SilentlyContinue
            $Result.Name | Should -Be 'TestModule'
            $Warnings -join ' ' | Should -Match 'PreReleaseModule'
        }
    }

    Context 'Error Handling' {
        It 'Should handle modules not found in repository' {
            Mock -ModuleName PSPreworkout -CommandName Find-PSResource {
                throw "Module 'NonExistentModule' could not be found"
            } -ParameterFilter { $Name -eq 'NonExistentModule' }

            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                return [PSCustomObject]@{
                    Name = 'NonExistentModule'
                    Version = [version]'1.0.0'
                    Type = 'Module'
                    Repository = 'PSGallery'
                    RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                    Description = 'Test module'
                    Author = 'Test'
                    CompanyName = 'Test'
                    Copyright = '(c) Test'
                    PublishedDate = [datetime]'2024-01-01'
                    InstalledDate = [datetime]'2024-01-01'
                    InstalledLocation = 'C:\Test'
                    IsPrerelease = $false
                    Prerelease = $null
                }
            } -ParameterFilter { $Name -eq 'NonExistentModule' }

            # Should not throw, but should write a warning
            { Get-ModulesWithUpdate -Name 'NonExistentModule' -WarningAction SilentlyContinue } | Should -Not -Throw
        }

        It 'Should handle version parsing errors gracefully' {
            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                return [PSCustomObject]@{
                    Name = 'BadVersionModule'
                    Version = 'invalid-version'  # This will cause parsing issues
                    Type = 'Module'
                    Repository = 'PSGallery'
                    RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'
                    Description = 'Test module'
                    Author = 'Test'
                    CompanyName = 'Test'
                    Copyright = '(c) Test'
                    PublishedDate = [datetime]'2024-01-01'
                    InstalledDate = [datetime]'2024-01-01'
                    InstalledLocation = 'C:\Test'
                    IsPrerelease = $false
                    Prerelease = $null
                }
            } -ParameterFilter { $Name -eq 'BadVersionModule' }

            # Should not throw, but should write a warning and continue
            { Get-ModulesWithUpdate -Name 'BadVersionModule' -WarningAction SilentlyContinue } | Should -Not -Throw
        }
    }

    Context 'Parameter Validation' {
        It 'Should accept wildcard patterns' {
            $Result = Get-ModulesWithUpdate -Name '*Module'
            $Result | Should -Not -BeNullOrEmpty
        }

        It 'Should return updates sorted by name for an array of module names' {
            $Result = Get-ModulesWithUpdate -Name @('TestModule', 'PreReleaseModule')
            $Result.Count | Should -Be 2
            $Result.Name | Should -Be @('PreReleaseModule', 'TestModule')
        }

        It 'Should handle empty results gracefully' {
            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                return @()
            }

            $Result = Get-ModulesWithUpdate -Name 'NonExistentModule'
            $Result | Should -BeNullOrEmpty
        }
    }

    Context 'Pipeline input' {
        It 'Should return each update once in pipeline order' {
            $Result = @('TestModule', 'PreReleaseModule' | Get-ModulesWithUpdate)

            $Result.Name | Should -Be @('TestModule', 'PreReleaseModule')
        }

        It 'Should skip a current module without replaying earlier updates' {
            $Result = @('TestModule', 'FourPartVersion', 'PreReleaseModule' | Get-ModulesWithUpdate)

            $Result.Name | Should -Be @('TestModule', 'PreReleaseModule')
        }

        It 'Should return one update per repeated input with PassThru' {
            $Result = @('TestModule', 'TestModule' | Get-ModulesWithUpdate -PassThru)

            $Result.Name | Should -Be @('TestModule', 'TestModule')
        }
    }

    Context 'PassThru Parameter' {
        It 'Should return objects when PassThru is specified' {
            $Result = Get-ModulesWithUpdate -Name 'TestModule' -PassThru
            $Result | Should -Not -BeNullOrEmpty
            $Result.PSTypeNames[0] | Should -Be 'PSPreworkout.ModuleInfo'
        }
    }

    Context 'Scope priority' {
        BeforeEach {
            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                if ($Name -contains 'Bad?') {
                    Write-Error 'Unsupported pattern' -ErrorAction SilentlyContinue -ErrorId ErrorFilteringNamesForUnsupportedWildcards
                }
                if ($Name -contains 'Missing*') {
                    Write-Error 'No match' -ErrorAction SilentlyContinue -ErrorId InstalledPackageNotFound
                }

                if ($Name -contains 'Dual' -or $Name -contains 'D*') {
                    if ($Scope -ne 'AllUsers') {
                        foreach ($Version in '1.0.0', '1.10.0', '1.9.0') {
                            [PSCustomObject]@{
                                Name = 'Dual'
                                Version = [version]$Version
                                Type = 'Module'
                                Repository = 'UserRepo'
                                RepositorySourceLocation = 'https://example.test/UserRepo'
                                IsPrerelease = $false
                            }
                        }
                    }
                    if ($Scope -ne 'CurrentUser') {
                        [PSCustomObject]@{ Name = 'DUAL'; Version = [version]'3.0.0'; Type = 'Module'; Repository = 'MachineRepo'; RepositorySourceLocation = 'https://example.test/MachineRepo' }
                    }
                }
                if ($Name -contains 'Values' -or $Name -contains 'V*') {
                    if ($Scope -eq 'CurrentUser') {
                        [PSCustomObject]@{ Name = 'Values'; Version = [version]'5.0.0'; Type = 'Script' }
                    } else {
                        foreach ($Version in '1.0.0', '1.5.0', '1.2.0') {
                            [PSCustomObject]@{
                                Name = 'Values'
                                Version = [version]$Version
                                Type = 'Module'
                                Repository = 'MachineRepo'
                                RepositorySourceLocation = 'https://example.test/MachineRepo'
                                IsPrerelease = $false
                            }
                        }
                    }
                }
            }
            Mock -ModuleName PSPreworkout -CommandName Find-PSResource {
                [PSCustomObject]@{ Name = $Name; Version = [version]'2.0.0'; IsPrerelease = $false }
            }
        }

        It 'Checks the highest user version and its repository even when AllUsers has a newer version' {
            $Output = Get-ModulesWithUpdate -Name Dual -Verbose 4>&1
            $Result = @($Output | Where-Object { $_ -isnot [System.Management.Automation.VerboseRecord] })

            $Result.Count | Should -Be 1
            $Result[0].Version | Should -Be ([version]'1.10.0')
            $Result[0].Repository | Should -Be 'UserRepo'
            $Output -join ' ' | Should -Match 'CurrentUser.*1\.10\.0'
            Should -Invoke Get-InstalledPSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Scope -eq 'CurrentUser' }
            Should -Invoke Get-InstalledPSResource -ModuleName PSPreworkout -Exactly 0 -ParameterFilter { $Scope -eq 'AllUsers' }
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Repository -eq 'UserRepo' }
        }

        It 'Falls back to the highest AllUsers module when the user has only a script' {
            $Output = Get-ModulesWithUpdate -Name Values -Verbose 4>&1
            $Result = $Output | Where-Object { $_ -isnot [System.Management.Automation.VerboseRecord] }

            $Result.Version | Should -Be ([version]'1.5.0')
            $Result.Repository | Should -Be 'MachineRepo'
            $Output -join ' ' | Should -Match 'AllUsers.*1\.5\.0'
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter { $Repository -eq 'MachineRepo' }
        }

        It 'Preserves matches across both scopes and ignores missing patterns in a wildcard batch' {
            $Result = Get-ModulesWithUpdate -Name 'V*', 'Missing*', 'D*' -ErrorAction Stop

            $Result.Name | Should -Be @('Dual', 'Values')
            $Result.Version | Should -Be @([version]'1.10.0', [version]'1.5.0')
            Should -Invoke Get-InstalledPSResource -ModuleName PSPreworkout -Exactly 2
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 2
        }

        It 'Reports an unsupported pattern once and keeps valid matches on Continue' {
            $Output = Get-ModulesWithUpdate -Name 'Bad?', 'D*' -ErrorAction Continue 2>&1
            $Errors = @($Output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] })

            $Errors.Count | Should -Be 1
            $Errors[0].FullyQualifiedErrorId | Should -Match '^ErrorFilteringNamesForUnsupportedWildcards,'
            $Output.Name | Should -Be 'Dual'
        }

        It 'Honors Stop for an unsupported pattern' {
            { Get-ModulesWithUpdate -Name 'Bad?', 'D*' -ErrorAction Stop } | Should -Throw '*Unsupported pattern*'
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0
        }

        It 'Does not fall back to AllUsers after a discovery failure mixed with a miss' {
            Mock -ModuleName PSPreworkout -CommandName Get-InstalledPSResource {
                Write-Error 'No match' -ErrorAction SilentlyContinue -ErrorId InstalledPackageNotFound
                Write-Error 'Access denied' -ErrorAction SilentlyContinue -ErrorId PermissionDenied
            } -ParameterFilter { $Scope -eq 'CurrentUser' }

            { Get-ModulesWithUpdate -Name Dual } | Should -Throw '*Access denied*'
            Should -Invoke Get-InstalledPSResource -ModuleName PSPreworkout -Exactly 0 -ParameterFilter { $Scope -eq 'AllUsers' }
            Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0
        }
    }
}

Describe 'Module update providers and repositories' {
    BeforeEach {
        Mock -ModuleName PSPreworkout Get-PSResourceRepository {
            [PSCustomObject]@{ Name = 'PSGallery'; Uri = 'https://www.powershellgallery.com/api/v2/' }
            [PSCustomObject]@{ Name = 'Private'; Uri = 'https://example.test/private' }
        }
        Mock -ModuleName PSPreworkout Invoke-WebRequest {
            # Include a script, an unrelated package and a preview newer than the stable release.
            [PSCustomObject]@{ Content = @'
<feed xmlns="http://www.w3.org/2005/Atom" xmlns:d="urn:data" xmlns:m="urn:metadata">
<entry><m:properties><d:Id>TestModule</d:Id><d:Version>3.0.0-preview</d:Version><d:Tags>PSModule</d:Tags>
<d:IsLatestVersion m:type="Edm.Boolean">false</d:IsLatestVersion><d:IsAbsoluteLatestVersion>true</d:IsAbsoluteLatestVersion></m:properties></entry>
<entry><m:properties><d:Id>TESTMODULE</d:Id><d:Version>1.10.0</d:Version><d:Tags>demo PSModule other</d:Tags>
<d:IsLatestVersion m:type="Edm.Boolean">true</d:IsLatestVersion></m:properties></entry>
<entry><m:properties><d:Id>TestModule</d:Id><d:Version>9.1.0</d:Version><d:Tags>PSScript</d:Tags>
<d:IsLatestVersion>true</d:IsLatestVersion></m:properties></entry>
<entry><m:properties><d:Id>Extra</d:Id><d:Version>9.0.0</d:Version><d:Tags>PSModule</d:Tags>
<d:IsLatestVersion>true</d:IsLatestVersion></m:properties></entry>
<entry><m:properties><d:Id>PreReleaseModule</d:Id><d:Version>2.0.0-beta2</d:Version><d:Tags>PSModule</d:Tags>
<d:IsAbsoluteLatestVersion m:type="Edm.Boolean">true</d:IsAbsoluteLatestVersion></m:properties></entry>
</feed>
'@ }
        }
    }

    It 'batches exact public names, keeps the correct channel and renders both labels' {
        $result = Get-ModulesWithUpdate -Name TestModule, PreReleaseModule
        $result.Name | Should -Be @('PreReleaseModule', 'TestModule')
        $result.OnlineFullVersion | Should -Be @('2.0.0-beta2', '1.10.0')
        $result[0].OnlineVersion | Should -BeOfType [version]
        $result[0].Provider | Should -Be PSResourceGet
        $result[0].Scope | Should -Be CurrentUser
        $result[0].IsOnlinePrerelease | Should -BeTrue
        $result | Out-String -Width 180 | Should -Match '2.0.0-beta1\s+2.0.0-beta2'
        Should -Invoke Invoke-WebRequest -ModuleName PSPreworkout -Exactly 1 -ParameterFilter {
            $Uri -match 'TestModule' -and $Uri -match 'PreReleaseModule' -and $MaximumRedirection -eq 0
        }
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0
    }

    It 'splits a large Gallery request without losing the last module' {
        Mock -ModuleName PSPreworkout Get-InstalledPSResource {
            foreach ($i in 1..11) {
                [PSCustomObject]@{ Name = "Item$i"; Version = '1.0'; Type = 'Module'; Repository = 'PSGallery'; RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2' }
            }
        }
        Mock -ModuleName PSPreworkout Invoke-WebRequest {
            $entries = foreach ($match in [regex]::Matches([uri]::UnescapeDataString($Uri), "Id eq '(Item[0-9]+)'")) {
                "<entry><properties><Id>$($match.Groups[1].Value)</Id><Version>2.0</Version><Tags>PSModule</Tags><IsLatestVersion>true</IsLatestVersion></properties></entry>"
            }
            [PSCustomObject]@{ Content = "<feed>$entries</feed>" }
        }
        @(Get-ModulesWithUpdate).Count | Should -Be 11
        Should -Invoke Invoke-WebRequest -ModuleName PSPreworkout -Exactly 2
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0
    }

    It 'retries only names missing from the batch in their original repository' {
        Mock -ModuleName PSPreworkout Find-PSResource {
            [PSCustomObject]@{ Name = 'ThreePartVersion'; Version = [version]'2.0' }
        }
        $result = Get-ModulesWithUpdate -Name TestModule, ThreePartVersion
        $result.Name | Should -Be @('TestModule', 'ThreePartVersion')
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter {
            $Name -eq 'ThreePartVersion' -and $Repository -eq 'PSGallery'
        }
    }

    It 'falls back on the same source for a failed request or malformed response' -ForEach @('timeout', 'invalid') {
        $failure = $_
        Mock -ModuleName PSPreworkout Invoke-WebRequest {
            if ($failure -eq 'timeout') { throw 'Timed out' }
            [PSCustomObject]@{ Content = '<feed>' }
        }
        (Get-ModulesWithUpdate PreReleaseModule).Name | Should -Be PreReleaseModule
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 1 -ParameterFilter {
            $Repository -eq 'PSGallery' -and $Prerelease
        }
    }

    It 'does not send unverified names to public or native lookups' {
        Mock -ModuleName PSPreworkout Get-InstalledPSResource {
            [PSCustomObject]@{ Name = 'NameOnly'; Type = 'Module'; Repository = 'PSGallery'; Version = '1.0' }
            foreach ($source in 'Unknown', 'Missing', 'PSGallery', '*', '') {
                [PSCustomObject]@{
                    Name = "Internal$source"
                    Type = 'Module'
                    Repository = $source
                    RepositorySourceLocation = 'https://example.test/old'
                    Version = '1.0'
                }
            }
        }
        Get-ModulesWithUpdate -WarningVariable warnings -WarningAction SilentlyContinue | Should -BeNullOrEmpty
        $warnings.Count | Should -Be 6
        Should -Invoke Invoke-WebRequest -ModuleName PSPreworkout -Exactly 0
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0
    }

    It 'checks the registration again before a provider retry' {
        Mock -ModuleName PSPreworkout Get-PSResourceRepository {
            [PSCustomObject]@{ Name = 'PSGallery'; Uri = 'https://example.test/changed' }
        } -ParameterFilter { $Name -eq 'PSGallery' }
        Get-ModulesWithUpdate ThreePartVersion -WarningVariable warnings -WarningAction SilentlyContinue | Should -BeNullOrEmpty
        $warnings -join ' ' | Should -Match 'registration changed'
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0
    }

    It 'keeps private failures private and selects the greatest eligible match for other modules' {
        Mock -ModuleName PSPreworkout Get-InstalledPSResource {
            foreach ($id in 'A', 'B') {
                [PSCustomObject]@{ Name = $id; Version = '1.0'; Type = 'Module'; Repository = 'Private'; RepositorySourceLocation = 'https://example.test/private' }
            }
        }
        Mock -ModuleName PSPreworkout Find-PSResource {
            if ($Name -eq 'A') { throw 'unavailable' }
            foreach ($version in '1.10', '1.9', '2.0-rc') {
                [PSCustomObject]@{ Name = 'B'; Version = $version; Repository = 'Private' }
            }
            [PSCustomObject]@{ Name = 'C'; Version = '8.0' }
            [PSCustomObject]@{ Name = 'B'; Version = '9.0'; Repository = 'Other' }
            [PSCustomObject]@{ Name = 'B'; Version = '8.0'; RepositorySourceLocation = 'https://example.test/changed' }
        }
        $result = Get-ModulesWithUpdate -WarningAction SilentlyContinue -WarningVariable warnings
        $result.Name | Should -Be B
        $result.OnlineFullVersion | Should -Be '1.10'
        $warnings -join ' ' | Should -Match 'unavailable'
        Should -Invoke Invoke-WebRequest -ModuleName PSPreworkout -Exactly 0
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 2 -ParameterFilter { $Repository -eq 'Private' }
        Should -Invoke Find-PSResource -ModuleName PSPreworkout -Exactly 0 -ParameterFilter { -not $Repository }
    }

    It 'shows one optional help tip for a pipeline with updates and none for a current module' {
        $result = 'TestModule', 'TestModule' | Get-ModulesWithUpdate -PassThru -InformationVariable messages
        $result.Count | Should -Be 2
        @($messages -match 'Update-Help').Count | Should -Be 1
        Get-ModulesWithUpdate FourPartVersion -PassThru -InformationVariable messages | Should -BeNullOrEmpty
        $messages -join ' ' | Should -Not -Match 'Update-Help'
    }

    Context 'PowerShellGet' {
        BeforeEach {
            Mock -ModuleName PSPreworkout Get-PSRepository {
                [PSCustomObject]@{ Name = 'PSGallery'; SourceLocation = 'https://www.powershellgallery.com/api/v2' }
                [PSCustomObject]@{ Name = 'Private'; SourceLocation = 'https://example.test/private' }
            }
            Mock -ModuleName PSPreworkout Get-PackageProvider { [PSCustomObject]@{ Version = [version]'3.0.0.1' } }
            Mock -ModuleName PSPreworkout Get-PowerShellGetInventory {
                [PSCustomObject]@{ Name = 'TestModule'; Repository = 'PSGallery'; RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'; Version = '1.0.0'; Scope = 'CurrentUser' }
                [PSCustomObject]@{ Name = 'Tool'; Repository = 'PSGallery'; RepositorySourceLocation = 'https://www.powershellgallery.com/api/v2'; Version = '3.0'; Scope = 'AllUsers' }
                [PSCustomObject]@{ Name = 'Tool'; Repository = 'Private'; RepositorySourceLocation = 'https://example.test/private'; Version = '1.0-beta.10'; Scope = 'CurrentUser' }
                [PSCustomObject]@{ Name = 'Tool'; Repository = 'Private'; RepositorySourceLocation = 'https://example.test/private'; Version = '1.0-beta.2'; Scope = 'CurrentUser' }
            }
            Mock -ModuleName PSPreworkout Find-Module {
                [PSCustomObject]@{ Name = 'Tool'; Repository = 'Private'; Version = '1.0-beta.11' }
            }
        }

        It 'uses the same object contract and Gallery query for either provider' {
            $modern = Get-ModulesWithUpdate TestModule -Provider PSResourceGet
            $legacy = Get-ModulesWithUpdate TestModule -Provider PowerShellGet
            $legacy.PSTypeNames[0] | Should -Be 'PSPreworkout.ModuleInfo'
            $legacy.PSObject.Properties.Name | Should -Be $modern.PSObject.Properties.Name
            $legacy.Version | Should -BeOfType [version]
            $legacy.OnlineVersion | Should -Be $modern.OnlineVersion
            $legacy.Provider | Should -Be PowerShellGet
            Should -Invoke Find-Module -ModuleName PSPreworkout -Exactly 0
        }

        It 'falls back automatically, reads inventory once and checks the selected user prerelease' {
            Mock -ModuleName PSPreworkout Test-PSPreworkoutCommand { $Name -ne 'Get-InstalledPSResource' }
            $result = 'To*', 'TestModule' | Get-ModulesWithUpdate
            $result.Name | Should -Be @('Tool', 'TestModule')
            $result[0].Scope | Should -Be CurrentUser
            $result[0].FullVersion | Should -Be '1.0-beta.10'
            $result[0].OnlineFullVersion | Should -Be '1.0-beta.11'
            Should -Invoke Get-PowerShellGetInventory -ModuleName PSPreworkout -Exactly 1
            Should -Invoke Find-Module -ModuleName PSPreworkout -Exactly 1 -ParameterFilter {
                $Repository -eq 'Private' -and $AllowPrerelease -and $Name -eq 'Tool'
            }
            Should -Invoke Get-InstalledPSResource -ModuleName PSPreworkout -Exactly 0
        }

        It 'does not bootstrap a missing or obsolete NuGet provider' {
            Mock -ModuleName PSPreworkout Get-PackageProvider { [PSCustomObject]@{ Version = [version]'2.8.5.200' } }
            Get-ModulesWithUpdate Tool -Provider PowerShellGet -WarningVariable warnings -WarningAction SilentlyContinue |
                Should -BeNullOrEmpty
            $warnings -join ' ' | Should -Match 'NuGet'
            Should -Invoke Find-Module -ModuleName PSPreworkout -Exactly 0
        }

        It 'restores the process TLS setting when PowerShellGet terminates early' {
            $original = [Net.ServicePointManager]::SecurityProtocol
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::SystemDefault
                Mock -ModuleName PSPreworkout Find-Module {
                    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
                    throw 'lookup failed'
                }
                Get-ModulesWithUpdate Tool -Provider PowerShellGet -WarningAction SilentlyContinue -WarningVariable warnings |
                    Should -BeNullOrEmpty
                $warnings -join ' ' | Should -Match 'lookup failed'
                [Net.ServicePointManager]::SecurityProtocol | Should -Be ([Net.SecurityProtocolType]::SystemDefault)
            } finally {
                [Net.ServicePointManager]::SecurityProtocol = $original
            }
        }

        It 'reports a missing manager without attempting installation' {
            Mock -ModuleName PSPreworkout Test-PSPreworkoutCommand { $false }
            { Get-ModulesWithUpdate } | Should -Throw '*No usable package manager*'
        }
    }
}

Describe 'PowerShellGet installation metadata' {
    It 'matches a saved file URI only to an unambiguous registered path' {
        InModuleScope PSPreworkout {
            $path = Join-Path ([IO.Path]::GetTempPath()) 'Local Feed'
            $source = [uri]::new($path).ToString()
            Mock Get-Package {
                [PSCustomObject]@{ Name = 'Example'; Version = '1.0'; Source = $source; Metadata = @{} }
            }
            $registrations = @{ Renamed = Get-ModuleSourceLocation $path }
            $item = Get-PowerShellGetInventory -Repositories $registrations
            $item.Repository | Should -Be Renamed
            $item.RepositorySourceLocation | Should -Be $path
            $item.Scope | Should -Be Unknown
            $registrations.Other = $path
            (Get-PowerShellGetInventory -Repositories $registrations).Repository | Should -BeNullOrEmpty
        }
    }

    It 'keeps percent escapes in literal paths and recovers a missing local installation directory' {
        InModuleScope PSPreworkout {
            $feedPath = Join-Path ([IO.Path]::GetTempPath()) 'Local%41'
            $other = Join-Path ([IO.Path]::GetTempPath()) 'LocalA'
            (Get-ModuleSourceLocation $feedPath) | Should -Not -Be (Get-ModuleSourceLocation $other)
            Mock Get-Package {
                [PSCustomObject]@{ Name = 'Demo'; Version = '1.0.0-beta'; Source = $feedPath; Metadata = @{} }
            }
            $root = [IO.Path]::GetPathRoot($feedPath)
            (Get-ModuleSourceLocation $root) | Should -Be $root
            Mock Test-Path { $true }
            Mock Import-Clixml {
                $machine = if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) { $env:ProgramFiles } else { '/usr/local/share' }
                $label = if (([string]$LiteralPath).StartsWith($machine)) { 'rc' } else { 'beta' }
                [PSCustomObject]@{ Name = 'Demo'; Version = "1.0.0-$label"; RepositorySourceLocation = $feedPath }
            }
            $item = Get-PowerShellGetInventory -Repositories @{ Other = $other }
            $item.Repository | Should -BeNullOrEmpty
            $item.Scope | Should -Be CurrentUser
            $item.InstalledLocation | Should -BeLike '*Demo*1.0.0'
            Mock Import-Clixml {
                [PSCustomObject]@{ Name = 'Demo'; Version = '1.0.0-beta'; RepositorySourceLocation = $other }
            }
            (Get-PowerShellGetInventory -Repositories @{ Other = $other }).Scope | Should -Be Unknown
        }
    }

    It 'maps standard roots and leaves similar directory names unclassified' {
        InModuleScope PSPreworkout {
            # Get-Package adds -Type dynamically for the PowerShellGet provider.
            Mock Get-Package {
                if ($ProviderName -ne 'PowerShellGet' -or $Type -ne 'Module' -or -not $AllVersions) {
                    throw 'Expected all versions from the PowerShellGet module provider.'
                }
                if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
                    $product = if ($PSVersionTable.PSEdition -eq 'Desktop') { 'WindowsPowerShell' } else { 'PowerShell' }
                    $user = Join-Path ([Environment]::GetFolderPath('MyDocuments')) "$product\Modules"
                    $shared = Join-Path $env:ProgramFiles "$product\Modules"
                } else {
                    $user = [System.Management.Automation.Platform]::SelectProductNameForDirectory('USER_MODULES')
                    $shared = '/usr/local/share/powershell/Modules'
                }
                foreach ($path in $user, (Join-Path $shared 'Example'), "$user-old") {
                    [PSCustomObject]@{
                        Name = 'Example'
                        Version = '1.0.0-beta'
                        Source = 'https://example.test/source'
                        Entities = @([PSCustomObject]@{ Role = 'author'; Name = 'Test Author' })
                        Metadata = @{ SourceName = @('Private'); InstalledLocation = @($path) }
                    }
                }
            }
            $items = @(Get-PowerShellGetInventory)
            $items.Scope | Should -Be @('CurrentUser', 'AllUsers', 'Unknown')
            $items[0].Repository | Should -BeOfType [string]
            $items[0].Repository | Should -Be Private
            $items[0].Author | Should -Be 'Test Author'
        }
    }
}
