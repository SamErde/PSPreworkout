BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    Import-Module PSReadLine -ErrorAction Stop
    $editorModule = Import-Module "$PSScriptRoot/../../PSPreworkout/PSPreworkout.psd1" -Force -PassThru -ErrorAction Stop
    & $editorModule {
        function script:Stop-TestEditorInvocation {
            throw 'Editor tests must invoke a launcher fixture.'
        }
        Set-Alias -Name winget -Value Stop-TestEditorInvocation -Scope Script
        Set-Alias -Name code -Value Stop-TestEditorInvocation -Scope Script
    }

    $historyPath = Join-Path $TestDrive 'custom history [test].txt'
    Set-Content -LiteralPath $historyPath -Value 'Get-Date'

    if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        $successPath = Join-Path $TestDrive 'successful-launch.cmd'
        $failurePath = Join-Path $TestDrive 'failed-launch.cmd'
        Set-Content -LiteralPath $successPath -Encoding Ascii -Value '@echo off', 'if not "%~2"=="" exit /b 42', 'echo %~1', 'exit /b 0'
        Set-Content -LiteralPath $failurePath -Encoding Ascii -Value '@echo off', 'exit /b 37'
    } else {
        $successPath = Join-Path $TestDrive 'successful-launch'
        $failurePath = Join-Path $TestDrive 'failed-launch'
        $argumentCountCheck = '[ "$#" -eq 1 ] || exit 42'
        [IO.File]::WriteAllText($successPath, "#!/bin/sh`n$argumentCountCheck`nprintf '%s\n' `"`$1`"`n")
        [IO.File]::WriteAllText($failurePath, "#!/bin/sh`nexit 37`n")
        & chmod +x $successPath $failurePath
        if ($LASTEXITCODE -ne 0) {
            throw 'Unable to make the launcher fixtures executable.'
        }
    }
    $successCommand = Get-Command -Name $successPath -ErrorAction Stop
    $failureCommand = Get-Command -Name $failurePath -ErrorAction Stop
    Set-Alias -Name Test-EditorFailure -Value $failurePath
    $failureAlias = Get-Alias -Name Test-EditorFailure

    function Get-TestEditorResult {
        param($Target)

        $Target
    }
    $wrapperCommand = Get-Command -Name Get-TestEditorResult -ErrorAction Stop

    $scriptLauncherPath = Join-Path $TestDrive 'script-launcher.ps1'
    Set-Content -LiteralPath $scriptLauncherPath -Value 'param($Target)', "Write-Error 'Launcher diagnostic'", '$Target'
    $scriptLauncher = Get-Command -Name $scriptLauncherPath -ErrorAction Stop
}

AfterAll {
    if ($editorModule) {
        & $editorModule {
            Remove-Item -Path Alias:winget, Alias:code, Function:Stop-TestEditorInvocation
        }
    }
}

Describe 'Edit-WinGetSettingsFile' {
    It 'invokes the native settings command and preserves its output' {
        Mock Get-Command { $successCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'winget' }

        Edit-WinGetSettingsFile | Should -BeExactly 'settings'
    }

    It 'reports when WinGet is unavailable' {
        Mock Get-Command { $null } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'winget' }

        { Edit-WinGetSettingsFile } | Should -Throw '*WinGet was not found*App Installer*'
    }

    It 'reports the native failure from a launcher alias' {
        Mock Get-Command { $failureAlias } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'winget' }

        { Edit-WinGetSettingsFile } | Should -Throw '*WinGet settings*exit code*37*'
    }

    It 'accepts a successful PowerShell launcher after a nonzero native exit' {
        Mock Get-Command { $wrapperCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'winget' }

        & $failureCommand
        Edit-WinGetSettingsFile | Should -BeExactly 'settings'
    }

    It 'preserves the error preference of a PowerShell launcher when native exit errors are enabled' -Skip:($PSVersionTable.PSVersion -lt [version]'7.4') {
        Mock Get-Command { $scriptLauncher } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'winget' }
        $result = & $editorModule {
            $PSNativeCommandUseErrorActionPreference = $true
            Edit-WinGetSettingsFile -ErrorAction SilentlyContinue
        }
        $result | Should -BeExactly 'settings'
    }
}

