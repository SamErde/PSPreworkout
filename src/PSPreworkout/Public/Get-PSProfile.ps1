function Get-PSProfile {
    <#
    .SYNOPSIS
    List PowerShell profile scripts across hosts and editions.

    .DESCRIPTION
    Get-PSProfile finds profile scripts for the current user and all users on this computer.
    It checks the running installation, standard installation folders and Windows registration
    records without starting another shell or running a profile. Portable installations in
    other locations may be missed.

    Each result describes one profile path. Use File to inspect file size or timestamps.
    A shared path appears once, even when multiple installations use it. Distinct paths
    that link to the same script each have their own result.

    When you start PowerShell in Windows Terminal, it uses the same console profiles as
    in other terminals. The all-hosts script is profile.ps1 and the console-specific
    script is Microsoft.PowerShell_profile.ps1. Windows Terminal launch settings do
    not add a separate PowerShell profile.

    InstallationPath identifies the PowerShell installation for an all-users script.
    For a shared current-user script this property is empty. IsSymbolicLink and LinkTarget
    describe the script itself. DirectoryLinkType and DirectoryLinkTarget describe a
    junction or symbolic link at its immediate parent directory.

    A broken symbolic link appears by default with IsBrokenLink set to $true and Exists
    set to $false. An inaccessible path or a directory in place of a script produces an
    error. Use -ErrorAction Stop to stop at the first error.

    .PARAMETER All
    Include all standard profile locations for detected editions, even when a profile
    script has not been created. PowerShell profiles are optional.

    .PARAMETER CurrentHost
    Limit results to the four paths in the current session's $PROFILE, in load order.
    These include all-hosts profiles. IsCurrentHost indicates applicability even in a
    session started with -NoProfile.

    .PARAMETER Scope
    Select CurrentUser, AllUsers or both. Values within a filter are alternatives.
    Results must match every filter you supply.

    .PARAMETER Edition
    Select Core (PowerShell 7), Desktop (Windows PowerShell) or both.

    .PARAMETER HostName
    Select one or more of AllHosts, Console, VSCode and ISE. Specify AllHosts explicitly
    to include shared profiles. VSCode refers to the PowerShell extension host.
    ISE applies only to Windows PowerShell.

    .EXAMPLE
    Get-PSProfile

    List existing profiles and broken profile links across hosts and editions.

    .EXAMPLE
    Get-PSProfile -CurrentHost -All

    Show all four profile locations for this session, including optional paths without files.

    .EXAMPLE
    Get-PSProfile -Scope CurrentUser -HostName Console, VSCode -Edition Core

    Find the current user's PowerShell 7 console and VS Code host scripts.

    .EXAMPLE
    Get-PSProfile | Where-Object IsBrokenLink | Select-Object Path, LinkTarget

    Find profile links whose targets no longer exist.

    .EXAMPLE
    Get-PSProfile | Where-Object Exists | Select-Object -ExpandProperty File | Sort-Object LastWriteTime -Descending

    Show the most recently edited profile files first.

    .OUTPUTS
    PSPreworkout.PSProfile

    .NOTES
    Get-PSProfiles is an alias for Get-PSProfile.

    Try the Personas extension for VS Code to view and edit PowerShell profiles across
    hosts and editions in the PowerShell Profiles view.

    .LINK
    https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_profiles

    .LINK
    https://marketplace.visualstudio.com/items?itemName=SamErde.personas
    #>
    [CmdletBinding(DefaultParameterSetName = 'Discover', HelpUri = 'https://day3bits.com/PSPreworkout/Get-PSProfile')]
    [Alias('Get-PSProfiles')]
    [OutputType('PSPreworkout.PSProfile')]
    param (
        [Parameter()]
        [switch]$All,

        [Parameter(ParameterSetName = 'Current', Mandatory)]
        [switch]$CurrentHost,

        [Parameter()]
        [ValidateSet('CurrentUser', 'AllUsers')]
        [string[]]$Scope,

        [Parameter(ParameterSetName = 'Discover')]
        [ValidateSet('Core', 'Desktop')]
        [string[]]$Edition,

        [Parameter(ParameterSetName = 'Discover')]
        [ValidateSet('AllHosts', 'Console', 'VSCode', 'ISE')]
        [string[]]$HostName
    )

    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    $locations = Get-PSProfileLocation -Edition $Edition -CurrentHost:$CurrentHost
    if (-not $CurrentHost) {
        $locations = $locations | Sort-Object PSEdition, Scope, InstallationPath, Name, HostName
    }

    foreach ($location in $locations) {
        if (($Scope -and $location.Scope -notin $Scope) -or ($HostName -and $location.HostName -notin $HostName)) {
            continue
        }

        $path = $location.Path
        try {
            $file = Get-PSProfileItem -LiteralPath $path -ErrorAction Stop
            if ($null -eq $file -and -not ($All -and $location.Installed)) {
                continue
            }
            if ($null -ne $file -and $file -isnot [IO.FileInfo]) {
                throw [IO.IOException]::new("The $($location.Name) profile path '$path' does not point to a file.")
            }

            $isLink = $file.LinkType -eq 'SymbolicLink'
            $broken = $isLink -and -not (Test-PSProfileLink -File $file -ErrorAction Stop)
            $parent = Get-PSProfileItem -LiteralPath ([IO.Path]::GetDirectoryName($path)) -ErrorAction Stop
            $linkedDirectory = $parent.LinkType -in 'Junction', 'SymbolicLink'
        } catch {
            $PSCmdlet.WriteError($_)
            continue
        }

        [PSCustomObject]@{
            PSTypeName          = 'PSPreworkout.PSProfile'
            Name                = $location.Name
            PSEdition           = $location.PSEdition
            HostName            = $location.HostName
            Scope               = $location.Scope
            Path                = $path
            InstallationPath    = $location.InstallationPath
            Exists              = $null -ne $file -and -not $broken
            IsCurrentHost       = $location.IsCurrentHost
            IsSymbolicLink      = $isLink
            IsBrokenLink        = $broken
            LinkTarget          = if ($isLink) { [string]$file.Target } else { $null }
            DirectoryLinkType   = if ($linkedDirectory) { $parent.LinkType } else { $null }
            DirectoryLinkTarget = if ($linkedDirectory) { [string]$parent.Target } else { $null }
            File                = $file
        }
    }
}
