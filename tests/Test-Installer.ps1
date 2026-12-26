param([Parameter(Mandatory)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$folder = (Resolve-Path -LiteralPath $OutputDirectory).Path
$msi = Join-Path $folder 'MicIndicator.msi'
$extract = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
try {
    # Administrative extraction leaves the runner's installed applications untouched.
    $process = Start-Process msiexec.exe -ArgumentList "/a `"$msi`" /qn /norestart TARGETDIR=`"$extract`"" -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "MSI extraction failed with $($process.ExitCode)" }
    $files = @(Get-ChildItem $extract -Recurse -File -Filter MicIndicator.exe)
    if ($files.Count -ne 1 -or
        (Get-FileHash $files[0].FullName).Hash -ne (Get-FileHash (Join-Path $folder 'MicIndicator.exe')).Hash) {
        throw 'Installer does not contain the expected executable.'
    }
    Write-Host 'MSI payload matches the input executable.'
} finally {
    if (Test-Path $extract) { Remove-Item -LiteralPath $extract -Recurse -Force }
}
