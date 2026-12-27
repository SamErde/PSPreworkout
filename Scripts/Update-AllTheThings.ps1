<#PSScriptInfo
.DESCRIPTION Dot-source this script, then call Update-AllTheThings to update selected PowerShell resources, packages and command-line tools interactively or unattended.
.VERSION 1.0.0
.GUID 3a1a1ec9-0ef6-4f84-963d-be1505dab6a8
.AUTHOR Sam Erde
.COPYRIGHT (c) 2024 Sam Erde. All rights reserved.
.TAGS Update PowerShell Windows macOS Linux Ubuntu
.LICENSEURI https://github.com/SamErde/PSPreWorkout/blob/main/LICENSE
.PROJECTURI https://github.com/SamErde/PSPreWorkout/
.ICONURI
#>

function Test-PSPreworkoutCommand {
    <#
    .SYNOPSIS
    Tests whether a command is available.

    .DESCRIPTION
    Resolves a command without emitting an error and returns whether it was found.

    .PARAMETER Name
    The name of the command to resolve.

    .PARAMETER ApplicationOnly
    Require a native executable that can be launched in a child process.

    .PARAMETER NonInteractive
    Discover PowerShellGet commands without importing the provider into the calling host.

    .OUTPUTS
    System.Boolean
    #>

    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [switch]$ApplicationOnly,

        [switch]$NonInteractive
    )

    if ($ApplicationOnly) {
        return $null -ne (Get-Command -Name $Name -CommandType Application -ErrorAction SilentlyContinue)
    }

    if ($Name -in 'Get-InstalledModule', 'Update-Module', 'Update-Script') {
        # Profile filters on Get-Command must not hide a conflicting executable.
        $PSDefaultParameterValues = @{ Disabled = $true }
        # Wildcards avoid importing PowerShellGet and prompting for its Set-Alias calls.
        # Interactive execution uses the current command resolution order, including PATH.
        if (-not $NonInteractive) {
            foreach ($candidate in (Get-Command -Name "$Name*" -ListImported -ErrorAction SilentlyContinue)) {
                if ($candidate.Name -eq $Name) {
                    return $candidate.CommandType -in 'Function', 'Cmdlet'
                }
                # PowerShell can resolve a bare name to a .ps1 or a Windows PATHEXT executable.
                if ($candidate.CommandType -in 'ExternalScript', 'Application' -and
                    [System.IO.Path]::GetFileNameWithoutExtension($candidate.Name) -eq $Name) {
                    return $false
                }
            }
        }

        # The unattended runspace invokes a module-qualified command, ignoring local wrappers.
        $available = Get-Command -Name "$Name*" -CommandType Function, Cmdlet -All -ErrorAction SilentlyContinue
        foreach ($candidate in $available) {
            if ($candidate.Name -eq $Name -and $candidate.ModuleName -eq 'PowerShellGet') { return $true }
        }
        return $false
    }
    return $null -ne (Get-Command -Name $Name -ErrorAction SilentlyContinue)
}

function Get-PSPreworkoutPlatform {
    <#
    .SYNOPSIS
    Gets the current operating-system platform.

    .DESCRIPTION
    Returns a stable platform name across Windows PowerShell 5.1 and PowerShell 7.

    .OUTPUTS
    System.String
    #>

    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ($PSVersionTable.PSEdition -eq 'Desktop') {
        return 'Windows'
    }
    if (Get-Variable -Name IsWindows -ValueOnly -ErrorAction SilentlyContinue) {
        return 'Windows'
    }

    if (Get-Variable -Name IsLinux -ValueOnly -ErrorAction SilentlyContinue) {
        return 'Linux'
    }

    if (Get-Variable -Name IsMacOS -ValueOnly -ErrorAction SilentlyContinue) {
        return 'macOS'
    }

    return 'Unknown'
}

