[CmdletBinding(DefaultParameterSetName = 'Build')]
param (
    # Type of version level update
    [Parameter(ParameterSetName = 'Build', Position = 0)]
    [ValidateSet('Major', 'Minor', 'Patch')]
    [string]
    $VersionLevel,

    # Custom version declaration
    [Parameter(ParameterSetName = 'Build')]
    [version]
    $CustomVersion,

    # Publish the script
    [Parameter(ParameterSetName = 'Build')]
    [switch]
    $Publish,

    # Destination for the generated standalone script
    [Parameter(ParameterSetName = 'Build')]
    [ValidateNotNullOrEmpty()]
    [string]
    $OutputPath,

    # Return the ordered source files without building or publishing.
    [Parameter(Mandatory, ParameterSetName = 'ListSourcePaths')]
    [switch]
    $ListSourcePaths
)

$ScriptsRoot = if ($PSScriptRoot) {
    $PSScriptRoot
} else {
    $PWD.Path
}

$RepositoryRoot = [System.IO.Path]::GetFullPath((Join-Path -Path $ScriptsRoot -ChildPath '..'))
$ModuleRoot = Join-Path -Path $RepositoryRoot -ChildPath 'src\PSPreworkout'
$ScriptInfoPath = Join-Path -Path $ScriptsRoot -ChildPath 'Update-AllTheThings_ScriptInfo.ps1'
$UpdateCommandPath = Join-Path -Path $ModuleRoot -ChildPath 'Public\Update-AllTheThings.ps1'

if (-not $PSBoundParameters.ContainsKey('OutputPath')) {
    $OutputPath = Join-Path -Path $ScriptsRoot -ChildPath 'Update-AllTheThings.ps1'
}

$SourcePaths = @(
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Test-PSPreworkoutCommand.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Get-PSPreworkoutPlatform.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Write-UpdateAllTheThingsProgress.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Invoke-UpdateNativeCommand.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Get-CimOperatingSystemCaption.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Get-WmiOperatingSystemCaption.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Get-WindowsOperatingSystemCaption.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Read-WinGetServerChoice.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Invoke-WinGetUpgrade.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Invoke-GitHubCliExtensionUpgrade.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Invoke-GitHubCopilotCliUpdate.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Set-UpdateRepositoryTrust.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Update-PowerShellArtifact.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Update-WinGetPackage.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Update-LinuxPackage.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Update-MacOSPackage.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Update-OptionalCli.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Private\Update-ChocolateyPackage.ps1')
    (Join-Path -Path $ModuleRoot -ChildPath 'Public\Test-IsElevated.ps1')
    $UpdateCommandPath
)

# Even -ListSourcePaths:$false selects the read-only parameter set.
if ($PSCmdlet.ParameterSetName -eq 'ListSourcePaths') {
    return $SourcePaths
}

$ScriptInfoContent = Get-Content -LiteralPath $ScriptInfoPath -Raw
$UpdateCommandContent = Get-Content -LiteralPath $UpdateCommandPath -Raw
$NewLine = [string][char]13 + [string][char]10

$VersionAtLineEnd = '\d+\.\d+\.\d+(?=[ \t]*\r?$)'
$BannerPattern = [regex]"(?m)\bv($VersionAtLineEnd)"
$HelpPattern = [regex]"(?m)^([ \t]*Version:[ \t]+)$VersionAtLineEnd"
$ScriptInfoPattern = [regex]"(?m)^(\.VERSION[ \t]+)$VersionAtLineEnd"

$BannerMatches = $BannerPattern.Matches($UpdateCommandContent)
if ($BannerMatches.Count -ne 1) {
    throw "Expected one banner version in '$UpdateCommandPath'."
}
if ($HelpPattern.Matches($UpdateCommandContent).Count -ne 1) {
    throw "Expected one Version field in the command help in '$UpdateCommandPath'."
}
if ($ScriptInfoPattern.Matches($ScriptInfoContent).Count -ne 1) {
    throw "Expected one .VERSION declaration in '$ScriptInfoPath'."
}

$CurrentVersion = [version]$BannerMatches[0].Groups[1].Value

if ($CustomVersion) {
    $NewVersion = $CustomVersion
} else {
    switch ($VersionLevel) {
        'Major' {
            $NewVersion = [version]::new($CurrentVersion.Major + 1, 0, 0)
        }
        'Minor' {
            $NewVersion = [version]::new($CurrentVersion.Major, $CurrentVersion.Minor + 1, 0)
        }
        'Patch' {
            $NewVersion = [version]::new($CurrentVersion.Major, $CurrentVersion.Minor, $CurrentVersion.Build + 1)
        }
        default {
            $NewVersion = $CurrentVersion
        }
    }
}

$ScriptInfoContent = $ScriptInfoPattern.Replace($ScriptInfoContent, '${1}' + $NewVersion)
$UpdateCommandContent = $BannerPattern.Replace($UpdateCommandContent, "v$NewVersion")
$UpdateCommandContent = $HelpPattern.Replace($UpdateCommandContent, '${1}' + $NewVersion)

$GeneratedParts = @(($ScriptInfoContent -replace "`r`n?|\n", $NewLine).TrimEnd())
foreach ($SourcePath in $SourcePaths) {
    if ($SourcePath -eq $UpdateCommandPath) {
        $GeneratedParts += ($UpdateCommandContent -replace "`r`n?|\n", $NewLine).TrimEnd()
    } else {
        $SourceContent = Get-Content -LiteralPath $SourcePath -Raw
        $GeneratedParts += ($SourceContent -replace "`r`n?|\n", $NewLine).TrimEnd()
    }
}

$GeneratedContent = ($GeneratedParts -join ($NewLine + $NewLine)) + $NewLine
$Utf8NoBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText($OutputPath, $GeneratedContent, $Utf8NoBom)

if ($Publish) {
    if (-not $env:POWERSHELLGALLERY_KEY) {
        throw 'POWERSHELLGALLERY_KEY environment variable is not set.'
    }

    Publish-Script -Path $OutputPath -NuGetApiKey $env:POWERSHELLGALLERY_KEY -ErrorAction Stop
}
