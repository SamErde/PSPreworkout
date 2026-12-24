function Set-ConsoleFont {
    <#
    .SYNOPSIS
    Set the default and per-application fonts for Windows Console Host.

    .DESCRIPTION
    Set-ConsoleFont sets FaceName for the current user under HKCU:\Console and its existing
    application subkeys. It skips %%Startup and leaves Windows Terminal profiles unchanged.
    Reopen the console to see the change. Shortcut settings can override these values.

    Use -WhatIf to preview the targets or -Confirm to approve each one. If a registry operation
    fails, the command stops. Earlier changes remain in place. Use -Verbose to see completed writes.

    .PARAMETER Font
    The font family name. Tab completion suggests installed fonts by name, including common
    monospace and Nerd Fonts. You can also enter a name directly.

    .EXAMPLE
    Set-ConsoleFont -Font 'FiraCode Nerd Font' -WhatIf

    Preview the default and application settings that would change.

    .EXAMPLE
    Set-ConsoleFont -Font 'FiraCode Nerd Font'
    #>
    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/Set-ConsoleFont')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Set-ClassicConsoleFont calls ShouldProcess for each registry key.')]
    param (
        [Parameter(Mandatory)]
        [string]$Font
    )

    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys
    Set-ClassicConsoleFont -Font $Font -Caller $PSCmdlet
}
