function Initialize-PSEnvironmentConfiguration {
    <#
    .SYNOPSIS
    Configure Git, install tools and customize your PowerShell session.

    .DESCRIPTION
    Preview the changes with -WhatIf. This command sets your global Git identity, configures
    PSReadLine and console encoding, and installs modules and WinGet packages by default.
    Unless you specify -SkipModules, setup trusts PSGallery and installs Pester with -SkipPublisherCheck.
    On Windows, setup sets Windows Terminal as the default terminal only if its packaged wt.exe is present.
    If a write fails, setup attempts to restore the previous terminal preferences.

    .PARAMETER Name
    The global Git user name to use for commits.

    .PARAMETER Email
    The global Git email address to use for commits.

    .PARAMETER Font
    The font family for the current user's Windows Console Host default and existing application
    settings. This leaves Windows Terminal profiles unchanged. If a font update fails, earlier
    changes remain in place and initialization continues with a warning.

    .PARAMETER Modules
    Modules to install for the current user and import. This list replaces the defaults.

    .PARAMETER SkipModules
    Skip installation and import of the default or custom module list. Leave PSGallery trust
    unchanged and skip Pester installation. On Linux and macOS, also skip installation and
    configuration of Microsoft.PowerShell.UnixTabCompletion. Git, PSReadLine and terminal
    settings still apply. To skip WinGet packages too, add -SkipPackages.

    .PARAMETER Packages
    WinGet package IDs to install for the current user. This list replaces the defaults.
    Setup requests silent installation and accepts package and source agreements.

    .PARAMETER SkipPackages
    Skip the WinGet package list. Use this on Linux and macOS. On Windows, setup still checks
    for an existing Windows Terminal installation.

    .EXAMPLE
    Initialize-PSEnvironmentConfiguration -Name 'Sam Erde' -Email 'sam@example.local' -Font 'FiraCode Nerd Font' -WhatIf

    Preview setup, including the global Git identity and Windows Console Host font changes.

    .EXAMPLE
    Initialize-PSEnvironmentConfiguration -Name 'Sam Erde' -Email 'sam@example.local' -SkipModules -SkipPackages -WhatIf

    Preview Git and session setup without changing Gallery trust or installing modules or packages.

    .NOTES
    Git must already be on PATH to set your identity. Setup runs Git configuration before installing packages.
    Use -Confirm to review individual changes.
    #>

    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/Initialize-PSEnvironmentConfiguration')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'PSReadLine Handler')]
    [Alias('Init-PSEnvConfig')]
    param (
        # Your name (used for Git config)
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Name,

        # Your email address (used for Git config)
        [Parameter(Mandatory)]
        [ValidateScript({ [mailaddress]::new($_) })]
        [string]
        $Email,

        # Path to your central profile, if you use this feature (draft)
        # [Parameter()]
        # [ValidateScript({ Test-Path -Path $_ -PathType Leaf -IsValid })]
        # [string]
        # $CentralProfile,

        # The font that you want to use for consoles
        [Parameter()]
        [string]$Font,

        # WinGet packages to install
        [Parameter()]
        [string[]]
        $Packages = @('Microsoft.WindowsTerminal', 'git.git', 'JanDeDobbeleer.OhMyPosh'),

        # Do not install any packages
        [Parameter()]
        [switch]
        $SkipPackages,

        # Choose from a list of packages to install (draft)
        # [Parameter()]
        # [switch]
        # $PickPackages,

        # PowerShell modules to install or force updates on
        [Parameter()]
        [string[]]
        $Modules = @('CompletionPredictor', 'Microsoft.PowerShell.ConsoleGuiTools', 'Microsoft.PowerShell.PSResourceGet', 'posh-git', 'PowerShellForGitHub', 'Terminal-Icons', 'PSReadLine', 'PowerShellGet'),

        # Do not install any modules
        [Parameter()]
        [switch]
        $SkipModules

        # Choose from a list of PowerShell modules to install (draft)
        # [Parameter()]
        # [switch]
        # $PickModules
    )

    begin {
        # Send non-identifying usage statistics to PostHog.
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys
    }

    process {
        #region Configure Git
        if ($PSBoundParameters.ContainsKey('Name') -and $PSCmdlet.ShouldProcess('Git global user.name', "Set to $Name")) {
            git config --global user.name $Name
        }
        if ($PSBoundParameters.ContainsKey('Email') -and $PSCmdlet.ShouldProcess('Git global user.email', "Set to $Email")) {
            git config --global user.email $Email
        }
        #endregion Configure Git


        #region Install PowerShell modules
        if (-not $SkipModules -and $PSCmdlet.ShouldProcess('PSGallery', 'Set PowerShellGet repository as trusted')) {
            Set-PSRepository -Name PSGallery -InstallationPolicy Trusted
        }
        if ($Modules -and -not $SkipModules.IsPresent) {
            foreach ($module in $Modules) {
                if ($PSCmdlet.ShouldProcess($module, 'Install and import PowerShell module')) {
                    Remove-Module -Name $module -Force -ErrorAction SilentlyContinue
                    $ModuleSplat = @{
                        Name       = $module
                        Scope      = 'CurrentUser'
                        Repository = 'PSGallery'
                    }
                    try {
                        Write-Verbose "Installing module: $module"
                        Install-Module @ModuleSplat -AllowClobber -Force
                    } catch {
                        $_
                    }
                    Import-Module -Name $module
                }
            }
        }
        # Update Pester and ignore the publisher warning
        if (-not $SkipModules -and $PSCmdlet.ShouldProcess('Pester', 'Install latest module with publisher-check bypass')) {
            Install-Module -Name Pester -Repository PSGallery -SkipPublisherCheck -AllowClobber -Force
        }
        #endregion Install PowerShell modules


        #region Default Settings, All Versions
        if ($PSCmdlet.ShouldProcess('PowerShell session defaults', 'Set default parameter values and UTF-8 encoding')) {
            $PSDefaultParameterValues = @{
                'ConvertTo-Csv:NoTypeInformation' = $True # Does not exist in pwsh
                'ConvertTo-Xml:NoTypeInformation' = $True
                'Export-Csv:NoTypeInformation'    = $True # Does not exist in pwsh
                'Format-[WT]*:AutoSize'           = $True
                '*:Encoding'                      = 'utf8'
                'Out-Default:OutVariable'         = 'LastOutput'
            }

            # Set input and output encoding both to UTF8 (already default in pwsh)
            $OutputEncoding = [console]::InputEncoding = [console]::OutputEncoding = New-Object System.Text.UTF8Encoding
        }

        $PSReadLineOptions = @{
            HistoryNoDuplicates           = $true
            HistorySearchCursorMovesToEnd = $true
        }
        if ($PSCmdlet.ShouldProcess('PSReadLine', 'Set history behavior')) {
            Set-PSReadLineOption @PSReadLineOptions
        }

        # Do not write to history file if command was less than 4 characters. Borrowed from Sean Wheeler.
        if ($PSCmdlet.ShouldProcess('PSReadLine', 'Set filtered history handler')) {
            $global:__DefaultHistoryHandler = (Get-PSReadLineOption).AddToHistoryHandler
            Set-PSReadLineOption -AddToHistoryHandler {
                param([string]$Line)
                $DefaultResult = $global:__defaultHistoryHandler.Invoke($Line)
                if ($DefaultResult -eq 'MemoryAndFile') {
                    if ($Line.Length -gt 3 -and $Line[0] -ne ' ' -and $Line[-1] -ne ';') {
                        return 'MemoryAndFile'
                    } else {
                        return 'MemoryOnly'
                    }
                } else {
                    return $DefaultResult
                }
            }
        }
        #endregion Default Settings, All Versions


        #region Version-Specific Settings
        if ($PSVersionTable.PSVersion -lt '6.0') {
            if ($PSCmdlet.ShouldProcess('PSReadLine', 'Set inline prediction view style')) {
                Set-PSReadLineOption -PredictionViewStyle Inline -PredictionSource History
            }
        } else {
            if ($PSCmdlet.ShouldProcess('PSReadLine', 'Set list prediction view style')) {
                Set-PSReadLineOption -PredictionViewStyle ListView -PredictionSource HistoryAndPlugin
            }

            if (-not $SkipModules -and ($IsLinux -or $IsMacOS)) {
                if ($PSCmdlet.ShouldProcess('Microsoft.PowerShell.UnixTabCompletion', 'Install and configure Unix tab completion')) {
                    Install-Module Microsoft.PowerShell.UnixTabCompletion
                    Install-PSUnixTabCompletion
                }
            }
        }
        #endregion Version-Specific Settings


        #region Font
        if ($PSBoundParameters.ContainsKey('Font')) {
            try {
                Set-ClassicConsoleFont -Font $Font -Caller $PSCmdlet
            } catch {
                Write-Warning "Failed to set console font: $_"
            }
        }
        #endregion Font


        #region Install Packages
        # Install packages
        if ($Packages -and -not $SkipPackages.IsPresent) {
            foreach ($package in $Packages) {
                try {
                    Write-Verbose "Installing package: $package."
                    if ($PSCmdlet.ShouldProcess($package, 'Install WinGet package')) {
                        winget install --id $package --accept-source-agreements --accept-package-agreements --source winget --scope user --silent
                    }
                } catch {
                    $_
                }
            }
        }
        #endregion Install Packages

        #region Windows Terminal
        if ((Get-PSPreworkoutPlatform) -eq 'Windows') {
            $terminalPath = "$env:LOCALAPPDATA\Microsoft\WindowsApps\Microsoft.WindowsTerminal_8wekyb3d8bbwe\wt.exe"
            if ((Test-Path -LiteralPath $terminalPath -PathType Leaf) -and
                $PSCmdlet.ShouldProcess('HKCU:\Console\%%Startup', 'Set Windows Terminal as default terminal')) {
                Invoke-WindowsTerminalDelegation
            }
        } else {
            Write-Verbose 'Windows Terminal registry configuration is only supported on Windows.'
        }
        #endregion Windows Terminal

    } # end process block

    end {
    } # end end block
}
