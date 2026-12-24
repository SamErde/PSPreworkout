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

    .PARAMETER NonInteractive
    Discover PowerShellGet commands without importing the provider into the calling host.

    .OUTPUTS
    System.Boolean
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [switch]$ApplicationOnly,

        [switch]$NonInteractive
    )

    if ($ApplicationOnly) {
        return $null -ne (Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue)
    }

    if ($Name -in 'Get-InstalledModule', 'Update-Module', 'Update-Script') {
        # Profile filters on Get-Command must not hide a conflicting executable.
        $PSDefaultParameterValues = @{ Disabled = $true }
        # Wildcards avoid importing PowerShellGet and prompting for its Set-Alias calls.
        # Interactive execution uses the current command resolution order, including PATH.
        if (-not $NonInteractive) {
            foreach ($candidate in (Get-Command -Name "$Name*" -ListImported -ErrorAction SilentlyContinue)) {
                if ($candidate.Name -eq $Name) {
                    return $candidate.CommandType -in 'Function', 'Cmdlet'
                }
                # PowerShell can resolve a bare name to a .ps1 or a Windows PATHEXT executable.
                if ($candidate.CommandType -in 'ExternalScript', 'Application' -and
                    [System.IO.Path]::GetFileNameWithoutExtension($candidate.Name) -eq $Name) {
                    return $false
                }
            }
        }

        # The unattended runspace invokes a module-qualified command, ignoring local wrappers.
        $available = Get-Command -Name "$Name*" -CommandType Function, Cmdlet -All -ErrorAction SilentlyContinue
        foreach ($candidate in $available) {
            if ($candidate.Name -eq $Name -and $candidate.ModuleName -eq 'PowerShellGet') { return $true }
        }
        return $false
    }
    return $null -ne (Get-Command -Name $Name -ErrorAction SilentlyContinue)
}
