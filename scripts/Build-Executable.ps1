param(
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][string]$Version
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($Version -cnotmatch '^(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,4})$' -or
    [version]$Version -gt [version]'255.255.65534' -or
    ([version]$Version).Minor -gt 255 -or ([version]$Version).Build -gt 65534) {
    throw 'Expected a three-part version within Windows Installer and assembly limits.'
}
$compiler = Join-Path ([Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()) 'csc.exe'
$folder = New-Item -ItemType Directory -Force -Path $OutputDirectory
$output = Join-Path $folder.FullName 'MicIndicator.exe'
$metadata = Join-Path $folder.FullName 'Version.cs'
@"
[assembly: System.Reflection.AssemblyVersion("$Version.0")]
[assembly: System.Reflection.AssemblyFileVersion("$Version.0")]
[assembly: System.Reflection.AssemblyProduct("Microphone Mute Indicator")]
"@ | Set-Content -LiteralPath $metadata -Encoding UTF8
$resources = Get-ChildItem (Join-Path $root 'Resources') -Filter 'Strings*.resx' -File |
    ForEach-Object { "/resource:$($_.FullName),$($_.Name)" }
& $compiler /nologo /target:winexe /platform:anycpu /optimize+ /warnaserror+ "/out:$output" `
    /reference:System.Drawing.dll /reference:System.Windows.Forms.dll `
    @resources $metadata (Join-Path $root 'src\MicIndicator.cs')
if ($LASTEXITCODE -ne 0) { throw "C# compiler failed with $LASTEXITCODE" }
& (Join-Path $root 'tests\Test-Localization.ps1') -AssemblyPath $output -Embedded
& (Join-Path $root 'tests\Test-Microphone.ps1') -AssemblyPath $output
