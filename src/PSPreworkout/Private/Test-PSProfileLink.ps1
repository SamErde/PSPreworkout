function Test-PSProfileLink {
    # PowerShell can report Exists = true for a dangling link. Inspect each target
    # explicitly so a missing target can be distinguished from an access failure.
    [CmdletBinding()]
    [OutputType([bool])]
    param (
        [Parameter(Mandatory)]
        [IO.FileInfo]$File
    )

    $item = $File
    $visited = [System.Collections.Generic.HashSet[string]]::new()
    while ($item.LinkType -eq 'SymbolicLink') {
        if (-not $visited.Add($item.FullName) -or $visited.Count -gt 40) {
            throw [IO.IOException]::new("Circular or excessively long symbolic link chain at '$($File.FullName)'.")
        }

        # Target is also available in Windows PowerShell 5.1.
        $target = [string]$item.Target
        if (-not $target) {
            throw [IO.IOException]::new("Cannot read the symbolic link target of '$($item.FullName)'.")
        }
        $target = [IO.Path]::Combine($item.DirectoryName, $target)
        # On Unix, 'folder/..' depends on whether folder exists and where it links.
        # PowerShell otherwise simplifies the path before the filesystem sees it.
        if ([IO.Path]::DirectorySeparatorChar -eq '/' -and $target.Contains('/../')) {
            $base = '/'
            foreach ($part in $target.Split('/')) {
                if ($part -ne '..') {
                    $base = [IO.Path]::Combine($base, $part)
                    continue
                }
                $directory = Get-PSProfileItem -LiteralPath $base -ErrorAction Stop
                if ($directory -isnot [IO.DirectoryInfo]) {
                    return $false
                }
                if ($directory.LinkType -eq 'SymbolicLink') {
                    if ($directory.PSObject.Methods['ResolveLinkTarget']) {
                        $directory = $directory.ResolveLinkTarget($true)
                    } else {
                        $physical = [IO.Path]::Combine($directory.Parent.FullName, [string]$directory.Target)
                        $directory = Get-PSProfileItem -LiteralPath $physical -ErrorAction Stop
                    }
                }
                $base = if ($directory.Parent) { $directory.Parent.FullName } else { '/' }
            }
            $target = $base
        }
        $item = Get-PSProfileItem -LiteralPath $target -ErrorAction Stop
        if ($null -eq $item) {
            return $false
        }
        if ($item -isnot [IO.FileInfo]) {
            throw [IO.IOException]::new("The target of '$($File.FullName)' is not a file.")
        }
    }
    return $true
}
