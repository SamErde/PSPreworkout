BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force
}

Describe 'Get-PSProfile' -Tag Unit {
    It 'exports the workshop name as an alias and recommends Personas in help' {
        (Get-Alias Get-PSProfiles).ResolvedCommand.Name | Should -BeExactly 'Get-PSProfile'
        (Get-Command Get-PSProfile).OutputType.Name | Should -BeExactly 'PSPreworkout.PSProfile'
        (Get-Help Get-PSProfile -Full).AlertSet.Alert.Text | Should -Match 'Personas extension for VS Code'
    }

    It 'enforces the current host parameter set and supported values' {
        (Get-Command Get-PSProfile).Parameters['Edition'].Aliases | Should -Not -Contain 'PSEdition'
        { Get-PSProfile -CurrentHost -HostName Console } | Should -Throw
        { Get-PSProfile -CurrentHost -Edition Core } | Should -Throw
        { Get-PSProfile -HostName WindowsTerminal } | Should -Throw
        { Get-PSProfile -Scope AnotherUser } | Should -Throw
        { Get-PSProfile -Edition Preview } | Should -Throw
    }

    It 'completes <Argument> with <Expected>' -ForEach @(
        @{ Argument = '-Scope CurrentUser,A'; Expected = 'AllUsers' }
        @{ Argument = '-Edition D'; Expected = 'Desktop' }
        @{ Argument = '-HostName VSCode, I'; Expected = 'ISE' }
    ) {
        $line = "Get-PSProfile $Argument"
        $matchesFound = [System.Management.Automation.CommandCompletion]::CompleteInput($line, $line.Length, $null)
        $matchesFound.CompletionMatches.CompletionText | Should -Contain $Expected
    }

    Context 'Isolated profile directories' {
        BeforeAll {
            . "$PSScriptRoot/../../PSPreworkout/Private/Write-PSPreworkoutTelemetry.ps1"
            . "$PSScriptRoot/../../PSPreworkout/Private/Get-PSPreworkoutPlatform.ps1"
            . "$PSScriptRoot/../../PSPreworkout/Private/Get-PSProfileLocation.ps1"
            . "$PSScriptRoot/../../PSPreworkout/Private/Get-PSProfileInstallation.ps1"
            . "$PSScriptRoot/../../PSPreworkout/Private/Get-PSProfileItem.ps1"
            . "$PSScriptRoot/../../PSPreworkout/Private/Test-PSProfileLink.ps1"
            . "$PSScriptRoot/../../PSPreworkout/Public/Get-PSProfile.ps1"
        }
        BeforeEach {
            $folder = New-Item -Path $TestDrive -Name ([guid]::NewGuid()) -ItemType Directory
            # Shadow the host variable locally so tests never touch real profile files.
            Set-Variable -Name PROFILE -Scope Local -Value ([PSCustomObject]@{
                CurrentUserCurrentHost = Join-Path $folder 'Microsoft.VSCode_profile.ps1'
                AllUsersCurrentHost    = Join-Path $folder 'shared host.ps1'
                CurrentUserAllHosts    = Join-Path $folder 'profile[1].ps1'
                AllUsersAllHosts       = Join-Path $folder 'shared.ps1'
                OtherProperty          = Join-Path $folder 'unrelated.ps1'
            })
        }

        It 'returns nothing and reports no errors when no profiles exist' {
            @(Get-PSProfile -CurrentHost -ErrorAction Stop -ErrorVariable profileErrors).Count | Should -Be 0
            $profileErrors | Should -BeNullOrEmpty
        }

        It 'returns only existing scripts in load order without running them or expanding wildcards' {
            Set-Content -LiteralPath $PROFILE.CurrentUserCurrentHost -Value 'throw "Do not run this profile"'
            Set-Content -LiteralPath $PROFILE.CurrentUserAllHosts -Value '# literal brackets'
            Set-Content -LiteralPath (Join-Path $folder 'profile1.ps1') -Value '# wildcard match'
            Set-Content -LiteralPath $PROFILE.OtherProperty -Value '# unrelated'

            $rows = @(Get-PSProfile -CurrentHost -ErrorAction Stop)
            $rows.Name | Should -BeExactly @('CurrentUserAllHosts', 'CurrentUserCurrentHost')
            $rows[0].PSObject.TypeNames[0] | Should -BeExactly 'PSPreworkout.PSProfile'
            $rows[0].Exists | Should -BeOfType [bool]
            $rows[0].Exists | Should -BeTrue
            $rows[0].Path | Should -BeExactly $PROFILE.CurrentUserAllHosts
            $rows[0].File | Should -BeOfType [System.IO.FileInfo]
            $rows[0].File.FullName | Should -BeExactly $PROFILE.CurrentUserAllHosts
            $rows[1].Path | Should -BeExactly $PROFILE.CurrentUserCurrentHost
        }

        It 'includes missing paths with -All and keeps file metadata specific to each scope' {
            Set-Content -LiteralPath $PROFILE.AllUsersAllHosts -Value '# shared'

            $rows = @(Get-PSProfile -CurrentHost -All -ErrorAction Stop -ErrorVariable profileErrors)
            $profileErrors | Should -BeNullOrEmpty
            $rows.Name | Should -BeExactly @('AllUsersAllHosts', 'AllUsersCurrentHost', 'CurrentUserAllHosts', 'CurrentUserCurrentHost')
            $rows[0].Exists | Should -BeTrue
            $rows[1].Exists | Should -BeFalse
            $rows[1].Path | Should -BeExactly $PROFILE.AllUsersCurrentHost
            $rows[1].File | Should -BeNullOrEmpty
        }

        It 'ignores undefined or blank paths in a partial host profile' {
            Set-Variable -Name PROFILE -Scope Local -Value ([PSCustomObject]@{
                CurrentUserCurrentHost = ' '
                CurrentUserAllHosts    = $PROFILE.CurrentUserAllHosts
            })
            $rows = @(Get-PSProfile -CurrentHost -All -ErrorAction Stop)
            $rows.Count | Should -Be 1
            $rows[0].Name | Should -BeExactly 'CurrentUserAllHosts'
        }

        It 'reports a directory instead of returning it as a profile and continues' {
            $PROFILE.AllUsersAllHosts = $TestDrive
            Set-Content -LiteralPath $PROFILE.CurrentUserCurrentHost -Value '# valid'
            $rows = @(Get-PSProfile -CurrentHost -ErrorAction SilentlyContinue -ErrorVariable profileErrors)
            $profileErrors[-1].Exception.Message | Should -Match 'AllUsersAllHosts'
            $rows.Count | Should -Be 1
            $rows[0].Name | Should -BeExactly 'CurrentUserCurrentHost'
        }

        It 'honors ErrorAction Stop for a non-file provider item' {
            $PROFILE.AllUsersAllHosts = 'Env:PATH'
            { Get-PSProfile -CurrentHost -All -ErrorAction Stop } | Should -Throw '*is not a file system path*'
        }

        It 'reports an unavailable drive and continues with other paths unless asked to stop' {
            $PROFILE.AllUsersAllHosts = 'MissingProfileDrive:\profile.ps1'
            $rows = @(Get-PSProfile -CurrentHost -All -ErrorAction SilentlyContinue -ErrorVariable profileErrors)
            $profileErrors[-1].Exception.Message | Should -Match 'MissingProfileDrive'
            $rows.Count | Should -Be 3
            $rows.Name | Should -Not -Contain 'AllUsersAllHosts'
            { Get-PSProfile -CurrentHost -All -ErrorAction Stop } | Should -Throw '*MissingProfileDrive*'
        }

        It 'treats a file removed during lookup as absent' {
            Set-Content -LiteralPath $PROFILE.CurrentUserAllHosts -Value '# temporary'
            Mock Get-Item { throw [System.Management.Automation.ItemNotFoundException]::new() }

            $rows = @(Get-PSProfile -CurrentHost -All -ErrorAction Stop)
            $rows.Count | Should -Be 4
            $rows[2].Exists | Should -BeFalse
            $rows[2].File | Should -BeNullOrEmpty
        }

        It 'reports access failures without labeling the affected scope as missing' {
            Mock Test-Path { throw [System.UnauthorizedAccessException]::new('Access denied') } -ParameterFilter {
                $LiteralPath -eq $PROFILE.AllUsersCurrentHost
            }

            $rows = @(Get-PSProfile -CurrentHost -All -ErrorAction SilentlyContinue -ErrorVariable profileErrors)
            $profileErrors[-1].Exception | Should -BeOfType [System.UnauthorizedAccessException]
            $rows.Count | Should -Be 3
            $rows.Name | Should -Not -Contain 'AllUsersCurrentHost'
            { Get-PSProfile -CurrentHost -All -ErrorAction Stop } | Should -Throw '*Access denied*'
        }

        It 'combines matching host and scope values without including shared scripts implicitly' {
            Mock Get-PSProfileInstallation { [PSCustomObject]@{ Directory = $folder.FullName; Installed = $true } }
            Mock Get-PSPreworkoutPlatform { 'Windows' }
            $rows = @(Get-PSProfile -Edition $PSVersionTable.PSEdition -Scope CurrentUser -HostName VSCode, Console -All)
            $rows.HostName | Should -BeExactly @('Console', 'VSCode')
            $rows[0].IsCurrentHost | Should -BeFalse
            $rows[1].IsCurrentHost | Should -BeTrue
            $rows[1].InstallationPath | Should -BeNullOrEmpty
            $rows[1].File | Should -BeNullOrEmpty
            $rows[1].IsBrokenLink | Should -BeFalse
            $rows[1].IsSymbolicLink | Should -BeFalse
        }

        It 'limits current scope without probing excluded paths or other installations' {
            Mock Get-PSProfileInstallation { throw 'Unexpected installation scan' }
            $PROFILE.AllUsersCurrentHost = 'MissingProfileDrive:\profile.ps1'
            $rows = @(Get-PSProfile -All -CurrentHost -Scope CurrentUser -ErrorAction Stop)
            $rows.Name | Should -BeExactly @('CurrentUserAllHosts', 'CurrentUserCurrentHost')
            $rows[1].HostName | Should -BeExactly 'VSCode'
        }

        It 'returns distinct paths for two links to the same target and flags dangling links' {
            $target = Join-Path $folder 'dotfiles.ps1'
            Set-Content -LiteralPath $target -Value '# shared'
            $null = New-Item -ItemType SymbolicLink -Path $PROFILE.CurrentUserCurrentHost -Target $target
            $null = New-Item -ItemType SymbolicLink -Path $PROFILE.AllUsersAllHosts -Target $target

            $rows = @(Get-PSProfile -CurrentHost -ErrorAction Stop)
            $rows.Count | Should -Be 2
            $rows[0].Path | Should -BeExactly $PROFILE.AllUsersAllHosts
            $rows[1].IsSymbolicLink | Should -BeTrue
            $rows[1].LinkTarget | Should -BeExactly $target
            $rows[1].Exists | Should -BeTrue
            $rows[1].IsBrokenLink | Should -BeFalse

            Remove-Item -LiteralPath $target
            $rows = @(Get-PSProfile -CurrentHost -ErrorAction Stop)
            $rows.Count | Should -Be 2
            $rows[0].Exists | Should -BeFalse
            $rows[0].IsBrokenLink | Should -BeTrue
            $rows[0].IsSymbolicLink | Should -BeTrue
            $rows[0].LinkTarget | Should -BeExactly $target
        }

        It 'reports a denied link target instead of classifying it as broken' {
            $target = Join-Path $folder 'private.ps1'
            Set-Content -LiteralPath $target -Value '# private'
            $null = New-Item -ItemType SymbolicLink -Path $PROFILE.CurrentUserCurrentHost -Target $target
            Mock Test-Path { throw [UnauthorizedAccessException]::new('Denied target') } -ParameterFilter {
                $LiteralPath -eq $target
            }

            { Get-PSProfile -CurrentHost -ErrorAction Stop } | Should -Throw '*Denied target*'
        }

        It 'identifies a linked parent separately from the profile script' {
            $real = New-Item -ItemType Directory -Path (Join-Path $folder 'real')
            $kind = if ((Get-PSPreworkoutPlatform) -eq 'Windows') { 'Junction' } else { 'SymbolicLink' }
            $linked = Join-Path $folder 'redirected'
            Set-Content -LiteralPath (Join-Path $real 'profile.ps1') -Value '# ordinary file'
            $null = New-Item -ItemType $kind -Path $linked -Target $real.FullName
            try {
                $PROFILE.CurrentUserAllHosts = Join-Path $linked 'profile.ps1'
                $row = Get-PSProfile -CurrentHost -ErrorAction Stop
                $row.Path | Should -BeExactly $PROFILE.CurrentUserAllHosts
                $row.DirectoryLinkType | Should -BeExactly $kind
                $row.DirectoryLinkTarget | Should -BeExactly $real.FullName
                $row.IsSymbolicLink | Should -BeFalse
                $row.LinkTarget | Should -BeNullOrEmpty
            } finally {
                [IO.Directory]::Delete($linked)
            }
        }

        It 'resolves a relative link from the physical parent but preserves the profile path' -Skip:($env:OS -eq 'Windows_NT') {
            $nested = New-Item -ItemType Directory -Path (Join-Path $folder 'dotfiles/nested') -Force
            Set-Content -LiteralPath (Join-Path $folder 'dotfiles/shared.ps1') -Value '# target'
            $linked = Join-Path $folder 'redirected'
            $null = New-Item -ItemType SymbolicLink -Path $linked -Target $nested.FullName
            Push-Location $nested
            try {
                $null = New-Item -ItemType SymbolicLink -Path 'profile.ps1' -Target '../shared.ps1'
            } finally {
                Pop-Location
            }
            $PROFILE.CurrentUserAllHosts = Join-Path $linked 'profile.ps1'
            $row = Get-PSProfile -CurrentHost -ErrorAction Stop
            $row.Exists | Should -BeTrue
            $row.Path | Should -BeExactly $PROFILE.CurrentUserAllHosts
            $row.LinkTarget | Should -BeExactly '../shared.ps1'
            $row.DirectoryLinkTarget | Should -BeExactly $nested.FullName
        }

        It 'does not collapse a nonexistent directory before a parent reference' -Skip:($env:OS -eq 'Windows_NT') {
            Push-Location $folder
            try {
                Set-Content -LiteralPath 'real.ps1' -Value '# real'
                $null = New-Item -ItemType SymbolicLink -Path $PROFILE.CurrentUserCurrentHost -Target 'absent/../real.ps1'
            } finally {
                Pop-Location
            }
            $row = Get-PSProfile -CurrentHost -ErrorAction Stop
            $row.Exists | Should -BeFalse
            $row.IsBrokenLink | Should -BeTrue
        }

        It 'resolves relative chains and detects cycles' -Skip:($env:OS -eq 'Windows_NT') {
            Push-Location $folder
            try {
                Set-Content -LiteralPath 'target.ps1' -Value '# target'
                $null = New-Item -ItemType SymbolicLink -Path 'middle.ps1' -Target 'target.ps1'
                $null = New-Item -ItemType SymbolicLink -Path $PROFILE.CurrentUserCurrentHost -Target 'middle.ps1'
            } finally {
                Pop-Location
            }
            $row = Get-PSProfile -CurrentHost -ErrorAction Stop
            $row.Exists | Should -BeTrue
            $row.LinkTarget | Should -BeExactly 'middle.ps1'
            $target = Join-Path $folder 'target.ps1'
            Remove-Item -LiteralPath $target
            $null = New-Item -ItemType SymbolicLink -Path $target -Target $PROFILE.CurrentUserCurrentHost
            try {
                { Get-PSProfile -CurrentHost -ErrorAction Stop } | Should -Throw '*Circular*'
            } finally {
                [IO.File]::Delete($target)
            }
        }

        It 'recognizes stable and preview installations on <PlatformName> with an executable' -ForEach @(
            @{ PlatformName = 'Linux'; Root = '/opt/microsoft/powershell' }
            @{ PlatformName = 'macOS'; Root = '/usr/local/microsoft/powershell' }
        ) {
            $stable = Join-Path $folder '7'
            $preview = Join-Path $folder '7-preview'
            $folders = New-Item -ItemType Directory -Path $stable, $preview, (Join-Path $folder '7.3')
            Set-Content -LiteralPath (Join-Path $stable 'pwsh'), (Join-Path $preview 'pwsh') -Value 'Never execute'
            Mock Test-Path { $true } -ParameterFilter { $LiteralPath -eq $Root }
            Mock Get-ChildItem { $folders } -ParameterFilter { $LiteralPath -eq $Root }

            $homes = @(Get-PSProfileInstallation -Edition Core -Platform $PlatformName)
            $installed = @($homes | Where-Object Installed)
            $installed.Directory | Should -Contain $stable
            $installed.Directory | Should -Contain $preview
            ($homes | Where-Object Directory -EQ (Join-Path $folder '7.3')).Installed | Should -BeFalse
        }

        It 'keeps a directory with a broken launcher without inventing empty profile locations' {
            $old = New-Item -ItemType Directory -Path (Join-Path $folder '7-preview')
            $target = Join-Path $folder 'removed'
            Set-Content -LiteralPath $target -Value 'Never execute'
            $null = New-Item -ItemType SymbolicLink -Path (Join-Path $old 'pwsh') -Target $target
            Remove-Item -LiteralPath $target
            Mock Test-Path { $true } -ParameterFilter { $LiteralPath -eq '/opt/microsoft/powershell' }
            Mock Get-ChildItem { $old } -ParameterFilter { $LiteralPath -eq '/opt/microsoft/powershell' }
            $homes = @(Get-PSProfileInstallation -Edition Core -Platform Linux)
            ($homes | Where-Object Directory -EQ $old.FullName).Installed | Should -BeFalse
        }

        It 'distinguishes a Windows PowerShell home from a folder left after removal' {
            $original = $env:SystemRoot
            try {
                $env:SystemRoot = $folder.FullName
                $system = [IO.Path]::Combine($folder.FullName, 'System32', 'WindowsPowerShell', 'v1.0')
                $old = [IO.Path]::Combine($folder.FullName, 'SysWOW64', 'WindowsPowerShell', 'v1.0')
                $null = New-Item -ItemType Directory -Path $system, $old -Force
                Set-Content -LiteralPath (Join-Path $system 'powershell.exe') -Value 'Never execute'
                $homes = @(Get-PSProfileInstallation -Edition Desktop -Platform Windows)
                ($homes | Where-Object Directory -EQ $system).Installed | Should -BeTrue
                ($homes | Where-Object Directory -EQ $old).Installed | Should -BeFalse
            } finally {
                [Environment]::SetEnvironmentVariable('SystemRoot', $original, 'Process')
            }
        }

        It 'discovers registered Windows installations outside Program Files' {
            $registryEntry = [PSCustomObject]@{ Directory = $folder.FullName }
            $registryEntry | Add-Member -MemberType ScriptMethod -Name GetValue -Value {
                param($Name)
                if ($Name -eq 'InstallLocation') { $this.Directory }
            }
            Set-Content -LiteralPath (Join-Path $folder 'pwsh.exe') -Value 'Never execute'
            Mock Test-Path { $LiteralPath -eq 'HKLM:\SOFTWARE\Microsoft\PowerShellCore\InstalledVersions' } -ParameterFilter {
                $LiteralPath -match '^HK(LM|CU):' -or ($PathType -eq 'Container' -and $LiteralPath -ne $folder.FullName)
            }
            Mock Get-ChildItem { $registryEntry } -ParameterFilter { $LiteralPath -like 'HKLM:*' }

            $homes = @(Get-PSProfileInstallation -Edition Core -Platform Windows)
            $homes.Directory | Should -Contain $folder.FullName
        }

        Context 'PowerShell 7, Preview and Windows PowerShell side by side' {
            BeforeEach {
                $stable = Join-Path $folder '7'
                $preview = Join-Path $folder '7-preview'
                $desktop = Join-Path $folder 'v1.0'
                $coreUser = Join-Path $folder 'PowerShell'
                $desktopUser = Join-Path $folder 'WindowsPowerShell'
                $null = New-Item -ItemType Directory -Path $stable, $preview, $desktop, $coreUser, $desktopUser
                $active = if ($PSVersionTable.PSEdition -eq 'Desktop') { $desktop } else { $stable }
                $user = if ($PSVersionTable.PSEdition -eq 'Desktop') { $desktopUser } else { $coreUser }
                $PROFILE.CurrentUserAllHosts = Join-Path $user 'profile.ps1'
                $PROFILE.CurrentUserCurrentHost = Join-Path $user 'Microsoft.VSCode_profile.ps1'
                $PROFILE.AllUsersAllHosts = Join-Path $active 'profile.ps1'
                $PROFILE.AllUsersCurrentHost = Join-Path $active 'Microsoft.VSCode_profile.ps1'
                Mock Get-PSPreworkoutPlatform { 'Windows' }
                Mock Get-PSProfileInstallation {
                    $directories = if ($Edition -eq 'Desktop') { $desktop } else { $stable, $preview, $stable }
                    foreach ($directory in $directories) {
                        [PSCustomObject]@{ Directory = $directory; Installed = $true }
                    }
                }
            }

            It 'uses one user set per edition, one AllUsers set per home and no Windows Terminal script' {
                $rows = @(Get-PSProfile -All -ErrorAction Stop)
                $rows.Count | Should -Be 17
                @($rows.Path | Select-Object -Unique).Count | Should -Be 17
                @($rows | Where-Object IsCurrentHost).Path | Should -BeExactly @(Get-PSProfile -CurrentHost -All).Path
                @($rows | Where-Object HostName -EQ ISE).PSEdition | Should -Be @('Desktop', 'Desktop')
                @($rows | Where-Object InstallationPath -EQ $preview).Count | Should -Be 3
                $rows.Path -match 'WindowsTerminal' | Should -BeNullOrEmpty
                $rows[0].PSEdition | Should -BeExactly 'Core'
                $rows[-1].PSEdition | Should -BeExactly 'Desktop'
                $display = $rows | Out-String -Width 160
                $display | Should -Match 'Scope\s+Host\s+Exists\s+Path'
                $display | Should -Match 'PSEdition:\s+Desktop'
            }

            It 'finds existing scripts for inactive hosts and both editions without executing them' {
                $ise = Join-Path $desktopUser 'Microsoft.PowerShellISE_profile.ps1'
                $console = Join-Path $preview 'Microsoft.PowerShell_profile.ps1'
                $code = Join-Path $coreUser 'Microsoft.VSCode_profile.ps1'
                $terminal = Join-Path $coreUser 'Microsoft.WindowsTerminal_profile.ps1'
                Set-Content -LiteralPath $ise, $console, $code, $terminal -Value 'throw "unexpected profile execution"'

                $rows = @(Get-PSProfile -ErrorAction Stop)
                $rows.Path | Should -BeExactly @($console, $code, $ise)
                $rows[0].InstallationPath | Should -BeExactly $preview
                $rows[1].InstallationPath | Should -BeNullOrEmpty
                $rows[2].HostName | Should -BeExactly 'ISE'
                $filtered = @(Get-PSProfile -Scope CurrentUser, AllUsers -Edition Desktop, Core -HostName Console, ISE)
                $filtered.Path | Should -BeExactly @($console, $ise)
                @(Get-PSProfile -Edition Core -HostName ISE -All).Count | Should -Be 0
            }

            It 'keeps existing user and system scripts but omits empty locations for an uninstalled edition' {
                $other = if ($PSVersionTable.PSEdition -eq 'Desktop') { 'Core' } else { 'Desktop' }
                $oldDirectory = if ($other -eq 'Core') { $coreUser } else { $desktopUser }
                $orphan = Join-Path $oldDirectory 'profile.ps1'
                Set-Content -LiteralPath $orphan -Value '# retained'
                $oldHome = Join-Path $folder 'old'
                $null = New-Item -ItemType Directory -Path $oldHome
                $shared = Join-Path $oldHome 'Microsoft.PowerShell_profile.ps1'
                Set-Content -LiteralPath $shared -Value '# retained'
                Mock Get-PSProfileInstallation { [PSCustomObject]@{ Directory = $oldHome; Installed = $false } }
                $rows = @(Get-PSProfile -All -Edition $other -ErrorAction Stop)
                $rows.Path | Should -BeExactly @($shared, $orphan)
                $rows[0].IsCurrentHost | Should -BeFalse
            }
        }
    }
}
