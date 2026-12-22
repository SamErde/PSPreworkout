BeforeAll {
    $env:PSPREWORKOUT_DISABLE_TELEMETRY = '1'
    $Sync = "$TestDrive/src/Sync-CommandExamples.ps1"
    $Page = "$TestDrive/docs/Get-Demo.md"
    $Site = "$TestDrive/site"
    $Html = "$Site/Get-Demo/index.html"
    $Module = "$TestDrive/src/PSPreworkout"
    $null = New-Item -ItemType Directory -Path "$Module/Public", "$TestDrive/docs", "$Site/Get-Demo" -Force
    Copy-Item -LiteralPath "$PSScriptRoot/../../Sync-CommandExamples.ps1" -Destination $Sync
    Set-Content "$Module/PSPreworkout.psd1" "@{ FunctionsToExport = @('Get-Demo') }"
    Set-Content "$Module/Public/Get-Demo.ps1" @'
function Get-Demo {
    <#
    .EXAMPLE
    $Value = '<demo>'
    Get-Demo $Value

    Keep this explanation outside the fence.
    #>
    param($Value)
}
'@
}

Describe 'Published command examples' {
    BeforeEach {
        Set-Content $Page @'
---
title: Get-Demo
---
# Get-Demo
## EXAMPLES
## PARAMETERS
'@
        Set-Content $Html @'
<h1>Get-Demo</h1>
<h2 id="examples">EXAMPLES</h2>
<pre><code><span>$Value</span> = '&lt;demo&gt;'
Get-Demo $Value</code></pre>
<h2 id="parameters">PARAMETERS</h2>
'@
        & $Sync -Update
    }

    It 'retains multiline commands, literal variables and the explanation on repeated updates' {
        $Hash = (Get-FileHash $Page).Hash
        & $Sync -Update
        (Get-FileHash $Page).Hash | Should -Be $Hash
        (Get-Content $Page -Raw) | Should -Match '```\n\nKeep this explanation'
        { & $Sync -SitePath $Site } | Should -Not -Throw
    }

    It 'rejects a mention of the command without an invocation' {
        $Path = "$Module/Public/Get-Demo.ps1"
        $Original = Get-Content $Path -Raw
        try {
            Set-Content $Path ($Original.Replace('Get-Demo $Value', "'Get-Demo'"))
            { & $Sync -Update } | Should -Throw '*Check the example*'
        } finally {
            Set-Content $Path $Original -NoNewline
        }
    }

    It 'rejects an example hidden in an HTML comment' {
        $Content = (Get-Content $Html -Raw).Replace('<pre>', '<!--<pre>').Replace('</pre>', '</pre>-->')
        Set-Content $Html $Content
        { & $Sync -SitePath $Site } | Should -Throw '*rendered example count*'
    }

    It 'rejects an example moved outside its section' {
        Set-Content $Html ((Get-Content $Html -Raw).Replace('<pre>', '<h2>Other</h2><pre>'))
        { & $Sync -SitePath $Site } | Should -Throw '*rendered example count*'
    }

    It 'rejects an incomplete rendered command' {
        Set-Content $Html ((Get-Content $Html -Raw).Replace('Get-Demo $Value', 'Get-Demo'))
        { & $Sync -SitePath $Site } | Should -Throw '*Incorrect rendered example*'
    }

    It 'rejects duplicate headings even when written using Setext syntax' {
        Add-Content $Page -Value "`nAnother heading`n==============="
        Add-Content $Html -Value '<h1>Another heading</h1>'
        { & $Sync -SitePath $Site } | Should -Throw '*single rendered H1*'
    }

    It 'rejects <Problem> in curated help' -ForEach @(
        @{ Problem = 'a placeholder'; Text = '{{ Fill in the Description }}' }
        @{ Problem = 'an empty link'; Text = '[empty]()' }
        @{ Problem = 'a second H1'; Text = '# Another heading' }
    ) {
        Add-Content -LiteralPath $Page -Value $Text
        { & $Sync -SitePath $Site } | Should -Throw
    }
}
