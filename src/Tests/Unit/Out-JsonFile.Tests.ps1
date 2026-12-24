BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force
}

Describe 'Out-JsonFile' {
    BeforeEach {
        Push-Location -LiteralPath $TestDrive
    }

    AfterEach {
        Pop-Location
    }

    It 'writes one ordered document at the requested depth without returning output' {
        $records = @(@{ n = 2; data = @{ nested = @{ value = 'first' } } }, @{ n = 1 })
        $result = $records | Out-JsonFile -FilePath items.json -Depth 4

        $result | Should -BeNullOrEmpty
        $json = Get-Content -LiteralPath items.json -Raw
        $json.Trim() | Should -BeExactly (ConvertTo-Json -InputObject $records -Depth 4)
    }

    It 'keeps a single pipeline value as a scalar' {
        9 | Out-JsonFile -FilePath single.json
        (Get-Content -LiteralPath single.json -Raw).Trim() | Should -BeExactly '9'
    }

    It 'preserves explicitly supplied empty and singleton arrays' {
        Out-JsonFile -Object @() -FilePath empty.json
        Out-JsonFile -Object @(9) -FilePath one.json
        (Get-Content -LiteralPath empty.json -Raw) -replace '\s' | Should -BeExactly '[]'
        (Get-Content -LiteralPath one.json -Raw) -replace '\s' | Should -BeExactly '[9]'
    }

    It 'neither creates nor replaces files for an empty pipeline' {
        Set-Content -LiteralPath existing.json -Value 'original'
        @() | Out-JsonFile -FilePath existing.json
        @() | Out-JsonFile -FilePath absent.json
        Get-Content -LiteralPath existing.json | Should -BeExactly 'original'
        Test-Path -LiteralPath absent.json | Should -BeFalse
    }

    It 'uses the direct variable name without trailing options' {
        $TestObject = @{ n = 7 }
        Out-JsonFile -Object $TestObject -Depth 4
        (Get-Content -LiteralPath TestObject.json -Raw | ConvertFrom-Json).n | Should -Be 7
    }

    It 'finds the object argument after other parameters and in positional calls' {
        $level = 4
        $named = 12
        $positional = 13
        Out-JsonFile -Depth $level -Object $named
        Out-JsonFile $positional
        Get-Content -LiteralPath named.json | Should -BeExactly '12'
        Get-Content -LiteralPath positional.json | Should -BeExactly '13'
    }

    It 'uses Unicode variable names without overwriting the fallback file' {
        Set-Content -LiteralPath Object.json -Value 'original'
        $名前 = 14
        Out-JsonFile -Object $名前
        Get-Content -LiteralPath '名前.json' | Should -BeExactly '14'
        Get-Content -LiteralPath Object.json | Should -BeExactly 'original'
    }

    It 'does not use the first variable of an array expression as the filename' {
        $a = 1
        $b = 2
        Set-Content -LiteralPath a.json -Value 'original'
        Out-JsonFile -Object $a,$b
        Get-Content -LiteralPath a.json | Should -BeExactly 'original'
        Out-JsonFile -Object $a , $b
        Get-Content -LiteralPath a.json | Should -BeExactly 'original'
        (Get-Content -LiteralPath Object.json -Raw) -replace '\s' | Should -BeExactly '[1,2]'
    }

    It 'uses Object.json for expressions, unrelated variables and pipeline input' {
        Out-JsonFile -Object $true
        Get-Content -LiteralPath Object.json | Should -BeExactly 'true'
        $item = @{ n = 2 }
        Out-JsonFile -Object $item.n
        Get-Content -LiteralPath Object.json | Should -BeExactly '2'
        Out-JsonFile -Object 3 -Depth $item.n
        Get-Content -LiteralPath Object.json | Should -BeExactly '3'
        $item | Out-JsonFile
        (Get-Content -LiteralPath Object.json -Raw | ConvertFrom-Json).n | Should -Be 2
    }

    It 'treats brackets literally in both the directory and the file name' {
        Set-Content -LiteralPath x1.txt -Value 'original'
        Out-JsonFile 5 'x[1].txt'
        Get-Content -LiteralPath x1.txt | Should -BeExactly 'original'
        Get-Content -LiteralPath 'x[1].txt' | Should -BeExactly '5'

        New-Item -ItemType Directory -Path 'dir[2]' | Out-Null
        Out-JsonFile 6 'dir[2]/report'
        Get-Content -LiteralPath 'dir[2]/report' | Should -BeExactly '6'
    }

    It 'uses the filesystem location even from a different provider' {
        Set-Location Env:
        Out-JsonFile 7 './relative.json'
        Out-JsonFile 8 'TestDrive:/drive.json'
        Out-JsonFile 9 'FileSystem::./qualified.json'
        Get-Content -LiteralPath "$TestDrive/relative.json" | Should -BeExactly '7'
        Get-Content -LiteralPath "$TestDrive/drive.json" | Should -BeExactly '8'
        Get-Content -LiteralPath "$TestDrive/qualified.json" | Should -BeExactly '9'
    }

    It 'resolves relative paths from a provider-qualified filesystem location' {
        Set-Location -LiteralPath "FileSystem::$TestDrive"
        Out-JsonFile 10 'qualified-location.json'
        Get-Content -LiteralPath "$TestDrive/qualified-location.json" | Should -BeExactly '10'
    }

    It 'rejects invalid destinations' {
        { Out-JsonFile 1 'missing/file.json' } | Should -Throw
        { Out-JsonFile 1 $TestDrive } | Should -Throw
        { Out-JsonFile 1 'Env:OutJsonFileTest' } | Should -Throw
        { Out-JsonFile 1 '~' } | Should -Throw
        { Out-JsonFile 1 '   ' } | Should -Throw
        { Out-JsonFile 1 'TestDrive:   ' } | Should -Throw
    }

    It 'rejects directory syntax before path normalization can select an existing file' {
        Set-Content -LiteralPath target.json -Value 'original'
        { Out-JsonFile 1 './target.json/.' } | Should -Throw
        { Out-JsonFile 2 './target.json/subdir/..' } | Should -Throw
        { Out-JsonFile 3 './   ' } | Should -Throw
        Get-Content -LiteralPath target.json | Should -BeExactly 'original'
    }

    It 'leaves the file intact on invalid depth or serialization failure' {
        $path = Join-Path $TestDrive 'keep.json'
        [System.IO.File]::WriteAllText($path, 'original')
        { Out-JsonFile 9 $path -Depth 101 } | Should -Throw
        { Out-JsonFile -Object @{ 1 = 'invalid key' } -FilePath $path } | Should -Throw
        [System.IO.File]::ReadAllText($path) | Should -BeExactly 'original'
    }
}