function Write-UpdateAllTheThingsProgress {
    <#
    .SYNOPSIS
    Writes progress for Update-AllTheThings.

    .DESCRIPTION
    Centralizes the parent progress record used by Update-AllTheThings and its
    private update helpers.

    .PARAMETER CurrentOperation
    The operation currently being performed.

    .PARAMETER PercentComplete
    The percentage of the overall update that is complete.

    .PARAMETER Completed
    Completes and removes the progress record.

    .OUTPUTS
    None
    #>

    [CmdletBinding()]
    param(
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$CurrentOperation,

        [Parameter()]
        [ValidateRange(0, 100)]
        [int]$PercentComplete = 0,

        [Parameter()]
        [switch]$Completed
    )

    if ($Completed) {
        Write-Progress -Id 0 -Activity 'Update Everything' -Completed
        return
    }

    $ProgressParameters = @{
        Id               = 0
        Activity         = 'Update Everything'
        CurrentOperation = $CurrentOperation
        Status           = "Progress: $PercentComplete`% Complete"
        PercentComplete  = $PercentComplete
    }
    Write-Progress @ProgressParameters
}

function Invoke-UpdateNativeCommand {
    <#
    .SYNOPSIS
    Invokes a native update command and validates its exit code.

    .DESCRIPTION
    Provides consistent invocation and explicit failure handling for native
    package-manager and optional CLI commands.

    .PARAMETER Name
    The native command to invoke.

    .PARAMETER ArgumentList
    Arguments passed to the native command.

    .PARAMETER FailureMessage
    Context included in the terminating error when the command fails.

    .PARAMETER NonInteractive
    Run with closed input and child-scoped prompt controls.

    .PARAMETER Command
    An invocation seam used by unit tests.

    .OUTPUTS
    None
    #>

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        [Parameter()]
        [AllowEmptyCollection()]
        [string[]]$ArgumentList = @(),

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$FailureMessage,

        [switch]$NonInteractive,

        [Parameter(DontShow)]
        [ValidateNotNull()]
        [scriptblock]$Command = {
            param($CommandName, $CommandArguments)

            $ErrorActionPreference = 'Stop'
            $Tool = Get-Command -Name $CommandName -ErrorAction Stop
            if ($Tool.CommandType -eq 'Alias') { $Tool = $Tool.ResolvedCommand }
            if ($Tool.CommandType -eq 'Application') {
                # Leave native stderr connected to the terminal for interactive prompts.
                & $Tool @CommandArguments | Out-Host
                return $global:LASTEXITCODE
            }

            # Give script shims the live native exit code even if their caller shadows it.
            # A function that never sets an exit code must not inherit an earlier failure.
            $Variables = $ExecutionContext.SessionState.PSVariable
            $Previous = $Variables.Get('global:LASTEXITCODE')
            if ($null -ne $Previous) { $PreviousCode = $Previous.Value }
            $global:LASTEXITCODE = $null
            try {
                $Variables.Set($Variables.Get('global:LASTEXITCODE'))
                # A PowerShell shim in another scope can emit errors despite our local preference.
                # Delay binding runs the block once per record. Keep Out-Default directly
                # after the shim so native stderr prompts remain visible without a newline.
                & $Tool @CommandArguments 2>&1 | Out-Default -InputObject {
                    if ($_ -is [System.Management.Automation.ErrorRecord] -and
                        $_.FullyQualifiedErrorId -notin 'NativeCommandError', 'NativeCommandErrorMessage') {
                        throw $_
                    }
                    $_
                }
                return [int]$global:LASTEXITCODE
            } finally {
                if ($null -eq $global:LASTEXITCODE) {
                    if ($null -eq $Previous) {
                        $Variables.Remove('global:LASTEXITCODE')
                    } else {
                        $Previous.Value = $PreviousCode
                    }
                }
            }
        }
    )

    if ($NonInteractive) {
        $ExitCode = Invoke-UnattendedNativeCommand -Name $Name -ArgumentList $ArgumentList
    } else {
        $ExitCode = & $Command $Name $ArgumentList
    }
    if ($ExitCode -ne 0) {
        throw "$FailureMessage failed with exit code $ExitCode."
    }
}

