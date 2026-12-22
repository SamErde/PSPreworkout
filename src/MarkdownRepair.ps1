<#
.SYNOPSIS
    Repair PlatyPS generated markdown files.
.NOTES
    This file is temporarily required to handle platyPS help generation.
        https://github.com/PowerShell/platyPS/issues/595
    This is a result of a breaking change introduced in PowerShell 7.4.0:
        https://learn.microsoft.com/en-us/powershell/scripting/whats-new/what-s-new-in-powershell-74?view=powershell-7.4
        Breaking Changes: Added the ProgressAction parameter to the Common Parameters
    modified from source: https://github.com/PowerShell/platyPS/issues/595#issuecomment-1820971702
#>

function Remove-CommonParameterFromMarkdown {
    <#
    .SYNOPSIS
        Remove a PlatyPS generated parameter block.
    .DESCRIPTION
        Removes parameter block for the provided parameter name from the markdown file provided.
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string[]]
        $Path,

        [Parameter(Mandatory = $false)]
        [string[]]
        $ParameterName = @('ProgressAction')
    )
    $ErrorActionPreference = 'Stop'
    foreach ($p in $Path) {
        $content = (Get-Content -LiteralPath $p -Raw).TrimEnd()
        $updateFile = $false
        foreach ($param in $ParameterName) {
            if (-not ($Param.StartsWith('-'))) {
                $param = "-$($param)"
            }
            # Remove the parameter block
            $pattern = "(?m)^### $param\r?\n[\S\s]*?(?=#{2,3}?)"
            $newContent = $content -replace $pattern, ''
            # Remove the parameter from the syntax block
            $pattern = " \[$param\s?.*?]"
            $newContent = $newContent -replace $pattern, ''
            if ($null -ne (Compare-Object -ReferenceObject $content -DifferenceObject $newContent)) {
                Write-Verbose "Removing $param from $p"
                # Update file content
                $content = $newContent
                $updateFile = $true
            }
        }
        # Save file if content has changed
        if ($updateFile -and $PSCmdlet.ShouldProcess($p, 'Remove common parameter sections from Markdown')) {
            $newContent | Out-File -Encoding utf8 -LiteralPath $p -Confirm:$false
            Write-Verbose "Updated file: $p"
        }
    }
    return
}

function Add-MissingCommonParameterToMarkdown {
    # .SYNOPSIS
    # Include missing parameters in the common parameter list.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string[]]
        $Path,

        [Parameter(Mandatory = $false)]
        [string[]]
        $ParameterName = @('ProgressAction')
    )
    $ErrorActionPreference = 'Stop'
    foreach ($p in $Path) {
        $content = (Get-Content -LiteralPath $p -Raw).TrimEnd()
        $updateFile = $false
        foreach ($NewParameter in $ParameterName) {
            if (-not ($NewParameter.StartsWith('-'))) {
                $NewParameter = "-$($NewParameter)"
            }
            $pattern = '(?m)^This cmdlet supports the common parameters:(.+?)\.'
            # Windows PowerShell 5.1 treats a script block passed to -replace as literal text.
            [System.Text.RegularExpressions.MatchEvaluator]$replacement = {
                param($ParameterMatch)
                $Params = $ParameterMatch.Groups[1].Value -split ' '
                $CommonParameters = @()
                foreach ($CommonParameter in $Params) {
                    if ($CommonParameter.StartsWith('-')) {
                        if ($CommonParameter.EndsWith(',')) {
                            $CleanParam = $CommonParameter.Substring(0, $CommonParameter.Length - 1)
                        } elseif ($p.EndsWith('.')) {
                            $CleanParam = $CommonParameter.Substring(0, $CommonParameter.Length - 1)
                        } else {
                            $CleanParam = $CommonParameter
                        }
                        $CommonParameters += $CleanParam
                    }
                }
                if ($NewParameter -notin $CommonParameters) {
                    $CommonParameters += $NewParameter
                }
                $CommonParameters[-1] = "and $($CommonParameters[-1]). "
                return 'This cmdlet supports the common parameters: ' + (($CommonParameters | Sort-Object) -join ', ')
            }
            $newContent = [regex]::Replace($content, $pattern, $replacement, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
            if ($null -ne (Compare-Object -ReferenceObject $content -DifferenceObject $newContent)) {
                Write-Verbose "Adding $NewParameter to $p"
                $updateFile = $true
                $content = $newContent
            }
        }
        # Save file if content has changed
        if ($updateFile -and $PSCmdlet.ShouldProcess($p, 'Update the common parameter list in Markdown')) {
            $newContent | Out-File -Encoding utf8 -LiteralPath $p -Confirm:$false
            Write-Verbose "Updated file: $p"
        }
    }
    return
}

function Repair-PlatyPSMarkdown {
    # .SYNOPSIS
    # Move common parameters out of the generated command syntax and parameter sections.
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string[]]
        $Path,

        [Parameter()]
        [string[]]
        $ParameterName = @('ProgressAction')
    )
    $ErrorActionPreference = 'Stop'
    foreach ($File in $Path) {
        if ($PSCmdlet.ShouldProcess($File, 'Repair PlatyPS common parameters')) {
            Remove-CommonParameterFromMarkdown -Path $File -ParameterName $ParameterName -Confirm:$false
            Add-MissingCommonParameterToMarkdown -Path $File -ParameterName $ParameterName -Confirm:$false
        }
    }
}
