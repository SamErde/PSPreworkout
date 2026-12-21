function Get-ModulesWithUpdate {
    <#
    .SYNOPSIS
    Get a list of installed PowerShell modules that have updates available in their source repository.

    .DESCRIPTION
    This function retrieves a list of installed PowerShell modules and checks for updates available in their source
    repository (e.g.: PowerShell Gallery or MAR).

    If a pre-release version is installed, it checks the repository for a newer pre-release version or an equivalent
    (or higher) stable version. Otherwise, it only checks for stable updates.

    .PARAMETER Name
    The module name or list of module names to check for updates. Wildcards and arrays are allowed.
    All modules ('*') are checked by default.

    .PARAMETER PassThru
    Display console output while returning module objects to the pipeline. When specified, the function
    will show available updates in the console and also return module objects for further processing.

    .EXAMPLE
    Get-ModulesWithUpdate
    This command retrieves all installed PowerShell modules and checks for updates in their source repository.

    .EXAMPLE
    Get-ModulesWithUpdate -PassThru
    This command checks all installed modules for updates. It returns PSModuleInfo objects to the pipeline and displays
    console output about available updates.

    .EXAMPLE
    Get-ModulesWithUpdate -Name 'Pester', 'PSScriptAnalyzer' -PassThru | Update-PSResource
    This command checks specific modules for updates, displays console output about available updates, and pipes the
    results to Update-PSResource.

    .NOTES
    This function uses Microsoft.PowerShell.PSResourceGet cmdlets for improved performance and functionality over the
    PowerShellGet module's cmdlets. The required module will be automatically installed if not present.

    Scope Priority: The function prioritizes CurrentUser scope modules over AllUsers scope modules, which matches
    PowerShell's own behavior for importing or updating modules. When a module is installed in both scopes, it checks
    for updates against the CurrentUser version since that's what PowerShell would load by default. Use -Verbose to see
    which version and scope is being used for each module.

    To Do:
    - Batch and "paginate" online checks to speed up. Find-PSResource can return multiple results in one request.
    - Add parameter for specifying specific repositories to check.

    #>
    [CmdletBinding()]
    [OutputType([PSCustomObject])]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Making it pretty.')]
    param(
        # List of modules to check for updates. This parameter accepts wildcards and checks all modules by default.
        [Parameter(
            Position = 0,
            ValueFromPipeline,
            ValueFromPipelineByPropertyName,
            HelpMessage = 'Enter a module name or an array of names. Wildcards are allowed.'
        )]
        [ValidateNotNullOrEmpty()]
        [SupportsWildcards()]
        [System.Collections.Generic.List[string]] $Name = @('*'),

        # Display console output while returning module objects to the pipeline.
        [Parameter()]
        [switch] $PassThru
    )

    begin {
        # Send non-identifying usage statistics to PostHog.
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

        # Check for required modules and attempt to install if missing.
        try {
            if (-not (Get-Command -Name 'Get-InstalledPSResource' -ErrorAction SilentlyContinue)) {
                Write-Information "The required module 'Microsoft.PowerShell.PSResourceGet' was not found. Attempting to install..." -InformationAction Continue
                try {
                    Install-Module -Name 'Microsoft.PowerShell.PSResourceGet' -Scope CurrentUser -AllowClobber -Force -Verbose:$false
                    Write-Information "Successfully installed 'Microsoft.PowerShell.PSResourceGet'." -InformationAction Continue
                    Import-Module -Name 'Microsoft.PowerShell.PSResourceGet' -Force -Verbose:$false
                } catch {
                    throw "Failed to install and import the required 'Microsoft.PowerShell.PSResourceGet' module. Please install it manually using: Install-Module -Name 'Microsoft.PowerShell.PSResourceGet'"
                }
            } else {
                # Import the module if it's not already imported.
                if (-not (Get-Module -Name 'Microsoft.PowerShell.PSResourceGet')) {
                    Import-Module -Name 'Microsoft.PowerShell.PSResourceGet' -Force -Verbose:$false
                }
            }
        } catch {
            throw "Error checking for required module 'Microsoft.PowerShell.PSResourceGet': $_"
        }

        function Get-ScopedModule {
            param ([string[]] $ModuleName, [string] $Scope)

            # An empty scope is normal. Keep matches even when other names in the batch are missing.
            $Installed = Get-InstalledPSResource -Name $ModuleName -Scope $Scope -Verbose:$false -ErrorAction SilentlyContinue -ErrorVariable DiscoveryErrors
            foreach ($DiscoveryError in $DiscoveryErrors) {
                $ErrorId = $DiscoveryError.FullyQualifiedErrorId.Split(',')[0]
                if ($ErrorId -eq 'ErrorFilteringNamesForUnsupportedWildcards') {
                    # Both scopes receive the same patterns. Report each invalid pattern only once.
                    if ($HasWildcards -and $Scope -eq 'CurrentUser') {
                        Write-Error -ErrorRecord $DiscoveryError
                    }
                } elseif ($ErrorId -ne 'InstalledPackageNotFound') {
                    throw $DiscoveryError
                }
            }

            $Installed | Where-Object { $_.Type -eq 'Module' }
        }
    } # end begin block

    process {
        # Collect updates only for the current input record.
        [System.Collections.Generic.List[PSCustomObject]] $ModulesWithUpdates = @()

        #region Get installed modules
        $HasWildcards = $Name | Where-Object { $_ -match '[*?]' }
        if ($HasWildcards) {
            Write-Host "Searching for installed modules matching patterns: $($Name -join ', ')" -ForegroundColor Cyan
        } else {
            Write-Host "Searching for specific installed modules: $($Name -join ', ')" -ForegroundColor Cyan
        }

        # Scope takes precedence over version. Once a name is selected, a later scope cannot replace it.
        $Selected = @{}
        foreach ($Scope in 'CurrentUser', 'AllUsers') {
            $Candidates = if ($HasWildcards) {
                Get-ScopedModule -ModuleName $Name -Scope $Scope
            } else {
                foreach ($ModuleName in $Name) {
                    if (-not $Selected.ContainsKey($ModuleName)) {
                        Get-ScopedModule -ModuleName $ModuleName -Scope $Scope
                    }
                }
            }

            foreach ($Group in ($Candidates | Group-Object Name)) {
                if ($Selected.ContainsKey($Group.Name)) { continue }

                $Best = $null
                foreach ($Candidate in $Group.Group) {
                    $Current = Get-ModuleVersionInfo -Resource $Candidate
                    if ($Current -and (-not $Best -or (Compare-ModuleVersion -Left $Current -Right $Best -ForInstalledSelection) -gt 0)) {
                        $Best = $Current
                    }
                }

                # Reserve the name even when every version in this scope was malformed.
                $Selected[$Group.Name] = $Best
                if ($Best) {
                    Write-Verbose "Module '$($Group.Name)': Using $Scope version $($Best.DisplayVersion)."
                }
            }
        }
        $Modules = @($Selected.psbase.Values | Where-Object { $_ } | Sort-Object { $_.Resource.Name })

        # Stop if no modules were found.
        if (-not $Modules -or $Modules.Count -eq 0) {
            Write-Warning 'No matching modules were found.'
            return
        } else {
            Write-Host "Found $($Modules.Count) installed modules." -ForegroundColor Cyan
        }
        #endregion Get installed modules

        #region Check for updates
        Write-Host 'Checking the source repository for newer versions of the modules...' -ForegroundColor Cyan
        foreach ($Installed in $Modules) {

            #region Get module information
            $Module = $Installed.Resource
            $InstalledVersion = $Module.Version
            $IsPrerelease = $Installed.IsPrerelease

            # Determine which repository to check based on the module's data.
            $Repository = $null
            if ($Module.Repository -and $Module.Repository -ne 'Unknown') {
                $Repository = $Module.Repository
            } else {
                Write-Verbose "No repository information found for '$($Module.Name)', checking all registered repositories."
            }
            #endregion Get module information

            try {
                # Get the latest online version from the module's original source repository.
                $OnlineModule = $null
                try {
                    if ($Repository) {
                        Write-Verbose "Searching repository '$Repository' for module '$($Module.Name)' with Prerelease:$IsPrerelease"
                        $OnlineModule = Find-PSResource -Name $Module.Name -Repository $Repository -Prerelease:$IsPrerelease
                    } else {
                        Write-Verbose "Searching all repositories for module '$($Module.Name)' with Prerelease:$IsPrerelease"
                        $OnlineModule = Find-PSResource -Name $Module.Name -Prerelease:$IsPrerelease
                    }
                } catch {
                    # If the specific repository fails, try without specifying repository.
                    Write-Verbose "Repository-specific search failed for module '$($Module.Name)', trying all repositories with Prerelease:$IsPrerelease"
                    try {
                        $OnlineModule = Find-PSResource -Name $Module.Name -Prerelease:$IsPrerelease
                    } catch {
                        Write-Verbose "All-repository search also failed for '$($Module.Name)'"
                    }

                    # If still no result, re-throw the original error to be handled by the outer catch.
                    if (-not $OnlineModule) {
                        throw
                    }
                }

                # If no online module was found, skip to the next module.
                if (-not $OnlineModule) {
                    Write-Warning "No online version found for module '$($Module.Name)' (Prerelease:$IsPrerelease)."
                    continue
                }

                $Online = Get-ModuleVersionInfo -Resource $OnlineModule
                if (-not $Online) { continue }

                Write-Debug "$($Module.Name) $($Installed.DisplayVersion) (Installed)"
                Write-Debug "$($Module.Name) $($Online.DisplayVersion) (Online)"

                # Stable installations never move to a prerelease, even with a higher numeric version.
                if (($IsPrerelease -or -not $Online.IsPrerelease) -and (Compare-ModuleVersion -Left $Online -Right $Installed) -gt 0) {
                    # Create a custom object with PSPreworkout.ModuleInfo type
                    $ModuleInfo = [PSCustomObject]@{
                        PSTypeName            = 'PSPreworkout.ModuleInfo'
                        Name                  = $Module.Name
                        Version               = $InstalledVersion
                        Repository            = $Module.Repository
                        Description           = $Module.Description
                        Author                = $Module.Author
                        CompanyName           = $Module.CompanyName
                        Copyright             = $Module.Copyright
                        PublishedDate         = $Module.PublishedDate
                        InstalledDate         = $Module.InstalledDate
                        UpdateAvailable       = $true
                        OnlineVersion         = $OnlineModule.Version
                        IsInstalledPrerelease = $IsPrerelease
                        IsOnlinePrerelease    = $Online.IsPrerelease
                    }
                    # Add the module to the list of modules with updates.
                    $ModulesWithUpdates.Add($ModuleInfo) | Out-Null

                    # Display module information when PassThru is specified.
                    if ($PassThru) {
                        Write-Host "$($Module.Name): $($Installed.DisplayVersion) → $($Online.DisplayVersion) 🆕" -ForegroundColor Green
                    }
                }
            } catch {
                # Handle different types of errors more specifically.
                $ErrorMessage = $_.Exception.Message
                if ($ErrorMessage -match 'could not be found') {
                    if ($Repository) {
                        Write-Warning "Module '$($Module.Name)' was not found in repository '$Repository'. It may have been installed manually or from a different source."
                    } else {
                        Write-Warning "Module '$($Module.Name)' was not found in any registered repositories. It may have been installed manually or from an unregistered source."
                    }
                } elseif ($ErrorMessage -match 'null-valued expression') {
                    Write-Warning "Module '$($Module.Name)' search returned null results. This may indicate a repository connectivity issue or the module may not be available in online repositories."
                } else {
                    Write-Warning "Error checking for updates to module '$($Module.Name)': $ErrorMessage"
                }
            }
        }
        #endregion Check for updates

        if (-not $ModulesWithUpdates -or $ModulesWithUpdates.Count -eq 0) {
            Write-Host 'No module updates found in the online repository.'
            return
        } else {
            # Return the list of modules with updates to the host or the pipeline.
            Write-Host "Found $($ModulesWithUpdates.Count) modules with updates available." -ForegroundColor Yellow
            foreach ($ModuleUpdate in $ModulesWithUpdates) { $ModuleUpdate }
        }
    } # end process block
}
