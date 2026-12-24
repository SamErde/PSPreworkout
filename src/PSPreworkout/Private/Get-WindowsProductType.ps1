function Get-WindowsProductType {
    <#
    .SYNOPSIS
    Identify workstations (1), domain controllers (2) and servers (3) without parsing a localized caption.
    #>
    [CmdletBinding()]
    param(
        [Parameter(DontShow)]
        [scriptblock]$CimQuery = {
            $query = Get-Command -Name 'CimCmdlets\Get-CimInstance' -CommandType Cmdlet -ErrorAction Stop
            (& $query -ClassName Win32_OperatingSystem -ErrorAction Stop).ProductType
        },

        [Parameter(DontShow)]
        [scriptblock]$WmiQuery = {
            $query = Get-Command -Name 'Microsoft.PowerShell.Management\Get-WmiObject' -CommandType Cmdlet -ErrorAction Stop
            (& $query -Class Win32_OperatingSystem -ErrorAction Stop).ProductType
        }
    )

    # WinGet runs locally. Qualified cmdlets avoid implicit remoting proxies.
    # Ignore inherited remote ComputerName and CimSession defaults as well.
    $PSDefaultParameterValues = @{ Disabled = $true }
    if (Test-PSPreworkoutCommand -Name 'Get-CimInstance') {
        try {
            return & $CimQuery
        } catch {
            Write-Verbose 'CIM could not identify the Windows product type.'
        }
    }
    if (Test-PSPreworkoutCommand -Name 'Get-WmiObject') {
        try {
            return & $WmiQuery
        } catch {
            Write-Verbose 'WMI could not identify the Windows product type.'
        }
    }
}
