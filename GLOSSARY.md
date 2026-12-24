# PSPreworkout

PSPreworkout helps people maintain their PowerShell environment and the tools they use alongside it.

## Language

**Update target**:
A group of artifacts or a tool selected for an update, such as PowerShell modules or WinGet packages.

**Unattended run**:
An update run that must proceed without asking a person for input.
An **update target** that needs a decision stays untouched unless the user has already given **update consent**.
_Avoid_: Automatic approval

**Update consent**:
Permission to proceed with a particular update that would otherwise need approval.
An **unattended run** alone grants no such permission.

**Update result**:
The outcome of processing an **update target**, including the reason when an update was skipped or failed.
Completing an update check does not imply that a new version was installed.
