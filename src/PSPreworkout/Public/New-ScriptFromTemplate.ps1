function New-ScriptFromTemplate {
    <#
        .SYNOPSIS
        Create a new advanced function from a template.

        .DESCRIPTION
        Creates a UTF-8 script named after the function, such as Get-Demo.ps1.
        Supply a complete name or a verb and noun. The command fills in comment-based help
        and an optional alias. It overwrites an existing file. Use -WhatIf to preview the write.

        .PARAMETER Name
        The name of the new function to create. It is recommended to use ApprovedVerb-Noun for names.

        .PARAMETER Verb
        The verb to use for the function name.

        .PARAMETER Noun
        The noun to use for the function name.

        .PARAMETER Synopsis
        A synopsis of the new function.

        .PARAMETER Description
        A description of the new function.

        .PARAMETER Alias
        Optionally define an alias for the new function.

        .PARAMETER Author
        Name of the author of the script. Defaults to the Git user.name setting, falling back to the current user name.

        .PARAMETER Path
        An existing directory for the script. The default is the current directory.

        .PARAMETER SkipValidation
        Skip the approved verb check and script analysis. By default, the command requires
        PSScriptAnalyzer and reports findings before writing the file.

        .EXAMPLE
        New-ScriptFromTemplate -Name 'Get-Demo' -Synopsis 'Get a demo.' -Description 'This function gets a demo.' -Alias 'Get-Sample'

        .EXAMPLE
        New-ScriptFromTemplate -Verb Get -Noun Something -Author 'Sam Erde'

    #>

    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/New-ScriptFromTemplate')]
    #[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Making it pretty.')]
    [Alias('New-Script')]
    param (
        # The name of the new function.
        [Parameter(Mandatory, ParameterSetName = 'Named', Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Name,

        # The verb to use for the function name.
        [Parameter(Mandatory, ParameterSetName = 'VerbNoun', Position = 0)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Verb,

        # The noun to use for the function name.
        [Parameter(Mandatory, ParameterSetName = 'VerbNoun', Position = 1)]
        [ValidateNotNullOrEmpty()]
        [string]
        $Noun,

        # Synopsis of the new function.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]
        $Synopsis,

        # Description of the new function.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]
        $Description,

        # Optional alias for the new function.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]
        $Alias,

        # Name of the author of the script
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]
        $Author,

        # Parameter name(s) to include
        #[Parameter()]
        #[ValidateNotNullOrEmpty()]
        #[string[]]
        #$Parameter,

        # Path of the directory to save the new function in.
        [Parameter()]
        [ValidateScript({ Test-Path -Path $_ -PathType Container })]
        [string]
        $Path,

        # Optionally skip validation checks.
        [Parameter()]
        [switch]
        $SkipValidation
    )

    # Send non-identifying usage statistics to PostHog.
    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    if ($PSBoundParameters.ContainsKey('Verb') -and -not $SkipValidation -and $Verb -notin (Get-Verb).Verb) {
        Write-Warning "`"$Verb`" is not an approved verb. Please run `"Get-Verb`" to see a list of approved verbs."
        break
    }

    if ($PSBoundParameters.ContainsKey('Verb') -and $PSBoundParameters.ContainsKey('Noun')) {
        $Name = "$Verb-$Noun"
    }

    if ($PSBoundParameters.ContainsKey('Name') -and -not $SkipValidation -and
        $Name -match '\w-\w' -and $Name.Split('-')[0] -notin (Get-Verb).Verb ) {
        Write-Warning "It looks like you are not using an approved verb: `"$($Name.Split('-')[0]).`" Please run `"Get-Verb`" to see a list of approved verbs."
    }

    # Set the script path and filename. Use current directory if no path specified.
    if (Test-Path -Path $Path -PathType Container) {
        $ScriptPath = [System.IO.Path]::Combine($Path, "$Name.ps1")
    } else {
        $ScriptPath = ".\$Name.ps1"
    }

    # Attempt to set the author name from the user's Git config or from the identity of the currently logged in user.
    if (-not $PSBoundParameters.ContainsKey('Author') ) {
        $Author = if ( (git config user.name).Length -gt 0 ) {
            git config user.name
        } else {
            [System.Environment]::UserName
        }
        Write-Verbose "Using author name: $Author"
    }

    # Create the function builder string builder and function body string.
    $FunctionBuilder = [System.Text.StringBuilder]::New()
    try {
        # The function lives under Public in source and in the root .psm1 in release ZIPs.
        $ModuleRoot = if ($MyInvocation.MyCommand.Module) {
            $MyInvocation.MyCommand.Module.ModuleBase
        } else {
            # Standalone dot-sourcing has no module metadata.
            Split-Path -Path $PSScriptRoot -Parent
        }
        $TemplatePath = Join-Path -Path $ModuleRoot -ChildPath 'Resources/ScriptTemplate.txt'
        $FunctionBody = Get-Content -LiteralPath $TemplatePath -Raw -ErrorAction Stop
    } catch {
        throw "Failed to read script template: $_"
    }

    # Replace template placeholders with strings from parameter inputs.
    $FunctionBody = $FunctionBody -replace 'New-Function', $Name
    $FunctionBody = $FunctionBody -replace '__SYNOPSIS__', $Synopsis
    $FunctionBody = $FunctionBody -replace '__DESCRIPTION__', $Description
    $FunctionBody = $FunctionBody -replace '__DATE__', (Get-Date -Format 'yyyy-MM-dd')
    $FunctionBody = $FunctionBody -replace '__AUTHOR__', $Author
    # Set an alias for the new function if one is given in parameters.
    if ($PSBoundParameters.ContainsKey('Alias')) {
        $FunctionBody = $FunctionBody -replace '__ALIAS__', "[Alias(`'$Alias`')]"
    } else {
        $FunctionBody = $FunctionBody -replace '__ALIAS__', ''
    }

    # Write the function body to the string builder.
    [void]$FunctionBuilder.Append($FunctionBody)

    # Analyze the script for common issues.
    if (-not $SkipValidation) {
        $Analysis = Invoke-ScriptAnalyzer -ScriptDefinition $FunctionBuilder.ToString() -IncludeDefaultRules -ErrorAction Stop
        if ($Analysis.Count -gt 0) {
            Write-Warning 'Script analysis found issues:'
            $Analysis | Format-Table -AutoSize
        }
    }

    # Create the new file.
    if ($PSCmdlet.ShouldProcess($ScriptPath, 'Create script from template')) {
        try {
            $FunctionBuilder.ToString() | Out-File -FilePath $ScriptPath -Encoding utf8 -Force -ErrorAction Stop
            Write-Verbose "Script created successfully: $ScriptPath"
        } catch {
            throw "Failed to create script file '$ScriptPath': $_"
        }
    }

} # end function New-ScriptFromTemplate
