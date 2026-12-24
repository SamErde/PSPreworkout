function Get-TypeAccelerator {
    <#
    .SYNOPSIS
    Get available type accelerators.

    .DESCRIPTION
    A type accelerator is a short name for a .NET type. By default, this command lists all type accelerators
    available in the current PowerShell session. If no names match, the command returns no results.

    Each result includes the accelerator name (Name), the full .NET type name as a string (Type),
    and the PowerShell version (PSVersion).

    .PARAMETER Name
    The accelerator name or wildcard pattern to match. Matching is case-insensitive.

    .EXAMPLE
    Get-TypeAccelerator -Name int

    Get the accelerator for System.Int32.

    .EXAMPLE
    Get-TypeAccelerator -Name ps*

    Get all type accelerators that begin with the string "ps".

    .OUTPUTS
    PSTypeAccelerator

    .NOTES
    Thanks to Jeff Hicks (@JDHITSolutions) for helpful suggestions and improvements on this output!

    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Get-TypeAccelerator')]
    [OutputType('PSTypeAccelerator')]
    param (
        [Parameter(Position = 0, HelpMessage = 'Enter an accelerator name or wildcard pattern, such as int or ps*.')]
        [SupportsWildcards()]
        [string]
        $Name = '*'
    )

    # Send non-identifying usage statistics to PostHog.
    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    Write-Debug "Getting type accelerators with the name: $Name"
    $registry = [PSObject].Assembly.GetType('System.Management.Automation.TypeAccelerators')::Get
    # Snapshot entries because downstream commands can register accelerators during enumeration.
    foreach ($entry in @($registry.GetEnumerator())) {
        if ($entry.Key -like $Name) {
            [PSCustomObject]@{
                PSTypeName = 'PSTypeAccelerator'
                PSVersion  = $PSVersionTable.PSVersion
                Name       = $entry.Key
                Type       = $entry.Value.FullName
            }
        }
    }
}
