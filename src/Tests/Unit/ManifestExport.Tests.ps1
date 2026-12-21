BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $script:source = Join-Path $PSScriptRoot '../..'
}

Describe 'Manual manifest workflow' {
    BeforeAll {
        # Run only the workflow's pwsh bodies, never the commit action.
        $workflow = Get-Content -LiteralPath "$source/../.github/workflows/Validate Module Manifest.yml" -Raw
        $steps = [regex]::Matches($workflow, '(?m)^ +shell: pwsh\r?\n +run: \|\r?\n((?:(?: {10}.*)?\r?\n)+)')
        $steps.Count | Should -Be 2
        $outputFile = Join-Path $TestDrive 'output.txt'

        function Invoke-WorkflowStep ([ValidateSet('Check', 'Update')][string]$Name) {
            # .SYNOPSIS
            # Invoke a manual workflow PowerShell step against a disposable copy.
            $index = if ($Name -eq 'Check') { 0 } else { 1 }
            $step = Join-Path $TestDrive 'step.ps1'
            [System.IO.File]::WriteAllText($step, $steps[$index].Groups[1].Value)
            [System.IO.File]::WriteAllText($outputFile, '')
            $oldWorkspace = $env:GITHUB_WORKSPACE
            $oldOutput = $env:GITHUB_OUTPUT
            try {
                $env:GITHUB_WORKSPACE = $workspace
                $env:GITHUB_OUTPUT = $outputFile
                $log = & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -File $step 2>&1
                [pscustomobject]@{
                    ExitCode = $LASTEXITCODE
                    Output   = [System.IO.File]::ReadAllText($outputFile).Trim()
                    Log      = $log -join [Environment]::NewLine
                }
            } finally {
                $env:GITHUB_WORKSPACE = $oldWorkspace
                $env:GITHUB_OUTPUT = $oldOutput
            }
        }
    }

    BeforeEach {
        $workspace = Join-Path $TestDrive ([guid]::NewGuid())
        $null = New-Item -ItemType Directory -Path "$workspace/src" -Force
        Copy-Item -LiteralPath "$source/Sync-ManifestExport.ps1" -Destination "$workspace/src"
        Copy-Item -LiteralPath "$source/PSPreworkout" -Destination "$workspace/src" -Recurse
        $modulePath = "$workspace/src/PSPreworkout"
        $script:manifest = "$modulePath/PSPreworkout.psd1"
    }

    It 'detects the deleted public function before any build repairs the copy' {
        $original = [System.IO.File]::ReadAllText($manifest)
        $expected = $original -replace "(?m)^        'Show-WithoutEmptyProperty',\r?\n", ''
        $expected | Should -Not -BeExactly $original
        $before = Get-FileHash -LiteralPath $manifest
        Remove-Item -LiteralPath "$modulePath/Public/Show-WithoutEmptyProperty.ps1"
        $check = Invoke-WorkflowStep -Name Check
        $check.ExitCode | Should -Be 0 -Because $check.Log
        $check.Output | Should -BeExactly 'needs_update=true'
        $check.Log | Should -Match 'Show-WithoutEmptyProperty'
        (Get-FileHash -LiteralPath $manifest).Hash | Should -Be $before.Hash

        $update = Invoke-WorkflowStep -Name Update
        $update.ExitCode | Should -Be 0 -Because $update.Log
        [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $expected
        $current = Invoke-WorkflowStep -Name Check
        $current.ExitCode | Should -Be 0 -Because $current.Log
        $current.Output | Should -BeExactly 'needs_update=false'
    }

    It 'fails both steps without claiming agreement or changing the manifest on invalid input' {
        $before = Get-FileHash -LiteralPath $manifest
        [System.IO.File]::WriteAllText("$modulePath/Public/Get-Broken.ps1", 'function Get-Broken {')
        foreach ($name in 'Check', 'Update') {
            $result = Invoke-WorkflowStep -Name $name
            $result.ExitCode | Should -Not -Be 0
            $result.Log | Should -Match 'Get-Broken.ps1'
            $result.Output | Should -BeNullOrEmpty
            (Get-FileHash -LiteralPath $manifest).Hash | Should -Be $before.Hash
        }
    }
}

Describe 'Reconcile manifest exports' {
    BeforeAll {
        $script:helper = Join-Path $source 'Sync-ManifestExport.ps1'
    }

    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid())
        $public = New-Item -ItemType Directory -Path "$root/Public" -Force
        $null = New-Item -ItemType Directory -Path "$root/Private"
        $file = "$public/Get-One.ps1"
        $manifest = "$root/Example.psd1"
        $baseline = @'
@{
    ModuleVersion = '1.0'
    FunctionsToExport = @('Get-One')
    AliasesToExport = @('go')
}
'@
        [System.IO.File]::WriteAllText($manifest, $baseline)
        [System.IO.File]::WriteAllText($file, "function Get-One { [Alias('go')] param() }")
    }

    Context 'Public functions and command aliases' {
        It 'finds recursive additions and command aliases without executing the files' {
            $null = New-Item -ItemType Directory -Path "$public/group"
            [System.IO.File]::WriteAllText("$public/group/Find-Item.ps1", @'
# function Get-Comment {}
throw 'Do not execute source during discovery'
function Find-Item {
    [Alias('lookup', 'fi')]
    param([Alias('ArgOnly')] $Value)
    function Get-Nested { [Alias('inner')] param() }
}
'@)
            [System.IO.File]::WriteAllText("$root/Private/Helpers.ps1", @'
function Get-Private { [Alias('private')] param() }
function Use-Helper {}
'@)
            $check = & $helper -ManifestPath $manifest
            $check.NeedsUpdate | Should -BeTrue
            $check.Changes | Should -Contain "Add 'Find-Item' to FunctionsToExport"
            [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline

            $null = & $helper -ManifestPath $manifest -Apply
            $data = Import-PowerShellDataFile -LiteralPath $manifest
            $data.FunctionsToExport | Should -BeExactly @('Find-Item', 'Get-One')
            $data.AliasesToExport | Should -BeExactly @('fi', 'go', 'lookup')
            $hash = (Get-FileHash -LiteralPath $manifest).Hash
            (& $helper -ManifestPath $manifest -Apply).NeedsUpdate | Should -BeFalse
            (Get-FileHash -LiteralPath $manifest).Hash | Should -Be $hash
        }

        It 'removes the last alias and keeps parameter aliases out of both arrays' {
            [System.IO.File]::WriteAllText($file, "function Get-One { param([Alias('SkipChoco')] [string]`$Name) }")
            $result = & $helper -ManifestPath $manifest -Apply
            $result.Changes | Should -Contain "Remove 'go' from AliasesToExport"
            [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline.Replace("@('go')", '@()')
            (& $helper -ManifestPath $manifest).NeedsUpdate | Should -BeFalse
        }

        It 'reports and repairs redundant exports and names in the wrong arrays' {
            $drift = $baseline.Replace("@('Get-One')", "@('Get-One','GET-ONE','go')").Replace("@('go')", "@('go','Get-One')")
            [System.IO.File]::WriteAllText($manifest, $drift)
            $result = & $helper -ManifestPath $manifest -Apply
            $result.Changes | Should -Contain "Remove duplicate 'GET-ONE' from FunctionsToExport"
            $result.Changes | Should -Contain "Remove misplaced 'go' from FunctionsToExport"
            $result.Changes | Should -Contain "Remove misplaced 'Get-One' from AliasesToExport"
            $data = Import-PowerShellDataFile -LiteralPath $manifest
            $data.FunctionsToExport | Should -BeExactly @('Get-One')
            $data.AliasesToExport | Should -BeExactly @('go')
        }

        It 'reports both sides of renaming a function and its command alias' {
            Remove-Item -LiteralPath $file
            [System.IO.File]::WriteAllText("$public/Get-Two.ps1", "function Get-Two { [System.Management.Automation.AliasAttribute('gt')] param() }")
            $result = & $helper -ManifestPath $manifest -Apply
            $result.Changes | Should -Contain "Remove 'Get-One' from FunctionsToExport"
            $result.Changes | Should -Contain "Add 'Get-Two' to FunctionsToExport"
            $result.Changes | Should -Contain "Remove 'go' from AliasesToExport"
            $result.Changes | Should -Contain "Add 'gt' to AliasesToExport"
            $data = Import-PowerShellDataFile -LiteralPath $manifest
            $data.FunctionsToExport | Should -BeExactly @('Get-Two')
            $data.AliasesToExport | Should -BeExactly @('gt')
        }

        It 'distinguishes alias names containing an embedded soft hyphen in <direction>' -ForEach @(
            @{ Direction = 'the manifest'; InManifest = $true }
            @{ Direction = 'the declaration'; InManifest = $false }
        ) {
            $different = "g$([char]0xAD)o"
            if ($InManifest) {
                [System.IO.File]::WriteAllText($manifest, $baseline.Replace("'go'", "'go', '$different'"))
                $expected = 'go'
            } else {
                [System.IO.File]::WriteAllText($file, "function Get-One { [Alias('go', '$different')] param() }")
                $expected = "go,$different"
            }
            (& $helper -ManifestPath $manifest).NeedsUpdate | Should -BeTrue
            $null = & $helper -ManifestPath $manifest -Apply
            $actual = (Import-PowerShellDataFile -LiteralPath $manifest).AliasesToExport -join ','
            [StringComparer]::Ordinal.Equals($actual, $expected) | Should -BeTrue
            (& $helper -ManifestPath $manifest).NeedsUpdate | Should -BeFalse
        }
    }

    Context 'Source declarations and validation' {
        It 'allows alias-like values with <arguments>' -ForEach @(
            @{ Arguments = "-Path variable:Example -Value 'Alias:go'" }
            @{ Arguments = "-Force variable:Example 'Alias:go'" }
        ) {
            [System.IO.File]::AppendAllText($file, "`nSet-Item $Arguments")
            (& $helper -ManifestPath $manifest).NeedsUpdate | Should -BeFalse
        }

        It 'allows reads and unrelated assignments with <code>' -ForEach @(
            @{ Code = '$target = $Alias:go' }
            @{ Code = '$values[$Alias:go] = "value"' }
            @{ Code = '"Alias:go" | Set-Item -Path variable:Example' }
            @{ Code = '@("Alias:go","Alias:two") | Set-Item -Path variable:Example' }
            @{ Code = '("Alias:go","Alias:two") | Set-Item -LiteralPath variable:Example' }
        ) {
            [System.IO.File]::AppendAllText($file, "`n$Code")
            (& $helper -ManifestPath $manifest).NeedsUpdate | Should -BeFalse
        }

        It 'refuses undecodable source bytes in check and apply modes' {
            $bytes = [System.Text.Encoding]::UTF8.GetBytes("function Get-One { [Alias('go!')] param() }")
            $bytes[[array]::IndexOf($bytes, [byte][char]'!')] = 0xFF
            [System.IO.File]::WriteAllBytes($file, $bytes)
            foreach ($apply in $false, $true) {
                { & $helper -ManifestPath $manifest -Apply:$apply } | Should -Throw '*Get-One.ps1*'
                [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline
            }
        }

        It 'previews drift under WhatIf and reports only actual writes as applied' {
            [System.IO.File]::WriteAllText($file, 'function Get-One {}')
            $preview = & $helper -ManifestPath $manifest -Apply -WhatIf
            $preview.NeedsUpdate | Should -BeTrue
            $preview.Applied | Should -BeFalse
            [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline
            (& $helper -ManifestPath $manifest -Apply -Confirm:$false).Applied | Should -BeTrue
            (& $helper -ManifestPath $manifest -Apply).Applied | Should -BeFalse
        }

        It 'rejects <reason> without writing' -ForEach @(
            @{ Reason = 'syntax errors'; Code = 'function Get-One {' }
            @{ Reason = 'missing definitions'; Code = '# function Get-One {}' }
            @{ Reason = 'mismatched basenames'; Code = 'function Get-Mismatch {}' }
            @{ Reason = 'ambiguous definitions'; Code = 'function Get-One {} function Get-Other {}' }
            @{ Reason = 'an explicit end block'; Code = 'end { function Get-One { [Alias("go")] param() } }' }
            @{ Reason = 'a grouped path piped directly'; Code = 'function Get-One {} ("Alias:go") | Remove-Item' }
            @{ Reason = 'conditional declarations'; Code = 'if ($true) { function Get-One {} }' }
            @{ Reason = 'conditional redefinitions'; Code = 'function Get-One {} if ($false) { function Get-One {} }' }
            @{ Reason = 'direct alias mutations'; Code = 'function Get-One {} Set-Alias test Get-One' }
            @{ Reason = 'direct alias provider writes'; Code = 'function Get-One {} Set-Item Alias:go Get-One' }
            @{ Reason = 'attached paths'; Code = 'function Get-One {} Set-Item -Path:Alias:go -Value Get-Date' }
            @{ Reason = 'attached literal paths'; Code = 'function Get-One {} Remove-Item -LiteralPath:Function:Get-One' }
            @{ Reason = 'qualified provider writes'; Code = 'function Get-One {} Set-Content Microsoft.PowerShell.Core\Alias::go Get-Date' }
            @{ Reason = 'switches ahead of positional paths'; Code = 'function Get-One {} Set-Item -Verbose Alias:go Get-Date' }
            @{ Reason = 'PassThru preceding an alias'; Code = 'function Get-One {} Set-Item -PassThru Alias:go Get-Date' }
            @{ Reason = 'the PSPath parameter alias'; Code = 'function Get-One {} Set-Item -PSPath Alias:go -Value Get-Date' }
            @{ Reason = 'the LP parameter alias'; Code = 'function Get-One {} Remove-Item -LP Function:Get-One' }
            @{ Reason = 'abbreviated paths'; Code = 'function Get-One {} Remove-Item -Pat:Function:Get-One' }
            @{ Reason = 'ambiguous paths'; Code = 'function Get-One {} Set-Item -Pa Alias:go -Value Get-Date' }
            @{ Reason = 'grouped paths'; Code = 'function Get-One {} Set-Item -LiteralPath ("Alias:go") Get-Date' }
            @{ Reason = 'mixed paths'; Code = 'function Get-One {} Remove-Item -Verbose $other,Alias:go' }
            @{ Reason = 'literal path arrays'; Code = 'function Get-One {} Clear-Item -Path @("Alias:go","Alias:two")' }
            @{ Reason = 'copy destinations'; Code = 'function Get-One {} Copy-Item variable:Example -Destination:Alias:go -Force' }
            @{ Reason = 'renamed aliases'; Code = 'function Get-One {} Rename-Item Alias:go gone' }
            @{ Reason = 'removed functions'; Code = 'function Get-One {} del Function:Get-One' }
            @{ Reason = 'wildcard escape characters'; Code = 'function Get-One { [Alias("go``x")]param() }' }
            @{ Reason = 'ordinal filename mismatches'; Code = "function Get-O$([char]0xAD)ne {}" }
            @{ Reason = 'alias assignments'; Code = 'function Get-One {} $Alias:go = "Get-One"' }
            @{ Reason = 'typed alias assignments'; Code = 'function Get-One {} [string]$Alias:go = "Get-Date"' }
            @{ Reason = 'grouped alias assignments'; Code = 'function Get-One {} ($Alias:go) = "Get-Date"' }
            @{ Reason = 'tuple assignments'; Code = 'function Get-One {} $null, $Alias:go = 1, "Get-Date"' }
            @{ Reason = 'a piped alias path'; Code = 'function Get-One {} "Alias:go" | Remove-Item' }
            @{ Reason = 'a piped array literal'; Code = 'function Get-One {} "Alias:go","Alias:two" | Remove-Item' }
            @{ Reason = 'a piped array expression'; Code = 'function Get-One {} @("Alias:go","Alias:two") | Remove-Item' }
            @{ Reason = 'a grouped piped array literal'; Code = 'function Get-One {} ("Alias:go","Alias:two") | Remove-Item' }
            @{ Reason = 'a grouped piped array expression'; Code = 'function Get-One {} (@("Alias:go","Alias:two")) | Remove-Item' }
            @{ Reason = 'qualified alias mutations'; Code = 'function Get-One {} Microsoft.PowerShell.Utility\New-Alias test Get-One' }
            @{ Reason = 'empty aliases'; Code = "function Get-One { [Alias('')]param() }" }
            @{ Reason = 'duplicate aliases'; Code = "function Get-One { [Alias('x', 'X')]param() }" }
            @{ Reason = 'function and alias collisions'; Code = "function Get-One { [Alias('GET-ONE')]param() }" }
            @{ Reason = 'dynamic aliases'; Code = 'function Get-One { [Alias($x)]param() }' }
            @{ Reason = 'unsupported alias types'; Code = "function Get-One { [Other.Alias('x')]param() }" }
        ) {
            [System.IO.File]::WriteAllText($file, $Code)
            foreach ($apply in $false, $true) {
                { & $helper -ManifestPath $manifest -Apply:$apply } | Should -Throw '*Get-One.ps1*'
                [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline
            }
        }

        It 'rejects <conflict> in <path>' -ForEach @(
            @{ Conflict = 'a repeated public name'; Path = 'Public/sub/Get-One.ps1'; Code = 'function Get-ONE {}' }
            @{ Conflict = 'a repeated command alias'; Path = 'Public/sub/Get-Two.ps1'; Code = "function Get-Two { [Alias('GO')]param() }" }
            @{ Conflict = 'a function with an alias name'; Path = 'Public/sub/go.ps1'; Code = 'function go {}' }
            @{ Conflict = 'a private override'; Path = 'Private/sub/Helpers.ps1'; Code = 'function Get-ONE {}' }
            @{ Conflict = 'a scoped private override'; Path = 'Private/sub/Helpers.ps1'; Code = 'function script:Get-One {}' }
            @{ Conflict = 'a private alias collision'; Path = 'Private/sub/Helpers.ps1'; Code = "function Get-Two { [Alias('GO')]param() }" }
        ) {
            $null = New-Item -ItemType File -Path "$root/$Path" -Force -Value $Code
            { & $helper -ManifestPath $manifest -Apply } | Should -Throw '*conflict*'
            [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline
        }

        It 'fails if the public source is missing or empty' {
            Remove-Item -LiteralPath $file
            { & $helper -ManifestPath $manifest -Apply } | Should -Throw '*Public*'
            Remove-Item -LiteralPath $public
            { & $helper -ManifestPath $manifest } | Should -Throw '*Public*'
            [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $baseline
        }
    }

    Context 'Manifest validation and preservation' {
        It 'rejects a manifest with <reason> before applying any repairs' -ForEach @(
            @{ Reason = 'parser errors'; Edit = { $baseline + ')' } }
            @{ Reason = 'extra statements'; Edit = { $baseline + '; throw "do not run"' } }
            @{ Reason = 'missing metadata'; Edit = { $baseline.Replace("ModuleVersion = '1.0'", '') } }
            @{ Reason = 'invalid metadata'; Edit = { $baseline.Replace('1.0', 'invalid') } }
            @{ Reason = 'a missing array'; Edit = { $baseline.Replace("AliasesToExport = @('go')", '') } }
            @{ Reason = 'a duplicate key'; Edit = { $baseline.Replace('AliasesToExport', 'FunctionsToExport') } }
            @{ Reason = 'a scalar'; Edit = { $baseline.Replace("@('go')", "'go'") } }
            @{ Reason = 'a non-string value'; Edit = { $baseline.Replace("@('go')", '@(123)') } }
            @{ Reason = 'an expression'; Edit = { $baseline.Replace("@('go')", '@($env:USER)') } }
        ) {
            $invalid = (& $Edit).Replace('Get-One', 'Get-Stale')
            [System.IO.File]::WriteAllText($manifest, $invalid)
            foreach ($apply in $false, $true) {
                { & $helper -ManifestPath $manifest -Apply:$apply } | Should -Throw '*Example.psd1*'
                [System.IO.File]::ReadAllText($manifest) | Should -BeExactly $invalid
            }
        }

        It 'does not create a missing manifest' {
            Remove-Item -LiteralPath $manifest
            { & $helper -ManifestPath $manifest -Apply } | Should -Throw '*Example.psd1*'
            Test-Path -LiteralPath $manifest | Should -BeFalse
        }

        It 'preserves metadata, comments and <style> when only aliases change' -ForEach @(
            @{ Style = 'LF UTF-8'; Encoding = [System.Text.UTF8Encoding]::new($false); Eol = "`n" }
            @{ Style = 'CRLF UTF-8 BOM'; Encoding = [System.Text.UTF8Encoding]::new($true); Eol = "`r`n" }
            @{ Style = 'CRLF UTF-16'; Encoding = [System.Text.Encoding]::Unicode; Eol = "`r`n" }
        ) {
            $content = @'
@{
    ModuleVersion = '1.0'
    # AliasesToExport = @('comment')
    Description = "FunctionsToExport = @('not a key')"
    PrivateData = @{ AliasesToExport = @('keep') }
    FunctionsToExport = @('Get-One')  # unchanged
    AliasesToExport = @(
        # keep this comment
        'go' # former alias
    )
}
'@ -replace '\r?\n', $Eol
            [System.IO.File]::WriteAllText($manifest, $content, $Encoding)
            [System.IO.File]::WriteAllText($file, "function Get-One { [Alias('it''s')] param() }")
            $null = & $helper -ManifestPath $manifest -Apply
            $expected = $content.Replace("'go' # former alias", "# former alias${Eol}        'it''s'")
            $expectedBytes = $Encoding.GetPreamble() + $Encoding.GetBytes($expected)
            [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($manifest)) | Should -BeExactly ([Convert]::ToBase64String($expectedBytes))
            (Test-ModuleManifest -Path $manifest).ExportedAliases.Keys | Should -Contain "it's"
            (& $helper -ManifestPath $manifest).NeedsUpdate | Should -BeFalse
        }

        It 'leaves the file untouched if its bytes cannot be decoded' {
            $badBytes = [System.Text.Encoding]::UTF8.GetBytes($baseline + "`n# ") + [byte]0xFF
            [System.IO.File]::WriteAllBytes($manifest, $badBytes)
            [System.IO.File]::WriteAllText($file, 'function Get-One {}')
            { & $helper -ManifestPath $manifest -Apply } | Should -Throw
            [System.IO.File]::ReadAllBytes($manifest) | Should -Be $badBytes
        }
    }
}
