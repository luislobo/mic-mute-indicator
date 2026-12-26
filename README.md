# Microphone Mute Indicator

A small Windows tray indicator for the default recording device's Windows mute state.

- Green: unmuted
- Red: muted
- Gray with a question mark: unavailable

Hover over the icon to see the device name and state. Right-click it to open Sound settings or exit.

## Run

Keep `StartMicIndicator.cmd`, `MicIndicator.ps1`, and `MicIndicator.cs` together, then double-click `StartMicIndicator.cmd`.
It uses Windows PowerShell and .NET Framework. If the icon is hidden, move it from the tray overflow to the taskbar.

## Scope

The indicator checks the Windows default recording endpoint once per second.
It does not detect a physical microphone mute, an application's mute, or a VoiceMeeter strip or bus mute. Virtual devices are shown by their Windows endpoint name.