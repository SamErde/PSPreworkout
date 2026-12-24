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
        if ($pipeline.HadErrors) {
            throw $pipeline.Streams.Error[0]
        }
        $output
    } finally {
        $pipeline.Dispose()
    }
}
