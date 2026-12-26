param(
    [Parameter(Mandatory)][string]$Tag,
    [Parameter(Mandatory)][string]$Thumbprint,
    [Parameter(Mandatory)][string]$TimestampUrl
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($Tag -cnotmatch '^v[0-9]+\.[0-9]+\.[0-9]+$') { throw 'Expected vMAJOR.MINOR.PATCH.' }
if ($Thumbprint -notmatch '^[0-9a-f]{40}$' -or $TimestampUrl -notmatch '^https://[^\s]+$') {
    throw 'Provide the approved signing certificate thumbprint and HTTPS timestamp service.'
}
$signTool = (Get-Command signtool.exe -CommandType Application -ErrorAction Stop).Source
function Sign-File([string]$Path) {
    & $signTool sign /fd SHA256 /sha1 $Thumbprint /tr $TimestampUrl /td SHA256 $Path
    if ($LASTEXITCODE -ne 0) { throw "Signing failed for $Path" }
    & $signTool verify /pa /all /tw $Path
    if ($LASTEXITCODE -ne 0) { throw "Verification failed for $Path" }
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Thumbprint -ne $Thumbprint -or
        -not $signature.TimeStamperCertificate) { throw "Untrusted signer or missing timestamp for $Path" }
}

# Use a fresh workspace and publish only the explicitly selected files.
$build = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
$destination = Join-Path $root 'dist\release'
if (Test-Path $destination) { throw 'Use a clean release checkout.' }
try {
    & "$PSScriptRoot\Build.ps1"
    & "$PSScriptRoot\Build-Executable.ps1" -OutputDirectory $build -Version $Tag.Substring(1)
    $exe = Join-Path $build 'MicIndicator.exe'
    $msi = Join-Path $build 'MicIndicator.msi'
    Sign-File $exe
    & "$PSScriptRoot\Build-Installer.ps1" -OutputDirectory $build
    Sign-File $msi
    & "$root\tests\Test-Installer.ps1" -OutputDirectory $build

    New-Item -ItemType Directory -Path $destination | Out-Null
    $prefix = "mic-mute-indicator-$Tag"
    Copy-Item "$root\dist\mic-mute-indicator.zip" "$destination\$prefix-script.zip"
    Copy-Item $msi "$destination\$prefix.msi"
    Compress-Archive -Path $exe, "$root\README.md", "$root\CHANGELOG.md", "$root\LICENSE" -DestinationPath "$destination\$prefix-portable.zip"
    $hashes = Get-ChildItem $destination -File | Sort-Object Name | ForEach-Object {
        "$((Get-FileHash $_.FullName -Algorithm SHA256).Hash)  $($_.Name)"
    }
    $hashes | Set-Content "$destination\SHA256SUMS.txt" -Encoding ASCII
} finally {
    if (Test-Path $build) { Remove-Item -LiteralPath $build -Recurse -Force }
}
