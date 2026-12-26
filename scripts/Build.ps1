$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
& (Join-Path $PSScriptRoot 'Verify.ps1')
$destination = Join-Path $root 'dist\mic-mute-indicator.zip'
New-Item -ItemType Directory -Path (Split-Path $destination -Parent) -Force | Out-Null
$inputs = @('src', 'Resources', 'StartMicIndicator.cmd', 'README.md', 'CHANGELOG.md', 'LICENSE') | ForEach-Object { Join-Path $root $_ }
Compress-Archive -Path $inputs -DestinationPath $destination -Force
Write-Host "Built $destination"
