$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$folders = @('src', 'tests', 'scripts') | ForEach-Object { Join-Path $root $_ }
foreach ($file in Get-ChildItem -Path $folders -Filter '*.ps1' -File -Recurse) {
    $tokens = $null
    $errors = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$errors)
    if ($errors.Count -gt 0) { throw "$($file.FullName): $($errors -join '; ')" }
}
& (Join-Path $root 'tests\Test-Localization.ps1')

& (Join-Path $root 'tests\Test-Microphone.ps1')
