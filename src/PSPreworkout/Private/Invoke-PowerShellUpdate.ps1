function Invoke-PowerShellUpdate {
    <#
    .SYNOPSIS
    Apply a PowerShell update, preserving per-module consent and reporting partial failures.
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [psobject]$Result,

        [switch]$NonInteractive
    )

    $parameters = @{ Confirm = $false; ErrorAction = 'Stop' }
    if ($Result.Target -ne 'Modules') {
        $command = if ($Result.Target -eq 'Scripts') { 'Update-Script' } else { 'Update-Help' }
        if ($command -eq 'Update-Help' -and (Get-Culture).LCID -eq 127) {
            $parameters.UICulture = 'en-US'
        }
        if ($NonInteractive) {
            $null = Invoke-UnattendedPowerShell -Name $command -Parameters $parameters
        } else {
            $null = & $command @parameters
        }
        $Result.Status = 'Completed'
        $Result.Message = "$command completed."
        return
    }

    if ($NonInteractive) {
        $modules = @(Invoke-UnattendedPowerShell -Name 'Get-InstalledModule' -Parameters @{ ErrorAction = 'Stop' })
    } else {
        $modules = @(Get-InstalledModule -ErrorAction Stop)
    }
    $completed = 0
    $failed = 0
    $index = 0
    try {
        foreach ($module in $modules) {
            $index++
            if (-not $NonInteractive) {
                Write-Progress -Id 1 -ParentId 0 -Activity 'Updating PowerShell Modules' -CurrentOperation $module.Name -PercentComplete (100 * $index / $modules.Count)
            }
            $metadata = $module.PSObject.Properties['AdditionalMetadata']
            $prerelease = $false
            if ($metadata -and $metadata.Value -is [System.Collections.IDictionary]) {
                $prerelease = [string]$metadata.Value['IsPrerelease'] -eq 'true'
            } elseif ($metadata -and $null -ne $metadata.Value) {
                $property = $metadata.Value.PSObject.Properties['IsPrerelease']
                $prerelease = $property -and [string]$property.Value -eq 'true'
            }
            if ($prerelease -or $module.Version -match '-|alpha|beta|prerelease|preview') {
                Write-Verbose "Skipping prerelease module $($module.Name)."
                continue
            }
            if (-not $PSCmdlet.ShouldProcess($module.Name, 'Update PowerShell module')) { continue }
            try {
                if ($NonInteractive) {
                    $parameters.Name = $module.Name
                    $null = Invoke-UnattendedPowerShell -Name 'Update-Module' -Parameters $parameters
                } else {
                    $null = Update-Module -Name $module.Name @parameters
                }
                $completed++
            } catch {
                if ($NonInteractive -or $ErrorActionPreference -eq 'Stop') { throw }
                Write-Warning "Unable to update module '$($module.Name)'. $($_.Exception.Message)"
                $failed++
            }
        }
    } finally {
        if (-not $NonInteractive) { Write-Progress -Id 1 -Activity 'Updating PowerShell Modules' -Completed }
    }
    if ($failed) {
        $Result.Status = 'Failed'
    } elseif ($completed) {
        $Result.Status = 'Completed'
    }
    $skipped = $modules.Count - $completed - $failed
    $Result.Message = "Modules completed $completed, skipped $skipped, failed $failed."
}
