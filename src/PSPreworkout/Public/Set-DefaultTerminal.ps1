function Set-DefaultTerminal {
    <#
    .SYNOPSIS
    Set Windows Terminal as the current user's default terminal.

    .DESCRIPTION
    Saves the Windows Terminal preference on Windows, even before Windows Terminal is installed.
    This changes the terminal host for console applications. It leaves the shell and default profile unchanged.

    .PARAMETER Name
    The only supported value is WindowsTerminal, which is also the default.

    .EXAMPLE
    Set-DefaultTerminal -WhatIf

    Preview the change without opening or creating the registry key.

    .EXAMPLE
    Set-DefaultTerminal -Name 'WindowsTerminal'

    Save the preference for the current user.

    .NOTES
    Windows must support terminal delegation and Windows Terminal must be installed to use the preference.
    If a write fails, the command attempts to restore the previous values and leaves the key in place.
    Avoid concurrent edits. If recovery fails, check the default terminal in Windows Settings before retrying.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param (
        [Parameter(Position = 0)]
        [ValidateSet('WindowsTerminal')]
        [string]$Name = 'WindowsTerminal'
    )

    process {
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

        if ((Get-PSPreworkoutPlatform) -ne 'Windows') {
            throw 'Set-DefaultTerminal is only supported on Windows.'
        }

        if ($PSCmdlet.ShouldProcess('HKCU:\Console\%%Startup', "Set default terminal to $Name")) {
            Invoke-WindowsTerminalDelegation
            Write-Information -MessageData 'Default terminal preference saved for Windows Terminal.' -InformationAction Continue
        }
    }
}
