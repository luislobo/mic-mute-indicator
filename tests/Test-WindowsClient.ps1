# Run on each client OS with the reviewed, signed packages. Does not launch or install them.
param(
    [Parameter(Mandatory)][string]$ReleaseDirectory,
    [Parameter(Mandatory)][ValidatePattern('^v[0-9]+\.[0-9]+\.[0-9]+$')][string]$Tag,
    [Parameter(Mandatory)][ValidatePattern('^[A-Fa-f0-9]{40}$')][string]$SignerThumbprint
)
$ErrorActionPreference = 'Stop'
$os = Get-CimInstance -ClassName Win32_OperatingSystem
if ($os.ProductType -ne 1 -or ([version]$os.Version).Major -ne 10 -or [int]$os.BuildNumber -lt 10240) {
    throw 'Use a Windows 10 or 11 client desktop.'
}
$client = if ([int]$os.BuildNumber -ge 22000) { 'Windows 11' } else { 'Windows 10' }
Write-Host "Checking $Tag on $client build $($os.BuildNumber) ($($os.OSArchitecture))"
$folder = (Resolve-Path -LiteralPath $ReleaseDirectory).Path
$prefix = "mic-mute-indicator-$Tag"
$portable = "$prefix-portable.zip"
$installer = "$prefix.msi"
$manifest = @(Get-Content -LiteralPath (Join-Path $folder 'SHA256SUMS.txt'))
if ($manifest.Count -ne 3) { throw 'Expected three checksums.' }
foreach ($name in "$prefix-script.zip", $portable, $installer) {
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $folder $name)).Hash
    if ($manifest -notcontains "$hash  $name") { throw "Missing or incorrect checksum for $name" }
}

function Assert-TrustedFile([string]$Path) {
    $signature = Get-AuthenticodeSignature -LiteralPath $Path
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Thumbprint -ne $SignerThumbprint -or
        -not $signature.TimeStamperCertificate) { throw "Check signature, certificate and timestamp on $Path" }
}

$defender = Get-MpComputerStatus
if (-not $defender.AntivirusEnabled -or -not $defender.RealTimeProtectionEnabled -or
    $defender.DefenderSignaturesOutOfDate -or -not $defender.AntivirusSignatureVersion) {
    throw 'Active Microsoft Defender with current definitions is required for this check.'
}
$start = Get-Date
Start-MpScan -ScanType CustomScan -ScanPath $folder
Assert-TrustedFile (Join-Path $folder $installer)
Add-Type -AssemblyName System.IO.Compression.FileSystem
$temp = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    $exe = Join-Path $temp 'MicIndicator.exe'
    $zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $folder $portable))
    try {
        $entries = @($zip.Entries | Where-Object { $_.FullName -eq 'MicIndicator.exe' })
        if ($entries.Count -ne 1) { throw 'Expected a single portable executable.' }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entries[0], $exe)
    } finally {
        $zip.Dispose()
    }
    Start-MpScan -ScanType CustomScan -ScanPath $exe
    $detections = @(Get-MpThreatDetection | Where-Object {
        $_.InitialDetectionTime -ge $start -or $_.LastThreatStatusChangeTime -ge $start
    })
    if ($detections.Count) { throw 'Review new Defender events in Protection history before continuing.' }
    Assert-TrustedFile $exe
    $actual = [Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion
    if ($actual -ne ($Tag.Substring(1) + '.0')) { throw "Unexpected executable version $actual" }
} finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}
Write-Host "Checksums, signatures, version and Defender checks passed (definitions $($defender.AntivirusSignatureVersion))."
Write-Host 'SmartScreen, tray behavior and installation still require interactive checks.'
