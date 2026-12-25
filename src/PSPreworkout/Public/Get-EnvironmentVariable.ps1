function Get-EnvironmentVariable {
    <#
    .SYNOPSIS
    Gets environment variables by name, pattern or target.

    .DESCRIPTION
    Returns one record per matching environment variable in each selected target.
    With no arguments, returns all variables from all available targets.

    .PARAMETER Name
    The literal variable name. Matching is case-sensitive on Linux and macOS and
    case-insensitive on Windows. A different spelling on Linux or macOS returns no match.

    .PARAMETER Pattern
    A regular expression for variable names. Matching is case-insensitive by default.
    An invalid pattern stops the command even when a target has no variables.

    .PARAMETER Target
    Each selected target is read once. Process is available on every platform.
    User and Machine read persistent settings on Windows and return no records elsewhere.

    .PARAMETER All
    Explicitly requests the default listing. Name, Pattern and Target filters still apply.

    .EXAMPLE
    Get-EnvironmentVariable -Name 'PATH' -Target Process

    Get PATH from the current process, including its process ID and name.

    .EXAMPLE
    Get-EnvironmentVariable -Target User, Machine

    List persistent user and machine variables on Windows.

    .EXAMPLE
    Get-EnvironmentVariable -Pattern '^u'

    Find names beginning with U or u across all available targets.

    .EXAMPLE
    Get-EnvironmentVariable -Pattern ('\A' + [regex]::Escape('Path') + '\z')

    Match every spelling of Path, including PATH, on any platform. Use this form for
    case-insensitive literal searches when migrating from earlier versions on Linux or macOS.

    .OUTPUTS
    PSPreworkout.EnvironmentVariable

    .NOTES
    Targets are independent. The same name can have different values in different targets.
    Only Process records include a PID and ProcessName. Values can contain sensitive data.

    See about_Environment_Variables for more information.
    #>
    [Alias('gev')]
    [CmdletBinding(DefaultParameterSetName = 'LookupByName', HelpUri = 'https://day3bits.com/PSPreworkout/Get-EnvironmentVariable')]
    [OutputType('PSPreworkout.EnvironmentVariable')]
    param (
        [Parameter(Position = 0, ParameterSetName = 'LookupByName')]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter(Position = 0, ParameterSetName = 'LookupByRegexPattern')]
        [ValidateNotNullOrEmpty()]
        [string]$Pattern,

        [Parameter()]
        [ValidateScript({ [Enum]::IsDefined([EnvironmentVariableTarget], $_) })]
        [System.EnvironmentVariableTarget[]]
        $Target = [System.EnvironmentVariableTarget].GetEnumValues(),

        [Parameter()]
        [switch]
        $All
    )

    begin {
        $comparison = [StringComparison]::Ordinal
        if ([Environment]::OSVersion.Platform -eq 'Win32NT') {
            $comparison = [StringComparison]::OrdinalIgnoreCase
        }

        $matcher = $null
        if ($PSBoundParameters.ContainsKey('Pattern')) {
            try {
                $matcher = [regex]::new($Pattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
            } catch {
                $PSCmdlet.ThrowTerminatingError($_)
            }
        }

        Write-Verbose "Parameters: Name=$Name Pattern=$Pattern Target=$Target All=$All"
        $processName = $null
    }

    process {
        foreach ($thisTarget in ($Target | Select-Object -Unique)) {
            $isProcess = $thisTarget -eq 'Process'
            foreach ($entry in [Environment]::GetEnvironmentVariables($thisTarget).GetEnumerator()) {
                if ($Name -and -not $Name.Equals($entry.Key, $comparison)) {
                    continue
                }
                if ($matcher -and -not $matcher.IsMatch($entry.Key)) {
                    continue
                }

                if ($isProcess -and $null -eq $processName) {
                    $processName = (Get-Process -Id $PID).ProcessName
                }
                [pscustomobject]@{
                    PSTypeName  = 'PSPreworkout.EnvironmentVariable'
                    Name        = $entry.Key
                    Value       = $entry.Value
                    Target      = $thisTarget
                    PID         = if ($isProcess) { $PID } else { $null }
                    ProcessName = if ($isProcess) { $processName } else { $null }
                }
            }
        }
    }
}
