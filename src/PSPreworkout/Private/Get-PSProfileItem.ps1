function Get-PSProfileItem {
    # Preserve access errors and keep ordinary absent files out of the caller's error history.
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [string]$LiteralPath
    )

    # Test-Path alone also returns false for an unavailable drive.
    $provider = $drive = $null
    $null = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($LiteralPath, [ref]$provider, [ref]$drive)
    if ($provider.Name -ne 'FileSystem') {
        throw [IO.IOException]::new("'$LiteralPath' is not a file system path.")
    }

    if (Test-Path -LiteralPath $LiteralPath -ErrorAction Stop) {
        try {
            Get-Item -LiteralPath $LiteralPath -Force -ErrorAction Stop
        } catch [System.Management.Automation.ItemNotFoundException] {
            # The file disappeared between Test-Path and Get-Item.
            return
        }
    }
}
