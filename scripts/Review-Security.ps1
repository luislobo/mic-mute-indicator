# Run locally on master with a maintainer's existing gh CLI authorization. GET only.
$ErrorActionPreference = 'Stop'
$repo = 'luislobo/mic-mute-indicator'
$root = Split-Path $PSScriptRoot -Parent
# Avoid nested quotes in jq expressions so Windows PowerShell 5.1 passes them intact.
function Read-GitHub([string]$Path, [string]$Filter) {
    $result = gh api "repos/$repo$Path" --jq $Filter
    if ($LASTEXITCODE -ne 0) { throw "Cannot read $Path. Check the existing account's repository access." }
    return $result
}
$commit = Read-GitHub '/commits/master' '.sha'
if ($commit -cnotmatch '^[0-9a-f]{40}$') { throw 'Cannot resolve master.' }
$local = git -C $root rev-parse HEAD
if ($LASTEXITCODE -ne 0 -or $local -ne $commit) { throw 'Review the exact commit currently on origin/master.' }
$changes = git -C $root status --porcelain
if ($LASTEXITCODE -ne 0 -or $changes) { throw 'Review from a clean checkout.' }

if ((Read-GitHub '' '.security_and_analysis.secret_scanning.status') -ne 'enabled') {
    throw 'Cannot confirm secret scanning is enabled.'
}
gh api "repos/$repo/vulnerability-alerts" --silent
if ($LASTEXITCODE -ne 0) { throw 'Cannot confirm Dependabot alerts are enabled.' }
foreach ($service in 'dependabot','secret-scanning','code-scanning') {
    $count = Read-GitHub "/$service/alerts?state=open&per_page=1" 'length'
    if ($count -ne '0') { throw "$service has open alerts or could not be verified." }
}

$run = Read-GitHub "/actions/workflows/ci.yml/runs?branch=master&head_sha=$commit&event=push&per_page=1" '.workflow_runs[0].conclusion'
if ($run -ne 'success') { throw "No successful latest push CI run for $commit." }
$analyses = Read-GitHub '/code-scanning/analyses?ref=refs%2Fheads%2Fmaster&tool_name=CodeQL&per_page=100' '.[] | [.commit_sha, .category, (.error | length)] | @tsv'
foreach ($language in 'actions','csharp') {
    $pattern = "^$commit`t/language:$language/?`t"
    $latest = $analyses | Where-Object { $_ -match $pattern } | Select-Object -First 1
    if (-not $latest -or $latest -notmatch ($pattern + '0$')) {
        throw "Missing or failed CodeQL analysis for $language at $commit."
    }
}
foreach ($name in 'signing','release') {
    $reviewers = Read-GitHub "/environments/$name" '[.protection_rules[].reviewers[]?] | length'
    if ($reviewers -notmatch '^[1-9][0-9]*$') { throw "Configure required reviewers for $name." }
    $rules = Read-GitHub "/environments/$name/deployment-branch-policies" '.branch_policies[] | [.type, .name] | @tsv'
    if (-not $rules -or ($rules -cnotmatch "^tag`tv.+$")) {
        throw "Confirm the $name environment permits only version tags (v*)."
    }
}
$names = Read-GitHub '/environments/signing/variables' '.variables[].name'
foreach ($name in 'SIGNING_THUMBPRINT','SIGNING_TIMESTAMP_URL') {
    if ($names -notcontains $name) { throw "Missing $name in signing." }
}
Write-Host "Read-only checks passed for $commit. Review tag rules, signer isolation and permissions before approval."
