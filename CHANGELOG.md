<!-- markdownlint-disable MD004 -->
<!-- markdownlint-disable MD024 -->
<!-- markdownlint-disable MD034 -->
<!-- markdownlint-disable MD013 -->
# Changelog

All notable changes to this project will be documented in this file.
The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [3.0.0](https://github.com/SamErde/PSPreworkout/compare/v2.2.1...v3.0.0) (2026-12-25)

### ⚠ BREAKING CHANGES

* **Initialize-PSEnvironmentConfiguration:** `-SkipModules` now leaves PSGallery trust unchanged and skips all module provisioning, including Pester and Unix tab completion. Run any needed steps separately. ([#393](https://github.com/SamErde/PSPreworkout/issues/393))
* **environment-variables:** On Linux and macOS, Get-EnvironmentVariable -Name now requires exact case. Use -Pattern for case-insensitive searches. Set-EnvironmentVariable rejects User and Machine targets outside Windows. Use -Target Process there.
* **Update-AllTheThings:** Unattended execution and update consent are separate. Windows Server WinGet requires explicit consent when prompts are disabled. Updates leave Gallery trust and global Chocolatey settings unchanged.

### Features

* **Get-LoadedAssembly:** find loaded assemblies by simple name ([#376](https://github.com/SamErde/PSPreworkout/issues/376)) ([2962871](https://github.com/SamErde/PSPreworkout/commit/29628717dd47bbc1529c1594dd37e92d402c3f91))
* **Get-ModulesWithUpdate:** batch Gallery update checks and support both PowerShell package managers ([#377](https://github.com/SamErde/PSPreworkout/issues/377)) ([f05cab2](https://github.com/SamErde/PSPreworkout/commit/f05cab2b6133e745457f989471a371ac2d78f3b7))
* **Get-PSProfile:** discover PowerShell profiles ([#384](https://github.com/SamErde/PSPreworkout/issues/384)) ([51d6e77](https://github.com/SamErde/PSPreworkout/commit/51d6e7711acc8467c47d8760705913ff5c2332ef))
* **Update-AllTheThings:** select targets and report interactive and unattended updates ([#361](https://github.com/SamErde/PSPreworkout/issues/361)) ([56454f3](https://github.com/SamErde/PSPreworkout/commit/56454f3250f6a128408f0d9df374470471c289b7)), refs [#351](https://github.com/SamErde/PSPreworkout/issues/351)

### Bug Fixes

* **editor-launch:** report launch failures and missing history in Edit-PSReadLineHistoryFile and launch failures in Edit-WinGetSettingsFile ([#383](https://github.com/SamErde/PSPreworkout/issues/383)) ([8662e2d](https://github.com/SamErde/PSPreworkout/commit/8662e2d3b741212fb7cc970d2bcf69c7f883bec0))
* **environment-variables:** match Get-EnvironmentVariable -Name case-sensitively on Linux and macOS and reject User and Machine targets in Set-EnvironmentVariable outside Windows ([#386](https://github.com/SamErde/PSPreworkout/issues/386)) ([45e5998](https://github.com/SamErde/PSPreworkout/commit/45e5998efa66192c22cae3b8a5316293204bfcdd)), refs [#385](https://github.com/SamErde/PSPreworkout/issues/385)
* **Get-CommandHistory:** handle apostrophes in command history filters ([#381](https://github.com/SamErde/PSPreworkout/issues/381)) ([c2a35d8](https://github.com/SamErde/PSPreworkout/commit/c2a35d87726df8a7d9d42777e137e60ef2a2010e))
* **Get-HashtableValueType:** isolate hashtable value type results ([#379](https://github.com/SamErde/PSPreworkout/issues/379)) ([5a9512b](https://github.com/SamErde/PSPreworkout/commit/5a9512bc2334a759f2cba8ca45a96ba5898f39f0))
* **Get-PowerShellPortable:** make portable PowerShell downloads reliable ([#373](https://github.com/SamErde/PSPreworkout/issues/373)) ([5692334](https://github.com/SamErde/PSPreworkout/commit/56923343aedae110214a097cda824e8e4c43a3ee))
* **Get-TypeAccelerator:** describe and stream results ([#370](https://github.com/SamErde/PSPreworkout/issues/370)) ([16cb7fe](https://github.com/SamErde/PSPreworkout/commit/16cb7fe72a721c5ce5827dec0f6f333e7a7db962)), refs [#367](https://github.com/SamErde/PSPreworkout/issues/367)
* **Install-CommandNotFoundUtility:** make WinGet command suggestions safe to preview and rerun ([#369](https://github.com/SamErde/PSPreworkout/issues/369)) ([99dba41](https://github.com/SamErde/PSPreworkout/commit/99dba4119aa7cf476aa51e74dff85f705ce73aad)), refs [#366](https://github.com/SamErde/PSPreworkout/issues/366)
* **Install-PowerShellISE:** respect update policy and validate ISE installation state ([#363](https://github.com/SamErde/PSPreworkout/issues/363)) ([ec90f98](https://github.com/SamErde/PSPreworkout/commit/ec90f98307c61c2a6153647338e2d9c97cf4258c))
* **Out-JsonFile:** preserve pipeline records and literal paths ([#371](https://github.com/SamErde/PSPreworkout/issues/371)) ([13eb613](https://github.com/SamErde/PSPreworkout/commit/13eb613b51ff85d3edc59bc6437c5f59de5fb59a))
* **Set-ConsoleFont:** set classic console font defaults and share per-key confirmation with Initialize-PSEnvironmentConfiguration ([#364](https://github.com/SamErde/PSPreworkout/issues/364)) ([abfa71d](https://github.com/SamErde/PSPreworkout/commit/abfa71d0b5c839ce53117f2e854c289f2e7c1cf5)), refs [#356](https://github.com/SamErde/PSPreworkout/issues/356)
* **Set-DefaultTerminal:** safely set Windows Terminal and recover failed registry writes in Initialize-PSEnvironmentConfiguration ([#359](https://github.com/SamErde/PSPreworkout/issues/359)) ([c22a054](https://github.com/SamErde/PSPreworkout/commit/c22a05484f3d593302ee95be9b953e87db601671)), refs [#354](https://github.com/SamErde/PSPreworkout/issues/354)
* **Initialize-PSEnvironmentConfiguration:** skip module provisioning and PSGallery trust with `-SkipModules`, fix `Install-WinGet` previews, and keep optional telemetry failures from interrupting `Update-AllTheThings` ([#393](https://github.com/SamErde/PSPreworkout/issues/393)) ([4bad1fa](https://github.com/SamErde/PSPreworkout/commit/4bad1fa9956364207b278988377be4a08109bd1f))
* **Show-LoadedAssembly:** preserve assembly identities and return each summary once ([#357](https://github.com/SamErde/PSPreworkout/issues/357)) ([7086849](https://github.com/SamErde/PSPreworkout/commit/708684960b037f9797f3e3edbbd0236b638c8f56)), refs [#353](https://github.com/SamErde/PSPreworkout/issues/353)
* **Show-WithoutEmptyProperty:** read each property once ([#355](https://github.com/SamErde/PSPreworkout/issues/355)) ([006b45d](https://github.com/SamErde/PSPreworkout/commit/006b45d35478e82f64921190dbe932173534ee35)), refs [#352](https://github.com/SamErde/PSPreworkout/issues/352)
* **Test-IsElevated:** check effective shell privileges and preserve native exit status in Update-AllTheThings ([#365](https://github.com/SamErde/PSPreworkout/issues/365)) ([1540e84](https://github.com/SamErde/PSPreworkout/commit/1540e84d383f1e21b3fb0ec8d0d348f0524da5b4))

## [2.2.1](https://github.com/SamErde/PSPreworkout/compare/v2.2.0...v2.2.1) (2026-12-21)

### Fixed

- `Get-ModulesWithUpdate` no longer repeats earlier results for each pipeline input. You can still request a name twice.
  [#306](https://github.com/SamErde/PSPreworkout/pull/306)
- When a module is installed in both scopes, `Get-ModulesWithUpdate` checks the newest `CurrentUser` version
  even if `AllUsers` has a higher version. [#308](https://github.com/SamErde/PSPreworkout/pull/308)
- `Get-ModulesWithUpdate` compares prerelease labels when version numbers match and shows the labels with
  `-PassThru`. Stable installs receive only stable updates. [#312](https://github.com/SamErde/PSPreworkout/pull/312)
- `New-ScriptFromTemplate` finds its bundled template when you import the module from the release ZIP.
  [#310](https://github.com/SamErde/PSPreworkout/pull/310)

### Changed

- `Update-AllTheThings` uses the same command runner for WinGet, GitHub CLI extensions and GitHub Copilot CLI.
  [#317](https://github.com/SamErde/PSPreworkout/pull/317)
- Module builds and manual manifest checks now use the same rules for exported functions and aliases.
  [#319](https://github.com/SamErde/PSPreworkout/pull/319)
- The release workflow uses the tested module ZIP for both GitHub and the PowerShell Gallery.
  [#318](https://github.com/SamErde/PSPreworkout/pull/318)

## [2.2.0](https://github.com/SamErde/PSPreworkout/releases/tag/v2.2.0) - 2026-09-14

### Added

- `Update-AllTheThings` - Add support for updating the GitHub CLI and GitHub Copilot CLI.

### Changed

- `Update-AllTheThings` - Refactor update orchestration into focused package-manager, native-command, and PowerShell update helpers.
- `Update-AllTheThings` - Improve cross-platform behavior, progress reporting, command detection, and generated script consistency.
- Expand unit and compatibility test coverage for update orchestration, package managers, CLI updates, and Windows PowerShell 5.1 behavior.

### Fixed

- `Update-AllTheThings` - Preserve later update stages when WinGet is skipped and avoid misleading or duplicate confirmation prompts.

### Security

- `Update-AllTheThings` - Add safeguards around WinGet server detection and server-side CLI updates, including safe fallbacks for legacy hosts.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v2.1.1...v2.2.0)

---

## [2.1.1](https://github.com/SamErde/PSPreworkout/releases/tag/v2.1.1) - 2026-05-11

### Changed

- `Get-PowerShellPortable` - Improve PowerShell 5.1 compatibility and make stream handling safer.

### Security

- Harden command safety across module operations to reduce risky execution paths.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v2.1.0...v2.1.1)

## [2.1.0](https://github.com/SamErde/PSPreworkout/releases/tag/v2.1.0) - 2025-12-04

### Added

- `Update-AllTheThings`
  - Add the **AcceptPrompts** to automatically accept prompts to continue when updating packages in Linux, by [@jorgeasaurus](https://github.com/jorgeasaurus)
  - Add unit tests for the script, by @jorgeasaurus

### Fixed

- `Update-AllTheThings` - Fix typo in "Chocolatey," by [@jorgeasaurus](https://github.com/jorgeasaurus)
&nbsp;  

> [!NOTE]
> Thanks to [Jorge Suarez](https://github.com/jorgeasaurus) for contributing this version, which adds improvements to `Update-AllTheThings`! Be sure to check out his featured projects:
>
> ### Intune Hydration Kit
>
> PowerShell module that bootstraps Microsoft Intune tenants with boilerplate configurations. .
>
> ### 📸 Intune-Snapshot-Recovery
>
> Automated backup and restore toolkit for Microsoft Intune tenant configurations using GitHub Actions.
>
> ### 🍎 PsJamfBackupRestore
>
> PowerShell-based solution for backing up and restoring Jamf Pro configurations, ensuring business continuity for macOS management.
>
> ### 💻 MgConsoleGuiGraphSearch
>
> Interactive Microsoft Graph search tool using console GUI for various Microsoft 365 and Azure AD object types.

## [2.0.0](https://github.com/SamErde/PSPreworkout/releases/tag/v2.0.0) - 2025-11-26

### Removed

- `New-Credential` - Removed the redundant function which behaves the same as `Get-Credential`.

### Added

- Telemetry: Added very basic, anonymous usage statistics to help improve the module.
  - `Write-PSPreworkoutTelemetry` - New private function for statistics about how often functions are used.
  - Added usage statistics for all 24 functions except for `Get-EnvironmentVariable`.
  - Tracks function usage, parameter names (not values), PowerShell version details, and OS.
  - Privacy-focused design: no personally identifiable information or parameter values are collected.
  - Data sent to PostHog analytics service to understand usage patterns and guide development priorities.

### Fixed

- `New-ScriptFromTemplate` - (Thanks to @jdhitsolutions for finding these issues!)
  - Fix 'Author' parameter that was incorrectly referencing $Name variable.
  - Fix examples that referenced non-existent 'Parameter' parameter.
- `Update-AllTheThings` - SkipChoco alias issue in module manifest.

### Security and Quality

- `Get-PowerShellPortable` - Refactor to be cleaner, more efficient, and better documented.
- `Get-CommandHistory` - Refactor for improved command filtering.
- Codebase readability improvements.
- Error handling standardization across experimental features.
- StepSecurity hardening for GitHub Actions.
- Dependency review integration and multiple version updates.
- Supply-chain security workflows: Scorecard, CodeQL, Codacy, and others.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.11...v2.0.0)

## [1.9.11](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.11) - 2025-07-31

This release fixes a bug in `Get-ModulesWithUpdate`.

### Fixed

- Remove 'PSResourceInfo' from the OutputType property because of a bootstrap condition it creates if the Microsoft.PowerShell.PSResource module has not already been imported.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.10...v1.9.11)

## [1.9.10](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.10) - 2025-07-29

This release includes a major refactor of `Get-ModulesWithUpdate` to better handle prerelease versions and improve performance.

### Changed

- Use Microsoft.PowerShell.PSResourceGet instead of PowerShellGet.
- Fix detection of prerelease versions that include a numerical suffix.
- Detect 'alpha' prerelease versions.
- Improve cross-platform support.
- Support update checks from the module's original source repository.
- Add PassThru parameter support.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.7...v1.9.10)

## [1.9.7](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.7) - 2025-07-15

### Changed

* Added and improved unit tests
* Cleaned up unnecessary code
* Improved help content
* Clean up files and workflows
* Sync module, change log, and release version numbers

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.6...v1.9.7)

## [1.9.6](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.6) - 2025-07-12

In this release, @JakeHildreth contributed a slick new utility function for analyzing hashtable data types. Thanks, Jake! 💛👊

Some minor improvements were also made to other functions and documentation.

### Added

* **Get-HashtableValueType** - New function to inspect and analyze the data types of hashtable values, by @JakeHildreth.
  * Supports pipeline input for seamless integration with existing workflows, by @JakeHildreth.
  * Returns custom formatted `System.Reflection.TypeInfo` objects, by @SamErde.
  * Supports filtering to specific hashtable keys with the `-Key` parameter, by @SamErde.
  * Includes intelligent tab completion for the `-Key` parameter, by @SamErde.

### Enhanced

* **Test-IsAdmin** - Enhanced test for elevated (admin/root) privileges on Linux and macOS platforms, by @SamErde.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.5...v1.9.6)

## [1.9.5](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.5) - 2025-07-02

This maintenance release fixes a syntax error in the module manifest, adds error handling to more operations, and enhances cross-platform compatibility.

### Fixed

* Missing comma in FunctionsToExport array in module manifest that could prevent proper module loading

### Enhanced

* Added comprehensive error handling for file operations, registry operations, and external command
* Improved cross-platform compatibility
* Enhanced extraction of default name value from Git config or currently logged on user

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.4...v1.9.5)

## [1.9.4](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.4) - 2025-06-23

This release fixes a bug in `Get-ModulesWithUpdate` in which it failed to check some prerelease module versions.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.3...v1.9.4)

## [1.9.3](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.3) - 2025-06-09

This release fixes a problem in the `New-ScriptFromTemplate` function that occured when the template was moved from the Public folder to the Resources folder.

### Fixed

* Issue #81 in New-FunctionFromTemplate by @SamErde

### Added

* PSScriptAnalyzer script validation for `New-ScriptFromTemplate` by @SamErde in [#82](https://github.com/SamErde/PSPreworkout/pull/82)

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.2...v1.9.3)

## [1.9.2](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.2) - 2025-06-03

### Fixed

This release fixes two code quality issues that caused `New-Credential` and `Get-ModulesWithUpdate` to return generic objects instead of the desired object types.

* Get-ModulesWithUpdate by @SamErde in [#78](https://github.com/SamErde/PSPreworkout/pull/78)
* New-Credential by @SamErde in [#77](https://github.com/SamErde/PSPreworkout/pull/78)

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.9.0...v1.9.2)

## [1.9.0](https://github.com/SamErde/PSPreworkout/releases/tag/v1.9.0) - 2025-06-03

### Added

This release adds a new function with custom formatting to show updates that available for installed modules.

* Get-ModulesWithUpdate by @SamErde in [#74](https://github.com/SamErde/PSPreworkout/pull/74)

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.8.3...v1.9.0)

## [1.8.3](https://github.com/SamErde/PSPreworkout/releases/tag/v1.8.3) - 2025-02-26

### Fixed

* Fixed an issue that resulted in the default parameter set returning no output in `Get-CommandHistory`.
* Added missing AliasesToExport value for 'gch' in manifest.
* Fixed string type declaration on array for `Get-CommandHistory`.
* Fixed an issue that was preventing PSPreworkout from being imported in Windows PowerShell.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.8.0...v1.8.3)

## [1.8.0](https://github.com/SamErde/PSPreworkout/releases/tag/v1.8.0) - 2025-02-24

This release adds improved error handling to several functions, a new `Get-CommandHistory` function, and improvements to project workflows.

### Changed

* Improved error handling by @SamErde in https://github.com/SamErde/PSPreworkout/pull/63

### Added

* Get-CommandHistory by @SamErde in https://github.com/SamErde/PSPreworkout/pull/68
* Build script now creates a new release artifact.
* New Pester tests.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.7.2...v1.8.0)

## [1.7.2](https://github.com/SamErde/PSPreworkout/releases/tag/v1.7.2) - 2025-02-19

### Fixed

- Add better error handling in `Install-CommandNotFoundUtility`.
- Fix bug in `Install-CommandNotFoundUtility`.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.7.1...v1.7.2)

## [1.7.1](https://github.com/SamErde/PSPreworkout/releases/tag/v1.7.1) - 2025-01-31

### Changed

- Move inline script template from `New-ScriptFromTemplate` to separate `ScriptTemplate.txt` file.
- Add `ScriptTemplate.txt` to module manifest.
- Repository workflow and project scaffolding improvements.
- Enable first basic integration test (more to come).

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.6.0...v1.7.1)

## [1.6.0](https://github.com/SamErde/PSPreworkout/releases/tag/v1.6.0) - 2024-11-15

This release is focused on enhancements that make the existing functions more usable and flexible.

### Changed

- Add **Depth** parameter to `Out-JsonFile` to specify how deeply to serialize objects as JSON.
- Set WinGet as the default terminal and console application in `Initialize-PSEnvironmentConfiguration`.

### Added

- Add `Set-DefaultTerminal` function for Windows.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.6.0...v1.5.0)

## [1.5.0](https://github.com/SamErde/PSPreworkout/releases/tag/v1.5.0) - 2024-11-04

This release is focused on enhancements that make the existing functions more usable and flexible. The main changes are refactoring Get-EnvironmentVariable and Out-JsonFile.

### Changed

- Improve `Get-EnvironmentVariable`. Return rich objects to pipeline and test more usage scenarios.
- Remove requirement for ".json" extension in `Out-JsonFile`.
- Accept input from pipeline in `Out-JsonFile`.
- Ensure file is created in file system provider with `Out-JsonFile`.
- Remove **GridView** parameters from `Get-TypeAccelerator` to give user control of output and display.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.5.0...v1.4.9)

## [1.4.9](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.9) - 2024-10-25

### Fixed

- Fix [#22](https://github.com/SamErde/PSPreworkout/issues/22) in `Edit-WinGetSettingsFile` by temporarily removing the **EditorPath** parameter. It will be back! (@SamErde, @JDHITSolutions)

### Added

- Add basic support for DNF on Linux to `Update-AllTheThings`. (@x1101)

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.4.9...v1.4.8)

## [1.4.8](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.8) - 2024-10-24

### Fixed

- Fix [#26](https://github.com/SamErde/PSPreworkout/issues/26) Windows/Linux detection in `Update-AllTheThings`. (@x1101)

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.4.8...v1.4.7)

## [1.4.7](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.7) - 2024-10-23

### Changed

- Fix HelpUri to open help pages to each specific function when `-Online` help is requested.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.4.7...v1.4.6)

## [1.4.6](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.6) - 2024-10-22

### Added

- Add updatable and online (external) help.

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.4.6...v1.4.3)

## [1.4.3](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.3) - 2024-10-16

### Fixed

- Fix object creation example for comment-based help in `Show-WithoutEmptyProperty`

*Full Changelog*: [v1.4.2...v1.4.3](https://github.com/SamErde/PSPreworkout/compare/v1.4.2...v1.4.3)

## [1.4.2](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.2) - 2024-10-15

### Changed

- Refactor `Show-WithoutEmptyProperty` and test with more examples
- Enhance `Out-JsonFile` with better validation and provider handling

*Full Changelog*: [v1.4.1...v1.4.2](https://github.com/SamErde/PSPreworkout/compare/v1.4.1...v1.4.2)

## [1.4.1](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.1) - 2024-10-14

### Fixed

- Fix [#16](https://github.com/SamErde/PSPreworkout/issues/16)
- Fix [#15](https://github.com/SamErde/PSPreworkout/issues/15)

*Full Changelog*: [v1.4.0...v1.4.1](https://github.com/SamErde/PSPreworkout/compare/v1.4.0...v1.4.1)

## [1.4.0](https://github.com/SamErde/PSPreworkout/releases/tag/v1.4.0) - 2024-10-14

### Added

- Add `Install-CommandNotFoundUtility`
- Add preferred `EditorPath` parameter to `Edit-WinGetSettingsFile`

### Fixed

- Fix download links for `Get-PowerShellPortable`
- Optimize `Get-PowerShellPortable` version check and download

*Full Changelog*: [v1.3.1...v1.4.0](https://github.com/SamErde/PSPreworkout/compare/v1.3.1...v1.4.0)

## [1.3.1](https://github.com/SamErde/PSPreworkout/releases/tag/v1.3.1) - 2024-10-10

### Added

- Add `Edit-PSReadLineHistoryFile`
- Add `Out-JsonFile`
- Add `Show-WithoutEmptyProperty`

### Fixed

- Fix broken build output due to corrupt formatter 🤷‍♂️
- Comment out incomplete parameters in `Initialize-PSEnvironmentConfiguration`
- Remove `-Force` on module install script block for `Initialize-PSEnvironmentConfiguration`

### Removed

- Remove user installation of PowerShell, which no longer provides user installation packages after 7.2.6

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.3.1...v1.2.5)

## [1.2.5](https://github.com/SamErde/PSPreworkout/releases/tag/v1.2.5) - 2024-09-16

### Changed

- Set ~/Downloads as the default download location for all OSes

### Fixed

- Fix some minor errors in path processing

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.2.5...v1.2.4)

## [1.2.4](https://github.com/SamErde/PSPreworkout/releases/tag/v1.2.4) - 2024-09-13

### Fixed

- Fix extraction of PowerShell .tar.gz file on macOS
- Fix references to location of the extracted PowerShell files

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.2.4...v1.2.2)

## [1.2.2](https://github.com/SamErde/PSPreworkout/releases/tag/v1.2.2) - 2024-09-13

### Added

- Add `Get-PowerShellPortable` - a function to download and extract a ZIP file of the latest release of PowerShell, which can be run without installing.
- Add some default PowerShell preferences to `Initialize-PSEnvironmentConfiguration`
- Add PSReadLine preferences and history handler to `Initialize-PSEnvironmentConfiguration`

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.2.2...v1.1.2)

## [1.1.2](https://github.com/SamErde/PSPreworkout/releases/tag/v1.1.2) - 2024-09-12

### Changed

- Get Author name from the currently logged-in user profile (if Windows) in `New-ScriptFromTemplate`
- Add parameter validation in `New-ScriptFromTemplate`

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v1.1.2...v1.1.1)

## [1.1.0](https://github.com/SamErde/PSPreworkout/releases/tag/v1.1.0) - 2024-09-11

### Changed

- Use singular nouns for Get-Types\TypeAccelerators\Assemblies
- Don't show grid or formatted view in `Get-LoadedAssembly`. Use `Show` function to present objects.
- Rename `Edit-WinGetSettings` to `Edit-WinGetSettingsFile`
- Use direct reference to WinGet settings file path instead of Get-WinGetSettings.
- Rename `Initialize-Configuration` to `Initialize-PSEnvironmentConfiguration`

### Added

- Add `Show-LoadedAssembly`
- Add `Set-ConsoleFont`

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v0.4.1...v1.1.1)

## [0.4.1](https://github.com/SamErde/PSPreworkout/releases/tag/v0.4.1) - 2024-09-09

### Changed

- Export aliases when importing module

[*Full Changelog*](https://github.com/SamErde/PSPreworkout/compare/v0.3.2...v0.4.1)

## [0.3.2](https://github.com/SamErde/PSPreworkout/tree/v0.3.2) - 2024-09-06

### Changed

- Temporarily exclude Chocolatey from the default execution of `Update-AllTheThings`
- Improve server and OS detection in `Update-AllTheThings`

### Added

- Add `Install-WinGet`
- Add `Edit-WinGetSettings`
- Add `Initialize-Configuration`

*Initial release.*
