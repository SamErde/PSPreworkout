BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $root = Join-Path $PSScriptRoot '../../PSPreworkout'
    . "$root/Private/Write-PSPreworkoutTelemetry.ps1"
    . "$root/Private/Get-PSPreworkoutPlatform.ps1"
    . "$root/Public/Install-WinGet.ps1"
}

Describe 'WinGet package ownership and confirmation' {
    BeforeAll {
        function Add-AppxPackage {
            [CmdletBinding(SupportsShouldProcess)]
            param([string]$Path)
            if ($PSCmdlet.ShouldProcess($Path, 'Install test package')) { throw 'Unexpected installation' }
        }
        function winget { throw 'Unexpected WinGet invocation' }
    }

    BeforeEach {
        Mock Get-PSPreworkoutPlatform { 'Windows' }
        Mock Invoke-WebRequest { [IO.File]::WriteAllText($OutFile, 'package') }
        $installed = [System.Collections.Generic.List[string]]::new()
        Mock Add-AppxPackage {
            if ([IO.File]::ReadAllText($Path) -ne 'package') { throw 'Unexpected package contents' }
            $installed.Add([IO.Path]::GetFileName($Path))
        }
        Mock winget { 'v1.2.3' }
        $parent = Join-Path $TestDrive ([IO.Path]::GetRandomFileName())
        $folder = [IO.Directory]::CreateDirectory((Join-Path $parent 'files[1]')).FullName
        $package = Join-Path $folder 'Microsoft.UI.Xaml.2.8.x64.appx'
    }

    It 'does no work and reports no success during preview with DownloadOnly=<Only>' -ForEach @(
        @{ Only = $true }
        @{ Only = $false }
    ) {
        Install-WinGet -DownloadPath $folder -WhatIf -DownloadOnly:$Only | Should -BeNullOrEmpty
        Should -Invoke Invoke-WebRequest -Exactly 0
        Should -Invoke Add-AppxPackage -Exactly 0
        Should -Invoke winget -Exactly 0
        Get-ChildItem -LiteralPath $folder -Force | Should -BeNullOrEmpty
    }

    It 'retains all three downloads at a relative literal path without querying WinGet' {
        Push-Location -LiteralPath $parent
        try {
            Install-WinGet -DownloadPath './files[1]' -DownloadOnly | Should -Match 'downloaded'
        } finally {
            Pop-Location
        }
        Get-ChildItem -LiteralPath $folder -Force | Should -HaveCount 3
        [IO.File]::ReadAllText($package) | Should -Be package
        Should -Invoke Add-AppxPackage -Exactly 0
        Should -Invoke winget -Exactly 0
    }

    It 'preserves existing files and refuses to replace a retained package' {
        [IO.File]::WriteAllText($package, 'original')
        { Install-WinGet -DownloadPath $folder -KeepDownload } | Should -Throw '*already exists*'
        [IO.File]::ReadAllText($package) | Should -Be original
        Should -Invoke Invoke-WebRequest -Exactly 0
        Should -Invoke Add-AppxPackage -Exactly 0
        Should -Invoke winget -Exactly 0
    }

    It 'installs the staged packages and respects KeepDownload=<Keep>' -ForEach @(
        @{ Keep = $true }
        @{ Keep = $false }
    ) {
        if (-not $Keep) { [IO.File]::WriteAllText($package, 'original') }
        $messages = @(Install-WinGet -DownloadPath $folder -KeepDownload:$Keep)
        $messages[-1] | Should -Match 'Add-AppxPackage completed'
        Should -Invoke Invoke-WebRequest -Exactly 3
        $installed | Should -Be @(
            'Microsoft.UI.Xaml.2.8.x64.appx'
            'Microsoft.VCLibs.x64.14.00.Desktop.appx'
            'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle'
        )
        Should -Invoke winget -Exactly 0
        if ($Keep) {
            Get-ChildItem -LiteralPath $folder -Force | Should -HaveCount 3
        } else {
            Get-ChildItem -LiteralPath $folder -Force | Should -HaveCount 1
            [IO.File]::ReadAllText($package) | Should -Be original
        }
    }

    It 'cleans up a partial download and never starts installation' {
        Mock Invoke-WebRequest { throw 'download failed' } -ParameterFilter { $OutFile -like '*VCLibs*' }
        { Install-WinGet -DownloadPath $folder -DownloadOnly } | Should -Throw '*download failed*'
        Get-ChildItem -LiteralPath $folder -Force | Should -BeNullOrEmpty
        Should -Invoke Add-AppxPackage -Exactly 0
        Should -Invoke winget -Exactly 0
    }

    It 'preserves an unrelated file in staging and reports the original failure' {
        Mock Invoke-WebRequest {
            [IO.File]::WriteAllText($OutFile, 'partial')
            $other = [IO.Path]::Combine([IO.Path]::GetDirectoryName($OutFile), 'other.txt')
            [IO.File]::WriteAllText($other, 'unrelated')
            throw 'download failed'
        }
        { Install-WinGet -DownloadPath $folder -WarningAction Stop } | Should -Throw '*download failed*'
        $remaining = @(Get-ChildItem -LiteralPath $folder -Recurse -Force -File)
        $remaining | Should -HaveCount 1
        $remaining[0].Name | Should -Be 'other.txt'
        [IO.File]::ReadAllText($remaining[0].FullName) | Should -Be unrelated
    }

    It 'respects KeepDownload=<Keep> after an installation failure' -ForEach @(
        @{ Keep = $true; FileCount = 3 }
        @{ Keep = $false; FileCount = 0 }
    ) {
        Mock Add-AppxPackage { throw 'installation failed' }
        { Install-WinGet -DownloadPath $folder -KeepDownload:$Keep } | Should -Throw '*installation failed*'
        @(Get-ChildItem -LiteralPath $folder -Force).Count | Should -Be $FileCount
        Should -Invoke winget -Exactly 0
    }
}
