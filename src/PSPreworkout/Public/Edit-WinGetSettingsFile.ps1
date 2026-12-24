function Edit-WinGetSettingsFile {
    <#
    .SYNOPSIS
    Edit the WinGet settings file.

    .DESCRIPTION
    Runs winget settings to open the WinGet settings file. WinGet creates the file if it does not already exist.
    WinGet must be available in the current session. The command reports a nonzero WinGet exit code as an error.

    .EXAMPLE
    Edit-WinGetSettingsFile
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Edit-WinGetSettingsFile')]
    param ()

    # Send non-identifying usage statistics to PostHog.
    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    $winGet = Get-Command -Name winget -ErrorAction Ignore
    if (-not $winGet) {
        throw 'WinGet was not found. Install or update App Installer and make sure winget is available in this session.'
    }

    try {
        Invoke-PSPreworkoutEditorLauncher -Command $winGet -Argument 'settings'
    } catch {
        throw [System.InvalidOperationException]::new("Failed to open WinGet settings. $($_.Exception.Message)", $_.Exception)
    }
} # end function Edit-WinGetSettingsFile
