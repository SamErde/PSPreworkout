function Set-EnvironmentVariable {
    <#
    .SYNOPSIS
    Sets an environment variable in one target.

    .DESCRIPTION
    Creates or replaces a variable in the current process or, on Windows, in persistent
    user or machine settings. Persistent changes do not update the current process.

    .PARAMETER Name
    The literal variable name. Names cannot contain an equals sign or a NUL character.
    Names are case-sensitive on Linux and macOS and case-insensitive on Windows.

    .PARAMETER Value
    The nonempty value to store. It cannot contain a NUL character.

    .PARAMETER Target
    Process changes the current process on any platform. User and Machine require Windows.
    Machine changes normally require an elevated shell. Unsupported targets raise an error
    before confirmation, including when using WhatIf.

    .EXAMPLE
    Set-EnvironmentVariable -Name 'FavoriteDrink' -Value 'Coffee' -Target Process

    Set FavoriteDrink for this process and any child processes it starts afterward.

    .EXAMPLE
    Set-EnvironmentVariable -Name 'FavoriteDrink' -Value 'Coffee' -Target User -WhatIf

    Preview a persistent change for the current user on Windows without writing the value.

    .OUTPUTS
    None
    #>
    [Alias('sev')]
    [CmdletBinding(SupportsShouldProcess, HelpUri = 'https://day3bits.com/PSPreworkout/Set-EnvironmentVariable')]
    param (
        # The name of the environment variable to set.
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,

        # The value of environment variable to set.
        [Parameter(Mandatory, Position = 1)]
        [string]
        $Value,

        # The target of the environment variable to set.
        [Parameter(Mandatory, Position = 2)]
        [ValidateScript({ [Enum]::IsDefined([EnvironmentVariableTarget], $_) })]
        [System.EnvironmentVariableTarget]
        $Target
    )

    begin {
        if ($Target -ne 'Process' -and [Environment]::OSVersion.Platform -ne 'Win32NT') {
            throw [PlatformNotSupportedException]::new("The $Target target requires Windows. Use Process on this platform.")
        }
        if ($Name.Contains('=') -or $Name.IndexOf([char]0) -ge 0) {
            throw 'The environment variable name cannot contain = or a NUL character.'
        }
        if ($Value.IndexOf([char]0) -ge 0) {
            throw 'The environment variable value cannot contain a NUL character.'
        }

        Write-PSPreworkoutTelemetry -EventName $MyInvocation.MyCommand.Name -ParameterNamesOnly $MyInvocation.BoundParameters.Keys
    }

    process {
        if ($PSCmdlet.ShouldProcess("$Target environment variable '$Name'", 'Set environment variable value')) {
            try {
                [Environment]::SetEnvironmentVariable($Name, $Value, $Target)
            } catch {
                throw "Failed to set environment variable '$Name' for target '$Target': $_"
            }
        }
    }
}