function Get-WindowsProductType {
    <#
    .SYNOPSIS
    Identify workstations (1), domain controllers (2) and servers (3) without parsing a localized caption.
    #>
    [CmdletBinding()]
    param(
        [Parameter(DontShow)]
        [scriptblock]$CimQuery = {
            $query = Get-Command -Name 'CimCmdlets\Get-CimInstance' -CommandType Cmdlet -ErrorAction Stop
            (& $query -ClassName Win32_OperatingSystem -ErrorAction Stop).ProductType
        },

        [Parameter(DontShow)]
        [scriptblock]$WmiQuery = {
            $query = Get-Command -Name 'Microsoft.PowerShell.Management\Get-WmiObject' -CommandType Cmdlet -ErrorAction Stop
            (& $query -Class Win32_OperatingSystem -ErrorAction Stop).ProductType
        }
    )

    # WinGet runs locally. Qualified cmdlets avoid implicit remoting proxies.
    # Ignore inherited remote ComputerName and CimSession defaults as well.
    $PSDefaultParameterValues = @{ Disabled = $true }
    if (Test-PSPreworkoutCommand -Name 'Get-CimInstance') {
        try {
            return & $CimQuery
        } catch {
            Write-Verbose 'CIM could not identify the Windows product type.'
        }
    }
    if (Test-PSPreworkoutCommand -Name 'Get-WmiObject') {
        try {
            return & $WmiQuery
        } catch {
            Write-Verbose 'WMI could not identify the Windows product type.'
        }
    }
}

function Invoke-UnattendedNativeCommand {
    <#
    .SYNOPSIS
    Close standard input, discard normal output and scope prompt controls to the child process.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [string[]]$ArgumentList
    )

    $start = [System.Diagnostics.ProcessStartInfo]::new()
    $start.FileName = (Get-Command -Name $Name -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.CreateNoWindow = $true
    # The updater supplies fixed, single-token arguments. Windows PowerShell lacks ArgumentList.
    if ($ArgumentList -match '[\s"]') { throw 'Expected single-token update arguments.' }
    $start.Arguments = $ArgumentList -join ' '
    if ($Name -eq 'apt') {
        $start.EnvironmentVariables['DEBIAN_FRONTEND'] = 'noninteractive'
    } elseif ($Name -eq 'gh') {
        $start.EnvironmentVariables['GH_PROMPT_DISABLED'] = '1'
        $start.EnvironmentVariables['GIT_TERMINAL_PROMPT'] = '0'
        $start.EnvironmentVariables['GCM_INTERACTIVE'] = '0'
        $start.EnvironmentVariables['GIT_SSH_COMMAND'] = 'ssh -o BatchMode=yes'
        $start.EnvironmentVariables['GIT_ASKPASS'] = ''
        $start.EnvironmentVariables['SSH_ASKPASS'] = ''
    }

    # .NET Framework flushes the console encoding's preamble into stdin during Start.
    # Keep the pipe empty and restore the caller's reader even if startup fails.
    $originalEncoding = $null
    $noBom = [System.Text.UTF8Encoding]::new($false)
    if ($start.PSObject.Properties['StandardInputEncoding']) {
        $start.StandardInputEncoding = $noBom
    } elseif ([Console]::InputEncoding.GetPreamble().Length) {
        $originalEncoding = [Console]::InputEncoding
        $originalReader = [Console]::In
    }

    $process = [System.Diagnostics.Process]::new()
    try {
        $process.StartInfo = $start
        try {
            if ($originalEncoding) {
                if ($originalEncoding.CodePage -eq 1200) {
                    [Console]::InputEncoding = [System.Text.UnicodeEncoding]::new($false, $false)
                } else {
                    [Console]::InputEncoding = $noBom
                }
            }
            [void]$process.Start()
        } finally {
            if ($originalEncoding) {
                [Console]::InputEncoding = $originalEncoding
                [Console]::SetIn($originalReader)
            }
        }
        $process.StandardInput.Close()
        $process.StandardOutput.BaseStream.CopyTo([System.IO.Stream]::Null)
        $process.WaitForExit()
        return $process.ExitCode
    } finally {
        $process.Dispose()
    }
}

function Invoke-UnattendedPowerShell {
    <#
    .SYNOPSIS
    Run a PowerShell update command without a host that can prompt for credentials or licenses.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name,

        [hashtable]$Parameters = @{}
    )

    # A fresh runspace resolves names again and can find a same-named executable on PATH.
    if ($Name -in 'Get-InstalledModule', 'Update-Module', 'Update-Script') {
        $Name = "PowerShellGet\$Name"
    }
    $pipeline = [powershell]::Create()
    try {
        $null = $pipeline.AddCommand($Name).AddParameters($Parameters)
        try {
            $output = $pipeline.Invoke()
        } catch [System.Management.Automation.MethodInvocationException] {
            throw $_.Exception.InnerException
        } finally {
            foreach ($warning in $pipeline.Streams.Warning) {
                Write-Warning $warning.Message
            }
        }
        # HadErrors also includes lookup failures that a provider explicitly suppressed.
        if ($pipeline.Streams.Error.Count) {
            throw $pipeline.Streams.Error[0]
        }
        $output
    } finally {
        $pipeline.Dispose()
    }
}

