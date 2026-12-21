Describe 'New-ScriptFromTemplate module layouts' -Tag Integration {
    BeforeAll {
        $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
        $SourceRoot = (Resolve-Path -Path "$PSScriptRoot/../..").Path
        $PowerShellPath = if ($PSEdition -eq 'Desktop') { "$PSHOME/powershell.exe" } else { "$PSHOME/pwsh" }
        $Probe = Join-Path -Path $TestDrive -ChildPath 'Probe.ps1'
        @'
param($Manifest, $Definition, $OutputPath)
$ErrorActionPreference = 'Stop'
$Module = Import-Module -Name $Manifest -PassThru
$Command = $Module.ExportedFunctions['New-ScriptFromTemplate']
if ((Split-Path -Path $Command.ScriptBlock.File -Leaf) -ne $Definition) {
    throw "Expected $Definition, got $($Command.ScriptBlock.File)"
}
$Parameters = @{
    Synopsis = 'Get a demo.'
    Description = 'Generate a demo script.'
    Author = 'Pester'
    Path = $OutputPath
    SkipValidation = $true
}
& $Command @Parameters -Name Get-Preview -WhatIf
& $Command @Parameters -Name Get-Demo -Confirm:$false
'@ | Set-Content -LiteralPath $Probe -Encoding utf8
    }

    It 'honors WhatIf and generates a script from the <Layout> module' -ForEach @(
        @{ Layout = 'Gallery'; Definition = 'New-ScriptFromTemplate.ps1' }
        @{ Layout = 'ZIP'; Definition = 'PSPreworkout.psm1' }
    ) {
        $ModuleRoot = Join-Path -Path $SourceRoot -ChildPath 'PSPreworkout'
        if ($Layout -eq 'ZIP') {
            $Artifacts = Join-Path -Path $SourceRoot -ChildPath 'Artifacts'
            if (-not $env:GITHUB_ACTIONS -and -not (Test-Path "$Artifacts/PSPreworkout.psd1") -and -not (Test-Path "$Artifacts/PSPreworkout.psm1")) {
                Set-ItResult -Skipped -Because 'Run the Build task first to produce the merged module.'
                return
            }

            # IntegrationTest precedes Archive. Zip the same build output in TestDrive.
            if ($PSEdition -eq 'Desktop') {
                Add-Type -AssemblyName System.IO.Compression.FileSystem
            }
            $Archive = Join-Path -Path $TestDrive -ChildPath 'PSPreworkout.zip'
            $ModuleRoot = Join-Path -Path $TestDrive -ChildPath 'Extracted'
            [System.IO.Compression.ZipFile]::CreateFromDirectory($Artifacts, $Archive)
            [System.IO.Compression.ZipFile]::ExtractToDirectory($Archive, $ModuleRoot)
        }

        $Manifest = Join-Path -Path $ModuleRoot -ChildPath 'PSPreworkout.psd1'
        $OutputPath = (New-Item -Path "$TestDrive/$Layout" -ItemType Directory).FullName
        & $PowerShellPath -NoLogo -NoProfile -NonInteractive -File $Probe $Manifest $Definition $OutputPath

        $LASTEXITCODE | Should -Be 0
        "$OutputPath/Get-Preview.ps1" | Should -Not -Exist
        "$OutputPath/Get-Demo.ps1" | Should -FileContentMatch '^function Get-Demo \{'
        "$OutputPath/Get-Demo.ps1" | Should -FileContentMatch 'Get a demo\.'
    }
}
