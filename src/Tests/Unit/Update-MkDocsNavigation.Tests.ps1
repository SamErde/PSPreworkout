BeforeAll {
    # Protect direct Invoke-Pester runs before importing or invoking module commands.
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'

    $NavigationScriptPath = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..', '..', '.github', 'cicd-scripts', 'Update-MkDocsNavigation.ps1'))
    # Source the script to get access to its functions
    . $NavigationScriptPath
}

Describe 'Update-MkDocsNavigation Script Tests' -Tag Unit {
    Context 'Script File Tests' {
        It 'Update-MkDocsNavigation.ps1 should exist' {
            $NavigationScriptPath | Should -Exist
        }

        It 'should have valid PowerShell syntax' {
            $errors = $null
            $null = [System.Management.Automation.PSParser]::Tokenize((Get-Content -Path $NavigationScriptPath -Raw), [ref]$errors)
            $errors.Count | Should -Be 0
        }

        It 'should have comment-based help' {
            $NavigationScriptPath | Should -FileContentMatch '\.SYNOPSIS'
            $NavigationScriptPath | Should -FileContentMatch '\.DESCRIPTION'
            $NavigationScriptPath | Should -FileContentMatch '\.EXAMPLE'
        }
    }

    Context 'Get-FunctionCategory Tests' {
        It 'should categorize Initialize-PSEnvironmentConfiguration as Customize' {
            Get-FunctionCategory -FunctionName 'Initialize-PSEnvironmentConfiguration' | Should -Be 'Customize'
        }

        It 'should categorize Install-CommandNotFoundUtility as Customize' {
            Get-FunctionCategory -FunctionName 'Install-CommandNotFoundUtility' | Should -Be 'Customize'
        }

        It 'should categorize Set-ConsoleFont as Customize' {
            Get-FunctionCategory -FunctionName 'Set-ConsoleFont' | Should -Be 'Customize'
        }

        It 'should categorize Edit-PSReadLineHistoryFile as Customize' {
            Get-FunctionCategory -FunctionName 'Edit-PSReadLineHistoryFile' | Should -Be 'Customize'
        }

        It 'should categorize New-ScriptFromTemplate as Develop' {
            Get-FunctionCategory -FunctionName 'New-ScriptFromTemplate' | Should -Be 'Develop'
        }

        It 'should categorize Get-TypeAccelerator as Develop' {
            Get-FunctionCategory -FunctionName 'Get-TypeAccelerator' | Should -Be 'Develop'
        }

        It 'should categorize Get-LoadedAssembly as Develop' {
            Get-FunctionCategory -FunctionName 'Get-LoadedAssembly' | Should -Be 'Develop'
        }

        It 'should categorize Show-LoadedAssembly as Develop' {
            Get-FunctionCategory -FunctionName 'Show-LoadedAssembly' | Should -Be 'Develop'
        }

        It 'should categorize Get-CommandHistory as Daily Functions' {
            Get-FunctionCategory -FunctionName 'Get-CommandHistory' | Should -Be 'Daily Functions'
        }

        It 'should categorize Test-IsElevated as Daily Functions' {
            Get-FunctionCategory -FunctionName 'Test-IsElevated' | Should -Be 'Daily Functions'
        }

        It 'should categorize Update-AllTheThings as Daily Functions' {
            Get-FunctionCategory -FunctionName 'Update-AllTheThings' | Should -Be 'Daily Functions'
        }

        It 'should categorize Out-JsonFile as Daily Functions' {
            Get-FunctionCategory -FunctionName 'Out-JsonFile' | Should -Be 'Daily Functions'
        }
    }

    Context 'Get-CategorizedFunction Tests' {
        BeforeAll {
            $ModuleManifestPath = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($PSScriptRoot, '..', '..', 'PSPreworkout', 'PSPreworkout.psd1'))

            if (Test-Path $ModuleManifestPath) {
                $script:CategorizedFunctions = Get-CategorizedFunction -ManifestPath $ModuleManifestPath
            } else {
                Write-Warning "Manifest not found at: $ModuleManifestPath"
                $script:CategorizedFunctions = $null
            }
        }

        It 'should return a hashtable with three categories' {
            if ($null -eq $script:CategorizedFunctions) {
                Set-ItResult -Skipped -Because "Manifest file not accessible in test environment"
                return
            }
            $script:CategorizedFunctions | Should -BeOfType [hashtable]
            $script:CategorizedFunctions.Keys.Count | Should -Be 3
            $script:CategorizedFunctions.Keys | Should -Contain 'Customize'
            $script:CategorizedFunctions.Keys | Should -Contain 'Develop'
            $script:CategorizedFunctions.Keys | Should -Contain 'Daily Functions'
        }

        It 'should have functions in Customize category' {
            if ($null -eq $script:CategorizedFunctions) {
                Set-ItResult -Skipped -Because "Manifest file not accessible in test environment"
                return
            }
            $script:CategorizedFunctions['Customize'].Count | Should -BeGreaterThan 0
        }

        It 'should have functions in Develop category' {
            if ($null -eq $script:CategorizedFunctions) {
                Set-ItResult -Skipped -Because "Manifest file not accessible in test environment"
                return
            }
            $script:CategorizedFunctions['Develop'].Count | Should -BeGreaterThan 0
        }

        It 'should have functions in Daily Functions category' {
            if ($null -eq $script:CategorizedFunctions) {
                Set-ItResult -Skipped -Because "Manifest file not accessible in test environment"
                return
            }
            $script:CategorizedFunctions['Daily Functions'].Count | Should -BeGreaterThan 0
        }

        It 'should not categorize aliases from AliasesToExport' {
            if ($null -eq $script:CategorizedFunctions) {
                Set-ItResult -Skipped -Because "Manifest file not accessible in test environment"
                return
            }
            $allFunctions = $script:CategorizedFunctions['Customize'] + $script:CategorizedFunctions['Develop'] + $script:CategorizedFunctions['Daily Functions']
            $allFunctions | Should -Not -Contain 'Edit-HistoryFile'
            $allFunctions | Should -Not -Contain 'Get-Assembly'
            $allFunctions | Should -Not -Contain 'Get-PSPortable'
            $allFunctions | Should -Not -Contain 'Init-PSEnvConfig'
            $allFunctions | Should -Not -Contain 'New-Script'
            $allFunctions | Should -Not -Contain 'Show-LoadedAssemblies'
        }

        It 'should have sorted function names within each category' {
            if ($null -eq $script:CategorizedFunctions) {
                Set-ItResult -Skipped -Because "Manifest file not accessible in test environment"
                return
            }
            foreach ($Group in $script:CategorizedFunctions.Values) {
                $Sorted = [string[]]$Group.Clone()
                [array]::Sort($Sorted, [StringComparer]::OrdinalIgnoreCase)
                $Group | Should -BeExactly $Sorted
            }
        }
    }

    Context 'ConvertTo-NavigationYaml Tests' {
        BeforeAll {
            $testCategories = @{
                Customize       = @('Function1', 'Function2')
                Develop         = @('DevFunction1')
                'Daily Functions' = @('DailyFunction1', 'DailyFunction2', 'DailyFunction3')
            }
            $script:NavigationLines = ConvertTo-NavigationYaml -CategorizedFunctions $testCategories
        }

        It 'should return an array of strings' {
            $script:NavigationLines | Should -HaveCount 11
            $script:NavigationLines | ForEach-Object { $_ | Should -BeOfType [string] }
        }

        It 'should start with nav: line' {
            $script:NavigationLines[0] | Should -Be 'nav:'
        }

        It 'should include Home entry' {
            $script:NavigationLines | Should -Contain '  - Home: "index.md"'
        }

        It 'should include Customize category header' {
            $script:NavigationLines | Should -Contain '  - Customize:'
        }

        It 'should include Develop category header' {
            $script:NavigationLines | Should -Contain '  - Develop:'
        }

        It 'should include Daily Functions category header' {
            $script:NavigationLines | Should -Contain '  - Daily Functions:'
        }

        It 'should format function entries correctly' {
            $script:NavigationLines | Should -Contain '      - Function1: "Function1.md"'
            $script:NavigationLines | Should -Contain '      - DevFunction1: "DevFunction1.md"'
            $script:NavigationLines | Should -Contain '      - DailyFunction1: "DailyFunction1.md"'
        }
    }

    Context 'Navigation validation' {
        BeforeEach {
            $Manifest = Join-Path $TestDrive 'commands.psd1'
            $Config = Join-Path $TestDrive 'navigation.yml'
            "@{ FunctionsToExport = @('Set-EnvironmentVariable', 'Set-ConsoleFont') }" | Set-Content $Manifest
            $Start = @(
                'site_name: Example'
                'nav:'
                '  - Home: "index.md"'
                '  - Customize:'
                '      - Set-ConsoleFont: "Set-ConsoleFont.md"'
            )
            $Group = '  - Daily Functions:'
            $Entry = '      - Set-EnvironmentVariable: "Set-EnvironmentVariable.md"'
            $End = @(
                ''
                '# Keep this comment and the settings below it.'
                '"theme":'
                '  name: material'
                'extra :'
                '  version: 1'
            )
            $Expected = $Start + $Group + $Entry + $End
            $Expected | Set-Content $Config
        }

        It 'repairs a <Fault> entry and remains stable on a second run' -ForEach @(
            @{ Fault = 'missing' }
            @{ Fault = 'duplicate' }
            @{ Fault = 'miscategorized' }
        ) {
            $Stale = switch ($Fault) {
                'missing' { $Start + $Group + $End }
                'duplicate' { $Start + $Group + $Entry + $Entry + $End }
                'miscategorized' { $Start + $Entry + $Group + $End }
            }
            $Stale | Set-Content $Config
            $Before = Get-FileHash $Config
            $Menu = ConvertTo-NavigationYaml -CategorizedFunctions (Get-CategorizedFunction -ManifestPath $Manifest)

            Update-MkDocsYaml -MkDocsPath $Config -NewNavLines $Menu | Should -BeTrue
            (Get-FileHash $Config).Hash | Should -Not -Be $Before.Hash
            Get-Content $Config | Should -BeExactly $Expected

            $First = Get-FileHash $Config
            Update-MkDocsYaml -MkDocsPath $Config -NewNavLines $Menu | Should -BeTrue
            (Get-FileHash $Config).Hash | Should -Be $First.Hash
        }

        It 'uses the same command order across locales' {
            "@{ FunctionsToExport = 'Test-IsElevated', 'Show-WithoutEmptyProperty', 'Update-AllTheThings' }" |
                Set-Content $Manifest
            $OriginalCulture = [cultureinfo]::CurrentCulture
            try {
                foreach ($Culture in 'en-US', 'uz-Latn-UZ') {
                    [cultureinfo]::CurrentCulture = $Culture
                    $Menu = Get-CategorizedFunction -ManifestPath $Manifest
                    $Menu['Daily Functions'] | Should -BeExactly @(
                        'Show-WithoutEmptyProperty', 'Test-IsElevated', 'Update-AllTheThings'
                    )
                }
            } finally {
                [cultureinfo]::CurrentCulture = $OriginalCulture
            }
        }

        It 'stops on unsupported top-level keys before writing' {
            @('? nav', ':', '  - Home: "index.md"') | Add-Content $Config
            $Before = Get-FileHash $Config
            { Update-MkDocsYaml -MkDocsPath $Config -NewNavLines 'nav:' } | Should -Throw '*simple top-level keys*'
            (Get-FileHash $Config).Hash | Should -Be $Before.Hash
        }

        It 'updates a regular dotfile but rejects a linked one' {
            $Link = Join-Path $TestDrive '.linked.yml'
            $Target = Join-Path $TestDrive '.mkdocs.yml'
            'nav:' | Set-Content -LiteralPath $Target
            $Menu = ConvertTo-NavigationYaml -CategorizedFunctions (Get-CategorizedFunction -ManifestPath $Manifest)
            Update-MkDocsYaml -MkDocsPath $Target -NewNavLines $Menu | Should -BeTrue
            Get-Content $Target | Should -BeExactly $Menu

            $Before = Get-FileHash $Target
            New-Item -ItemType HardLink -Path $Link -Target $Target | Out-Null
            { Update-MkDocsYaml -MkDocsPath $Link -NewNavLines 'nav:' } | Should -Throw '*regular*'
            (Get-FileHash $Target).Hash | Should -Be $Before.Hash
        }

        It 'emits identical UTF-8 bytes for LF and CRLF checkouts' {
            $Menu = ConvertTo-NavigationYaml -CategorizedFunctions (Get-CategorizedFunction -ManifestPath $Manifest)
            $Bytes = [System.Text.Encoding]::UTF8.GetBytes(($Expected -join "`n") + "`n")
            foreach ($Separator in @("`n", "`r`n")) {
                Set-Content -LiteralPath $Config -Value (($Expected -join $Separator) + $Separator) -NoNewline
                Update-MkDocsYaml -MkDocsPath $Config -NewNavLines $Menu | Should -BeTrue
                [System.IO.File]::ReadAllBytes($Config) | Should -Be $Bytes
            }
        }

        It 'rejects a second <Header> block after other settings without rewriting the file' -ForEach @(
            @{ Header = 'nav:' }
            @{ Header = '"nav" :' }
            @{ Header = "'nav':" }
        ) {
            @($Header, '  - Home: "index.md"') | Add-Content $Config
            $Before = Get-FileHash $Config
            { Update-MkDocsYaml -MkDocsPath $Config -NewNavLines 'nav:' } | Should -Throw '*single top-level*'
            (Get-FileHash $Config).Hash | Should -Be $Before.Hash
        }

        It 'returns an error for a malformed manifest and leaves the menu intact' {
            '@{ FunctionsToExport =' | Set-Content $Manifest
            $Before = Get-FileHash $Config
            & pwsh -NoProfile -File $NavigationScriptPath -ManifestPath $Manifest -MkDocsPath $Config 2>&1 | Out-Null
            $LASTEXITCODE | Should -Not -Be 0
            (Get-FileHash $Config).Hash | Should -Be $Before.Hash
        }

        It 'rejects <Fault> exports' -ForEach @(
            @{ Fault = 'missing'; Data = '@{}' }
            @{ Fault = 'empty'; Data = '@{ FunctionsToExport = @() }' }
            @{ Fault = 'wildcard'; Data = '@{ FunctionsToExport = "*" }' }
            @{ Fault = 'null'; Data = '@{ FunctionsToExport = @("Get-One", $null) }' }
            @{ Fault = 'duplicate'; Data = "@{ FunctionsToExport = 'Get-One', 'get-one' }" }
        ) {
            $Data | Set-Content $Manifest
            { Get-CategorizedFunction -ManifestPath $Manifest } | Should -Throw '*FunctionsToExport*'
        }

        It 'fails if the updated configuration cannot be written' {
            Mock Set-Content { Write-Error 'Write failed' }
            { Update-MkDocsYaml -MkDocsPath $Config -NewNavLines 'nav:' } | Should -Throw '*Write failed*'
        }
    }

    Context 'Integration Tests' {
        BeforeAll {
            # Create a temporary test directory
            $testDir = Join-Path $TestDrive 'mkdocs-test'
            New-Item -Path $testDir -ItemType Directory -Force | Out-Null

            # Create a minimal test manifest
            $testManifest = Join-Path $testDir 'test.psd1'
            @'
@{
    FunctionsToExport = @(
        'Edit-PSReadLineHistoryFile',
        'Install-CommandNotFoundUtility',
        'New-ScriptFromTemplate',
        'Get-CommandHistory',
        'Test-IsElevated'
    )
    AliasesToExport = @(
        'Edit-HistoryFile',
        'Get-Assembly',
        'New-Script'
    )
}
'@ | Set-Content -Path $testManifest

            # Create a minimal mkdocs.yml for testing
            $testMkDocs = Join-Path $testDir 'mkdocs.yml'
            $testContent = @'
site_name: "Test Site"
theme:
  name: material

nav:
  - Home: "index.md"
  - Old Category:
      - OldFunction: "OldFunction.md"

markdown_extensions:
  - pymdownx.superfences
'@
            $testContent | Set-Content -Path $testMkDocs
        }

        It 'should successfully update a test mkdocs.yml file' {
            $categorized = Get-CategorizedFunction -ManifestPath $testManifest
            $navLines = ConvertTo-NavigationYaml -CategorizedFunctions $categorized
            $result = Update-MkDocsYaml -MkDocsPath $testMkDocs -NewNavLines $navLines

            $result | Should -BeTrue
        }

        It 'should preserve content before nav section' {
            $content = Get-Content -Path $testMkDocs
            $content | Should -Contain 'site_name: "Test Site"'
            $content | Should -Contain 'theme:'
        }

        It 'should preserve content after nav section' {
            $content = Get-Content -Path $testMkDocs
            $content | Should -Contain 'markdown_extensions:'
            $content | Should -Contain '  - pymdownx.superfences'
        }

        It 'should replace old nav content with new content' {
            $content = Get-Content -Path $testMkDocs
            $content | Should -Not -Contain 'Old Category:'
            $content | Should -Not -Contain 'OldFunction:'
        }

        It 'should include new categorized functions' {
            $content = Get-Content -Path $testMkDocs
            $content | Should -Contain '  - Customize:'
            $content | Should -Contain '  - Develop:'
            $content | Should -Contain '  - Daily Functions:'
        }
    }
}
