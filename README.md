# Microphone Mute Indicator

A small Windows tray indicator for the default recording device's Windows mute state.

- Green: unmuted
- Red: muted
- Gray with a question mark: unavailable

Hover over the icon to see the device name and state. Right-click it to open Sound settings or exit.

## Run

For the script edition, extract the whole ZIP and double-click StartMicIndicator.cmd.
It uses Windows PowerShell and .NET Framework. If the icon is hidden, move it from the tray overflow to the taskbar.

## Languages

The interface follows the Windows UI language, with English fallback. Resources cover English, Spanish, French, Portuguese, German, Russian, Chinese (Simplified and Traditional), Hindi, Arabic, Bengali, Indonesian, Japanese, Korean, and Vietnamese.
Translations are in the Resources directory.

## Scope

The indicator checks the Windows default recording endpoint once per second.
It does not detect a physical microphone mute, an application's mute, or a VoiceMeeter strip or bus mute. Virtual devices are shown by their Windows endpoint name.

## Build and verify

From the repository root, run in Windows PowerShell:

    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Verify.ps1
    powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Build.ps1

Verify checks PowerShell syntax, compiles the C# source, and checks localization. Build runs verification and packages the source and all resources into dist/mic-mute-indicator.zip. The launcher compiles C# at startup.

## C# lint

With the .NET 10 SDK installed, run from the repository root:

```powershell
dotnet restore .\lint\MicIndicator.Lint.csproj --source .
dotnet build .\lint\MicIndicator.Lint.csproj --no-restore
dotnet format whitespace .\lint\MicIndicator.Lint.csproj --verify-no-changes --no-restore
```

CI runs these checks independently of VS Code. The lint project is only for analysis; its DLL is not the distributed app.

## Release packaging

The existing ZIP and the CI script package are source distributions. The launcher compiles C# at startup. No signed binary release has been verified yet.

The new [release workflow](RELEASING.md) prepares three downloads for a reviewed version tag.

- **Script ZIP** includes the launcher, source and editable translation files.
- **Portable ZIP** contains a precompiled `MicIndicator.exe` with embedded translations. Extract it and run the EXE directly on Windows with .NET Framework 4.8.
- **MSI** installs the same executable for the current user in `%LOCALAPPDATA%\MicIndicator` and adds a Start menu shortcut. Exit the indicator before upgrading or removing it through Installed apps.

Use one edition at a time. Check the published SHA-256 hashes and the signatures on the EXE and MSI before running them. See [security checks](SECURITY.md) for the offline workflow tests, scanning coverage and release prerequisites.
