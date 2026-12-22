BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    # Run the fixture in a child process so its expected failure stays out of the parent build.
    $PowerShell = (Get-Process -Id $PID).Path
    $InvokeBuild = (Get-Command -Name Invoke-Build -ErrorAction Stop).ResolvedCommand.Path
    $Source = "$PSScriptRoot/../.."
    $BuildFile = "$TestDrive/src/PSPreworkout.build.ps1"
    $null = New-Item -ItemType Directory -Path "$TestDrive/src/PSPreworkout", "$TestDrive/Scripts",
        "$TestDrive/.github/cicd-scripts", "$TestDrive/.github/release/nested/archive/artifacts", "$TestDrive/src/Draft" -Force
    Copy-Item -LiteralPath "$Source/PSPreworkout.build.ps1", "$Source/PSPreworkout.Settings.ps1",
        "$Source/PSScriptAnalyzerSettings.psd1" -Destination "$TestDrive/src"
    Copy-Item -LiteralPath "$Source/PSPreworkout/PSPreworkout.psd1" -Destination "$TestDrive/src/PSPreworkout"
}

Describe 'PowerShell automation analysis' {
    It 'checks nested scripts with literal brackets but ignores drafts and build artifacts' {
        $ScriptPath = "$TestDrive/.github/release/nested/archive/artifacts/Check[1].ps1"
        Set-Content -LiteralPath $ScriptPath -ErrorAction Stop -Value 'function Test-Broken {'
        $Failed = & $PowerShell -NoProfile -NonInteractive -File $InvokeBuild -Task AnalyzeAutomation -File $BuildFile 2>&1
        $LASTEXITCODE | Should -Not -Be 0
        ($Failed -join [Environment]::NewLine) | Should -Match 'MissingEndCurlyBrace'

        foreach ($OutputFolder in 'Scripts/Artifacts/generated', '.github/release/nested/generated/Archive') {
            $Destination = New-Item -ItemType Directory -Path "$TestDrive/$OutputFolder" -Force -ErrorAction Stop
            Copy-Item -LiteralPath $ScriptPath -Destination $Destination.FullName -ErrorAction Stop
        }
        Move-Item -LiteralPath $ScriptPath -Destination "$TestDrive/src/Draft" -ErrorAction Stop
        $Clean = & $PowerShell -NoProfile -NonInteractive -File $InvokeBuild -Task AnalyzeAutomation -File $BuildFile 2>&1
        $LASTEXITCODE | Should -Be 0 -Because ($Clean -join [Environment]::NewLine)
    }
}
