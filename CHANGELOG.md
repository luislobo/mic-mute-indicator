# Changelog

Changes under Unreleased are present in the development checkout. See [versioning and releases](RELEASING.md) for the release process.

## Unreleased

### Added

- A portable Windows executable with embedded translations and a per-user MSI with a Start menu shortcut. The PowerShell distribution remains available.
- A localized notification when Windows switches the default recording endpoint, even between microphones with the same name and mute state.
- Project-owned workflow validation, credential checks, CodeQL configuration and a reviewed, signed release workflow.
- A Windows validation command with JSON reporting, an optional MSI lifecycle test and read-only release checks.

### Changed

- Launching either edition when the indicator is already running in the same Windows session exits without creating another tray icon.
- The indicator remembers the last usable endpoint through temporary audio failures and refreshes after reconnection or wake.
