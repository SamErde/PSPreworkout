function Invoke-WindowsTerminalDelegation {
    # Both public commands request confirmation before calling this function.
    $target = [ordered]@{
        DelegationConsole  = '{2EACA947-7F5F-4CFA-BA87-8F7FBEEFBE69}'
        DelegationTerminal = '{E12CFF52-A866-4C77-9A90-F570A7AA2C6B}'
    }

    function Get-DelegationValue {
        param($Key, [string]$Name)

        if ($Key.GetValueNames() -notcontains $Name) {
            return $null
        }
        if ($Key.GetValueKind($Name) -ne [Microsoft.Win32.RegistryValueKind]::String) {
            throw "Expected a REG_SZ value for $Name."
        }
        $value = $Key.GetValue($Name)
        if ($null -eq $value) {
            throw "Could not read $Name."
        }
        return $value
    }

    # Another invocation could otherwise roll back an identical, successful update.
    $key = $null
    $created = $false
    $mutex = $null
    try {
        $mutex = [Threading.Mutex]::new($true, 'Local\PSPreworkout.DefaultTerminal', [ref]$created)
        if (-not $created) {
            throw 'Another default terminal update is in progress. Try again later.'
        }

        $key = Open-TerminalStartupKey
        $previous = @{}
        foreach ($name in $target.Keys) {
            $previous[$name] = Get-DelegationValue -Key $key -Name $name
        }

        $attempted = [System.Collections.Generic.Stack[string]]::new()
        try {
            foreach ($name in $target.Keys) {
                if ($previous[$name] -ne $target[$name]) {
                    $attempted.Push($name)
                    $key.SetValue($name, $target[$name], [Microsoft.Win32.RegistryValueKind]::String)
                }
            }
        } catch {
            $failure = "Failed to set $name. $_"
            foreach ($entry in $attempted) {
                try {
                    $current = Get-DelegationValue -Key $key -Name $entry
                    if ($current -ceq $previous[$entry]) {
                        continue
                    }
                    if ($current -cne $target[$entry]) {
                        throw 'The value changed during the update.'
                    }
                    if ($null -eq $previous[$entry]) {
                        $key.DeleteValue($entry)
                    } else {
                        $key.SetValue($entry, $previous[$entry], [Microsoft.Win32.RegistryValueKind]::String)
                    }
                } catch {
                    $failure += " Could not restore $entry. $_"
                }
            }
            throw $failure
        }
    } catch {
        # Propagate .NET method errors to the caller even under ErrorActionPreference Continue.
        throw
    } finally {
        if ($key) { $key.Dispose() }
        if ($created) { $mutex.ReleaseMutex() }
        if ($mutex) { $mutex.Dispose() }
    }
}
