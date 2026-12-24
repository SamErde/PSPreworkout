function Get-ModuleSourceLocation {
    param([string]$Location)

    # PowerShellGet registers local paths while PSResourceGet records file URIs.
    if ($Location -like 'file:*') {
        $uri = $null
        if (-not [uri]::TryCreate($Location, [UriKind]::Absolute, [ref]$uri) -or -not $uri.IsFile) { return '' }
        if ($uri.Query -or $uri.Fragment) { return '' }
        $Location = $uri.LocalPath
    }
    if ([string]::Equals($Location, 'https://www.powershellgallery.com/api/v2/')) { return $Location.TrimEnd('/') }
    if ([IO.Path]::IsPathRooted($Location)) {
        if ($Location -eq [IO.Path]::GetPathRoot($Location)) { return $Location }
        return $Location.TrimEnd([IO.Path]::DirectorySeparatorChar, '/')
    }
    $Location
}

function Get-PowerShellGetInventory {
    param([hashtable]$Repositories)

    # Get-InstalledModule -AllVersions requires one literal name and rescans both roots per call.
    # Query the same PackageManagement provider once, including side-by-side prereleases.
    if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        $product = if ($PSVersionTable.PSEdition -eq 'Desktop') { 'WindowsPowerShell' } else { 'PowerShell' }
        $documents = [Environment]::GetFolderPath('MyDocuments')
        if (-not $documents) { $documents = Join-Path $HOME 'Documents' }
        $userRoot = Join-Path $documents "$product\Modules"
        $sharedRoot = Join-Path $env:ProgramFiles "$product\Modules"
        $comparison = [StringComparison]::OrdinalIgnoreCase
    } else {
        $userRoot = [System.Management.Automation.Platform]::SelectProductNameForDirectory('USER_MODULES')
        $sharedRoot = [System.Management.Automation.Platform]::SelectProductNameForDirectory('SHARED_MODULES')
        $comparison = [StringComparison]::Ordinal
    }

    $separator = [IO.Path]::DirectorySeparatorChar
    foreach ($package in (Get-Package -ProviderName PowerShellGet -Type Module -AllVersions -ErrorAction Stop)) {
        $metadata = $package.Metadata
        # PowerShellGet derives SourceName from current registrations. Match the saved location
        # independently, including records where the provider supplies no name.
        $source = Get-ModuleSourceLocation -Location $package.Source
        $repository = [string]$metadata['SourceName']
        if ($source -and -not $repository) {
            $names = @($Repositories.psbase.Keys | Where-Object { [string]::Equals($Repositories[$_], $source) })
            if ($names.Count -eq 1) { $repository = $names[0] }
        }
        $location = [string]$metadata['InstalledLocation']
        # Some 2.x providers drop installation metadata for local packages without a publish date.
        # Only infer a versioned location when a single provider record exists under the known roots.
        if (-not $location -and $package.Name -match '\A[A-Za-z0-9_-][A-Za-z0-9_.-]*\z' -and
            $package.Version -match '\A([0-9]+(?:\.[0-9]+){1,3})(?:[-+]|\z)') {
            $relative = Join-Path $package.Name $Matches[1]
            $locations = foreach ($root in $userRoot, $sharedRoot) {
                $directory = Join-Path $root $relative
                $record = Join-Path $directory 'PSGetModuleInfo.xml'
                if (-not (Test-Path -LiteralPath $record -PathType Leaf)) { continue }
                try {
                    $saved = Import-Clixml -LiteralPath $record -ErrorAction Stop
                    $savedSource = Get-ModuleSourceLocation -Location $saved.RepositorySourceLocation
                    if ($saved.Name -eq $package.Name -and [string]$saved.Version -eq $package.Version -and
                        $source -and [string]::Equals($savedSource, $source)) {
                        $directory
                    }
                } catch {
                    Write-Verbose "Cannot verify installation at '$directory'. $_"
                }
            }
            if (@($locations).Count -eq 1) { $location = [string]$locations }
        }
        $path = $location.TrimEnd($separator) + $separator
        $scope = if ($path.StartsWith("$userRoot$separator", $comparison)) {
            'CurrentUser'
        } elseif ($path.StartsWith("$sharedRoot$separator", $comparison)) {
            'AllUsers'
        } else {
            'Unknown'
        }

        [PSCustomObject]@{
            Name                     = $package.Name
            Version                  = $package.Version
            Repository               = $repository
            RepositorySourceLocation = $source
            Scope                    = $scope
            InstalledLocation        = $location
            Description              = $package.Summary
            Author                   = ($package.Entities | Where-Object Role -EQ author).Name -join ', '
            CompanyName              = ($package.Entities | Where-Object Role -EQ owner).Name -join ', '
            Copyright                = [string]$metadata['copyright']
            PublishedDate            = [string]$metadata['published'] -as [datetime]
            InstalledDate            = [string]$metadata['installeddate'] -as [datetime]
        }
    }
}

function Get-ScopedPSResource {
    [CmdletBinding()]
    param([string[]]$Name, [string]$Scope)

    # An empty scope is normal. Keep matches even when other names in the batch are missing.
    $resources = Get-InstalledPSResource -Name $Name -Scope $Scope -Verbose:$false -ErrorAction SilentlyContinue -ErrorVariable discoveryErrors
    foreach ($failure in $discoveryErrors) {
        $errorId = $failure.FullyQualifiedErrorId.Split(',')[0]
        if ($errorId -eq 'ErrorFilteringNamesForUnsupportedWildcards') {
            if ($Scope -eq 'CurrentUser') { Write-Error -ErrorRecord $failure }
        } elseif ($errorId -ne 'InstalledPackageNotFound') {
            throw $failure
        }
    }
    $resources | Where-Object Type -EQ Module
}

function Get-SelectedModule {
    [CmdletBinding()]
    param([string[]]$Name, [string]$Provider, [object[]]$Inventory)

    $selected = @{}
    $scopes = 'CurrentUser', 'AllUsers'
    if ($Provider -eq 'PowerShellGet') {
        $scopes += 'Unknown'
        $matchesByName = foreach ($item in $Inventory) {
            foreach ($pattern in $Name) {
                if ($item.Name -like $pattern) {
                    $item
                    break
                }
            }
        }
    }
    foreach ($scope in $scopes) {
        $candidates = if ($Provider -eq 'PowerShellGet') {
            $matchesByName | Where-Object Scope -EQ $scope
        } elseif ($Name -match '[*?\[]') {
            Get-ScopedPSResource -Name $Name -Scope $scope
        } else {
            foreach ($moduleName in $Name) {
                if (-not $selected.ContainsKey($moduleName)) {
                    Get-ScopedPSResource -Name $moduleName -Scope $scope
                }
            }
        }

        foreach ($group in ($candidates | Group-Object Name)) {
            if ($selected.ContainsKey($group.Name)) { continue }

            $best = $null
            foreach ($candidate in $group.Group) {
                $current = Get-ModuleVersionInfo -Resource $candidate
                if ($current -and (-not $best -or (Compare-ModuleVersion -Left $current -Right $best -ForInstalledSelection) -gt 0)) {
                    $best = $current
                }
            }
            # Even a malformed user installation reserves its name.
            $selected[$group.Name] = $best
            if ($best) {
                $best | Add-Member -NotePropertyName Scope -NotePropertyValue $scope
                Write-Verbose "Module '$($group.Name)': Using $scope version $($best.DisplayVersion)."
            }
        }
    }
    $selected.psbase.Values | Where-Object { $_ } | Sort-Object { $_.Resource.Name }
}
