param([Parameter(Mandatory)][string]$Executable)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

function Test-Startup([string]$Program, [string]$Arguments, [int]$ExpectedExit = 0) {
    $options = @{ FilePath = $Program; PassThru = $true }
    if ($Arguments) { $options.ArgumentList = $Arguments }
    $process = Start-Process @options
    if (-not $process.WaitForExit(30000)) {
        $process.Kill()
        throw "$Program did not exit within 30 seconds."
    }
    if ($process.ExitCode -ne $ExpectedExit) { throw "$Program returned $($process.ExitCode), expected $ExpectedExit." }
}

$folder = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
try {
    Expand-Archive -LiteralPath (Join-Path $root 'dist\mic-mute-indicator.zip') -DestinationPath $folder
    foreach ($file in 'CHANGELOG.md', 'StartMicIndicator.cmd', 'src\MicIndicator.cs', 'src\MicIndicator.ps1') {
        if (-not (Test-Path (Join-Path $folder $file) -PathType Leaf)) { throw "Missing $file" }
    }
    & (Join-Path $root 'tests\Test-Localization.ps1') -PackageRoot $folder
    $launch = "-NoProfile -NonInteractive -STA -ExecutionPolicy Bypass -File `"$folder\src\MicIndicator.ps1`""
    $first = $false
    $guard = [Threading.Mutex]::new($false, 'Local\MicMuteIndicator.Tray', [ref]$first)
    try {
        if (-not $first) { throw 'Exit the running indicator before testing.' }
        # A second normal launch exits quietly. A blocked smoke test reports a distinct code.
        Test-Startup 'powershell.exe' $launch
        Test-Startup $Executable ''
        Test-Startup 'powershell.exe' "$launch -SmokeTest" 2
        Test-Startup $Executable '--smoke-test' 2
    } finally {
        $guard.Dispose()
    }
    Test-Startup 'powershell.exe' "$launch -SmokeTest"
    Test-Startup $Executable '--smoke-test'
    Write-Host 'Script and executable completed the tray startup and polling checks.'
} finally {
    if (Test-Path $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
}
