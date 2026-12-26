param([Parameter(Mandatory)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$folder = (Resolve-Path -LiteralPath $OutputDirectory).Path
$exe = Join-Path $folder 'MicIndicator.exe'
$version = [version]([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion)
$wix = Join-Path $env:WIX 'bin'
$object = Join-Path $folder 'MicIndicator.wixobj'
$msi = Join-Path $folder 'MicIndicator.msi'

& (Join-Path $wix 'candle.exe') -nologo -wx "-dVersion=$($version.ToString(3))" `
    "-dSource=$folder" "-dRoot=$root" -out $object (Join-Path $root 'installer\MicIndicator.wxs')
if ($LASTEXITCODE -ne 0) { throw "WiX compiler failed with $LASTEXITCODE" }
& (Join-Path $wix 'light.exe') -nologo -wx -ext WixUIExtension -out $msi $object
if ($LASTEXITCODE -ne 0) { throw "WiX linker failed with $LASTEXITCODE" }