Describe 'Edit-PSReadLineHistoryFile' {
    BeforeEach {
        Mock Get-PSReadLineOption { [pscustomobject]@{ HistorySavePath = $historyPath } } -ModuleName PSPreworkout
        Mock Start-Process { throw 'An unexpected default file handler launch occurred.' } -ModuleName PSPreworkout
    }

    It 'passes the configured history path as a single argument to the VS Code launcher through the alias' {
        Mock Get-Command { $successCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        $historyAlias = Get-Alias -Name Edit-HistoryFile -ErrorAction Stop
        & $historyAlias | Should -BeExactly $historyPath
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }

    It 'reports a nonzero VS Code exit without retrying with the default handler' {
        Mock Get-Command { $failureCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        { Edit-PSReadLineHistoryFile } | Should -Throw '*VS Code*exit code*37*'
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }

    It 'reports a failed native launch with native error handling enabled' -Skip:($PSVersionTable.PSVersion -lt [version]'7.4') {
        Mock Get-Command { $failureCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }
        $failure = {
            & $editorModule {
                $PSNativeCommandUseErrorActionPreference = $true
                Edit-PSReadLineHistoryFile
            }
        } | Should -Throw '*VS Code*exit code*37*' -PassThru
        $failure.Exception.InnerException.GetType().Name | Should -BeExactly 'NativeCommandExitException'
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }

    It 'quietly opens history with the default handler when VS Code is absent' {
        Mock Get-Command { throw 'An optional Code lookup must suppress command-not-found.' } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }
        Mock Get-Command { $null } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' -and $ErrorAction -in @('Ignore', 'SilentlyContinue') }
        Mock Start-Process {} -ModuleName PSPreworkout -ParameterFilter { $FilePath -eq $historyPath }

        { Edit-PSReadLineHistoryFile -ErrorAction Stop } | Should -Not -Throw
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 1 -ParameterFilter { $FilePath -eq $historyPath }
    }

    It 'reports a nonterminating error from the default file handler' {
        Mock Get-Command { $null } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }
        Mock Start-Process { Write-Error 'No associated application' } -ModuleName PSPreworkout
        Mock Start-Process { Write-Error 'No associated application' -ErrorAction Stop } -ModuleName PSPreworkout -ParameterFilter { $ErrorAction -eq 'Stop' }

        { Edit-PSReadLineHistoryFile -ErrorAction Continue } | Should -Throw '*default file handler*No associated application*'
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 1 -ParameterFilter { $ErrorAction -eq 'Stop' }
    }

    It 'reports a PSReadLine settings error before any editor lookup' {
        Mock Get-PSReadLineOption { Write-Error 'PSReadLine is unavailable' } -ModuleName PSPreworkout
        Mock Get-PSReadLineOption { Write-Error 'PSReadLine is unavailable' -ErrorAction Stop } -ModuleName PSPreworkout -ParameterFilter { $ErrorAction -eq 'Stop' }
        Mock Get-Command { throw 'Unexpected editor lookup' } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        { Edit-PSReadLineHistoryFile -ErrorAction Continue } | Should -Throw '*PSReadLine history*PSReadLine is unavailable*'
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }

    It 'does not start an editor after rejecting pipeline input' {
        Mock Get-Command { $successCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        1, 2 | Edit-PSReadLineHistoryFile -ErrorAction SilentlyContinue
        Should -Invoke Get-PSReadLineOption -ModuleName PSPreworkout -Exactly -Times 0
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }

    It 'reports a <Kind> before looking for an editor' -ForEach @(
        @{ Kind = 'missing file'; ChildPath = 'missing history [test].txt' }
        @{ Kind = 'directory'; ChildPath = 'history directory' }
        @{ Kind = 'directory ending in a dot segment'; ChildPath = '.' }
    ) {
        if ($ChildPath -eq 'history directory') {
            $null = New-Item -Path $TestDrive -Name $ChildPath -ItemType Directory
        }
        $unavailablePath = Join-Path -Path $TestDrive -ChildPath $ChildPath
        Mock Get-PSReadLineOption { [pscustomobject]@{ HistorySavePath = $unavailablePath } } -ModuleName PSPreworkout
        Mock Get-Command { throw 'Unexpected editor lookup' } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        $failure = { Edit-PSReadLineHistoryFile } | Should -Throw '*PSReadLine history file does not exist*' -ExceptionType ([System.IO.FileNotFoundException]) -PassThru
        $failure.Exception.FileName | Should -BeExactly ([System.IO.Path]::GetFullPath($unavailablePath))
        Should -Invoke Get-Command -ModuleName PSPreworkout -Exactly -Times 0 -ParameterFilter { $Name -eq 'code' }
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }

    It 'opens a relative history file from the process working directory' {
        $relativePath = [System.IO.Path]::GetFileName($historyPath)
        Mock Get-PSReadLineOption { [pscustomobject]@{ HistorySavePath = $relativePath } } -ModuleName PSPreworkout
        Mock Get-Command { $successCommand } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        $previousWorkingDirectory = [System.Environment]::CurrentDirectory
        Push-Location -LiteralPath $PSScriptRoot
        try {
            [System.Environment]::CurrentDirectory = $TestDrive
            Set-Location -Path 'Env:'
            Edit-PSReadLineHistoryFile | Should -BeExactly $historyPath
        } finally {
            [System.Environment]::CurrentDirectory = $previousWorkingDirectory
            Pop-Location
        }
    }

    It 'reports an empty history path before any editor lookup' {
        Mock Get-PSReadLineOption { [pscustomobject]@{ HistorySavePath = ' ' } } -ModuleName PSPreworkout
        Mock Get-Command { throw 'Unexpected editor lookup' } -ModuleName PSPreworkout -ParameterFilter { $Name -eq 'code' }

        { Edit-PSReadLineHistoryFile } | Should -Throw '*PSReadLine*history file path*'
        Should -Invoke Start-Process -ModuleName PSPreworkout -Exactly -Times 0
    }
}
