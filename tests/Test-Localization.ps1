param([string]$AssemblyPath, [switch]$Embedded, [string]$PackageRoot)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if ($PackageRoot) { $root = $PackageRoot }
$resources = Join-Path $root 'Resources'
# Loading an EXE from bytes does not load its Windows Forms dependency.
if (-not ('System.Resources.ResXResourceReader' -as [type])) {
    Add-Type -AssemblyName System.Windows.Forms
}
if ($AssemblyPath) {
    $assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes((Resolve-Path $AssemblyPath).Path))
    $type = $assembly.GetType('MicIndicator', $true)
} else {
    Add-Type -Path (Join-Path $root 'src\MicIndicator.cs') -ReferencedAssemblies System.Windows.Forms, System.Drawing
    $type = [MicIndicator]
}
$load = $type.GetMethod('LoadStrings', [Reflection.BindingFlags]'NonPublic,Static')
$keys = @('Checking', 'Unavailable', 'Muted', 'Unmuted', 'SoundSettings', 'Exit', 'UnknownMicrophone', 'MicrophoneChanged')
$cases = [ordered]@{
    'en-US' = 'Strings.resx'
    'it-IT' = 'Strings.resx'
    'es-MX' = 'Strings.es.resx'
    'fr-CA' = 'Strings.fr.resx'
    'pt-BR' = 'Strings.pt.resx'
    'de-DE' = 'Strings.de.resx'
    'ru-RU' = 'Strings.ru.resx'
    'ar-SA' = 'Strings.ar.resx'
    'bn-BD' = 'Strings.bn.resx'
    'hi-IN' = 'Strings.hi.resx'
    'id-ID' = 'Strings.id.resx'
    'ja-JP' = 'Strings.ja.resx'
    'ko-KR' = 'Strings.ko.resx'
    'vi-VN' = 'Strings.vi.resx'
    'zh-CN' = 'Strings.zh-Hans.resx'
    'zh-SG' = 'Strings.zh-Hans.resx'
    'zh-TW' = 'Strings.zh-Hant.resx'
    'zh-HK' = 'Strings.zh-Hant.resx'
}
foreach ($case in $cases.GetEnumerator()) {
    $reader = [System.Resources.ResXResourceReader]::new((Join-Path $resources $case.Value))
    $expected = @{}
    foreach ($entry in $reader) { $expected[$entry.Key] = [string]$entry.Value }
    $reader.Close()
    $culture = [Globalization.CultureInfo]::GetCultureInfo($case.Key)
    $directory = [string]$resources
    if ($Embedded) { $directory = $null }
    $actual = $load.Invoke($null, @($directory, $culture))
    foreach ($key in $keys) {
        if (-not $expected.ContainsKey($key) -or [string]::IsNullOrWhiteSpace($expected[$key])) { throw "$($case.Value): missing $key" }
        if ($actual[$key] -cne $expected[$key]) { throw "$($case.Key): unexpected $key" }
    }
    foreach ($key in @('Muted', 'Unmuted')) {
        if ($actual[$key] -notmatch '\{0\}') { throw "$($case.Key): $key lacks {0}" }
    }
}
Write-Host "Localization checks passed for $($cases.Count) cultures."