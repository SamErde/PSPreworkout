function Invoke-PSPreworkoutEditorLauncher {
    <#
    .SYNOPSIS
    Invokes a resolved editor launcher and checks for a launch failure.
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [System.Management.Automation.CommandInfo]$Command,

        [Parameter(Mandatory)]
        [string]$Argument
    )

    $resolvedCommand = if ($Command -is [System.Management.Automation.AliasInfo]) { $Command.ResolvedCommand } else { $Command }
    $isApplication = $resolvedCommand -is [System.Management.Automation.ApplicationInfo]

    # Catch native exit errors where enabled without changing normal PowerShell or legacy stderr handling.
    if ($isApplication -and (Get-Variable -Name PSNativeCommandUseErrorActionPreference -ValueOnly -ErrorAction Ignore)) {
        $ErrorActionPreference = 'Stop'
    }

    # Asynchronous Windows GUI launches can succeed without updating LASTEXITCODE.
    & $Command $Argument
    if ($?) {
        return
    }

    if (-not $isApplication) {
        throw 'The launcher reported a failure.'
    }
    if ($LASTEXITCODE -ne 0) {
        throw "The launcher returned exit code $LASTEXITCODE."
    }
}
