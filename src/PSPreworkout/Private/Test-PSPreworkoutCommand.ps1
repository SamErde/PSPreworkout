function Test-PSPreworkoutCommand {
    <#
    .SYNOPSIS
    Tests whether a command is available.

    .DESCRIPTION
    Resolves a command without emitting an error and returns whether it was found.

    .PARAMETER Name
    The name of the command to resolve.

    .PARAMETER ApplicationOnly
    Require a native executable that can be launched in a child process.

    .OUTPUTS
    System.Boolean
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [switch]$ApplicationOnly
    )

    if ($ApplicationOnly) {
        return $null -ne (Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue)
    }

    # Exact-name lookups can auto-import PowerShellGet and preview its own Set-Alias calls.
    if ($WhatIfPreference -and $Name -in 'Get-InstalledModule', 'Update-Module', 'Update-Script') {
        $matchesFound = Get-Command -Name "$Name*" -ErrorAction SilentlyContinue
        return $Name -in @($matchesFound | Select-Object -ExpandProperty Name)
    }
    return $null -ne (Get-Command -Name $Name -ErrorAction SilentlyContinue)
}
