function Get-InstalledFontName {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $fonts = [System.Drawing.Text.InstalledFontCollection]::new()
    try {
        foreach ($family in $fonts.Families) {
            try {
                $family.Name
            } finally {
                $family.Dispose()
            }
        }
    } finally {
        $fonts.Dispose()
    }
}

Register-ArgumentCompleter -CommandName Set-ConsoleFont, Initialize-PSEnvironmentConfiguration -ParameterName Font -ScriptBlock {
    if ((Get-PSPreworkoutPlatform) -ne 'Windows') {
        return
    }

    # PowerShell wraps a quoted prefix in one pair of quotes and decodes embedded quotes.
    $prefix = [string]$args[2]
    if ($prefix.Length -ge 2 -and $prefix[0] -in "'", '"' -and $prefix[-1] -eq $prefix[0]) {
        $prefix = $prefix.Substring(1, $prefix.Length - 2)
    }
    try {
        Get-InstalledFontName |
            Where-Object {
                $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -and
                $_ -match 'Mono|Courier|Consolas|Fixed|Console|Terminal|Nerd Font|\bNFP?\b'
            } |
            Sort-Object -Unique |
            ForEach-Object {
                $escaped = [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($_)
                [System.Management.Automation.CompletionResult]::new("'$escaped'", $_, 'ParameterValue', $_)
            }
    } catch {
        # Font discovery is optional. Manual font names still work without System.Drawing.
        return
    }
}
