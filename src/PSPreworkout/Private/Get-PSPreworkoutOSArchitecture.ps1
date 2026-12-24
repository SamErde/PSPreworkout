function Get-PSPreworkoutOSArchitecture {
    <#
    .SYNOPSIS
    Gets the operating system architecture across Windows PowerShell 5.1 and PowerShell 7.
    #>

    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ($PSVersionTable.PSEdition -ne 'Desktop') {
        return [string][System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
    }

    # A 32-bit Windows PowerShell process reports its own architecture in PROCESSOR_ARCHITECTURE.
    if ($env:PROCESSOR_ARCHITEW6432) {
        return $env:PROCESSOR_ARCHITEW6432
    }
    return $env:PROCESSOR_ARCHITECTURE
}