function Invoke-PowerShellUpdate {
    <#
    .SYNOPSIS
    Apply a PowerShell update, preserving per-module consent and reporting partial failures.
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [psobject]$Result,

        [switch]$NonInteractive,
        [switch]$ForwardWhatIf
    )

    # An underlying provider can emit a non-terminating error despite the outer command's Stop policy.
    $checkOutput = {
        process {
            if ($_ -is [System.Management.Automation.ErrorRecord]) { throw $_ }
            $_
        }
    }
    $parameters = @{ Confirm = $false; ErrorAction = 'Stop' }
    # Forward explicit and inherited preview overrides across module scopes. Otherwise leave provider defaults alone.
    if ($ForwardWhatIf) { $parameters.WhatIf = [bool]$WhatIfPreference }
    if ($Result.Target -ne 'Modules') {
        $command = if ($Result.Target -eq 'Scripts') { 'Update-Script' } else { 'Update-Help' }
        if ($command -eq 'Update-Help' -and (Get-Culture).LCID -eq 127) {
            $parameters.UICulture = 'en-US'
        }
        if ($NonInteractive) {
            $null = Invoke-UnattendedPowerShell -Name $command -Parameters $parameters
        } else {
            $null = & $command @parameters 2>&1 | & $checkOutput
        }
        $Result.Status = 'Completed'
        $Result.Message = "$command completed."
        return
    }

    if ($NonInteractive) {
        $modules = @(Invoke-UnattendedPowerShell -Name 'Get-InstalledModule' -Parameters @{ ErrorAction = 'Stop' })
    } else {
        $modules = @(Get-InstalledModule -ErrorAction Stop 2>&1 | & $checkOutput)
    }
    $completed = 0
    $failed = 0
    $index = 0
    try {
        foreach ($module in $modules) {
            $index++
            if (-not $NonInteractive) {
                Write-Progress -Id 1 -ParentId 0 -Activity 'Updating PowerShell Modules' -CurrentOperation $module.Name -PercentComplete (100 * $index / $modules.Count)
            }
            $metadata = $module.PSObject.Properties['AdditionalMetadata']
            $prerelease = $false
            if ($metadata -and $metadata.Value -is [System.Collections.IDictionary]) {
                $prerelease = [string]$metadata.Value['IsPrerelease'] -eq 'true'
            } elseif ($metadata -and $null -ne $metadata.Value) {
                $property = $metadata.Value.PSObject.Properties['IsPrerelease']
                $prerelease = $property -and [string]$property.Value -eq 'true'
            }
            if ($prerelease -or $module.Version -match '-|alpha|beta|prerelease|preview') {
                Write-Verbose "Skipping prerelease module $($module.Name)."
                continue
            }
            if (-not $PSCmdlet.ShouldProcess($module.Name, 'Update PowerShell module')) { continue }
            try {
                if ($NonInteractive) {
                    $parameters.Name = $module.Name
                    $null = Invoke-UnattendedPowerShell -Name 'Update-Module' -Parameters $parameters
                } else {
                    $null = Update-Module -Name $module.Name @parameters 2>&1 | & $checkOutput
                }
                $completed++
            } catch {
                if ($NonInteractive -or $ErrorActionPreference -eq 'Stop') { throw }
                Write-Warning "Unable to update module '$($module.Name)'. $($_.Exception.Message)"
                $failed++
            }
        }
    } finally {
        if (-not $NonInteractive) { Write-Progress -Id 1 -Activity 'Updating PowerShell Modules' -Completed }
    }
    if ($failed) {
        $Result.Status = 'Failed'
    } elseif ($completed) {
        $Result.Status = 'Completed'
    }
    $skipped = $modules.Count - $completed - $failed
    $Result.Message = "Modules completed $completed, skipped $skipped, failed $failed."
}

