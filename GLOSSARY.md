# PSPreworkout

PSPreworkout checks the current shell's privileges before choosing how to run package updates.

## Language

**Elevated shell**
A shell whose current Windows access token has the Administrators role enabled, or whose effective
user ID is zero on macOS or Linux. Permission to request higher privileges alone does not qualify.
