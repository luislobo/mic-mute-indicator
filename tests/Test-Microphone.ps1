param([string]$AssemblyPath)
$ErrorActionPreference = 'Stop'
if ($AssemblyPath) {
    $assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes((Resolve-Path $AssemblyPath).Path))
} else {
    if (-not ('MicIndicator' -as [type])) {
        $root = Split-Path $PSScriptRoot -Parent
        Add-Type -Path (Join-Path $root 'src\MicIndicator.cs') -ReferencedAssemblies System.Windows.Forms, System.Drawing
    }
    $assembly = [MicIndicator].Assembly
}

$type = $assembly.GetType('MicrophoneTracker', $true)
$tracker = [Activator]::CreateInstance($type)
function Test-Reading($Scenario, [int]$Mute, $Name, $Endpoint, $Expected) {
    $actual = $tracker.Observe($Mute, $Name, $Endpoint)
    if ($actual.ToString() -cne $Expected) { throw "$Scenario expected $Expected, got $actual" }
}

Test-Reading 'Startup without an input' -1 $null $null Refresh
Test-Reading 'Still unavailable' -1 $null $null None
Test-Reading 'First input' 0 'USB' A Refresh
Test-Reading 'Steady input' 0 'USB' A None
Test-Reading 'Mute' 1 'USB' A Refresh
Test-Reading 'Different input with identical name and mute state' 1 'USB' B MicrophoneChanged
Test-Reading 'No repeat notification' 1 'USB' B None
Test-Reading 'Rename' 1 'Headset' B Refresh
Test-Reading 'Disconnect' -1 $null $null Refresh
Test-Reading 'Reconnect same input' 1 'Headset' B Refresh
Test-Reading 'Audio service unavailable on wake' -1 $null $null Refresh
Test-Reading 'Resume with a different default' 0 'Built-in' C MicrophoneChanged
Test-Reading 'ID unavailable but mute changed' 1 'Built-in' $null Refresh
Test-Reading 'ID restored' 1 'Built-in' C None
Test-Reading 'Switch while asleep, no intervening poll' 0 'USB' A MicrophoneChanged
Test-Reading 'Transient volume failure on new input' -1 'Headset' B Refresh
Test-Reading 'New input ready' 0 'Headset' B MicrophoneChanged
Test-Reading 'Sustained loss' -1 $null $null Refresh
Test-Reading 'Repeated failed read' -1 $null $null None
Test-Reading 'Same endpoint returns without a friendly name' 0 $null B Refresh
Test-Reading 'Friendly name recovers' 0 'Headset' B Refresh
Test-Reading 'Rapid switch back to A' 0 'USB' A MicrophoneChanged
Test-Reading 'Switch back to B, now muted' 1 'Headset' B MicrophoneChanged
Test-Reading 'Unmute after switching' 0 'Headset' B Refresh
Test-Reading 'Unnamed new default' 0 $null C MicrophoneChanged
Test-Reading 'Unknown ID during replacement' 0 $null $null None
Test-Reading 'Replacement ID resolves' 0 $null D MicrophoneChanged
Test-Reading 'Same resolved ID' 0 $null D None

# Simulate a fresh process starting before Core Audio can return endpoint IDs.
$tracker = [Activator]::CreateInstance($type)
Test-Reading 'Startup with no ID' 0 'Mic' $null Refresh
Test-Reading 'Empty ID' 0 'Mic' '' None
Test-Reading 'First ID resolves quietly' 0 'Mic' A None
Test-Reading 'Error with stale identity' -1 'Mic' B Refresh
Test-Reading 'Original endpoint recovers' 0 'Mic' A Refresh
Test-Reading 'A real replacement after recovery' 0 'Mic' B MicrophoneChanged
Write-Host 'Microphone transition checks passed.'
