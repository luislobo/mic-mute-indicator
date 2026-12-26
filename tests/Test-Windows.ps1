param([Parameter(Mandatory)][string]$Executable)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

function Test-Startup([string]$Program, [string]$Arguments) {
    $process = Start-Process -FilePath $Program -ArgumentList $Arguments -PassThru
    if (-not $process.WaitForExit(30000)) {
        $process.Kill()
        throw "$Program did not exit after its first timer tick."
    }
    if ($process.ExitCode -ne 0) { throw "$Program failed with $($process.ExitCode)" }
}

$folder = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
try {
    Expand-Archive -LiteralPath (Join-Path $root 'dist\mic-mute-indicator.zip') -DestinationPath $folder
    foreach ($file in 'StartMicIndicator.cmd', 'src\MicIndicator.cs', 'src\MicIndicator.ps1') {
        if (-not (Test-Path (Join-Path $folder $file) -PathType Leaf)) { throw "Missing $file" }
    }
    & (Join-Path $root 'tests\Test-Localization.ps1') -PackageRoot $folder
    Test-Startup 'powershell.exe' "-NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File `"$folder\src\MicIndicator.ps1`" -SmokeTest"
    Test-Startup $Executable '--smoke-test'
    Write-Host 'Script and executable completed the tray startup and polling checks.'
} finally {
    if (Test-Path $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
}
