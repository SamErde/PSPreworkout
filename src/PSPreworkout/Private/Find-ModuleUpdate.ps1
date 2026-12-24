function Get-ModuleUpdateRepository {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([string]$Provider, [string]$Name)

    $query = @{ ErrorAction = 'Stop' }
    if ($Name) { $query.Name = $Name }
    $repositories = @{}
    if ($Provider -eq 'PSResourceGet') {
        foreach ($repo in (Get-PSResourceRepository @query)) {
            if ($repo.IsAllowedByPolicy -ne $false) {
                $repositories[$repo.Name] = Get-ModuleSourceLocation -Location $repo.Uri
            }
        }
    } else {
        foreach ($repo in (Get-PSRepository @query)) {
            $repositories[$repo.Name] = Get-ModuleSourceLocation -Location $repo.SourceLocation
        }
    }
    $repositories
}

function Get-GalleryModuleVersion {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([object[]]$Modules)

    # At most 20 results per request (stable and absolute latest for ten exact IDs).
    $versions = @{}
    for ($offset = 0; $offset -lt $Modules.Count; $offset += 10) {
        $last = [Math]::Min($offset + 9, $Modules.Count - 1)
        $batch = @{}
        $ids = foreach ($item in $Modules[$offset..$last]) {
            $batch[$item.Resource.Name] = $item
            "Id eq '$($item.Resource.Name)'"
        }
        $filter = "(IsLatestVersion or IsAbsoluteLatestVersion) and ($($ids -join ' or '))"
        $uri = 'https://www.powershellgallery.com/api/v2/Packages?$filter=' + [Uri]::EscapeDataString($filter)
        try {
            $response = Invoke-WebRequest -Uri $uri -UseBasicParsing -TimeoutSec 15 -MaximumRedirection 0 -ErrorAction Stop
            [xml]$feed = $response.Content
            foreach ($entry in $feed.feed.entry) {
                $fields = $entry.properties
                $id = [string]$fields.Id
                if (-not $batch.ContainsKey($id) -or $fields.Tags -notmatch '(?:^|\s)PSModule(?:\s|$)') { continue }

                # Typed OData booleans are XML elements, even when their text says "false".
                $flag = if ($batch[$id].IsPrerelease) { 'IsAbsoluteLatestVersion' } else { 'IsLatestVersion' }
                if ($fields.SelectSingleNode("*[local-name()='$flag']").InnerText -ne 'true') { continue }
                $resource = [PSCustomObject]@{ Name = $id; Version = [string]$fields.Version }
                $candidate = Get-ModuleVersionInfo -Resource $resource
                if (-not $candidate -or ($candidate.IsPrerelease -and -not $batch[$id].IsPrerelease)) { continue }
                if (-not $versions[$id] -or (Compare-ModuleVersion -Left $candidate -Right $versions[$id]) -gt 0) {
                    $versions[$id] = $candidate
                }
            }
        } catch {
            Write-Verbose "Gallery batch failed. Retrying missing modules with the package manager. $_"
        }
    }
    $versions
}

