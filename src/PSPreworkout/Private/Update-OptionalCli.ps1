function Update-OptionalCli {
    <#
    .SYNOPSIS
    Updates an optional command-line tool.

    .DESCRIPTION
    Updates GitHub CLI extensions or GitHub Copilot CLI when the tool is installed.

    .PARAMETER CommandName
    The optional tool to check and update.

    .OUTPUTS
    None
    #>

    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('gh', 'copilot')]
        [string]$CommandName
    )

    switch ($CommandName) {
        'gh' {
            $CurrentOperation = 'Updating GitHub CLI Extensions'
            $DisplayName = "[7] $CurrentOperation"
            $PercentComplete = 90
            $TargetName = 'GitHub CLI extensions'
            $ActionName = 'Upgrade all installed extensions'
            $Arguments = @('extension', 'upgrade', '--all')
            $FailureMessage = 'GitHub CLI extension upgrade'
        }
        'copilot' {
            $CurrentOperation = 'Updating GitHub Copilot CLI'
            $DisplayName = "[8] $CurrentOperation"
            $PercentComplete = 95
            $TargetName = 'GitHub Copilot CLI'
            $ActionName = 'Update installed CLI'
            $Arguments = @('update')
            $FailureMessage = 'GitHub Copilot CLI update'
        }
    }

    if (-not (Test-PSPreworkoutCommand -Name $CommandName)) {
        Write-Verbose "$DisplayName was skipped because $CommandName was not found."
        return
    }

    Write-Information $DisplayName -InformationAction Continue
    Write-UpdateAllTheThingsProgress -CurrentOperation $CurrentOperation -PercentComplete $PercentComplete
    if ($PSCmdlet.ShouldProcess($TargetName, $ActionName)) {
        Invoke-UpdateNativeCommand -Name $CommandName -ArgumentList $Arguments -FailureMessage $FailureMessage
    }
}
