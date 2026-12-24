function Edit-PSReadLineHistoryFile {
    <#
    .SYNOPSIS
    Edit the PSReadLine history file.

    .DESCRIPTION
    Opens the history file configured in PSReadLine. This can be useful for removing commands from future history-based
    suggestions. The command uses the VS Code launcher when the code command is available. Otherwise, it uses the
    system's default file handler.

    .EXAMPLE
    Edit-PSReadLineHistoryFile
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Edit-PSReadLineHistoryFile')]
    [Alias('Edit-HistoryFile')]
    param ()

    begin {
        # Send non-identifying usage statistics to PostHog.
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys
    }

    process {
        try {
            $historyFilePath = (Get-PSReadLineOption -ErrorAction Stop).HistorySavePath
        } catch {
            throw [System.InvalidOperationException]::new("Failed to read the PSReadLine history settings. $($_.Exception.Message)", $_.Exception)
        }
        if ([string]::IsNullOrWhiteSpace($historyFilePath)) {
            throw 'PSReadLine did not provide a history file path. Check its HistorySavePath setting.'
        }

        $code = Get-Command -Name code -ErrorAction Ignore
        if ($code) {
            try {
                Invoke-PSPreworkoutEditorLauncher -Command $code -Argument $historyFilePath
            } catch {
                throw [System.InvalidOperationException]::new("Failed to open the PSReadLine history file in VS Code. $($_.Exception.Message)", $_.Exception)
            }
        } else {
            try {
                Start-Process -FilePath $historyFilePath -ErrorAction Stop
            } catch {
                throw [System.InvalidOperationException]::new("Failed to open the PSReadLine history file with the default file handler. $($_.Exception.Message)", $_.Exception)
            }
        }
    }
} # end function Edit-PSReadLineHistoryFile
