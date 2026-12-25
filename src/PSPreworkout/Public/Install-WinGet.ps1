function Install-WinGet {
    <#
    .SYNOPSIS
    Download WinGet and its x64 dependencies on Windows and optionally install them.

    .DESCRIPTION
    Download the App Installer bundle and the x64 VCLibs and XAML packages.
    The command downloads into a temporary folder under the destination and installs
    the packages with Add-AppxPackage. It attempts to remove temporary downloads even if installation
    fails. With -KeepDownload or -DownloadOnly, choose a directory where the package names
    are available. Existing files are never overwritten.

    .PARAMETER DownloadPath
    An existing directory for the packages. The default is the current directory.

    .PARAMETER DownloadOnly
    Download and keep the packages without installing them.

    .PARAMETER KeepDownload
    Keep the completed downloads even if installation is declined or fails.

    .EXAMPLE
    Install-WinGet -WhatIf

    Preview the download and installation without changing files.

    .EXAMPLE
    Install-WinGet -DownloadPath $HOME -DownloadOnly

    Save the packages in the home directory without installing them or running WinGet.

    .EXAMPLE
    Install-WinGet -KeepDownload

    Installs WinGet and keeps the downloaded AppX packages.

    .NOTES
    Run this experimental command on Windows. Use -WhatIf to preview the steps.
    With -Confirm, declining the download also skips installation. After a successful
    installation, run winget -v in a new shell to check the installed version.
#>

    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/Install-WinGet')]
    param (

        # Path to download the packages to (directory must already exist)
        [Parameter()]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]
        $DownloadPath = '.',

        # Option to only download and not install
        [Parameter()]
        [switch]
        $DownloadOnly,

        # Option to keep the downloaded packages
        [Parameter()]
        [switch]
        $KeepDownload
    )

    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    if ((Get-PSPreworkoutPlatform) -ne 'Windows') {
        throw 'Install-WinGet is only supported on Windows.'
    }

    $directory = Get-Item -LiteralPath $DownloadPath -Force -ErrorAction Stop
    if ($directory -isnot [IO.DirectoryInfo]) {
        throw 'DownloadPath must be an existing file system directory.'
    }
    $destination = $directory.FullName
    if (-not $PSCmdlet.ShouldProcess($destination, 'Download WinGet package dependencies')) {
        if ($WhatIfPreference -and -not $DownloadOnly) {
            $null = $PSCmdlet.ShouldProcess('WinGet package dependencies', 'Install AppX packages')
        }
        return
    }

    # Keep dependencies before the bundle in installation order.
    $packages = [ordered]@{
        'Microsoft.UI.Xaml.2.8.x64.appx'                         = 'https://github.com/microsoft/microsoft-ui-xaml/releases/download/v2.8.6/Microsoft.UI.Xaml.2.8.x64.appx'
        'Microsoft.VCLibs.x64.14.00.Desktop.appx'                = 'https://aka.ms/Microsoft.VCLibs.x64.14.00.Desktop.appx'
        'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe.msixbundle' = 'https://aka.ms/getwinget'
    }
    $retain = $DownloadOnly -or $KeepDownload
    if ($retain) {
        foreach ($name in $packages.Keys) {
            $file = Join-Path $destination $name
            if (Test-Path -LiteralPath $file -ErrorAction Stop) {
                throw "Package '$file' already exists. Choose a different download directory."
            }
        }
    }

    # Isolate partial downloads from existing packages, including on a failed install.
    $staging = Join-Path $destination ([IO.Path]::GetRandomFileName())
    $temporaryFiles = [System.Collections.Generic.List[string]]::new()
    $null = New-Item -Path $staging -ItemType Directory -Confirm:$false -ErrorAction Stop
    try {
        $ProgressPreference = 'SilentlyContinue'
        foreach ($name in $packages.Keys) {
            $file = Join-Path $staging $name
            $temporaryFiles.Add($file)
            Invoke-WebRequest -Uri $packages[$name] -OutFile $file -UseBasicParsing -ErrorAction Stop
        }

        $source = $staging
        if ($retain) {
            foreach ($name in $packages.Keys) {
                # Move refuses to overwrite even if a file appeared during the download.
                $file = Join-Path $staging $name
                [IO.File]::Move($file, (Join-Path $destination $name))
                $null = $temporaryFiles.Remove($file)
            }
            $source = $destination
            Write-Output "WinGet packages were downloaded to $destination."
        }
        if ($DownloadOnly -or -not $PSCmdlet.ShouldProcess('WinGet package dependencies', 'Install AppX packages')) {
            return
        }

        foreach ($name in $packages.Keys) {
            Add-AppxPackage -Path (Join-Path $source $name) -Confirm:$false -ErrorAction Stop
        }
        Write-Output 'Add-AppxPackage completed for all three WinGet packages.'
    } finally {
        # A partial download can leave a file. Never recursively delete unrelated entries.
        foreach ($file in $temporaryFiles) {
            try {
                [IO.File]::Delete($file)
            } catch {
                Write-Warning "Could not clean up '$file'. $_" -WarningAction Continue
            }
        }
        try {
            [IO.Directory]::Delete($staging)
        } catch {
            Write-Warning "Could not remove temporary directory '$staging'. $_" -WarningAction Continue
        }
    }
}
