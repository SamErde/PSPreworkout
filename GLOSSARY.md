# PSPreworkout

PSPreworkout helps users configure and maintain their PowerShell environment and related tools.

## Language

**Classic console default**
The current user's Windows Console Host setting for applications without a more specific setting.

**Application console setting**
A Windows Console Host setting for one application that overrides the **classic console default**.
Windows Terminal profiles have separate font settings.

**Default terminal**
The application Windows uses to host console sessions for the current user, such as Windows Terminal.
The shell running inside it can be PowerShell, Windows PowerShell, or Command Prompt.

**Update target**
A group of artifacts or a tool selected for an update, such as PowerShell modules or WinGet packages.

**Unattended run**
An update run that must proceed without asking a person for input.
An **update target** that needs a decision stays untouched unless the user has already given **update consent**.
_Avoid_: Automatic approval

**Update consent**
Permission to proceed with a particular update that would otherwise need approval.
An **unattended run** alone grants no such permission.

**Update result**
The outcome of processing an **update target**, including the reason when an update was skipped or failed.
Completing an update check does not imply that a new version was installed.

**Elevated shell**
A shell whose current Windows access token has the Administrators role enabled, or whose effective
user ID is zero on macOS or Linux. Permission to request higher privileges alone does not qualify.

**Empty property**
In `Show-WithoutEmptyProperty`, a property whose value evaluates to false in PowerShell.
This includes zero, `$false` and `$null`.

**Selected installation**
The newest copy of a module in the current user's scope, or the newest
copy shared by all users when there is no user copy.

**Available update**
A later version from the **selected installation**’s repository.
A stable installation qualifies only for stable releases. A prerelease installation also qualifies
for newer prereleases and the stable release of the same version.
