# Copilot Instructions

## PowerShell Coding Standards

- Always use approved PowerShell verbs for function names (get, set, new, start, remove, update, etc.)
- Use Pascal case for all function names, variables, and parameters
- Follow OTBS (One True Brace Style) formatting
- Include one blank line at the end of every script
- Remove all trailing spaces
- Use proper cmdlet binding and parameter validation
- Always include comment-based help for functions

## General Coding Guidelines

- Always add meaningful comments for complex logic
- Prefer explicit error handling over silent failures
- Include unit tests for all new functions

## Response Preferences

- Include brief explanations of why a particular approach is recommended
- When suggesting refactoring, explain the benefits
- Provide both the solution and alternative approaches when applicable

## Security Guidelines

- Never hardcode credentials or API keys
- Always validate input parameters
- Implement proper authentication and authorization checks

## PowerShell Commit Message Template

Use Conventional Commit PR titles for squash merges to main. Place optional emoji in the description.

- `feat(cmdlet): ✨ add a new command`
- `fix(function): handle a missing module`
- `perf: reduce startup time`
- `feat(module)!: remove a deprecated parameter`

Use `fix` for user-facing security fixes. Use `ci`, `docs`, `test`, `chore`, `style`, `build`, or
`refactor` for routine changes. See [RELEASING.md](RELEASING.md) for the package rules.
