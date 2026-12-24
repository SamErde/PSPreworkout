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

    $process = [System.Diagnostics.Process]::Start($start)
    try {
        $process.StandardInput.Close()
        $process.StandardOutput.BaseStream.CopyTo([System.IO.Stream]::Null)
        $process.WaitForExit()
        return $process.ExitCode
    } finally {
        $process.Dispose()
    }
}
