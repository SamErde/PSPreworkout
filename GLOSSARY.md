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

**Environment variable target**
The process, user or machine to which an environment variable belongs.
The same name can have independent values in different targets.

**PowerShell profile**
An optional startup script for one user or all users, scoped to a specific PowerShell host or to all hosts.

**Profile location**
A path where a PowerShell host looks for a **PowerShell profile**. A fully configured system
can have no file at any of these locations.

**Profile scope**
The users a **PowerShell profile** applies to, either the current user or all users.

**Profile host**
The PowerShell environment a **PowerShell profile** applies to, such as the console,
the VS Code PowerShell extension or Windows PowerShell ISE. An all-hosts profile applies
across hosts for the same edition and **profile scope**.

**Current host profiles**
The **profile locations** that apply to the running PowerShell session, including those
for all hosts. A location can apply even when the session skipped profile loading.

**Broken profile link**
A symbolic link at a **profile location** whose target no longer exists.
An access error alone does not establish that a link is broken.

**Windows Terminal profile**
A launch configuration that specifies which command Windows Terminal starts and how the session
looks. When the command starts PowerShell, the PowerShell host determines which
**PowerShell profiles** apply.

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
