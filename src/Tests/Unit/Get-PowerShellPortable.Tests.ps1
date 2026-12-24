BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module (Join-Path $PSScriptRoot '../../PSPreworkout/PSPreworkout.psd1') -ErrorAction Stop

    $architecture = if ($PSVersionTable.PSEdition -eq 'Desktop') {
        if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    } else {
        [string][System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
    }
    $script:zipName = 'PowerShell-7.7.1-win-' + ($architecture -replace '^AMD64$', 'x64').ToLowerInvariant() + '.zip'
    $script:releaseUrl = 'https://github.com/PowerShell/PowerShell/releases/download/v7.7.1'

    function Get-TestReleaseAsset {
        param([string]$Name)

        @{
            name                 = $Name
            browser_download_url = "$script:releaseUrl/$Name"
        }
    }
}

Describe 'Get-PowerShellPortable' -Tag Unit {
    BeforeEach {
        $script:destination = (New-Item -Path $TestDrive -Name "download [literal] $([guid]::NewGuid())" -ItemType Directory).FullName
        $script:release = @{ assets = @(Get-TestReleaseAsset -Name $script:zipName) }
        Mock -ModuleName PSPreworkout -CommandName Get-PSPreworkoutPlatform { 'Windows' }
        Mock -ModuleName PSPreworkout -CommandName Invoke-RestMethod { $script:release }
        Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
            [System.IO.File]::WriteAllText($OutFile, 'downloaded archive')
        }
        Mock -ModuleName PSPreworkout -CommandName Unblock-File {}
    }

    It 'exports the command with its alias and online help' {
        (Get-Alias -Name Get-PSPortable).Definition | Should -BeExactly 'Get-PowerShellPortable'
        (Get-Command -Name Get-PowerShellPortable).HelpUri | Should -BeExactly 'https://day3bits.com/PSPreworkout/Get-PowerShellPortable'
    }

    It 'chooses the exact archive and downloads only that file when Extract is <label>' -TestCases @(
        @{ label = 'omitted'; extractArguments = @{} }
        @{ label = 'explicitly false'; extractArguments = @{ Extract = $false } }
    ) {
        param($extractArguments)

        $script:release.assets = @(
            (Get-TestReleaseAsset -Name "$script:zipName.sha256")
            (Get-TestReleaseAsset -Name ($script:zipName -replace '\.zip$', '.msi'))
            (Get-TestReleaseAsset -Name $script:zipName)
        )

        $output = @(PSPreworkout\Get-PowerShellPortable -Path $script:destination @extractArguments -ErrorAction Stop)

        $output.Count | Should -Be 0
        (Get-ChildItem -LiteralPath $script:destination -Force).Name | Should -BeExactly $script:zipName
        Should -Invoke -ModuleName PSPreworkout -CommandName Invoke-WebRequest -Times 1 -Exactly -ParameterFilter {
            $Uri -eq "$script:releaseUrl/$script:zipName" -and $UseBasicParsing
        }
    }

    It 'stops before downloading if the archive is <case>' -TestCases @(
        @{ case = 'missing'; message = '*Expected one downloadable PowerShell archive*' }
        @{ case = 'ambiguous'; message = '*Expected one downloadable PowerShell archive*' }
        @{ case = 'missing a download URL'; message = '*has no download URL*' }
    ) {
        param($case, $message)

        switch ($case) {
            'missing' { $script:release.assets = @(Get-TestReleaseAsset -Name "$script:zipName.sha256") }
            'ambiguous' { $script:release.assets += Get-TestReleaseAsset -Name ($script:zipName -replace '7\.7\.1', '7.7.2') }
            'missing a download URL' { $script:release.assets[0].browser_download_url = $null }
        }

        { PSPreworkout\Get-PowerShellPortable -Path $script:destination -ErrorAction Stop } | Should -Throw $message

        Should -Invoke -ModuleName PSPreworkout -CommandName Invoke-WebRequest -Times 0 -Exactly
        @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should -Be 0
    }

    It 'selects the Linux ARM32 archive for a 32-bit ARM operating system' {
        Mock -ModuleName PSPreworkout -CommandName Get-PSPreworkoutPlatform { 'Linux' }
        Mock -ModuleName PSPreworkout -CommandName Get-PSPreworkoutOSArchitecture { 'Arm' }
        $script:release.assets = @(
            (Get-TestReleaseAsset -Name 'powershell-7.7.1-linux-arm64.tar.gz')
            (Get-TestReleaseAsset -Name 'powershell-7.7.1-linux-arm32.tar.gz')
            (Get-TestReleaseAsset -Name 'powershell-7.7.1-linux-arm32-fxdependent.tar.gz')
        )

        PSPreworkout\Get-PowerShellPortable -Path $script:destination -ErrorAction Stop

        (Get-ChildItem -LiteralPath $script:destination -Force).Name | Should -BeExactly 'powershell-7.7.1-linux-arm32.tar.gz'
    }

    It 'reports a release metadata failure without trying to download an archive' {
        Mock -ModuleName PSPreworkout -CommandName Invoke-RestMethod { throw 'metadata request failed' }

        { PSPreworkout\Get-PowerShellPortable -Path $script:destination -ErrorAction Stop } | Should -Throw '*Could not get the latest PowerShell release*metadata request failed*'

        Should -Invoke -ModuleName PSPreworkout -CommandName Invoke-WebRequest -Times 0 -Exactly
        @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should -Be 0
    }

    It 'rejects a non-filesystem path before contacting GitHub' {
        { PSPreworkout\Get-PowerShellPortable -Path 'Variable:' -ErrorAction Stop } | Should -Throw '*existing file system directory*'

        Should -Invoke -ModuleName PSPreworkout -CommandName Invoke-RestMethod -Times 0 -Exactly
    }

    It 'preserves an existing archive if a retry fails after writing part of the file' {
        $archivePath = Join-Path $script:destination $script:zipName
        [System.IO.File]::WriteAllText($archivePath, 'previous archive')
        Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
            [System.IO.File]::WriteAllText($OutFile, 'partial download')
            throw 'download interrupted'
        }

        { PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop } | Should -Throw '*Could not download PowerShell*download interrupted*'

        [System.IO.File]::ReadAllText($archivePath) | Should -BeExactly 'previous archive'
        (Get-ChildItem -LiteralPath $script:destination -Force).Name | Should -BeExactly $script:zipName
    }

    It 'replaces an existing archive on a successful retry' {
        $archivePath = Join-Path $script:destination $script:zipName
        [System.IO.File]::WriteAllText($archivePath, 'previous archive')

        PSPreworkout\Get-PowerShellPortable -Path $script:destination -ErrorAction Stop

        [System.IO.File]::ReadAllText($archivePath) | Should -BeExactly 'downloaded archive'
        (Get-ChildItem -LiteralPath $script:destination -Force).Name | Should -BeExactly $script:zipName
    }

    It 'extracts a ZIP into a literal path and refreshes matching files on retry' {
        $fixture = New-Item -Path $TestDrive -Name 'fixture' -ItemType Directory
        $fixtureFile = Join-Path $fixture.FullName 'pwsh.exe'
        [System.IO.File]::WriteAllText($fixtureFile, 'archived content')
        $script:zipFixture = Join-Path $TestDrive 'fixture.zip'
        Compress-Archive -LiteralPath $fixtureFile -DestinationPath $script:zipFixture
        Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
            [System.IO.File]::Copy($script:zipFixture, $OutFile)
        }
        $extractionPath = Join-Path $script:destination ([System.IO.Path]::GetFileNameWithoutExtension($script:zipName))
        $extractedFile = Join-Path $extractionPath 'pwsh.exe'

        PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop -InformationVariable statusMessages
        [System.IO.File]::ReadAllText($extractedFile) | Should -BeExactly 'archived content'
        ($statusMessages.MessageData -join ' ') | Should -Match 'PowerShell has been extracted'

        $unrelatedFile = Join-Path $extractionPath 'keep.txt'
        [System.IO.File]::WriteAllText($unrelatedFile, 'keep me')
        [System.IO.File]::WriteAllText($extractedFile, 'older content')
        PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop

        [System.IO.File]::ReadAllText($extractedFile) | Should -BeExactly 'archived content'
        [System.IO.File]::ReadAllText($unrelatedFile) | Should -BeExactly 'keep me'
        @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should -Be 2
    }

    Context 'Unix tar extraction' -Skip:($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        BeforeEach {
            $platformName = if ($IsMacOS) { 'osx' } else { 'linux' }
            $architecture = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString().ToLowerInvariant()
            if ($platformName -eq 'linux' -and $architecture -eq 'arm') { $architecture = 'arm32' }
            $script:tarName = "powershell-7.7.1-$platformName-$architecture.tar.gz"
            $script:release.assets = @(Get-TestReleaseAsset -Name $script:tarName)
            Mock -ModuleName PSPreworkout -CommandName Get-PSPreworkoutPlatform {
                if ($IsMacOS) { 'macOS' } else { 'Linux' }
            }
        }

        It 'extracts a gzip archive without leaving an intermediate tar file' {
            $fixture = New-Item -Path $TestDrive -Name 'tar-fixture' -ItemType Directory
            [System.IO.File]::WriteAllText((Join-Path $fixture.FullName 'pwsh'), 'archived content')
            $script:tarFixture = Join-Path $TestDrive 'fixture.tar.gz'
            & (Get-Command -Name tar -CommandType Application | Select-Object -First 1).Source -czf $script:tarFixture -C $fixture.FullName pwsh
            $LASTEXITCODE | Should -Be 0
            Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
                [System.IO.File]::Copy($script:tarFixture, $OutFile)
            }

            PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop

            $extractionName = $script:tarName -replace '\.tar\.gz$', ''
            [System.IO.File]::ReadAllText((Join-Path $script:destination "$extractionName/pwsh")) | Should -BeExactly 'archived content'
            @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should -Be 2
        }

        It 'reports tar failure, retains the archive, and removes the new staging folder' {
            PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction SilentlyContinue -ErrorVariable tarErrors -InformationVariable statusMessages

            $? | Should -BeFalse
            $reportedErrors = @($tarErrors | Where-Object FullyQualifiedErrorId -Like 'PowerShellPortableFailed,*')
            $reportedErrors.Count | Should -Be 1
            $reportedErrors[0].Exception.Message | Should -Match 'Could not extract PowerShell.*tar exited with code'
            ($statusMessages.MessageData -join ' ') | Should -Not -Match 'PowerShell has been extracted'
            (Get-ChildItem -LiteralPath $script:destination -Force).Name | Should -BeExactly $script:tarName
        }

        It 'preserves an existing extraction when tar fails after unpacking a file' {
            $extractionName = $script:tarName -replace '\.tar\.gz$', ''
            $existing = [System.IO.Directory]::CreateDirectory((Join-Path $script:destination $extractionName))
            $existingFile = Join-Path $existing.FullName 'pwsh'
            [System.IO.File]::WriteAllText($existingFile, 'working copy')

            $fixture = New-Item -Path $TestDrive -Name 'truncated-fixture' -ItemType Directory
            [System.IO.File]::WriteAllText((Join-Path $fixture.FullName 'pwsh'), 'new copy')
            [System.IO.File]::WriteAllText((Join-Path $fixture.FullName 'second-file'), ('x' * 2048))
            $tarFile = Join-Path $TestDrive 'fixture.tar'
            & (Get-Command -Name tar -CommandType Application | Select-Object -First 1).Source --format=ustar -cf $tarFile -C $fixture.FullName pwsh second-file
            $LASTEXITCODE | Should -Be 0
            $bytes = [System.IO.File]::ReadAllBytes($tarFile)
            $script:tarFixture = Join-Path $TestDrive 'truncated.tar.gz'
            $stream = [System.IO.Compression.GZipStream]::new([System.IO.File]::Create($script:tarFixture), [System.IO.Compression.CompressionMode]::Compress)
            try {
                # Include the first file and the second header, then end within the second file.
                $stream.Write($bytes, 0, 1600)
            } finally {
                $stream.Dispose()
            }

            Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
                [System.IO.File]::Copy($script:tarFixture, $OutFile)
            }
            { PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop } | Should -Throw '*Could not extract PowerShell*'

            [System.IO.File]::ReadAllText($existingFile) | Should -BeExactly 'working copy'
            Test-Path -LiteralPath (Join-Path $existing.FullName 'second-file') | Should -BeFalse
            @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should -Be 2
        }

        It 'refuses to refresh a linked extraction entry and preserves existing files' {
            $fixture = New-Item -Path $TestDrive -Name 'linked-entry-fixture' -ItemType Directory
            [System.IO.File]::WriteAllText((Join-Path $fixture.FullName 'pwsh'), 'archived content')
            $script:tarFixture = Join-Path $TestDrive 'linked-entry-fixture.tar.gz'
            & (Get-Command -Name tar -CommandType Application | Select-Object -First 1).Source -czf $script:tarFixture -C $fixture.FullName pwsh
            $LASTEXITCODE | Should -Be 0
            Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
                [System.IO.File]::Copy($script:tarFixture, $OutFile)
            }

            $extractionName = $script:tarName -replace '\.tar\.gz$', ''
            $existing = [System.IO.Directory]::CreateDirectory((Join-Path $script:destination $extractionName))
            $existingFile = Join-Path $TestDrive 'existing-file'
            [System.IO.File]::WriteAllText($existingFile, 'existing data')
            [System.IO.File]::CreateSymbolicLink((Join-Path $existing.FullName 'pwsh'), $existingFile) | Out-Null

            { PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop } | Should -Throw '*existing path*cannot be replaced*'

            [System.IO.File]::ReadAllText($existingFile) | Should -BeExactly 'existing data'
            @(Get-ChildItem -LiteralPath $script:destination -Force).Count | Should -Be 2
        }

        It 'replaces files during a refresh without changing other hard-linked names' {
            $fixture = New-Item -Path $TestDrive -Name 'replacement-fixture' -ItemType Directory
            [System.IO.File]::WriteAllText((Join-Path $fixture.FullName 'pwsh'), 'archived content')
            $script:tarFixture = Join-Path $TestDrive 'replacement-fixture.tar.gz'
            & (Get-Command -Name tar -CommandType Application | Select-Object -First 1).Source -czf $script:tarFixture -C $fixture.FullName pwsh
            $LASTEXITCODE | Should -Be 0
            Mock -ModuleName PSPreworkout -CommandName Invoke-WebRequest {
                [System.IO.File]::Copy($script:tarFixture, $OutFile)
            }

            $extractionName = $script:tarName -replace '\.tar\.gz$', ''
            $existing = [System.IO.Directory]::CreateDirectory((Join-Path $script:destination $extractionName))
            $otherFile = Join-Path $TestDrive 'other-name'
            [System.IO.File]::WriteAllText($otherFile, 'existing data')
            $executablePath = Join-Path $existing.FullName 'pwsh'
            New-Item -ItemType HardLink -Path $executablePath -Target $otherFile -ErrorAction Stop | Out-Null

            PSPreworkout\Get-PowerShellPortable -Path $script:destination -Extract -ErrorAction Stop

            [System.IO.File]::ReadAllText($executablePath) | Should -BeExactly 'archived content'
            [System.IO.File]::ReadAllText($otherFile) | Should -BeExactly 'existing data'
        }
    }
}
