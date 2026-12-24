function Set-ClassicConsoleFont {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [ValidatePattern('\S')]
        [string]$Font,

        # Keep Yes to All and No to All scoped to the entire calling command.
        [Parameter(Mandatory)]
        [System.Management.Automation.PSCmdlet]$Caller
    )

    if ((Get-PSPreworkoutPlatform) -ne 'Windows') {
        Write-Information 'Setting the console font is only supported on Windows.' -InformationAction Continue
        return
    }

    $root = 'HKCU:\Console'
    $exists = Test-Path -LiteralPath $root -ErrorAction Stop
    $targets = @(
        $root
        if ($exists) {
            # %%Startup stores terminal delegation settings.
            Get-ChildItem -LiteralPath $root -ErrorAction Stop |
                Where-Object { $_.PSChildName -ne '%%Startup' } |
                Select-Object -ExpandProperty PSPath
        }
    )

    foreach ($target in $targets) {
        if ($Caller.ShouldProcess($target, "Set console font to $Font")) {
            if (-not $exists) {
                $null = New-Item -Path $root -Confirm:$false -ErrorAction Stop
            }
            Set-ItemProperty -LiteralPath $target -Name FaceName -Value $Font -Confirm:$false -ErrorAction Stop
            Write-Verbose "Set console font to '$Font' on $target."
        }
    }
}
