function Show-LoadedAssembly {
    <#
    .SYNOPSIS
    Show loaded PowerShell assemblies that have a file location.

    .DESCRIPTION
    Returns one summary for each assembly from Get-LoadedAssembly, in the same order.
    Each summary includes the assembly name, version, location, global assembly cache
    status and trust status.

    .PARAMETER GridView
    Also display the summaries in a grid. PowerShell 7 prefers Out-ConsoleGridView
    and falls back to Out-GridView on Windows. Windows PowerShell 5.1 uses Out-GridView.
    If the grid is unavailable or fails, the command warns and still returns the summaries.
    Selecting rows in the grid does not filter the pipeline output.

    .EXAMPLE
    Show-LoadedAssembly

    Returns one summary per loaded assembly that has a file location.

    .EXAMPLE
    Show-LoadedAssembly -GridView

    Displays the summaries in a grid when available and returns every summary once.

    .OUTPUTS
    System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Show-LoadedAssembly')]
    [Alias('Show-LoadedAssemblies')]
    [OutputType([System.Management.Automation.PSCustomObject])]
    param (
        [Parameter()]
        [switch]
        $GridView
    )

    # Send non-identifying usage statistics to PostHog.
    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    $rows = foreach ($assembly in Get-LoadedAssembly) {
        $identity = $assembly.GetName()
        [PSCustomObject]@{
            Name                = $identity.Name
            Version             = $identity.Version
            Location            = $assembly.Location
            GlobalAssemblyCache = $assembly.GlobalAssemblyCache
            IsFullyTrusted      = $assembly.IsFullyTrusted
        }
    }

    if ($GridView -and $rows) {
        $viewerNames = @(
            if ($PSVersionTable.PSEdition -eq 'Core') { 'Out-ConsoleGridView' }
            if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) { 'Out-GridView' }
        )

        $gridWarning = $null
        try {
            foreach ($name in $viewerNames) {
                $viewer = Get-Command -Name $name -CommandType Cmdlet, Function -TotalCount 1 -ErrorAction Ignore
                if ($viewer) { break }
            }

            if ($viewer) {
                $null = $rows | & $viewer -ErrorAction Stop
            } else {
                $gridWarning = "No grid viewer is available. Looked for $($viewerNames -join ' and ')."
            }
        } catch {
            $gridWarning = "Could not display the assembly grid. $($_.Exception.Message)"
        }

        if ($gridWarning) {
            Write-Warning $gridWarning
        }
    }

    $rows
}
