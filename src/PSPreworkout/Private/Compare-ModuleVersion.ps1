function Get-ModuleVersionInfo {
    <#
    .SYNOPSIS
    Reads a package version while keeping the original resource for output.
    .PARAMETER Resource
    The installed or available package record.
    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    param(
        [Parameter(Mandatory)]
        $Resource
    )

    $VersionText, $Metadata = [string]$Resource.Version -split '\+', 2
    $Core, $InlineLabel = $VersionText -split '-', 2

    # Build metadata has no precedence. Only prerelease identifiers forbid leading zeroes.
    $Identifiers = '\A[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\z'
    $Version = $null
    if ($Core -cnotmatch '\A[0-9]+(?:\.[0-9]+){1,3}\z' -or -not [version]::TryParse($Core, [ref]$Version) -or
        ($null -ne $Metadata -and $Metadata -cnotmatch $Identifiers)) {
        Write-Warning "Error parsing version for module '$($Resource.Name)': '$($Resource.Version)'."
        return
    }

    # Validate both sources. A nonblank PSResourceGet label takes precedence over an inline label.
    $ResourceLabel = if (-not [string]::IsNullOrWhiteSpace($Resource.Prerelease)) { [string]$Resource.Prerelease }
    $Label = $null
    foreach ($Candidate in $InlineLabel, $ResourceLabel) {
        if ($null -eq $Candidate) { continue }
        if ($Candidate -cnotmatch $Identifiers -or $Candidate -match '(^|\.)0[0-9]+(\.|$)') {
            Write-Warning "Error parsing prerelease label '$Candidate' for module '$($Resource.Name)': '$($Resource.Version)'."
            return
        }
        $Label = $Candidate
    }

    $DisplayVersion = [string]$Resource.Version
    if ($Label) {
        $DisplayVersion = "$Core-$Label"
        if ($Metadata) { $DisplayVersion += "+$Metadata" }
    } elseif ($Resource.IsPrerelease) {
        $DisplayVersion += ' (prerelease)'
    }

    # System.Version represents an omitted build or revision as -1.
    [PSCustomObject]@{
        Resource       = $Resource
        NumericVersion = $Version
        Version        = [version]::new($Version.Major, $Version.Minor, [Math]::Max(0, $Version.Build), [Math]::Max(0, $Version.Revision))
        Label          = $Label
        IsPrerelease   = $Resource.IsPrerelease -or $Label
        DisplayVersion = $DisplayVersion
    }
}

function Compare-ModuleVersion {
    <#
    .SYNOPSIS
    Returns a negative, zero or positive value for an earlier, equivalent or later package.
    .PARAMETER Left
    The candidate returned by Get-ModuleVersionInfo.
    .PARAMETER Right
    The current version returned by Get-ModuleVersionInfo.
    .PARAMETER ForInstalledSelection
    Prefer an unlabeled prerelease over a possibly older labeled copy in the same scope.
    #>
    [CmdletBinding()]
    [OutputType([int])]
    param(
        [Parameter(Mandatory)]
        $Left,

        [Parameter(Mandatory)]
        $Right,

        [switch] $ForInstalledSelection
    )

    $Order = $Left.Version.CompareTo($Right.Version)
    if ($Order) { return $Order }
    if ($Left.IsPrerelease -ne $Right.IsPrerelease) {
        if ($Left.IsPrerelease) { return -1 }
        return 1
    }

    # A flag alone cannot establish that one prerelease is newer than another.
    if (-not $Left.Label -or -not $Right.Label) {
        if ($ForInstalledSelection) {
            return ([bool]$Right.Label).CompareTo([bool]$Left.Label)
        }
        return 0
    }

    # NuGet compares whole numeric identifiers numerically and other identifiers as text.
    $LeftParts = $Left.Label.Split('.')
    $RightParts = $Right.Label.Split('.')
    $LeftNumber = $RightNumber = 0
    for ($Index = 0; $Index -lt [Math]::Min($LeftParts.Length, $RightParts.Length); $Index++) {
        $LeftNumeric = [int]::TryParse($LeftParts[$Index], [ref]$LeftNumber)
        $RightNumeric = [int]::TryParse($RightParts[$Index], [ref]$RightNumber)
        if ($LeftNumeric -and $RightNumeric) {
            $Order = $LeftNumber.CompareTo($RightNumber)
        } elseif ($LeftNumeric) {
            return -1
        } elseif ($RightNumeric) {
            return 1
        } else {
            $Order = [StringComparer]::OrdinalIgnoreCase.Compare($LeftParts[$Index], $RightParts[$Index])
        }
        if ($Order) { return $Order }
    }

    return $LeftParts.Length.CompareTo($RightParts.Length)
}
