function Invoke-LinuxPackageUpdate {
    <#
    .SYNOPSIS
    Run an approved Linux update without requesting a sudo password in unattended mode.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('apt', 'dnf')]
        [string]$Name,

        [switch]$AcceptPrompts,
        [switch]$NonInteractive
    )

    $command = $Name
    $prefix = @()
    if (-not (Test-IsElevated -Detailed:$false)) {
        $command = 'sudo'
        if ($NonInteractive) {
            $prefix += '-n'
            if ($Name -eq 'apt') { $prefix += 'DEBIAN_FRONTEND=noninteractive' }
        }
        $prefix += $Name
    }
    if ($Name -eq 'apt') {
        Invoke-UpdateNativeCommand -Name $command -ArgumentList ($prefix + 'update') -FailureMessage 'apt package index update' -NonInteractive:$NonInteractive
        $arguments = $prefix + 'upgrade'
        $failure = 'apt package upgrade'
    } else {
        $arguments = $prefix + 'update'
        $failure = 'dnf package update'
    }
    if ($AcceptPrompts) { $arguments += '-y' }
    Invoke-UpdateNativeCommand -Name $command -ArgumentList $arguments -FailureMessage $failure -NonInteractive:$NonInteractive
}
