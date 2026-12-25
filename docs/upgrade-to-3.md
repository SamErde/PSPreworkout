# Upgrading to PSPreworkout 3.0

Review scheduled updates, environment setup and scripts that use environment variables before upgrading.
The standalone [Update-AllTheThings script](https://github.com/SamErde/PSPreworkout/tree/main/Scripts)
has its own version. The updater changes below also apply to script 0.7.0.

## Check the command your job will run

Run this in the same shell and account as the job. If you use the standalone script,
[dot-source it first](Update-AllTheThings.md#notes).

```powershell
Get-Command Update-AllTheThings -All | Select-Object Name, Source, Version
(Get-Command Update-AllTheThings).Parameters.Keys
```

Look for `Only`, `NonInteractive` and `PassThru`. If any are missing, check which copy is
loaded before continuing. A function loaded from a script can take precedence over the
module command. In a fresh session with the module installed, use
`Import-Module PSPreworkout -MinimumVersion 3.0.0` to require the new behavior.

## Review scheduled updates

Start with a preview. Replace the targets with those the job actually needs.

```powershell
Update-AllTheThings -Only Modules, Scripts, Help -NonInteractive -WhatIf -PassThru |
    Select-Object Target, Status, Message
```

- **Limit the run.** Use `-Only` on its own for target selection. The four skip switches
  still allow other tools to run. The legacy alias `-SkipChoco` **enables** Chocolatey.
  Omit it and `-IncludeChocolatey` to leave Chocolatey out of a default run.
- **Separate unattended execution from consent.** Start scheduled jobs with a
  non-interactive host and pass `-NonInteractive` to the function. Add `-AcceptPrompts`
  only for approved apt or dnf upgrades or WinGet upgrades on Windows Server.
  On Server, `-Confirm:$false` alone now skips WinGet. Preview skips the Windows
  product check, so an actual run can still skip that target.
- **Prepare the job account.** The updater leaves Gallery trust and global Chocolatey
  settings as it finds them. Review existing settings, providers and licenses before
  removing `-WhatIf`. WinGet accepts package and source agreements and Chocolatey
  accepts licenses whenever those upgrades run.
- **Check each result.** `-PassThru` emits one result per target. `Completed` can mean
  everything was already current. Log results as they arrive because an unattended
  failure terminates the run after reporting the remaining targets as skipped.

See [Update-AllTheThings](Update-AllTheThings.md) for platform requirements and failure handling.
For a read-only check with PSResourceGet or PowerShellGet, use
[Get-ModulesWithUpdate](Get-ModulesWithUpdate.md). The updater's Modules target uses
PowerShellGet and skips prereleases.

## Review setup scripts that use `-SkipModules`

In 3.0, [Initialize-PSEnvironmentConfiguration](Initialize-PSEnvironmentConfiguration.md)
with `-SkipModules` skips the default or custom module list, leaves PSGallery trust
unchanged and skips Pester installation. On Linux and macOS it also skips installing
and configuring Unix tab completion. Earlier versions skipped only the module list.

If your script relies on any of those steps, keep `-SkipModules` and handle the
steps you need separately. Review repository trust explicitly. Removing the switch
would also enable installation of the default or custom module list.

Preview your installed command with `-WhatIf` before relying on the change.
If the preview still lists PSGallery trust, Pester or Unix tab completion, that
version still performs those steps. The separate `Update-AllTheThings -SkipModules`
switch continues to skip only the Modules update target.

## Review WinGet downloads

[Install-WinGet](Install-WinGet.md) now stages its downloads separately.
If you use `-KeepDownload` or `-DownloadOnly`, choose a directory without existing
copies of the packages. The command refuses to overwrite them. A preview emits no
success messages. Check the version with `winget -v` after installation if you need it.

## Check environment variable names and targets

On Linux and macOS, [Get-EnvironmentVariable](Get-EnvironmentVariable.md) now matches
literal names case-sensitively. Use the exact spelling or a case-insensitive regular
expression to find variants. Windows literal lookups remain case-insensitive.

```powershell
Get-EnvironmentVariable -Name 'PATH' -Target Process
Get-EnvironmentVariable -Pattern '^path$' -Target Process
```

Use [Set-EnvironmentVariable](Set-EnvironmentVariable.md) with `-Target Process` for
cross-platform scripts. This affects the current process and future child processes.
Writes to `User` or `Machine` require Windows and now raise an error elsewhere, even
with `-WhatIf`. On Windows, persistent writes leave the current process unchanged.
Use a nonempty value and a name without an equals sign. Neither may contain a NUL character.
