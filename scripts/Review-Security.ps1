# Run as a maintainer with an already authorized gh CLI. All requests are GETs.
$ErrorActionPreference = 'Stop'
$repo = 'luislobo/mic-mute-indicator'
function Assert-NoAlerts([string]$Endpoint) {
    $count = gh api "repos/$repo/$Endpoint/alerts?state=open&per_page=1" --jq 'length'
    if ($LASTEXITCODE -ne 0 -or $count -ne '0') {
        throw "$Endpoint has open alerts or could not be verified."
    }
}
$status = gh api "repos/$repo" --jq '.security_and_analysis.secret_scanning.status'
if ($LASTEXITCODE -ne 0 -or $status -ne 'enabled') { throw 'Cannot confirm secret scanning is enabled.' }
gh api "repos/$repo/vulnerability-alerts" --silent
if ($LASTEXITCODE -ne 0) { throw 'Cannot confirm Dependabot alerts are enabled.' }
Assert-NoAlerts 'dependabot'
Assert-NoAlerts 'secret-scanning'
Assert-NoAlerts 'code-scanning'
$commit = gh api "repos/$repo/commits/master" --jq '.sha'
if ($LASTEXITCODE -ne 0 -or $commit -notmatch '^[0-9a-f]{40}$') { throw 'Cannot resolve master.' }
Write-Host "Review the successful CI run and CodeQL results for master at $commit before authorizing that SHA."
