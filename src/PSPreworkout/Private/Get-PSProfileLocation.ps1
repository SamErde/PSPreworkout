function Get-PSProfileLocation {
    [CmdletBinding()]
    param (
        [string[]]$Edition,
        [switch]$CurrentHost
    )

    $platform = Get-PSPreworkoutPlatform
    $names = [ordered]@{
        AllHosts = 'profile.ps1'
        Console  = 'Microsoft.PowerShell_profile.ps1'
        VSCode   = 'Microsoft.VSCode_profile.ps1'
        ISE      = 'Microsoft.PowerShellISE_profile.ps1'
    }

    # Give the host's paths precedence, including paths supplied by other embedded hosts.
    $comparer = if ($platform -eq 'Windows') { [StringComparer]::OrdinalIgnoreCase } else { [StringComparer]::Ordinal }
    $seen = [System.Collections.Generic.HashSet[string]]::new($comparer)
    if (-not $Edition -or $PSVersionTable.PSEdition -in $Edition) {
        foreach ($name in 'AllUsersAllHosts', 'AllUsersCurrentHost', 'CurrentUserAllHosts', 'CurrentUserCurrentHost') {
            $path = $PROFILE.$name
            if ([string]::IsNullOrWhiteSpace($path) -or -not $seen.Add($path)) {
                continue
            }
            $scope = if ($name.StartsWith('AllUsers')) { 'AllUsers' } else { 'CurrentUser' }
            $hostName = if ($name.EndsWith('AllHosts')) {
                'AllHosts'
            } else {
                switch ([IO.Path]::GetFileName($path)) {
                    $names.Console { 'Console' }
                    $names.VSCode { 'VSCode' }
                    $names.ISE { 'ISE' }
                    default { $Host.Name }
                }
            }
            [PSCustomObject]@{
                Name             = $name
                PSEdition        = $PSVersionTable.PSEdition
                HostName         = $hostName
                Scope            = $scope
                Path             = $path
                InstallationPath = if ($scope -eq 'AllUsers') { [IO.Path]::GetDirectoryName($path) } else { $null }
                IsCurrentHost    = $true
                Installed        = $true
            }
        }
    }
    if ($CurrentHost) {
        return
    }

    $currentDirectory = if ($PROFILE.CurrentUserAllHosts) {
        [IO.Path]::GetDirectoryName($PROFILE.CurrentUserAllHosts)
    } elseif ($PROFILE.CurrentUserCurrentHost) {
        [IO.Path]::GetDirectoryName($PROFILE.CurrentUserCurrentHost)
    }

    foreach ($kind in 'Core', 'Desktop') {
        if (($Edition -and $kind -notin $Edition) -or ($kind -eq 'Desktop' -and $platform -ne 'Windows')) {
            continue
        }

        $homes = @(Get-PSProfileInstallation -Edition $kind -Platform $platform)
        $userDirectory = if ($kind -eq $PSVersionTable.PSEdition) {
            $currentDirectory
        } elseif ($platform -eq 'Windows') {
            # Respect redirected Documents even when the other edition is no longer installed.
            $documents = if ($currentDirectory -and [IO.Path]::GetFileName($currentDirectory) -in 'PowerShell', 'WindowsPowerShell') {
                [IO.Path]::GetDirectoryName($currentDirectory)
            } else {
                [Environment]::GetFolderPath('MyDocuments', 'DoNotVerify')
            }
            if ($documents) {
                $folder = if ($kind -eq 'Desktop') { 'WindowsPowerShell' } else { 'PowerShell' }
                [IO.Path]::Combine($documents, $folder)
            }
        }

        if ($userDirectory) {
            $homes += [PSCustomObject]@{
                Directory = $userDirectory
                Installed = $true -in $homes.Installed
            }
        }
        foreach ($root in $homes) {
            $directory = $root.Directory
            $scope = if ($comparer.Equals($directory, $userDirectory)) { 'CurrentUser' } else { 'AllUsers' }
            foreach ($hostName in $names.Keys) {
                if ($hostName -eq 'ISE' -and $kind -ne 'Desktop') {
                    continue
                }
                $path = [IO.Path]::Combine($directory, $names[$hostName])
                if (-not $seen.Add($path)) {
                    continue
                }
                $suffix = if ($hostName -eq 'AllHosts') { 'AllHosts' } else { 'CurrentHost' }
                [PSCustomObject]@{
                    Name             = "$scope$suffix"
                    PSEdition        = $kind
                    HostName         = $hostName
                    Scope            = $scope
                    Path             = $path
                    InstallationPath = if ($scope -eq 'AllUsers') { $directory } else { $null }
                    IsCurrentHost    = $false
                    Installed        = $root.Installed
                }
            }
        }
    }
}
