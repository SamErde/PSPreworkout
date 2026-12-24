function Get-LoadedAssembly {
    <#
    .SYNOPSIS
    Get loaded assemblies that have a file location.

    .DESCRIPTION
    Get assemblies in the current PowerShell application domain that have a nonempty Location.
    Results are sorted by FullName. Assemblies loaded from memory without a file location are excluded.

    .PARAMETER Name
    Match the simple assembly name, such as System.Management.Automation. Matching is case-insensitive
    and supports PowerShell wildcards. All matching versions are returned. A name that matches nothing
    produces no output.

    .EXAMPLE
    Get-LoadedAssembly

    List loaded assemblies that have a file location, sorted by full name.

    .EXAMPLE
    Get-LoadedAssembly -Name System.Management.Automation

    Get all loaded versions of System.Management.Automation that have a file location.

    .EXAMPLE
    Get-LoadedAssembly 'System.*'

    Match the 'System.' prefix in simple assembly names.

    .OUTPUTS
    System.Reflection.Assembly

    .NOTES
    Use the simple name without a file extension, version, culture or public key token.
    #>
    [CmdletBinding(HelpUri = 'https://day3bits.com/PSPreworkout/Get-LoadedAssembly')]
    [OutputType([System.Reflection.Assembly])]
    [Alias('Get-Assembly')]
    param (
        [Parameter(Position = 0)]
        [SupportsWildcards()]
        [ValidateNotNullOrEmpty()]
        # Parse the pattern once so an invalid wildcard fails during parameter binding.
        [ValidateScript({ $null = '' -like $_; $true })]
        [string]
        $Name = '*'
    )

    # Send non-identifying usage statistics to PostHog.
    Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys

    [System.AppDomain]::CurrentDomain.GetAssemblies() |
        Where-Object -FilterScript { $_.Location -and ($Name.Equals('*') -or $_.GetName().Name -like $Name) } |
        Sort-Object -Property FullName
}
