function Update-AllTheThings {
    <#
    .SYNOPSIS
    Update selected PowerShell resources, packages and command-line tools.

    .DESCRIPTION
    Update stable PowerShell modules, scripts and help, supported platform packages,
    GitHub CLI extensions and GitHub Copilot CLI. On macOS, list system updates and
    upgrade Homebrew packages. Chocolatey requires an explicit opt-in.
    Repository trust and global Chocolatey settings are left unchanged.
    Prepare providers and review trust before scheduling a run. WinGet accepts source
    and package agreements. Chocolatey accepts licenses for the requested upgrades.
    WinGet skips unidentified Windows systems. On Windows Server, -Confirm:$false
    skips WinGet unless -AcceptPrompts is also present. The dedicated Server
    prompt defaults to No. With -Confirm or a Low or Medium ConfirmPreference,
    the standard PowerShell confirmation applies and may default to Yes.
    Interactive PowerShell updates warn and continue on failure unless error or
    warning handling is set to Stop. To use the standalone script, dot-source it first.

    .PARAMETER Only
    Run just the named targets in the usual order. Cannot be combined with skip
    switches or IncludeChocolatey. Selecting Chocolatey opts in to its updates.

    .PARAMETER SkipModules
    Skip PowerShell modules.

    .PARAMETER SkipScripts
    Skip PowerShell scripts.

    .PARAMETER SkipHelp
    Skip PowerShell help.

    .PARAMETER SkipWinGet
    Skip WinGet packages.

    .PARAMETER IncludeChocolatey
    Upgrade Chocolatey and its packages. The legacy alias SkipChoco also enables them.

    .PARAMETER AcceptPrompts
    Automatically accept prompts for Linux upgrades (apt and dnf) and authorize
    WinGet updates on Windows Server. This does not suppress PowerShell confirmation.

    .PARAMETER NonInteractive
    Suppress console feedback and avoid prompting. Skip targets needing further
    consent, Homebrew, Copilot and unelevated Chocolatey. PowerShell updates use a
    separate session without a prompting host. Update failures stop the run.
    Cannot be combined with Confirm. Third-party installers may display their own UI.

    .PARAMETER PassThru
    Emit one result per selected target with Target, Status and Message.
    Completed means the command succeeded, even if nothing needed updating.

    .EXAMPLE
    Update-AllTheThings -WhatIf

    Preview the default targets without running updates or changing persistent settings.

    .EXAMPLE
    Update-AllTheThings -Only Modules, Scripts, Help -Confirm

    Review PowerShell updates interactively without invoking package managers or optional tools.

    .EXAMPLE
    Update-AllTheThings -Only Apt, Dnf -NonInteractive -AcceptPrompts -PassThru

    Approve Linux upgrades for a scheduled job. Run as root or configure non-interactive sudo first.

    .EXAMPLE
    Update-AllTheThings -Only WinGet, GitHubCLI -NonInteractive -PassThru

    Update Windows client packages and GitHub CLI extensions. Without AcceptPrompts, Windows Server skips WinGet.

    .OUTPUTS
    None by default. With PassThru, a PSCustomObject per target with status Completed, Skipped, WhatIf or Failed.

    .NOTES
    Author: Sam Erde
    Version: 1.0.0
    #>

    [CmdletBinding(
        SupportsShouldProcess,
        ConfirmImpact = 'Medium',
        HelpUri = 'https://day3bits.com/PSPreworkout/Update-AllTheThings'
    )]
    [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseSingularNouns', '', Justification = 'This is what we do.')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive Use')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSShouldProcess', '', Justification = 'Each target has its own ShouldProcess decision.')]
    [Alias('uatt')]
    param (
        [Parameter()]
        [switch]$SkipModules,

        [Parameter()]
        [switch]$SkipScripts,

        [Parameter()]
        [switch]$SkipHelp,

        [Parameter()]
        [switch]$SkipWinGet,

        [Parameter()]
        [Alias('SkipChoco')]
        [switch]$IncludeChocolatey,

        [Parameter()]
        [switch]$AcceptPrompts,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [ValidateSet('Modules', 'Scripts', 'Help', 'WinGet', 'Apt', 'Dnf', 'MacOS', 'Homebrew', 'GitHubCLI', 'Copilot', 'Chocolatey')]
        [string[]]$Only,

        [Parameter()]
        [switch]$NonInteractive,

        [Parameter()]
        [switch]$PassThru
    )

    $explicitSelection = $PSBoundParameters.ContainsKey('Only')
    if ($explicitSelection -and ($SkipModules -or $SkipScripts -or $SkipHelp -or $SkipWinGet -or $IncludeChocolatey)) {
        throw 'Use -Only by itself, without skip switches or -IncludeChocolatey.'
    }
    if ($NonInteractive -and $PSBoundParameters['Confirm']) {
        throw 'Use either -NonInteractive or -Confirm.'
    }

    # A function imported from a module has a different session state from its caller.
    # Preserve a wrapping command's preview, confirmation and error policy.
    $caller = $PSCmdlet.SessionState.PSVariable
    if (-not $PSBoundParameters.ContainsKey('WhatIf')) {
        $WhatIfPreference = $caller.GetValue('WhatIfPreference', $WhatIfPreference)
    }
    if (-not $PSBoundParameters.ContainsKey('Confirm')) {
        $ConfirmPreference = $caller.GetValue('ConfirmPreference', $ConfirmPreference)
    }
    if (-not $PSBoundParameters.ContainsKey('ErrorAction')) {
        $ErrorActionPreference = $caller.GetValue('ErrorActionPreference', $ErrorActionPreference)
    }

    if (-not $PSBoundParameters.ContainsKey('WarningAction')) {
        $WarningPreference = $caller.GetValue('WarningPreference', $WarningPreference)
    }

    $options = @{
        WhatIf         = [bool]$WhatIfPreference
        ForwardWhatIf  = $PSBoundParameters.ContainsKey('WhatIf') -or ($WhatIfPreference -ne $global:WhatIfPreference)
        NonInteractive = $NonInteractive
        AcceptPrompts  = $AcceptPrompts
    }
    if ($NonInteractive) {
        # Do not let wildcard defaults re-enable prompts on nested commands.
        $PSDefaultParameterValues = @{ Disabled = $true }
        $options.Confirm = $false
        $ConfirmPreference = 'None'
        $ProgressPreference = 'SilentlyContinue'
        $InformationPreference = 'SilentlyContinue'
        $DebugPreference = 'SilentlyContinue'
        if ($WarningPreference -eq 'Inquire') { $WarningPreference = 'Continue' }
        if ($VerbosePreference -eq 'Inquire') { $VerbosePreference = 'Continue' }
        if ($ErrorActionPreference -eq 'Inquire') { $ErrorActionPreference = 'Stop' }
    } elseif ($PSBoundParameters.ContainsKey('Confirm')) {
        $options.Confirm = $PSBoundParameters['Confirm']
    } elseif ($ConfirmPreference -in 'Low', 'Medium') {
        $options.Confirm = $true
    }

    $stopOnFailure = $NonInteractive -or $ErrorActionPreference -eq 'Stop' -or $WarningPreference -eq 'Stop'
    if ($stopOnFailure) { $options.ErrorAction = 'Stop' }

    if (Test-PSPreworkoutCommand -Name 'Write-PSPreworkoutTelemetry') {
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys
    }

    if (-not $NonInteractive) {
        $Banner = @"
  __  __        __     __         ___   ____
 / / / /__  ___/ /__ _/ /____    / _ | / / /
/ /_/ / _ \/ _  / _ `/ __/ -_)  / __ |/ / /
\____/ .__/\_,_/\_,_/\__/\__/  /_/ |_/_/_/
 ___/_/__         ________   _
/_  __/ /  ___   /_  __/ /  (_)__  ___ ____
 / / / _ \/ -_)   / / / _ \/ / _ \/ _ `(_-<
/_/ /_//_/\__/   /_/ /_//_/_/_//_/\_, /___/
                                 /___/ v1.0.0

"@
        Write-Host $Banner
    }

    $platform = Get-PSPreworkoutPlatform
    $defaults = [ordered]@{
        Modules    = -not $SkipModules
        Scripts    = -not $SkipScripts
        Help       = -not $SkipHelp
        WinGet     = $platform -eq 'Windows' -and -not $SkipWinGet
        Apt        = $platform -eq 'Linux'
        Dnf        = $platform -eq 'Linux'
        MacOS      = $platform -eq 'macOS'
        Homebrew   = $platform -eq 'macOS'
        GitHubCLI  = $true
        Copilot    = $true
        Chocolatey = $IncludeChocolatey
    }
    $targets = @(
        foreach ($name in $defaults.Keys) {
            if ($explicitSelection) {
                if ($name -in $Only) { $name }
            } elseif ($defaults[$name]) {
                $name
            }
        }
    )

    $counts = @{ Completed = 0; Skipped = 0; WhatIf = 0; Failed = 0 }
    $failure = $null
    try {
        foreach ($name in $targets) {
            $result = [PSCustomObject]@{ Target = $name; Status = 'Skipped'; Message = '' }
            if ($failure) {
                $result.Message = 'An earlier update failed.'
            } else {
                try {
                    Invoke-UpdateTarget -Result $result -Platform $platform @options
                } catch {
                    $result.Status = 'Failed'
                    $result.Message = $_.Exception.Message
                    if ($stopOnFailure -or $name -notin 'Modules', 'Scripts', 'Help') {
                        $failure = $_
                    } else {
                        # A command-specific warning policy can also terminate. Preserve the original failure.
                        $updateError = $_
                        try {
                            Write-Warning "$name failed. $($result.Message)"
                        } catch {
                            $failure = $updateError
                        }
                    }
                }
            }
            $counts[$result.Status]++
            if ($PassThru) { $result }
        }
        if ($failure) { $PSCmdlet.ThrowTerminatingError($failure) }

        if (-not $NonInteractive) {
            Write-UpdateAllTheThingsProgress -CurrentOperation 'Finished' -PercentComplete 100
            Write-Host ("Completed {0}, skipped {1}, previewed {2}, failed {3}." -f $counts.Completed, $counts.Skipped, $counts.WhatIf, $counts.Failed)
        }
    } finally {
        if (-not $NonInteractive) { Write-UpdateAllTheThingsProgress -Completed }
    }
}
