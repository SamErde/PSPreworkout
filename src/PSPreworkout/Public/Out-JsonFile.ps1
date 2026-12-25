function Out-JsonFile {
    <#
    .SYNOPSIS
    Convert an object to JSON and write it to a file.

    .DESCRIPTION
    Writes one JSON document to a literal file path. A single input keeps its shape, including an array
    passed to -Object. Multiple pipeline records become an array in input order. An empty pipeline leaves
    the destination untouched.

    Without -FilePath, a simple variable passed directly to the command supplies the file name.
    Pipeline input and ambiguous expressions use Object.json in the current FileSystem location.

    .EXAMPLE
    $TestObject = [pscustomobject]@{ Name = 'Desk'; Stock = 3 }
    Out-JsonFile -Object $TestObject -FilePath (Join-Path $HOME 'TestObject.json')

    Writes $TestObject as JSON to "$HOME/TestObject.json".

    .EXAMPLE
    1, 2, 3 | Out-JsonFile -FilePath 'report[1].json'

    Writes the JSON array [1, 2, 3] to a file named report[1].json.

    .EXAMPLE
    $TestObject = @{ Order = @{ Item = @{ Name = 'Desk'; Stock = 3 } } }
    Out-JsonFile -Object $TestObject -Depth 4

    Writes $TestObject as JSON to TestObject.json in the current FileSystem location.

    .INPUTS
    System.Object. Pipe one or more objects to serialize to JSON.

    .OUTPUTS
    None. The command writes to a file and returns no output.

    .NOTES
    The command buffers pipeline input in memory. Emit distinct objects when values change between records.
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Out-JsonFile')]
    param (
        # The object to convert to JSON. Pass an array directly to preserve empty and single-element arrays.
        [Parameter(Mandatory, ValueFromPipeline, Position = 0)]
        [Object]
        $Object,

        # Depth of the entire JSON document, including the outer array for multiple records.
        # Accepts 0 through 100. The default is 2.
        [Parameter()]
        [ValidateRange(0, 100)]
        [Int32]
        $Depth = 2,

        # Literal file path in an existing directory. Any extension is allowed.
        # Relative paths use the current FileSystem location, even from another provider.
        # Existing files are overwritten after successful conversion.
        [Parameter(Position = 1)]
        [ValidateNotNullOrEmpty()]
        [string]
        $FilePath
    )

    begin {
        # Send non-identifying usage statistics to PostHog.
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

        if (!$FilePath) {
            $FilePath = 'Object.json'
            # Inspect the complete argument without evaluating the caller's expression.
            if ($PSBoundParameters.ContainsKey('Object') -and $MyInvocation.Statement) {
                $ast = [System.Management.Automation.Language.Parser]::ParseInput(
                    $MyInvocation.Statement, [ref]$null, [ref]$null
                )
                $command = $ast.EndBlock.Statements[0].PipelineElements[0]
                if ($command -is [System.Management.Automation.Language.CommandAst] -and
                    $command.GetCommandName() -in 'Out-JsonFile', 'PSPreworkout\Out-JsonFile') {
                    $binding = [System.Management.Automation.Language.StaticParameterBinder]::BindCommand($command)
                    $argument = $binding.BoundParameters['Object']
                    if ($argument -and $argument.Value.Extent.Text -match '^\$(\w+)$' -and
                        $Matches[1] -notin 'true', 'false') {
                        $FilePath = "$($Matches[1]).json"
                    }
                }
            }
        }

        # Anchor relative paths to the last FileSystem location, even when running from another provider.
        $paths = $ExecutionContext.SessionState.Path
        $location = Get-Location -PSProvider FileSystem
        $FilePath = $FilePath -replace '^(?:Microsoft\.PowerShell\.Core\\)?FileSystem::', ''
        # Reject directory syntax before normalization can turn 'file/.' into 'file'.
        if ($FilePath -match '(^|[\\/])\.{0,2}$') {
            throw 'FilePath must include a file name.'
        }
        if ($FilePath -match '^~([\\/]|$)') {
            $FilePath = $HOME + $FilePath.Substring(1)
        } elseif ($paths.CurrentLocation.Provider.Name -ne 'FileSystem' -and
            !$paths.IsPSAbsolute($FilePath, [ref]$null) -and $FilePath -notmatch '^[\\/]{2}') {
            # On Windows, a single leading separator starts at the drive root. Leave UNC paths intact.
            if ($FilePath -match '^[\\/]') {
                $basePath = if ($location.Drive) {
                    "$($location.Drive.Name):\"
                } else {
                    [System.IO.Path]::GetPathRoot($location.ProviderPath)
                }
            } else {
                $basePath = if ($location.Drive) { $location.Path } else { $location.ProviderPath }
            }
            $FilePath = Join-Path -Path $basePath -ChildPath $FilePath
        }

        $provider = $drive = $null
        $outFile = $paths.GetUnresolvedProviderPathFromPSPath($FilePath, [ref]$provider, [ref]$drive)
        # A caller-local drive may hide a different drive with the same name inside the module.
        if ($drive -and $location.Drive -and $drive.Name -eq $location.Drive.Name -and
            ![object]::ReferenceEquals($drive, $location.Drive)) {
            throw "Cannot resolve the current FileSystem drive '$($drive.Name)' in this scope."
        }
        if ($provider.Name -ne 'FileSystem' -or
            [string]::IsNullOrWhiteSpace([System.IO.Path]::GetFileName($outFile)) -or
            (Test-Path -LiteralPath $outFile -PathType Container)) {
            throw "Expected a FileSystem file path, got '$FilePath'."
        }

        $records = [System.Collections.Generic.List[object]]::new()
    }

    process {
        $records.Add($Object)
    }

    end {
        if ($records.Count -eq 0) { return }

        $value = $records
        if ($records.Count -eq 1) {
            $value = $records[0]
        }

        # Without a local catch, a conversion error can end only the assignment and leave the write running.
        try {
            $json = ConvertTo-Json -InputObject $value -Depth $Depth -ErrorAction Stop
        } catch {
            $PSCmdlet.ThrowTerminatingError($_)
        }

        Out-File -LiteralPath $outFile -InputObject $json -Force -ErrorAction Stop
    }
}
