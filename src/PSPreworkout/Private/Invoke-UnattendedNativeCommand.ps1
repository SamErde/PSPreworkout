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
