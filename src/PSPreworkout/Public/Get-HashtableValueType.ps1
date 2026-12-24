function Get-HashtableValueType {
    <#
    .SYNOPSIS
    Get the object type of each value in a hashtable.

    .DESCRIPTION
    This function retrieves the object type information of each value in a hashtable and returns
    System.Reflection.TypeInfo objects with additional ItemKey properties for identification.
    Results are sorted by key for each input hashtable. Entries with null values are skipped.
    Use the Key parameter to look up one entry.

    .PARAMETER Hashtable
    The hashtable to inspect.

    .PARAMETER Key
    A nonempty string key to look up using the hashtable's own key comparer. ItemKey uses the
    supplied spelling for a filtered result. A missing key produces a warning. Tab completion
    suggests nonempty string keys when PowerShell can resolve the Hashtable argument.

    .OUTPUTS
    System.Reflection.TypeInfo
    Type information for each non-null value, enhanced with an ItemKey property
    and formatted using the PSPreworkout.HashtableValueType custom type.

    .EXAMPLE
    Get-HashtableValueType -Hashtable @{ Key1 = 123; Key2 = "Hello"; Key3 = @(1, 2, 3) }

    Returns type information for all keys in the hashtable, sorted by key name.

    .EXAMPLE
    Get-HashtableValueType -Hashtable @{ Key1 = 123; Key2 = "Hello"; Key3 = @(1, 2, 3) } -Key "Key2"

    Returns type information only for the "Key2" entry (System.String).

    .EXAMPLE
    @{ Name = "John"; Age = 30; Active = $true } | Get-HashtableValueType

    Demonstrates pipeline input usage to analyze hashtable value types.

    .EXAMPLE
    $config = @{ "Server Name" = "web01"; Port = 8080; SSL = $true }
    Get-HashtableValueType $config -Key 'Server Name'

    To try key completion, type a space after -Key and press Tab. Keys with spaces are quoted.

    .NOTES
    This function is useful for debugging hashtables and understanding the data types of their values.
    The output includes custom formatting via PSPreworkout.Format.ps1xml for improved readability.
    See https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_hash_tables
    #>
    [CmdletBinding()]
    [OutputType([System.Reflection.TypeInfo])]
    param (
        # The hashtable to inspect.
        [Parameter(Mandatory, Position = 0, ValueFromPipeline)]
        [ValidateNotNullOrEmpty()]
        [hashtable]$Hashtable,

        # Optional key to filter results to a specific hashtable entry.
        [Parameter()]
        [ValidateNotNullOrEmpty()]
        # Provide tab completion for the Key parameter based on the provided hashtable's keys.
        [ArgumentCompleter({
                param($CommandName, $ParameterName, $WordToComplete, $CommandAst, $FakeBoundParameters)
                [void]($CommandName, $ParameterName, $CommandAst)
                $hashtableArg = $FakeBoundParameters['Hashtable']
                if ($hashtableArg -isnot [System.Collections.IDictionary]) {
                    return
                }

                # Prefer the decoded literal when PowerShell can resolve it as a string.
                $prefix = $FakeBoundParameters['Key']
                if ($prefix -isnot [string]) {
                    $prefix = [string]$WordToComplete
                    if ($prefix.Length -ge 2 -and $prefix[0] -in "'", '"' -and $prefix[-1] -eq $prefix[0]) {
                        $prefix = $prefix.Substring(1, $prefix.Length - 2)
                    }
                }

                $matchingKeys = $hashtableArg.PSBase.Keys | Where-Object {
                    $_ -is [string] -and $_.Length -gt 0 -and $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
                } | Sort-Object
                foreach ($matchingKey in $matchingKeys) {
                    $escapedKey = [System.Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($matchingKey)
                    [System.Management.Automation.CompletionResult]::new("'$escapedKey'", $matchingKey, 'ParameterValue', $matchingKey)
                }
            })]
        [string]$Key
    )

    begin {
        # Send non-identifying usage statistics to PostHog.
        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys
    }

    process {
        if ($PSBoundParameters.ContainsKey('Key')) {
            Write-Verbose "Filtering to specific key: [$Key]"
            if (-not $Hashtable.ContainsKey($Key)) {
                Write-Warning "Key [$Key] not found in hashtable."
                return
            }
            $entries = [System.Collections.DictionaryEntry]::new($Key, $Hashtable[$Key])
        } else {
            Write-Verbose 'Processing all hashtable entries.'
            $entries = $Hashtable.GetEnumerator() | Sort-Object -Property Key
        }

        foreach ($entry in $entries) {
            if ($null -eq $entry.Value) {
                Write-Verbose "Value for key [$($entry.Key)] is null, skipping type analysis."
                continue
            }
            Write-Verbose "Getting the object type of the value for [$($entry.Key)]."

            # Select-Object attaches the key to the emitted wrapper without changing the shared reflection type.
            $result = [PSCustomObject]@{
                ItemKey   = $entry.Key
                ValueType = [System.Reflection.TypeInfo]$entry.Value.GetType()
            } | Select-Object -Property ItemKey -ExpandProperty ValueType
            $result.PSTypeNames.Insert(0, 'PSPreworkout.HashtableValueType')
            $result
        }
    }
}