function Find-ModuleUpdate {
    [CmdletBinding()]
    param([object[]]$Modules, [string]$Provider, [hashtable]$Repositories)

    $hasNuGet = $null
    $eligible = foreach ($installed in $Modules) {
        $module = $installed.Resource
        $source = [string]$module.Repository
        $registration = $Repositories[$source]
        $recorded = Get-ModuleSourceLocation -Location $module.RepositorySourceLocation
        if (-not $source -or -not $registration -or $source -eq 'Unknown' -or
            [WildcardPattern]::ContainsWildcardCharacters($source) -or
            [WildcardPattern]::ContainsWildcardCharacters($module.Name) -or
            -not [string]::Equals($recorded, $registration)) {
            Write-Warning "Skipping '$($module.Name)'. Its original repository '$source' could not be verified."
            continue
        }
        $installed
    }

    $gallery = @($eligible | Where-Object {
            $_.Resource.Repository -eq 'PSGallery' -and
            [string]::Equals($Repositories['PSGallery'], 'https://www.powershellgallery.com/api/v2') -and
            $_.Resource.Name -match '\A[A-Za-z0-9_.-]{1,100}\z'
        })
    $versions = Get-GalleryModuleVersion -Modules $gallery
    foreach ($installed in $eligible) {
        $module = $installed.Resource
        $online = $versions[$module.Name]
        if (-not $online) {
            $query = @{ Name = $module.Name; Repository = $module.Repository; ErrorAction = 'Stop' }
            try {
                # A previous pipeline record or a failed batch may have outlived a registration.
                $live = Get-ModuleUpdateRepository -Provider $Provider -Name $module.Repository
                if (-not [string]::Equals($live[$module.Repository], $Repositories[$module.Repository])) {
                    throw 'The repository registration changed during the check.'
                }
                $results = if ($Provider -eq 'PSResourceGet') {
                    Find-PSResource @query -Type Module -Prerelease:$installed.IsPrerelease
                } else {
                    if ($null -eq $hasNuGet) {
                        $hasNuGet = [bool](Get-PackageProvider -Name NuGet -ListAvailable -ErrorAction SilentlyContinue |
                                Where-Object { $_.Version -ge [version]'2.8.5.201' })
                    }
                    if (-not $hasNuGet) { throw 'Find-Module requires the NuGet provider 2.8.5.201 or later.' }
                    if ($installed.IsPrerelease) { $query.AllowPrerelease = $true }
                    # PowerShellGet 2.x restores TLS settings in its end block, skipped on a terminating error.
                    $protocol = [Net.ServicePointManager]::SecurityProtocol
                    try {
                        Find-Module @query
                    } finally {
                        if ([Net.ServicePointManager]::SecurityProtocol -ne $protocol) {
                            [Net.ServicePointManager]::SecurityProtocol = $protocol
                        }
                    }
                }
            } catch {
                Write-Warning "Cannot check '$($module.Name)' in '$($module.Repository)'. $_"
                continue
            }
            foreach ($result in $results) {
                if ($result.Name -ne $module.Name -or ($result.Repository -and $result.Repository -ne $module.Repository)) { continue }
                if ($result.RepositorySourceLocation -and
                    -not [string]::Equals((Get-ModuleSourceLocation -Location $result.RepositorySourceLocation), $Repositories[$module.Repository])) {
                    Write-Warning "Ignoring '$($module.Name)' from an unexpected repository location."
                    continue
                }
                $candidate = Get-ModuleVersionInfo -Resource $result
                if (-not $candidate -or ($candidate.IsPrerelease -and -not $installed.IsPrerelease)) { continue }
                if (-not $online -or (Compare-ModuleVersion -Left $candidate -Right $online) -gt 0) {
                    $online = $candidate
                }
            }
            if (-not $results) {
                Write-Warning "No version of '$($module.Name)' found in '$($module.Repository)'."
            }
        }
        if ($online -and (Compare-ModuleVersion -Left $online -Right $installed) -gt 0) {
            [PSCustomObject]@{
                PSTypeName            = 'PSPreworkout.ModuleInfo'
                Name                  = $module.Name
                Provider              = $Provider
                Scope                 = $installed.Scope
                InstalledLocation     = $module.InstalledLocation
                Repository            = $module.Repository
                Version               = if ($Provider -eq 'PowerShellGet') { $installed.NumericVersion } else { $module.Version }
                OnlineVersion         = if ($Provider -eq 'PowerShellGet' -or $versions[$module.Name]) {
                    $online.NumericVersion
                } else {
                    $online.Resource.Version
                }
                FullVersion           = $installed.DisplayVersion
                OnlineFullVersion     = $online.DisplayVersion
                IsInstalledPrerelease = $installed.IsPrerelease
                IsOnlinePrerelease    = $online.IsPrerelease
                UpdateAvailable       = $true
                Description           = $module.Description
                Author                = $module.Author
                CompanyName           = $module.CompanyName
                Copyright             = $module.Copyright
                PublishedDate         = $module.PublishedDate
                InstalledDate         = $module.InstalledDate
            }
        }
    }
}
