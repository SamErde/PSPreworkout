function Get-CommandHistory {
    <#
        .SYNOPSIS
        Get a filtered and de-duplicated list of commands from your history.

        .DESCRIPTION
        This function searches the current PowerShell session history from Get-History. By default, it includes
        completed entries and applies the default exclusions. It returns one entry per command line, ordered by
        history ID.

        .PARAMETER All
        Include entries of any execution status and bypass the default exclusions, -Exclude, and -Filter.
        Results are still deduplicated by command line and ordered by history ID.

        .PARAMETER Exclude
        One or more regular expression patterns to exclude. The default alternatives match Get-History,
        Invoke-CommandHistory, Get-CommandHistory, and clear anywhere in the command line. The supplied patterns
        are joined to the default alternatives with | and matched case-insensitively against the full command line.

        .PARAMETER Filter
        One or more regular expression patterns to include. Whitespace-only patterns are ignored, and the remaining
        patterns are joined with |. The combined expression is trimmed and matched case-insensitively against the
        full command line. The other filters also apply.

        .EXAMPLE
        Get-CommandHistory -Filter 'Disk'

        Find completed commands containing 'Disk' that pass the default exclusions.

        .EXAMPLE
        Get-CommandHistory -Exclude 'Get-Service', 'Get-Process'

        Omit completed commands containing 'Get-Service' or 'Get-Process' in addition to the default exclusions.

        .EXAMPLE
        Get-CommandHistory -All

        List the unique command lines in the current session history, including entries of any execution status.

        .NOTES
        Author: Sam Erde
        Version: 2.0.0
        Modified: 2025-09-08
    #>

    [CmdletBinding(DefaultParameterSetName = 'BasicFilter')]
    [Alias('gch')]
    [OutputType([Microsoft.PowerShell.Commands.HistoryInfo[]])]
    param (
        # Bypass history filters.
        [Parameter(ParameterSetName = 'NoFilter')]
        [switch] $All,

        # Additional regex patterns to exclude from the history results.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string[]] $Exclude,

        # Regex patterns to search for in the command history.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string[]] $Filter
    )

    begin {
        # Send non-identifying usage statistics to PostHog.
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

        if (-not $All.IsPresent) {
            $IgnorePattern = 'Get-History|Invoke-CommandHistory|Get-CommandHistory|clear'
            if ($Exclude) {
                $IgnorePattern += "|$($Exclude -join '|')"
            }

            $MatchPattern = ($Filter | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }) -join '|'
            $MatchPattern = $MatchPattern.Trim()
        }
    }

    process {
        Get-History | Where-Object {
            $All.IsPresent -or (
                $_.ExecutionStatus -eq 'Completed' -and
                $_.CommandLine -notmatch $IgnorePattern -and
                (-not $MatchPattern -or $_.CommandLine -match $MatchPattern)
            )
        } | Sort-Object -Property CommandLine -Unique | Sort-Object -Property Id
    }

} # end function Get-CommandHistory
