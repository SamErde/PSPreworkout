function Invoke-UnattendedPowerShell {
    <#
    .SYNOPSIS
    Run a PowerShell update command without a host that can prompt for credentials or licenses.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [hashtable]$Parameters = @{}
    )

    # A fresh runspace resolves names again and can find a same-named executable on PATH.
    if ($Name -in 'Get-InstalledModule', 'Update-Module', 'Update-Script') {
        $Name = "PowerShellGet\$Name"
    }
    $pipeline = [powershell]::Create()
    try {
        $null = $pipeline.AddCommand($Name).AddParameters($Parameters)
        try {
            $output = $pipeline.Invoke()
        } catch [System.Management.Automation.MethodInvocationException] {
            throw $_.Exception.InnerException
        } finally {
            foreach ($warning in $pipeline.Streams.Warning) {
                Write-Warning $warning.Message
            }
        }
        # HadErrors also includes lookup failures that a provider explicitly suppressed.
        if ($pipeline.Streams.Error.Count) {
            throw $pipeline.Streams.Error[0]
        }
        $output
    } finally {
        $pipeline.Dispose()
    }
}
