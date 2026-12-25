# Discover PowerShell profiles without starting other shells

`Get-PSProfile` uses the running installation, registered installations and standard locations
to find profile scripts across editions. Launching other shells to query their paths could run
unfamiliar executables during a file lookup, so discovery can miss unregistered portable
installations outside standard locations.

## Consequences

- An existing script remains useful even after its host is uninstalled. Report it once per
  profile path, including when several installations share that path. Two paths that link
  to the same script still represent distinct profile locations.
- A broken symbolic link is evidence of a configured profile location. Include it by
  default so a user can diagnose why a profile stopped working. Report an inaccessible
  target as an error because its existence is unknown.
- Inspect the script and its immediate parent separately. A directory junction can
  redirect a whole profile folder even when the script is an ordinary file. Limit the
  inspection to those two entries to avoid traversing ancestors or enumerating hard links.
- Windows Terminal launches a shell. PowerShell uses its console profiles there.
  A script named `Microsoft.WindowsTerminal_profile.ps1` has no special meaning to PowerShell.
  Windows Terminal launch settings and arbitrary startup scripts are outside the command's scope.
