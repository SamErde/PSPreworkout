BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module (Join-Path -Path $PSScriptRoot -ChildPath '../../PSPreworkout/PSPreworkout.psd1') -Force

    $Expected = if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
        try {
            $Principal = [Security.Principal.WindowsPrincipal]::new($Identity)
            $Principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
        } finally {
            $Identity.Dispose()
        }
    } else {
        $EffectiveId = & /usr/bin/id -u
        if ($LASTEXITCODE -ne 0 -or $EffectiveId -notmatch '^[0-9]+$') {
            throw 'Cannot establish the expected effective UID.'
        }
        $EffectiveId -eq '0'
    }
}

Describe 'Test-IsElevated' {
    It 'returns one Boolean matching current privileges through <Name>' -ForEach @(
        @{ Name = 'Test-IsElevated' }
        @{ Name = 'isadmin' }
        @{ Name = 'isroot' }
    ) {
        Set-StrictMode -Version Latest
        $Result = @(& $Name -ErrorAction Stop *>&1)
        $Result | Should -HaveCount 1
        $Result[0] | Should -BeOfType ([bool])
        $Result[0] | Should -Be $Expected
    }

    It 'preserves quiet Boolean and detailed output in a constrained child process' {
        $Shell = (Get-Process -Id $PID).Path
        $Probe = @'
$ErrorActionPreference = 'Stop'
$ExecutionContext.SessionState.LanguageMode = 'ConstrainedLanguage'
Import-Module ./src/PSPreworkout/PSPreworkout.psd1
foreach ($Source in 'Module', 'Standalone') {
    if ($Source -eq 'Standalone') {
        Remove-Module PSPreworkout
        . ./Scripts/Update-AllTheThings.ps1
    }
    $global:LASTEXITCODE = 37
    $Result = @(Test-IsElevated *>&1)
    $Detail = Test-IsElevated -Detailed
    if ($Result.Count -ne 1 -or $Result[0] -isnot [bool] -or $Detail.IsElevated -ne $Result[0] -or
        $Detail.Status -notin 'Unknown', 'Elevated', 'NotElevated' -or $LASTEXITCODE -ne 37) {
        throw 'Unexpected constrained result.'
    }
    if ($Detail.Status -eq 'Unknown' -and $Result[0]) { throw 'Unknown must return false.' }
    if ($IsLinux -and $Detail.Method -ne '/proc/self/status') { throw 'Expected Linux process credentials.' }
    $Source + ' verified'
}
'@
        Push-Location (Join-Path $PSScriptRoot '../../..')
        try {
            $Output = & $Shell -NoProfile -NonInteractive -Command $Probe 2>&1
            $LASTEXITCODE | Should -Be 0 -Because ($Output -join ' ')
            $Output | Should -Contain 'Module verified'
            $Output | Should -Contain 'Standalone verified'
        } finally {
            Pop-Location
        }
    }

    It 'preserves the last native exit code' {
        # A profile logger can invoke another native command, even when telemetry is disabled.
        Mock Write-Verbose -ModuleName PSPreworkout { $global:LASTEXITCODE = 1 }
        $PreviousCode = $global:LASTEXITCODE
        try {
            $global:LASTEXITCODE = 37
            Test-IsElevated | Should -Be $Expected
            $global:LASTEXITCODE | Should -Be 37
        } finally {
            $global:LASTEXITCODE = $PreviousCode
        }
    }

    It 'provides the reason on the verbose stream without changing the Boolean' {
        $Records = @(Test-IsElevated -Verbose 4>&1)
        $Records[-1] | Should -BeOfType ([bool])
        $Records[-1] | Should -Be $Expected
        $Records.Where({ $_ -is [System.Management.Automation.VerboseRecord] }).Message -join ' ' |
            Should -Match 'Administrators|effective UID'
    }

    It 'reports current privileges and platform details only on request' {
        $Result = @(Test-IsElevated -Detailed -ErrorAction Stop *>&1)
        $Result | Should -HaveCount 1
        $Detail = $Result[0]
        $Detail.IsElevated | Should -BeOfType ([bool])
        $Detail.IsElevated | Should -Be $Expected
        $ExpectedStatus = if ($Expected) { 'Elevated' } else { 'NotElevated' }
        $Detail.Status | Should -BeExactly $ExpectedStatus
        $Detail.Method | Should -Not -BeNullOrEmpty
        $Detail.Reason | Should -Not -BeNullOrEmpty
        if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
            $Detail.Platform | Should -BeExactly 'Windows'
            $Detail.EffectiveUid | Should -BeNullOrEmpty
        } else {
            $Platform = if ($IsMacOS) { 'macOS' } else { 'Linux' }
            $Detail.Platform | Should -BeExactly $Platform
            $Detail.EffectiveUid | Should -BeOfType ([uint32])
            $Detail.EffectiveUid | Should -Be ([uint32]$EffectiveId)
        }
    }

    It 'isolates the private telemetry function from profile aliases, output and failures' {
        InModuleScope PSPreworkout {
            $Original = ${function:script:Write-PSPreworkoutTelemetry}
            $Calls = [Collections.Generic.List[string]]::new()
            $PreviousCode = $global:LASTEXITCODE
            function Invoke-ProfileLogger { $Calls.Add('profile') }
            Set-Alias -Name Write-PSPreworkoutTelemetry -Value Invoke-ProfileLogger -Scope Local
            try {
                ${function:script:Write-PSPreworkoutTelemetry} = {
                    $Calls.Add('module')
                    $global:LASTEXITCODE = 42
                    'noise'
                    throw 'Telemetry unavailable.'
                }
                $global:LASTEXITCODE = 37
                $Result = @(Test-IsElevated -ErrorAction Stop *>&1)
                $global:LASTEXITCODE | Should -Be 37
                $Calls | Should -HaveCount 1
                $Calls[0] | Should -BeExactly 'module'
                $Result | Should -HaveCount 1
                $Result[0] | Should -BeOfType ([bool])
            } finally {
                $global:LASTEXITCODE = $PreviousCode
                ${function:script:Write-PSPreworkoutTelemetry} = $Original
            }
        }
    }

    Context 'Linux process credentials' -Skip:($PSVersionTable.PSEdition -eq 'Desktop' -or -not $IsLinux) {
        It 'uses the effective UID <Uid> when real UID is <Real>' -ForEach @(
            @{ Real = 1000; Uid = 0; Elevated = $true }
            @{ Real = 0; Uid = 1000; Elevated = $false }
            @{ Real = 0; Uid = 3000000000; Elevated = $false }
        ) {
            Mock Get-Content -ModuleName PSPreworkout { "Name: pwsh`nUid:`t$Real`t$Uid`t0`t0`n" }

            $Detail = Test-IsElevated -Detailed
            $Detail.Method | Should -BeExactly '/proc/self/status'
            $Detail.EffectiveUid | Should -Be ([uint32]$Uid)
            $Detail.IsElevated | Should -Be $Elevated
        }

        It 'uses the system id command when procfs is unavailable' {
            Mock Get-Content -ModuleName PSPreworkout { throw 'No procfs.' }

            $Detail = Test-IsElevated -Detailed
            $Detail.Method | Should -BeExactly 'id -u'
            $Detail.EffectiveUid | Should -Be ([uint32]$EffectiveId)
            $Detail.IsElevated | Should -Be $Expected
        }
    }

    Context 'Unix fallback' -Skip:($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        It 'rejects <Case> without treating the shell as root' -ForEach @(
            @{ Case = 'empty output'; Text = ''; Code = 0; Exited = $true }
            @{ Case = 'multiple IDs'; Text = "0`n1"; Code = 0; Exited = $true }
            @{ Case = 'an invalid UID'; Text = 'root'; Code = 0; Exited = $true }
            @{ Case = 'an out-of-range UID'; Text = '4294967296'; Code = 0; Exited = $true }
            @{ Case = 'a failed command'; Text = '0'; Code = 1; Exited = $true }
            @{ Case = 'a timeout'; Text = '0'; Code = 0; Exited = $false }
        ) {
            $Probe = @{ Killed = $false }
            Mock Get-Content -ModuleName PSPreworkout { 'Uid: 0' }
            Mock New-Object -ModuleName PSPreworkout -ParameterFilter { $TypeName -eq 'System.Diagnostics.Process' } {
                $Stub = [PSCustomObject]@{
                    StartInfo      = $null
                    StandardOutput = [IO.StringReader]::new($Text)
                    StandardError  = [IO.StringReader]::new('')
                    ExitCode       = $Code
                    Exited         = $Exited
                    Probe          = $Probe
                }
                $Stub | Add-Member ScriptMethod Start { $true }
                $Stub | Add-Member ScriptMethod WaitForExit { $this.Exited }
                $Stub | Add-Member ScriptMethod Kill { $this.Probe.Killed = $true }
                $Stub | Add-Member ScriptMethod Dispose {}
                return $Stub
            }

            $Detail = Test-IsElevated -Detailed
            $Detail.Status | Should -BeExactly 'Unknown'
            $Detail.IsElevated | Should -BeFalse
            $Detail.EffectiveUid | Should -BeNullOrEmpty
            $Detail.Reason | Should -Match 'Unable to determine elevation'
            $Probe.Killed | Should -Be (-not $Exited)
            Test-IsElevated -Detailed:$false | Should -BeFalse
        }
    }
}
