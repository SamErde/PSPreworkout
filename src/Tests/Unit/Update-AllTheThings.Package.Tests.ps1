BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    $RepositoryRoot = [System.IO.Path]::GetFullPath(
        (Join-Path -Path $PSScriptRoot -ChildPath '..\..\..')
    )
    $BuildScriptPath = Join-Path -Path $RepositoryRoot -ChildPath 'Scripts\Update-AllTheThings_Build.ps1'
    $PackagedScriptPath = Join-Path -Path $RepositoryRoot -ChildPath 'Scripts\Update-AllTheThings.ps1'
    $SmokeTestPath = Join-Path -Path $PSScriptRoot -ChildPath '..\Helpers\Test-UpdateAllTheThingsPackage.ps1'
    $PowerShellPath = (Get-Process -Id $PID).Path
    $VersionLine = Select-String -LiteralPath $PackagedScriptPath -Pattern '^\.VERSION\s+'
    $DefaultVersion = [version]($VersionLine.Line -replace '^\.VERSION\s+', '')
}

Describe 'Update-AllTheThings packaged script' {
    It 'matches the generated source artifact byte for byte' {
        $GeneratedScriptPath = Join-Path -Path $TestDrive -ChildPath 'Update-AllTheThings.ps1'

        & $BuildScriptPath -OutputPath $GeneratedScriptPath

        $GeneratedBytes = [System.IO.File]::ReadAllBytes($GeneratedScriptPath)
        $PackagedBytes = [System.IO.File]::ReadAllBytes($PackagedScriptPath)

        [Convert]::ToBase64String($GeneratedBytes) |
            Should -BeExactly ([Convert]::ToBase64String($PackagedBytes))
    }

    It 'runs the <Build> package under WhatIf with matching metadata, banner and help' -ForEach @(
        @{ Build = 'default'; Parameters = @{} }
        @{ Build = 'patch'; Parameters = @{ VersionLevel = 'Patch' } }
        @{ Build = 'custom'; Parameters = @{ VersionLevel = 'Patch'; CustomVersion = '7.8.9.10' } }
    ) {
        $ExpectedVersion = switch ($Build) {
            'default' { $DefaultVersion }
            'patch' { [version]::new($DefaultVersion.Major, $DefaultVersion.Minor, $DefaultVersion.Build + 1) }
            'custom' { $Parameters.CustomVersion }
        }
        $GeneratedScriptPath = Join-Path -Path $TestDrive -ChildPath "Update-AllTheThings-$Build.ps1"
        & $BuildScriptPath @Parameters -OutputPath $GeneratedScriptPath

        $Metadata = @(Select-String -LiteralPath $GeneratedScriptPath -Pattern '^\.VERSION\s+')
        $Metadata | Should -HaveCount 1
        $Metadata[0].Line | Should -BeExactly ".VERSION $ExpectedVersion"

        $Result = @(
            & $PowerShellPath -NoLogo -NoProfile -NonInteractive -File $SmokeTestPath -PackagePath $GeneratedScriptPath -ExpectedVersion $ExpectedVersion
        )
        $LASTEXITCODE | Should -Be 0
        $Result[-1] | Should -BeExactly 'Verified Update-AllTheThings package'
    }
}
