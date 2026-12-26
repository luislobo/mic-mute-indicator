param([switch]$SmokeTest)
$ErrorActionPreference = 'Stop'
Add-Type -Path (Join-Path $PSScriptRoot "MicIndicator.cs") -ReferencedAssemblies System.Windows.Forms, System.Drawing
exit [MicIndicator]::Run((Join-Path $PSScriptRoot '..\Resources'), $SmokeTest.IsPresent)
