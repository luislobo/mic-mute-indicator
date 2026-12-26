# Offline only. The fixtures intercept every GitHub call and never change settings.
$ErrorActionPreference = 'Stop'
$scripts = Join-Path (Split-Path $PSScriptRoot -Parent) 'scripts'
function Assert-Blocked([scriptblock]$Command, [string]$Expected) {
    try { & $Command } catch {
        if ($_.Exception.Message -match $Expected) { return }
        throw
    }
    throw "Expected rejection matching $Expected"
}

$notes = [IO.Path]::GetTempFileName()
try {
    $valid = "## Unreleased`n`n## [1.2.3] - 2026-01-02`n- Fix`n## [1.2.2] - 2026-01-01`n- Change"
    Set-Content -LiteralPath $notes -Value $valid
    & "$scripts\Test-ReleaseVersion.ps1" -Tag v1.2.3 -Changelog $notes 6>$null
    foreach ($tag in 'v1.02.3','v256.0.0','v0.256.0','v0.0.65535','v1.2.3-beta','1.2.3') {
        Assert-Blocked { & "$scripts\Test-ReleaseVersion.ps1" -Tag $tag -Changelog $notes } 'MAJOR'
    }
    Assert-Blocked { & "$scripts\Test-ReleaseVersion.ps1" -Tag v1.3.0 -Changelog $notes } 'dated'
    Set-Content -LiteralPath $notes -Value $valid.Replace('1.2.2','1.3.0')
    Assert-Blocked { & "$scripts\Test-ReleaseVersion.ps1" -Tag v1.2.3 -Changelog $notes } 'descending'
    Set-Content -LiteralPath $notes -Value '## [1.2.3] - 2026-01-02'
    Assert-Blocked { & "$scripts\Test-ReleaseVersion.ps1" -Tag v1.2.3 -Changelog $notes } 'notes'
} finally {
    Remove-Item -LiteralPath $notes
}

$sha = 'a' * 40
$fixtures = @{
    'commits/master' = $sha
    '' = 'enabled'
    'vulnerability-alerts' = $null
    'dependabot/alerts' = '0'
    'secret-scanning/alerts' = '0'
    'code-scanning/alerts' = '0'
    'actions/workflows/ci.yml/runs' = 'success'
    'code-scanning/analyses' = @("$sha`t/language:actions`tok","$sha`t/language:csharp`tok")
    'environments/signing' = '1'
    'environments/release' = '1'
    'environments/signing/deployment-branch-policies' = "tag`tv*"
    'environments/release/deployment-branch-policies' = "tag`tv*"
    'environments/signing/variables' = @('SIGNING_THUMBPRINT','SIGNING_TIMESTAMP_URL')
}
function git {
    $global:LASTEXITCODE = 0
    if ($args[2] -eq 'rev-parse') { return $sha }
    if ($args[2] -ne 'status') { throw 'Unexpected git operation' }
}
function gh {
    $global:LASTEXITCODE = 0
    if ($args[0] -ne 'api' -or $args[2] -notin '--jq','--silent') { throw 'Expected a read-only API request' }
    $key = ($args[1] -replace '^repos/luislobo/mic-mute-indicator/?','').Split('?')[0]
    if (-not $fixtures.ContainsKey($key)) { throw "Unexpected endpoint $key" }
    $fixtures[$key]
}
& "$scripts\Review-Security.ps1" 6>$null
function Test-Rejection($Key, $Value, $Expected) {
    $previous = $fixtures[$Key]
    $fixtures[$Key] = $Value
    try { Assert-Blocked { & "$scripts\Review-Security.ps1" } $Expected }
    finally { $fixtures[$Key] = $previous }
}
Test-Rejection 'commits/master' ('b' * 40) 'exact commit'
Test-Rejection '' 'disabled' 'secret scanning'
Test-Rejection 'dependabot/alerts' '1' 'open alerts'
Test-Rejection 'actions/workflows/ci.yml/runs' 'failure' 'push CI'
Test-Rejection 'code-scanning/analyses' "$sha`t/language:actions`tok" 'csharp'
Test-Rejection 'code-scanning/analyses' "$sha`t/language:actions`tfailed" 'actions'
Test-Rejection 'environments/signing' '0' 'reviewers'
Test-Rejection 'environments/release/deployment-branch-policies' @("tag`tv*", "branch`tmain") 'version tags'
Test-Rejection 'environments/signing/variables' 'SIGNING_TIMESTAMP_URL' 'THUMBPRINT'
Write-Host 'Offline release check tests passed.'
