param([Parameter(Mandatory)][string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$source = Join-Path $root 'installer\MicIndicator.wxs'
# ICE91 warns that LocalAppData files cannot serve a machine-wide installation.
# Exclude it only while this package explicitly rejects that installation mode.
[xml]$wixSource = Get-Content -LiteralPath $source -Raw
$product = $wixSource.Wix.Product
if ($product.Package.InstallScope -cne 'perUser' -or
    $product.Package.InstallPrivileges -cne 'limited' -or
    $product.Condition.InnerText -cne 'NOT ALLUSERS') {
    throw 'Revisit ICE91 validation before changing the per-user installation scope.'
}
$folder = (Resolve-Path -LiteralPath $OutputDirectory).Path
$exe = Join-Path $folder 'MicIndicator.exe'
$version = [version]([Diagnostics.FileVersionInfo]::GetVersionInfo($exe).FileVersion)
$wix = Join-Path $env:WIX 'bin'
$object = Join-Path $folder 'MicIndicator.wixobj'
$msi = Join-Path $folder 'MicIndicator.msi'

& (Join-Path $wix 'candle.exe') -nologo -wx "-dVersion=$($version.ToString(3))" `
    "-dSource=$folder" "-dRoot=$root" -out $object $source
if ($LASTEXITCODE -ne 0) { throw "WiX compiler failed with $LASTEXITCODE" }
& (Join-Path $wix 'light.exe') -nologo -wx -sice:ICE91 -out $msi $object
if ($LASTEXITCODE -ne 0) { throw "WiX linker failed with $LASTEXITCODE" }
