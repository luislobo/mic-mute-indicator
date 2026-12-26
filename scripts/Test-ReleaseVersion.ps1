param(
    [Parameter(Mandatory)][string]$Tag,
    [string]$Changelog = (Join-Path $PSScriptRoot '..\CHANGELOG.md')
)
$ErrorActionPreference = 'Stop'
if ($Tag -cnotmatch '^v(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,2})\.(0|[1-9][0-9]{0,4})$' -or
    [int]$Matches[1] -gt 255 -or [int]$Matches[2] -gt 255 -or [int]$Matches[3] -gt 65534) {
    throw 'Expected vMAJOR.MINOR.PATCH with no leading zeros, within v255.255.65534.'
}
$version = $Tag.Substring(1)
$sections = (Get-Content -Raw -LiteralPath $Changelog -Encoding UTF8) -split '(?m)^## '
$releases = @($sections | Select-Object -Skip 1 | Where-Object { $_ -notmatch '^Unreleased\s' })
if (-not $releases.Count -or -not $releases[0].StartsWith("[$version] - ")) {
    throw "Add a dated [$version] entry at the top of the released changelog entries."
}
$previous = $null
foreach ($entry in $releases) {
    if ($entry -notmatch '^\[([0-9]+\.[0-9]+\.[0-9]+)\] - ([0-9]{4}-[0-9]{2}-[0-9]{2})\r?\n\s*\S') {
        throw 'Each release must have a dated heading and release notes.'
    }
    $current = [version]$Matches[1]
    [void][datetime]::ParseExact($Matches[2], 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
    if ($previous -and $current -ge $previous) { throw 'List versions in strictly descending order.' }
    $previous = $current
}
Write-Host "Release version and changelog agree on $Tag."
