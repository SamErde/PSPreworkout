function Get-PowerShellPortable {
    <#
    .SYNOPSIS
    Download a portable version of PowerShell to run anywhere on demand.

    .DESCRIPTION
    Downloads the portable archive for the current operating system and architecture from the latest
    stable PowerShell release. The archive can be extracted and run without installing PowerShell.
    A successful download replaces an archive of the same name. A failed download keeps any existing archive.
    Status messages use the information stream.

    .PARAMETER Path
    An existing file system directory for the downloaded archive. The default is ~/Downloads,
    which is created when needed.

    .PARAMETER Extract
    Extract the archive into a directory named after the archive, without its extension.
    Omit this switch or pass -Extract:$false to download only. The archive is kept if extraction fails.
    Extracting into an existing directory overwrites matching files and keeps unrelated files.
    Before updating files, the command rejects symbolic links, junctions, other reparse points,
    and file or directory conflicts at the destination.
    If updating an existing directory fails, some files may have been updated.
    On Linux and macOS, extraction requires tar.

    .EXAMPLE
    Get-PowerShellPortable -Path $HOME -Extract -InformationAction Continue

    Download and extract the latest portable PowerShell release in your home directory and show
    the download and extraction status.

    .OUTPUTS
    None
    #>

    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Get-PowerShellPortable')]
    [Alias('Get-PSPortable')]
    param (
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]
        $Path,

        [Parameter()]
        [switch]
        $Extract
    )

    function Write-PortableError {
        param([string]$Message)

        $errorRecord = [System.Management.Automation.ErrorRecord]::new(
            [System.InvalidOperationException]::new($Message),
            'PowerShellPortableFailed',
            [System.Management.Automation.ErrorCategory]::InvalidOperation,
            $null
        )
        $PSCmdlet.WriteError($errorRecord)
    }

    function Write-PortableFile {
        param([string]$Source, [string]$Destination)

        if ([System.IO.File]::Exists($Destination)) {
            [System.IO.File]::Replace($Source, $Destination, [NullString]::Value)
        } else {
            [System.IO.File]::Move($Source, $Destination)
        }
    }

    # Send non-identifying usage statistics to PostHog.
    try {
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys -ErrorAction Stop
    } catch {
        Write-Debug "Could not collect PSPreworkout telemetry. $_"
    }

    $platform = Get-PSPreworkoutPlatform
    switch ($platform) {
        'Windows' { $platformName = 'win'; $extension = 'zip' }
        'Linux'   { $platformName = 'linux'; $extension = 'tar.gz' }
        'macOS'   { $platformName = 'osx'; $extension = 'tar.gz' }
        default {
            Write-PortableError 'The current operating system is not supported by Get-PowerShellPortable.'
            return
        }
    }

    $architecture = Get-PSPreworkoutOSArchitecture
    switch ($architecture) {
        'AMD64' { $architecture = 'x64' }
        'Arm' {
            if ($platform -eq 'Linux') {
                $architecture = 'arm32'
            }
        }
    }

    if (-not $architecture) {
        Write-PortableError 'Could not determine the operating system architecture.'
        return
    }

    $useDefaultPath = -not $PSBoundParameters.ContainsKey('Path')
    if ($useDefaultPath) {
        $destination = Join-Path -Path $HOME -ChildPath 'Downloads'
    } else {
        try {
            $directory = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
            if ($directory.PSProvider.Name -ne 'FileSystem' -or -not $directory.PSIsContainer) {
                throw 'The path must be an existing file system directory.'
            }
            $destination = $directory.FullName
        } catch {
            Write-PortableError "Invalid download directory '$Path'. $_"
            return
        }
    }

    try {
        $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/PowerShell/PowerShell/releases/latest' -UseBasicParsing -ErrorAction Stop
    } catch {
        Write-PortableError "Could not get the latest PowerShell release. $_"
        return
    }

    $assetSuffix = "$platformName-$architecture.$extension"
    $assetPattern = '^powershell-[0-9][a-z0-9.-]*-' + [regex]::Escape($assetSuffix) + '\z'
    $assets = @($release.assets | Where-Object { $_.name -match $assetPattern })
    if ($assets.Count -ne 1) {
        Write-PortableError "Expected one downloadable PowerShell archive matching '$assetSuffix' in the latest release. Found $($assets.Count) matching assets."
        return
    }

    if ([string]::IsNullOrWhiteSpace($assets[0].browser_download_url)) {
        Write-PortableError "The release asset '$($assets[0].name)' has no download URL."
        return
    }

    $archivePath = Join-Path -Path $destination -ChildPath $assets[0].name
    $downloadPath = Join-Path -Path $destination -ChildPath ".$([guid]::NewGuid()).download"
    try {
        if ($useDefaultPath) {
            $null = [System.IO.Directory]::CreateDirectory($destination)
        }

        Invoke-WebRequest -Uri $assets[0].browser_download_url -OutFile $downloadPath -UseBasicParsing -ErrorAction Stop
        Write-PortableFile -Source $downloadPath -Destination $archivePath
    } catch {
        Write-PortableError "Could not download PowerShell to '$archivePath'. $_"
        return
    } finally {
        if ([System.IO.File]::Exists($downloadPath)) {
            Remove-Item -LiteralPath $downloadPath -Force -ErrorAction SilentlyContinue
        }
    }

    Write-Information "PowerShell has been downloaded to $archivePath."
    if ($platform -eq 'Windows') {
        try {
            Unblock-File -LiteralPath $archivePath -ErrorAction Stop
        } catch {
            Write-PortableError "Could not unblock the downloaded PowerShell archive '$archivePath'. $_"
            return
        }
    }
    if (-not $Extract) {
        return
    }

    $directoryName = [System.IO.Path]::GetFileNameWithoutExtension($assets[0].name) -replace '\.tar$', ''
    $pwshPath = Join-Path -Path $destination -ChildPath $directoryName
    $stagingPath = Join-Path -Path $destination -ChildPath ".$([guid]::NewGuid()).extract"
    try {
        $null = [System.IO.Directory]::CreateDirectory($stagingPath)

        if ($platform -eq 'Windows') {
            # Expand-Archive resolves its destination as a wildcard path even with a literal source.
            $archiveDestination = [System.Management.Automation.WildcardPattern]::Escape($stagingPath)
            Expand-Archive -LiteralPath $archivePath -DestinationPath $archiveDestination -Force -ErrorAction Stop
        } else {
            $tar = Get-Command -Name tar -CommandType Application -ErrorAction Stop | Select-Object -First 1
            $tarOutput = & $tar.Source -xzf $archivePath -C $stagingPath 2>&1
            if ($LASTEXITCODE -ne 0) {
                throw "tar exited with code ${LASTEXITCODE}. $($tarOutput -join ' ')"
            }
        }
        if ([System.IO.Directory]::Exists($pwshPath)) {
            $reparsePoint = [System.IO.FileAttributes]::ReparsePoint
            if ([System.IO.File]::GetAttributes($pwshPath) -band $reparsePoint) {
                throw "The extraction directory '$pwshPath' is a link."
            }

            # Check existing entries before moving any files into the destination.
            $targets = foreach ($item in Get-ChildItem -LiteralPath $stagingPath -Recurse -Force -ErrorAction Stop) {
                $relativePath = $item.FullName.Substring($stagingPath.Length + 1)
                $targetPath = Join-Path -Path $pwshPath -ChildPath $relativePath
                $attributes = try {
                    [System.IO.File]::GetAttributes($targetPath)
                } catch [System.IO.FileNotFoundException], [System.IO.DirectoryNotFoundException] {
                    $null
                }
                if ($attributes -and (($attributes -band $reparsePoint) -or
                    [bool]($attributes -band [System.IO.FileAttributes]::Directory) -ne $item.PSIsContainer)) {
                    throw "The existing path '$targetPath' cannot be replaced by the extracted entry."
                }
                [pscustomobject]@{
                    Source      = $item.FullName
                    Destination = $targetPath
                    IsDirectory = $item.PSIsContainer
                }
            }

            foreach ($target in $targets) {
                if ($target.IsDirectory) {
                    $null = [System.IO.Directory]::CreateDirectory($target.Destination)
                } else {
                    $null = [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($target.Destination))
                    Write-PortableFile -Source $target.Source -Destination $target.Destination
                }
            }
        } else {
            [System.IO.Directory]::Move($stagingPath, $pwshPath)
        }
    } catch {
        Write-PortableError "Could not extract PowerShell to '$pwshPath'. $_"
        return
    } finally {
        if ([System.IO.Directory]::Exists($stagingPath)) {
            Remove-Item -LiteralPath $stagingPath -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    Write-Information "PowerShell has been extracted to $pwshPath."
    if ($platform -eq 'Windows') {
        Write-Information "Run '$(Join-Path -Path $pwshPath -ChildPath 'pwsh.exe')' to launch it without installing PowerShell."
    }
}
