function Invoke-UpdateNativeCommand {
    <#
    .SYNOPSIS
    Invokes a native update command and validates its exit code.

    .DESCRIPTION
    Provides consistent invocation and explicit failure handling for native
    package-manager and optional CLI commands.

    .PARAMETER Name
    The native command to invoke.

    .PARAMETER ArgumentList
    Arguments passed to the native command.

    .PARAMETER FailureMessage
    Context included in the terminating error when the command fails.

    .PARAMETER NonInteractive
    Run with closed input and child-scoped prompt controls.

    .PARAMETER Command
    An invocation seam used by unit tests.

    .OUTPUTS
    None
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$ArgumentList = @(),

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$FailureMessage,

        [switch]$NonInteractive,

        [Parameter(DontShow)]
        [ValidateNotNull()]
        [scriptblock]$Command = {
            param($CommandName, $CommandArguments)

            $ErrorActionPreference = 'Stop'
            $Tool = Get-Command -Name $CommandName -ErrorAction Stop
            if ($Tool.CommandType -eq 'Alias') { $Tool = $Tool.ResolvedCommand }
            if ($Tool.CommandType -eq 'Application') {
                # Leave native stderr connected to the terminal for interactive prompts.
                & $Tool @CommandArguments | Out-Host
                return $global:LASTEXITCODE
            }

            # Give script shims the live native exit code even if their caller shadows it.
            # A function that never sets an exit code must not inherit an earlier failure.
            $Variables = $ExecutionContext.SessionState.PSVariable
            $Previous = $Variables.Get('global:LASTEXITCODE')
            if ($null -ne $Previous) { $PreviousCode = $Previous.Value }
            $global:LASTEXITCODE = $null
            try {
                $Variables.Set($Variables.Get('global:LASTEXITCODE'))
                # A PowerShell shim in another scope can emit errors despite our local preference.
                # Delay binding runs the block once per record. Keep Out-Default directly
                # after the shim so native stderr prompts remain visible without a newline.
                & $Tool @CommandArguments 2>&1 | Out-Default -InputObject {
                    if ($_ -is [System.Management.Automation.ErrorRecord] -and
                        $_.FullyQualifiedErrorId -notin 'NativeCommandError', 'NativeCommandErrorMessage') {
                        throw $_
                    }
                    $_
                }
                return [int]$global:LASTEXITCODE
            } finally {
                if ($null -eq $global:LASTEXITCODE) {
                    if ($null -eq $Previous) {
                        $Variables.Remove('global:LASTEXITCODE')
                    } else {
                        $Previous.Value = $PreviousCode
                    }
                }
            }
        }
    )

    if ($NonInteractive) {
        $ExitCode = Invoke-UnattendedNativeCommand -Name $Name -ArgumentList $ArgumentList
    } else {
        $ExitCode = & $Command $Name $ArgumentList
    }
    if ($ExitCode -ne 0) {
        throw "$FailureMessage failed with exit code $ExitCode."
    }
}
