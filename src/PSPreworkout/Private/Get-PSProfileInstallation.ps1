function Get-PSProfileInstallation {
    # Find PowerShell homes without invoking executables or searching the user's PATH.
    [CmdletBinding()]
    param (
        [string]$Edition,
        [string]$Platform
    )

    if ($Edition -eq $PSVersionTable.PSEdition) {
        [PSCustomObject]@{ Directory = $PSHOME; Installed = $true }
    }

    if ($Edition -eq 'Desktop') {
        $executable = 'powershell.exe'
        $candidates = foreach ($system in 'System32', 'SysWOW64') {
            [IO.Path]::Combine($env:SystemRoot, $system, 'WindowsPowerShell', 'v1.0')
        }
    } else {
        $executable = if ($Platform -eq 'Windows') { 'pwsh.exe' } else { 'pwsh' }
        $roots = switch ($Platform) {
            'Windows' {
                foreach ($base in $env:ProgramW6432, $env:ProgramFiles, ${env:ProgramFiles(x86)}) {
                    if ($base) {
                        [IO.Path]::Combine($base, 'PowerShell')
                    }
                }
            }
            'Linux' { '/opt/microsoft/powershell' }
            'macOS' { '/usr/local/microsoft/powershell' }
        }

        $candidates = @(
            foreach ($root in ($roots | Select-Object -Unique)) {
                if (Test-Path -LiteralPath $root -PathType Container) {
                    Get-ChildItem -LiteralPath $root -Directory |
                        Where-Object { $_.Name -match '^7(\.\d+)*(-preview|-lts)?$' } |
                        Select-Object -ExpandProperty FullName
                }
            }

            if ($Platform -eq 'Windows') {
                foreach ($key in 'HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node', 'HKCU:\SOFTWARE') {
                    $registered = "$key\Microsoft\PowerShellCore\InstalledVersions"
                    if (Test-Path -LiteralPath $registered) {
                        foreach ($entry in Get-ChildItem -LiteralPath $registered) {
                            $entry.GetValue('InstallLocation')
                        }
                    }
                }
            } elseif ($Platform -eq 'Linux') {
                '/snap/powershell/current/opt/powershell'
                '/snap/powershell-preview/current/opt/powershell'
            }
        )
    }

    # A removed installation can leave working profile scripts behind.
    foreach ($directory in $candidates) {
        if ($directory -and [IO.Path]::IsPathRooted($directory) -and
            (Test-Path -LiteralPath $directory -PathType Container)) {
            try {
                $launcher = Get-PSProfileItem -LiteralPath ([IO.Path]::Combine($directory, $executable)) -ErrorAction Stop
                $installed = $launcher -is [IO.FileInfo] -and (Test-PSProfileLink -File $launcher -ErrorAction Stop)
            } catch {
                $PSCmdlet.WriteError($_)
                $installed = $false
            }
            [PSCustomObject]@{ Directory = $directory; Installed = $installed }
        }
    }
}
