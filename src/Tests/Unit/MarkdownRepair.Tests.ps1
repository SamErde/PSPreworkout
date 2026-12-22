BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    . "$PSScriptRoot/../../MarkdownRepair.ps1"
    $Page = "$TestDrive/Get-Demo.md"
}

Describe 'PlatyPS common parameter repair' {
    BeforeEach {
        Set-Content -LiteralPath $Page -Value @'
Get-Demo [-ProgressAction <ActionPreference>] [<CommonParameters>]

### -ProgressAction
Set the progress preference.

### CommonParameters
This cmdlet supports the common parameters: -Debug, -Verbose.
'@
    }

    It 'previews <Command> without writing the file' -ForEach @(
        @{ Command = 'Remove-CommonParameterFromMarkdown' }
        @{ Command = 'Add-MissingCommonParameterToMarkdown' }
        @{ Command = 'Repair-PlatyPSMarkdown' }
    ) {
        $Original = (Get-FileHash -LiteralPath $Page).Hash
        & $Command -Path $Page -WhatIf
        (Get-FileHash -LiteralPath $Page).Hash | Should -Be $Original
    }

    It 'repairs each page without prompting and keeps the common parameter documented' {
        $Other = "$TestDrive/Get-Other.md"
        Copy-Item -LiteralPath $Page -Destination $Other
        $ConfirmPreference = 'Low'
        Repair-PlatyPSMarkdown -Path $Page, $Other -Confirm:$false
        foreach ($File in $Page, $Other) {
            $Text = Get-Content -LiteralPath $File -Raw
            $Text | Should -Match 'Get-Demo \[<CommonParameters>\]'
            $Text | Should -Not -Match '### -ProgressAction'
            $Text | Should -Match 'common parameters: .*?-ProgressAction'
        }
    }
}