function Invoke-LinuxPackageUpdate {
    <#
    .SYNOPSIS
    Run an approved Linux update without requesting a sudo password in unattended mode.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('apt', 'dnf')]
        [string]$Name,

        [switch]$AcceptPrompts,
        [switch]$NonInteractive
    )

    $command = $Name
    $prefix = @()
    if (-not (Test-IsElevated -Detailed:$false)) {
        $command = 'sudo'
        if ($NonInteractive) {
            $prefix += '-n'
            if ($Name -eq 'apt') { $prefix += 'DEBIAN_FRONTEND=noninteractive' }
        }
        $prefix += $Name
    }
    if ($Name -eq 'apt') {
        Invoke-UpdateNativeCommand -Name $command -ArgumentList ($prefix + 'update') -FailureMessage 'apt package index update' -NonInteractive:$NonInteractive
        $arguments = $prefix + 'upgrade'
        $failure = 'apt package upgrade'
    } else {
        $arguments = $prefix + 'update'
        $failure = 'dnf package update'
    }
    if ($AcceptPrompts) { $arguments += '-y' }
    Invoke-UpdateNativeCommand -Name $command -ArgumentList $arguments -FailureMessage $failure -NonInteractive:$NonInteractive
}

function Invoke-UpdateTarget {
    <#
    .SYNOPSIS
    Check eligibility and obtain consent for one selected target, recording its outcome.
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [psobject]$Result,

        [Parameter(Mandatory)]
        [string]$Platform,

        [switch]$NonInteractive,
        [switch]$ForwardWhatIf,
        [switch]$AcceptPrompts
    )

    # Each invocation has its own ShouldProcess state. Yes to All for modules cannot approve WinGet.
    $name = $Result.Target
    $native = @{ NonInteractive = $NonInteractive }
    $requiredPlatform = $null
    switch ($name) {
        'Modules' {
            $tool = 'Get-InstalledModule'
            $operation = 'Updating PowerShell Modules'
            $percent = 1
        }
        'Scripts' {
            $tool = 'Update-Script'
            $operation = 'Updating PowerShell Scripts'
            $percent = 65
        }
        'Help' {
            $tool = 'Update-Help'
            $operation = 'Updating PowerShell Help'
            $percent = 70
        }
        'WinGet' {
            $requiredPlatform = 'Windows'
            $tool = 'winget'
            $operation = 'Updating WinGet Packages'
            $percent = 80
            $run = {
                $arguments = @('upgrade', '--silent', '--scope', 'user', '--accept-package-agreements', '--accept-source-agreements', '--all')
                if ($NonInteractive) { $arguments += '--disable-interactivity' }
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList $arguments -FailureMessage 'WinGet package upgrade' @native
            }
        }
        { $_ -in 'Apt', 'Dnf' } {
            $requiredPlatform = 'Linux'
            $tool = $name.ToLowerInvariant()
            $operation = "Updating $tool packages"
            $percent = 80
            $run = {
                Invoke-LinuxPackageUpdate -Name $tool -AcceptPrompts:$AcceptPrompts @native
            }
        }
        'MacOS' {
            $requiredPlatform = 'macOS'
            $tool = 'softwareupdate'
            $operation = 'Listing macOS software updates'
            $percent = 80
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList '-l' -FailureMessage 'macOS software update query' @native
            }
        }
        'Homebrew' {
            $requiredPlatform = 'macOS'
            $tool = 'brew'
            $operation = 'Updating Homebrew packages'
            $percent = 85
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'update' -FailureMessage 'Homebrew update' @native
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'upgrade' -FailureMessage 'Homebrew upgrade' @native
            }
        }
        'GitHubCLI' {
            $tool = 'gh'
            $operation = 'Updating GitHub CLI Extensions'
            $percent = 90
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'extension', 'upgrade', '--all' -FailureMessage 'GitHub CLI extension upgrade' @native
            }
        }
        'Copilot' {
            $tool = 'copilot'
            $operation = 'Updating GitHub Copilot CLI'
            $percent = 95
            $run = {
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList 'update' -FailureMessage 'GitHub Copilot CLI update' @native
            }
        }
        'Chocolatey' {
            $tool = 'choco'
            $operation = 'Updating Chocolatey Packages'
            $percent = 98
            $run = {
                $flags = @('-y', '--limit-output', '--accept-license', '--no-color')
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList (@('upgrade', 'chocolatey') + $flags) -FailureMessage 'Chocolatey self-update' @native
                Invoke-UpdateNativeCommand -Name $tool -ArgumentList (@('upgrade', 'all') + $flags) -FailureMessage 'Chocolatey package update' @native
            }
        }
        default { throw "Unknown update target '$name'." }
    }

    $isPowerShell = $name -in 'Modules', 'Scripts', 'Help'
    if ($requiredPlatform -and $Platform -ne $requiredPlatform) {
        $Result.Message = "Requires $requiredPlatform."
    } elseif (-not (Test-PSPreworkoutCommand -Name $tool -ApplicationOnly:($NonInteractive -and -not $isPowerShell) -NonInteractive:$NonInteractive)) {
        $Result.Message = "$tool was not found."
    } elseif ($name -eq 'Modules' -and -not (Test-PSPreworkoutCommand -Name 'Update-Module' -NonInteractive:$NonInteractive)) {
        $Result.Message = 'Update-Module was not found.'
    }
    if ($Result.Message) {
        if ($isPowerShell) {
            Write-Warning "Skipping $name. $($Result.Message)"
        } else {
            Write-Verbose "$operation was skipped because $($Result.Message)"
        }
        return
    }

    if ($NonInteractive) {
        if ($name -in 'Apt', 'Dnf' -and -not $AcceptPrompts) {
            $Result.Message = 'Linux upgrades require -AcceptPrompts in unattended mode.'
        } elseif ($name -in 'Homebrew', 'Copilot') {
            $Result.Message = 'This tool may prompt for input. Run it interactively.'
        } elseif ($name -eq 'Chocolatey' -and -not (Test-IsElevated -Detailed:$false)) {
            $Result.Message = 'Unattended Chocolatey updates require elevation.'
        }
    }

    if ($name -eq 'WinGet' -and -not $WhatIfPreference) {
        $productType = Get-WindowsProductType
        if ("$productType" -notin '1', '2', '3') {
            $Result.Message = 'Unable to identify the Windows product type.'
        } elseif ($productType -ne 1) {
            $operation += ' on Windows Server'
            $noPrompt = $NonInteractive -or ($PSBoundParameters.ContainsKey('Confirm') -and -not $PSBoundParameters['Confirm'])
            if (-not $AcceptPrompts -and $noPrompt) {
                $Result.Message = 'Windows Server requires -AcceptPrompts when prompting is disabled.'
            } elseif (-not $AcceptPrompts -and $ConfirmPreference -notin 'Low', 'Medium') {
                Write-Warning 'This is a server and updates could affect production systems.'
                if ((Read-WinGetServerChoice) -ne 0) {
                    $Result.Message = 'Server update declined.'
                    return
                }
            }
        }
    }
    if ($Result.Message) {
        Write-Warning "Skipping $name. $($Result.Message)"
        return
    }

    if (-not $NonInteractive) {
        Write-UpdateAllTheThingsProgress -CurrentOperation $operation -PercentComplete $percent
    }

    # Preview the whole module stage without starting PowerShellGet provider discovery.
    if ($name -ne 'Modules' -or $WhatIfPreference) {
        if (-not $PSCmdlet.ShouldProcess($name, $operation)) {
            if ($WhatIfPreference) {
                $Result.Status = 'WhatIf'
                $Result.Message = $operation
            } else {
                $Result.Message = 'Declined.'
            }
            return
        }
    }
    if (-not $NonInteractive) { Write-Information $operation -InformationAction Continue }
    if ($isPowerShell) {
        $confirmModules = $name -eq 'Modules' -and $ConfirmPreference -in 'Low', 'Medium'
        Invoke-PowerShellUpdate -Result $Result -NonInteractive:$NonInteractive -Confirm:$confirmModules `
            -WhatIf:$WhatIfPreference -ForwardWhatIf:$ForwardWhatIf -ErrorAction $ErrorActionPreference
    } else {
        & $run
        $Result.Status = 'Completed'
        $Result.Message = $operation
    }
}

function Read-WinGetServerChoice {
    <#
    .SYNOPSIS
    Prompts before updating packages on Windows Server.

    .DESCRIPTION
    Shows a host choice prompt that defaults to declining WinGet package updates.

    .OUTPUTS
    System.Int32
    #>

    [CmdletBinding()]
    [OutputType([int])]
    param(
        [Parameter(DontShow)]
        [ValidateNotNull()]
        [object]$HostUserInterface = $Host.UI
    )

    $Options = [System.Management.Automation.Host.ChoiceDescription[]]@(
        [System.Management.Automation.Host.ChoiceDescription]::new('&Yes', 'Continue with WinGet package updates.')
        [System.Management.Automation.Host.ChoiceDescription]::new('&No', 'Skip WinGet package updates.')
    )

    return $HostUserInterface.PromptForChoice(
        'Windows Server OS Found',
        "Do you want to run 'winget upgrade' on your server?",
        $Options,
        1
    )
}

function Test-IsElevated {
    <#
    .SYNOPSIS
    Tests whether the current shell has administrator or root privileges.

    .DESCRIPTION
    Checks the enabled Administrators role on Windows or effective UID zero on macOS and Linux.
    The check never requests elevation, prompts for input or changes $LASTEXITCODE.
    Permission to use sudo or membership in an administrator group alone does not qualify.
    If the check fails, the Boolean result is false. Use -Detailed to distinguish Unknown from NotElevated.

    .PARAMETER Detailed
    Return IsElevated, Status, Platform, Method, Reason and EffectiveUid. Use the IsElevated
    property in conditions. Status distinguishes Elevated, NotElevated and Unknown.
    EffectiveUid is null on Windows or when the effective UID is unavailable.

    .EXAMPLE
    Test-IsElevated

    Returns a Boolean suitable for use in an if statement.

    .EXAMPLE
    Test-IsElevated -Verbose

    Explains the check on the verbose stream and returns the same Boolean.

    .EXAMPLE
    $check = Test-IsElevated -Detailed
    if ($check.Status -eq 'Unknown') { throw $check.Reason }
    if (-not $check.IsElevated) { throw 'An elevated shell is required.' }

    Stops a script with a distinct message when the check fails or the shell lacks privileges.

    .OUTPUTS
    System.Boolean
    System.Management.Automation.PSCustomObject
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Test-IsElevated')]
    [Alias('isadmin', 'isroot')]
    [OutputType([bool], [PSCustomObject])]
    param (
        [Parameter()]
        [switch]$Detailed
    )

    # An inherited Inquire preference must not introduce an interactive prompt.
    if ($VerbosePreference -eq 'Inquire') {
        $VerbosePreference = 'Continue'
    }

    # The standalone script has no telemetry helper. Ignore any caller function of that name.
    $FullLanguage = $ExecutionContext.SessionState.LanguageMode -eq 'FullLanguage'
    if ($FullLanguage -and $MyInvocation.MyCommand.ModuleName -eq 'PSPreworkout') {
        # A profile can wrap a command used by telemetry with a native executable.
        $Variables = $ExecutionContext.SessionState.PSVariable
        $ExitVariable = $Variables.Get('global:LASTEXITCODE')
        if ($null -ne $ExitVariable) {
            $PreviousExitCode = $ExitVariable.Value
        }
        try {
            $Telemetry = @{
                EventName          = $MyInvocation.MyCommand.Name
                ParameterNamesOnly = $MyInvocation.BoundParameters.Keys
            }
            $null = & ${function:script:Write-PSPreworkoutTelemetry} @Telemetry -ErrorAction Stop -Verbose:$false -Debug:$false
        } catch {
            $PSCmdlet.WriteVerbose('Unable to record telemetry.')
        } finally {
            if ($null -eq $ExitVariable) {
                $Variables.Remove('global:LASTEXITCODE')
            } elseif ($ExitVariable.Value -ne $PreviousExitCode) {
                $ExitVariable.Value = $PreviousExitCode
            }
        }
    }

    # Profile defaults can run native commands while binding Get-Content or New-Object.
    $PSDefaultParameterValues = @{ Disabled = $true }
    $Platform = if ($PSVersionTable.PSEdition -eq 'Desktop' -or $IsWindows) {
        'Windows'
    } elseif ($IsLinux) {
        'Linux'
    } elseif ($IsMacOS) {
        'macOS'
    } else {
        'Unknown'
    }

    $EffectiveUid = $null
    $Method = 'None'
    try {
        if ($Platform -eq 'Windows') {
            $Method = 'WindowsPrincipal'
            $Identity = [Security.Principal.WindowsIdentity]::GetCurrent()
            try {
                $Principal = [Security.Principal.WindowsPrincipal]::new($Identity)
                $IsElevated = $Principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
            } finally {
                $Identity.Dispose()
            }
            $Reason = if ($IsElevated) {
                'The Administrators role is enabled in the current token.'
            } else {
                'The Administrators role is not enabled in the current token.'
            }
        } elseif ($Platform -in 'Linux', 'macOS') {
            if ($Platform -eq 'Linux') {
                # Uid fields are real, effective, saved and filesystem IDs, in that order.
                try {
                    $Path = 'Microsoft.PowerShell.Core\FileSystem::/proc/self/status'
                    $ProcStatus = Microsoft.PowerShell.Management\Get-Content -LiteralPath $Path -Raw -ReadCount 1 -ErrorAction Stop
                    # Array matches leave $Matches unchanged, potentially reusing a caller's capture.
                    if ($ProcStatus -is [string] -and $ProcStatus -match '(?m)^Uid:[ \t]+[0-9]+[ \t]+([0-9]+)[ \t]+[0-9]+[ \t]+[0-9]+$') {
                        $EffectiveUid = [uint32]$Matches[1]
                        $Method = '/proc/self/status'
                    }
                } catch {
                    if ($FullLanguage) {
                        $PSCmdlet.WriteVerbose('Unable to read the effective UID from procfs. Trying the system id command.')
                    }
                }
            }

            if ($null -eq $EffectiveUid) {
                # A fixed executable bypasses aliases and PATH. Process leaves $LASTEXITCODE intact.
                $Method = 'id -u'
                $IdPath = if ([IO.File]::Exists('/usr/bin/id')) { '/usr/bin/id' } else { '/bin/id' }
                $Process = Microsoft.PowerShell.Utility\New-Object -TypeName System.Diagnostics.Process -ErrorAction Stop
                try {
                    $Process.StartInfo = [Diagnostics.ProcessStartInfo]::new($IdPath, '-u')
                    $Process.StartInfo.UseShellExecute = $false
                    $Process.StartInfo.RedirectStandardOutput = $true
                    $Process.StartInfo.RedirectStandardError = $true
                    $null = $Process.Start()
                    $OutputTask = $Process.StandardOutput.ReadToEndAsync()
                    $null = $Process.StandardError.ReadToEndAsync()
                    if (-not $Process.WaitForExit(2000)) {
                        $Process.Kill()
                        throw 'The system id command timed out.'
                    }
                    if ($Process.ExitCode -ne 0 -or -not $OutputTask.Wait(2000) -or
                        $OutputTask.Result -notmatch '\A([0-9]+)\r?\n?\z') {
                        throw 'The system id command did not return a valid effective UID.'
                    }
                    $EffectiveUid = [uint32]$Matches[1]
                } finally {
                    $Process.Dispose()
                }
            }

            $IsElevated = $EffectiveUid -eq 0
            $Reason = "The effective UID is $EffectiveUid. Root has UID 0."
        } else {
            throw 'Unsupported platform.'
        }
        $Status = if ($IsElevated) { 'Elevated' } else { 'NotElevated' }
    } catch {
        $Status = 'Unknown'
        $IsElevated = $false
        $Reason = "Unable to determine elevation on $Platform. $($_.Exception.Message)"
    }

    $Message = "$Platform ($Method) - $Reason"
    if ($FullLanguage) {
        $PSCmdlet.WriteVerbose($Message)
    } else {
        Microsoft.PowerShell.Utility\Write-Verbose $Message
    }
    if ($Detailed) {
        $Properties = [ordered]@{
            IsElevated   = $IsElevated
            Status       = $Status
            Platform     = $Platform
            Method       = $Method
            Reason       = $Reason
            EffectiveUid = $EffectiveUid
        }
        if ($FullLanguage) {
            return [PSCustomObject]$Properties
        }
        return Microsoft.PowerShell.Utility\New-Object -TypeName PSObject -Property $Properties
    }
    return $IsElevated
}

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
