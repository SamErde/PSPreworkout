# PSPreworkout

PSPreworkout helps users configure their PowerShell environment.

## Language

**Classic console default**
The current user's Windows Console Host setting for applications without a more specific setting.

**Application console setting**
A Windows Console Host setting for one application that overrides the **classic console default**.
Windows Terminal profiles have separate font settings.

**Default terminal**
The application Windows uses to host console sessions for the current user, such as Windows Terminal.
The shell running inside it can be PowerShell, Windows PowerShell, or Command Prompt.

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
