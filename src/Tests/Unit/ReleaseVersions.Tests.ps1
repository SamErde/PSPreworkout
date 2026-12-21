BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $root = (Resolve-Path -LiteralPath "$PSScriptRoot/../../..").Path
}

Describe 'Release file synchronization' {
    BeforeEach {
        $copy = Join-Path -Path $TestDrive -ChildPath ([guid]::NewGuid())
        $null = New-Item -ItemType Directory -Path "$copy/src", "$copy/docs"
        Copy-Item -LiteralPath "$root/src/PSPreworkout" -Destination "$copy/src" -Recurse
        Copy-Item -LiteralPath "$root/Scripts" -Destination $copy -Recurse
        Copy-Item -LiteralPath "$root/docs/Update-AllTheThings.md" -Destination "$copy/docs"
        Set-Content -LiteralPath "$copy/.release-please-manifest.json" -Value '{"src/PSPreworkout":"2.2.1","Scripts":"0.6.1"}'
        $sync = "$root/.github/release/Sync-Versions.ps1"
        Push-Location -LiteralPath $copy
    }

    AfterEach {
        Pop-Location
    }

    It 'previews the complete update without rewriting any input or the standalone script' {
        $files = Get-ChildItem -Path $copy -Recurse -File -Force
        $before = $files | Get-FileHash
        & $sync -WhatIf
        Compare-Object -ReferenceObject $before -DifferenceObject ($files | Get-FileHash) -Property Path, Hash |
            Should -BeNullOrEmpty
    }

    It 'rejects a missing standalone script before changing other files' {
        $manifest = './src/PSPreworkout/PSPreworkout.psd1'
        $before = Get-FileHash -LiteralPath $manifest
        Remove-Item -LiteralPath './Scripts/Update-AllTheThings.ps1'
        { & $sync } | Should -Throw '*Scripts/Update-AllTheThings.ps1*'
        (Get-FileHash -LiteralPath $manifest).Hash | Should -BeExactly $before.Hash
    }

    It 'rejects noncanonical versions before synchronizing files' {
        Set-Content -LiteralPath './.release-please-manifest.json' -Value '{"src/PSPreworkout":"2.02.1","Scripts":"0.6.1"}'
        { & $sync } | Should -Throw '*version*'
    }
}
