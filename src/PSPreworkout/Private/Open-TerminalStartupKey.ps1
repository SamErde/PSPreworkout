function Open-TerminalStartupKey {
    # CreateSubKey also opens an existing key without replacing its contents.
    [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Console\%%Startup')
}
