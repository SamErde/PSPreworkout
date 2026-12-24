function Install-PowerShellISE {
    <#
    .SYNOPSIS
    Install the Windows PowerShell ISE

    .DESCRIPTION
    Run this command as an administrator on Windows. It installs the ISE capability on Windows clients
    or the ISE feature on Windows Server. If ISE is already installed, the command reports that and exits.

    The command uses the configured installation source. It does not change Windows Update policy or
    restart the Windows Update service. If the source lacks the required files, ask your administrator
    to make them available.

    .EXAMPLE
    Install-PowerShellISE -WhatIf

    Preview the installation without making changes.

    .EXAMPLE
    Install-PowerShellISE

    Install ISE if it is missing.
    #>

    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/Install-PowerShellISE')]
    param ()

    # Send non-identifying usage statistics to PostHog.
    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    if ((Get-PSPreworkoutPlatform) -ne 'Windows') {
        throw 'Install-PowerShellISE is only supported on Windows.'
    }

    if (-not (Test-WindowsAdministrator)) {
        Write-Error 'Run Install-PowerShellISE as an administrator.'
        return
    }

    $os = @(Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop)
    if ($os.Count -ne 1 -or $os[0].ProductType -notin 1, 2, 3) {
        throw 'Cannot determine the Windows product type.'
    }

    # ProductType 2 and 3 identify domain controllers and other servers.
    if ($os[0].ProductType -in 2, 3) {
        $featureName = 'PowerShell-ISE'
        $feature = @(Get-WindowsFeature -Name $featureName -ErrorAction Stop)
        if ($feature.Count -ne 1 -or $feature[0].Name -ne $featureName) {
            throw "Cannot identify the Windows Server feature $featureName."
        }
        $state = $feature[0].InstallState
        if ($state -eq 'Installed') {
            Write-Output 'The Windows PowerShell ISE is already installed on this Windows Server.'
            return
        }
        if ($state -notin 'Available', 'Removed') {
            throw "Cannot install $featureName in feature state '$state'."
        }

        if ($PSCmdlet.ShouldProcess('Windows Server', 'Install PowerShell ISE Windows feature')) {
            $result = Install-WindowsFeature -Name $featureName -ErrorAction Stop
            if (-not $result.Success) {
                throw "Failed to install $featureName. Exit code $($result.ExitCode)."
            }
            $result
        }
        return
    }

    $capabilityName = 'Microsoft.Windows.PowerShell.ISE~~~~0.0.1.0'
    $capability = @(Get-WindowsCapability -Name $capabilityName -Online -ErrorAction Stop)
    if ($capability.Count -ne 1 -or $capability[0].Name -ne $capabilityName) {
        throw "Cannot identify the Windows capability $capabilityName."
    }
    $state = $capability[0].State
    if ($state -eq 'Installed') {
        Write-Output 'The Windows PowerShell ISE is already installed.'
        return
    }
    if ($state -ne 'NotPresent') {
        throw "Cannot install $capabilityName in capability state '$state'."
    }

    if ($PSCmdlet.ShouldProcess('Windows client', 'Install PowerShell ISE Windows capability')) {
        Add-WindowsCapability -Name $capabilityName -Online -ErrorAction Stop
    }
}
