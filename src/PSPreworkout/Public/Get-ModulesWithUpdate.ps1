function Get-ModulesWithUpdate {
    <#
    .SYNOPSIS
    Finds newer versions of installed PowerShell modules in their original repositories.

    .DESCRIPTION
    Checks the newest CurrentUser installation of each module, falling back to AllUsers only when
    there is no user copy. Stable installations receive stable updates. Prereleases also qualify
    for later prereleases and the stable release of the same version.

    .PARAMETER Name
    Module names or wildcard patterns. The default is all managed modules.

    .PARAMETER Provider
    Select PSResourceGet or PowerShellGet. Auto prefers PSResourceGet when available.

    .PARAMETER PassThru
    Show version changes and a reminder about Update-Help in addition to the usual objects.

    .OUTPUTS
    PSPreworkout.ModuleInfo

    .EXAMPLE
    Get-ModulesWithUpdate -PassThru

    Show available updates and return one object per module.

    .EXAMPLE
    Get-ModulesWithUpdate -Name Pester, PSScriptAnalyzer -Provider PSResourceGet | Update-PSResource -WhatIf

    Preview updates by name with PSResourceGet.

    .EXAMPLE
    Get-ModulesWithUpdate -Name 'Az.*' -Provider PowerShellGet | Update-Module -WhatIf

    Preview updates by name with PowerShellGet.

    .EXAMPLE
    Get-ModulesWithUpdate -Provider PSResourceGet | ForEach-Object {
        Update-PSResource -Name $_.Name -Repository $_.Repository -Scope $_.Scope -Prerelease:$_.IsOnlinePrerelease -WhatIf
    }

    Preview each update with its selected scope, repository and release channel.

    .EXAMPLE
    Get-ModulesWithUpdate -Provider PowerShellGet | Where-Object Scope -NE Unknown | ForEach-Object {
        Update-Module -Name $_.Name -Scope $_.Scope -AllowPrerelease:$_.IsOnlinePrerelease -WhatIf
    }

    Preview updates with explicit scope and prerelease options in PowerShellGet 2.x.

    After a successful update, run Update-Help with the module name if the module supports updatable help.

    .NOTES
    Gallery requests are batched. Missing results and other repositories use the selected provider.
    The saved source location must match a registered repository. PowerShellGet resolves repository
    names from the current registrations. Unknown sources are skipped.
    Neither updater binds scope or prerelease options by property name. Update-Module selects its own
    repository even when you specify the destination scope.
    #>
    [CmdletBinding()]
    [OutputType('PSPreworkout.ModuleInfo')]
    param(
        [Parameter(Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [SupportsWildcards()]
        [System.Collections.Generic.List[string]] $Name = @('*'),

        [Parameter()]
        [ValidateSet('Auto', 'PSResourceGet', 'PowerShellGet')]
        [string] $Provider = 'Auto',

        [Parameter()]
        [switch] $PassThru
    )

    begin {
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

        $inventory = $null
        $foundUpdate = $false
        if ($Provider -ne 'PowerShellGet' -and (Test-PSPreworkoutCommand Get-InstalledPSResource) -and
            (Test-PSPreworkoutCommand Find-PSResource) -and (Test-PSPreworkoutCommand Get-PSResourceRepository)) {
            $manager = 'PSResourceGet'
        } elseif ($Provider -ne 'PSResourceGet' -and (Test-PSPreworkoutCommand Get-InstalledModule) -and
            (Test-PSPreworkoutCommand Find-Module) -and (Test-PSPreworkoutCommand Get-PSRepository)) {
            $manager = 'PowerShellGet'
        } else {
            throw "No usable package manager for '$Provider'. Install PSResourceGet or PowerShellGet."
        }

        $repositories = Get-ModuleUpdateRepository -Provider $manager
        if ($manager -eq 'PowerShellGet') {
            $inventory = @(Get-PowerShellGetInventory -Repositories $repositories)
        }
    }

    process {
        $modules = @(Get-SelectedModule -Name $Name -Provider $manager -Inventory $inventory)
        if ($modules.Count -eq 0) {
            Write-Warning 'No matching modules were found.'
            return
        }
        foreach ($update in (Find-ModuleUpdate -Modules $modules -Provider $manager -Repositories $repositories)) {
            $foundUpdate = $true
            if ($PassThru) {
                Write-Information "$($update.Name) ($($update.Scope)) $($update.FullVersion) -> $($update.OnlineFullVersion)" -InformationAction Continue
            }
            $update
        }
    }

    end {
        if ($PassThru -and $foundUpdate) {
            Write-Information 'After a successful update, run Update-Help -Module <name> for modules that support updatable help.' -InformationAction Continue
        }
    }
}
