function Test-IsElevated {
    <#
    .SYNOPSIS
    Tests whether the current shell has administrator or root privileges.

    .DESCRIPTION
    Checks the enabled Administrators role on Windows or effective UID zero on macOS and Linux.
    The check never requests elevation, prompts for input or changes $LASTEXITCODE.
    Permission to use sudo or membership in an administrator group alone does not qualify.
    If the check fails, the Boolean result is false. Use -Detailed to distinguish Unknown from NotElevated.

    .PARAMETER Detailed
    Return IsElevated, Status, Platform, Method, Reason and EffectiveUid. Use the IsElevated
    property in conditions. Status distinguishes Elevated, NotElevated and Unknown.
    EffectiveUid is null on Windows or when the effective UID is unavailable.

    .EXAMPLE
    Test-IsElevated

    Returns a Boolean suitable for use in an if statement.

    .EXAMPLE
    Test-IsElevated -Verbose

    Explains the check on the verbose stream and returns the same Boolean.

    .EXAMPLE
    $check = Test-IsElevated -Detailed
    if ($check.Status -eq 'Unknown') { throw $check.Reason }
    if (-not $check.IsElevated) { throw 'An elevated shell is required.' }

    Stops a script with a distinct message when the check fails or the shell lacks privileges.

    .OUTPUTS
    System.Boolean
    System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Test-IsElevated')]
    [Alias('isadmin', 'isroot')]
    [OutputType([bool], [PSCustomObject])]
    param (
        [Parameter()]
        [switch]$Detailed
    )

    # An inherited Inquire preference must not introduce an interactive prompt.
    if ($VerbosePreference -eq 'Inquire') {
        $VerbosePreference = 'Continue'
    }

    # The standalone script has no telemetry helper. Ignore any caller function of that name.
    $FullLanguage = $ExecutionContext.SessionState.LanguageMode -eq 'FullLanguage'
    if ($FullLanguage -and $MyInvocation.MyCommand.ModuleName -eq 'PSPreworkout') {
        # A profile can wrap a command used by telemetry with a native executable.
        $Variables = $ExecutionContext.SessionState.PSVariable
        $ExitVariable = $Variables.Get('global:LASTEXITCODE')
        if ($null -ne $ExitVariable) {
            $PreviousExitCode = $ExitVariable.Value
        }
        try {
            $Telemetry = @{
                EventName          = $MyInvocation.MyCommand.Name
                ParameterNamesOnly = $MyInvocation.BoundParameters.Keys
            }
            $null = & ${function:script:Write-PSPreworkoutTelemetry} @Telemetry -ErrorAction Stop -Verbose:$false -Debug:$false
        } catch {
            $PSCmdlet.WriteVerbose('Unable to record telemetry.')
        } finally {
            if ($null -eq $ExitVariable) {
                $Variables.Remove('global:LASTEXITCODE')
            } elseif ($ExitVariable.Value -ne $PreviousExitCode) {
                $ExitVariable.Value = $PreviousExitCode
            }
        }
    }

    # Profile defaults can run native commands while binding Get-Content or New-Object.
    $PSDefaultParameterValues = @{ Disabled = $true }
    $Platform = if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        'Windows'
    } elseif ($IsLinux) {
        'Linux'
    } elseif ($IsMacOS) {
        'macOS'
    } else {
        'Unknown'
    }

    $EffectiveUid = $null
    $Method = 'None'
    try {
        if ($Platform -eq 'Windows') {
            $Method = 'WindowsPrincipal'
            $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
            try {
                $Principal = [Security.Principal.WindowsPrincipal]::new($Identity)
                $IsElevated = $Principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
            } finally {
                $Identity.Dispose()
            }
            $Reason = if ($IsElevated) {
                'The Administrators role is enabled in the current token.'
            } else {
                'The Administrators role is not enabled in the current token.'
            }
        } elseif ($Platform -in 'Linux', 'macOS') {
            if ($Platform -eq 'Linux') {
                # Uid fields are real, effective, saved and filesystem IDs, in that order.
                try {
                    $Path = 'Microsoft.PowerShell.Core\FileSystem::/proc/self/status'
                    $ProcStatus = Microsoft.PowerShell.Management\Get-Content -LiteralPath $Path -Raw -ReadCount 1 -ErrorAction Stop
                    # Array matches leave $Matches unchanged, potentially reusing a caller's capture.
                    if ($ProcStatus -is [string] -and $ProcStatus -match '(?m)^Uid:[ \t]+[0-9]+[ \t]+([0-9]+)[ \t]+[0-9]+[ \t]+[0-9]+$') {
                        $EffectiveUid = [uint32]$Matches[1]
                        $Method = '/proc/self/status'
                    }
                } catch {
                    if ($FullLanguage) {
                        $PSCmdlet.WriteVerbose('Unable to read the effective UID from procfs. Trying the system id command.')
                    }
                }
            }

            if ($null -eq $EffectiveUid) {
                # A fixed executable bypasses aliases and PATH. Process leaves $LASTEXITCODE intact.
                $Method = 'id -u'
                $IdPath = if ([IO.File]::Exists('/usr/bin/id')) { '/usr/bin/id' } else { '/bin/id' }
                $Process = Microsoft.PowerShell.Utility\New-Object -TypeName System.Diagnostics.Process -ErrorAction Stop
                try {
                    $Process.StartInfo = [Diagnostics.ProcessStartInfo]::new($IdPath, '-u')
                    $Process.StartInfo.UseShellExecute = $false
                    $Process.StartInfo.RedirectStandardOutput = $true
                    $Process.StartInfo.RedirectStandardError = $true
                    $null = $Process.Start()
                    $OutputTask = $Process.StandardOutput.ReadToEndAsync()
                    $null = $Process.StandardError.ReadToEndAsync()
                    if (-not $Process.WaitForExit(2000)) {
                        $Process.Kill()
                        throw 'The system id command timed out.'
                    }
                    if ($Process.ExitCode -ne 0 -or -not $OutputTask.Wait(2000) -or
                        $OutputTask.Result -notmatch '\A([0-9]+)\r?\n?\z') {
                        throw 'The system id command did not return a valid effective UID.'
                    }
                    $EffectiveUid = [uint32]$Matches[1]
                } finally {
                    $Process.Dispose()
                }
            }

            $IsElevated = $EffectiveUid -eq 0
            $Reason = "The effective UID is $EffectiveUid. Root has UID 0."
        } else {
            throw 'Unsupported platform.'
        }
        $Status = if ($IsElevated) { 'Elevated' } else { 'NotElevated' }
    } catch {
        $Status = 'Unknown'
        $IsElevated = $false
        $Reason = "Unable to determine elevation on $Platform. $($_.Exception.Message)"
    }

    $Message = "$Platform ($Method) - $Reason"
    if ($FullLanguage) {
        $PSCmdlet.WriteVerbose($Message)
    } else {
        Microsoft.PowerShell.Utility\Write-Verbose $Message
    }
    if ($Detailed) {
        $Properties = [ordered]@{
            IsElevated   = $IsElevated
            Status       = $Status
            Platform     = $Platform
            Method       = $Method
            Reason       = $Reason
            EffectiveUid = $EffectiveUid
        }
        if ($FullLanguage) {
            return [PSCustomObject]$Properties
        }
        return Microsoft.PowerShell.Utility\New-Object -TypeName PSObject -Property $Properties
    }
    return $IsElevated
}
