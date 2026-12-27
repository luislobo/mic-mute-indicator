# Default mode builds unsigned Windows test packages. Only -IncludeMsiLifecycle installs them.
[CmdletBinding(DefaultParameterSetName='Windows')]
param(
    [Parameter(ParameterSetName='Windows')][switch]$IncludeMsiLifecycle,
    [Parameter(ParameterSetName='Windows')][switch]$KeepTestInstaller,
    [Parameter(Mandatory, ParameterSetName='Managed')][string]$AssemblyPath,
    [Parameter(Mandatory, ParameterSetName='Client')][string]$ReleaseDirectory,
    [Parameter(Mandatory, ParameterSetName='Client')][string]$SignerThumbprint,
    [Parameter(Mandatory, ParameterSetName='Client')]
    [Parameter(ParameterSetName='Windows')]
    [Parameter(ParameterSetName='Managed')][string]$Tag,
    [switch]$CheckGitHub,
    [string]$ReportPath = (Join-Path $PSScriptRoot '..\dist\validation.json')
)
$ErrorActionPreference = 'Stop'
$mode = $PSCmdlet.ParameterSetName
$root = Split-Path $PSScriptRoot -Parent
$tests = Join-Path $root 'tests'
$report = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($ReportPath)
$checks = [ordered]@{}
$started = [DateTime]::UtcNow
$work = Join-Path ([IO.Path]::GetTempPath()) ('MicIndicator-' + [guid]::NewGuid())
$project = Join-Path $root 'lint\MicIndicator.Lint.csproj'

function Invoke-Check([string]$Name, [scriptblock]$Action, [string]$Skip, [string[]]$Needs) {
    foreach ($dependency in $Needs) {
        if ($checks[$dependency].Status -ne 'Passed') { $Skip = "Requires $dependency"; break }
    }
    if ($Skip) {
        $status = 'Skipped'
        $detail = $Skip
    } else {
        $diagnostics = @()
        try {
            & $Action | ForEach-Object {
                # Native compilers and WiX can write diagnostics to stdout.
                if ($diagnostics.Count -lt 5 -and $_ -match '\b(error|warning)\b') {
                    $diagnostics += [string]$_
                }
                $_
            } | Out-Host
            $status = 'Passed'
            $detail = ''
        } catch {
            $status = 'Failed'
            $detail = (@($_.Exception.Message) + $diagnostics) -join [Environment]::NewLine
            if ($env:GITHUB_ACTIONS -eq 'true') {
                $message = "$detail`n$($_.ScriptStackTrace)"
                $escaped = $message.Replace('%', '%25').Replace("`r", '%0D').Replace("`n", '%0A')
                Write-Host "::error title=${Name}::$escaped"
            }
        }
    }
    $checks[$Name] = [ordered]@{ Status = $status; Detail = $detail }
    Write-Host "[$status] $Name $detail"
}

function Invoke-Tool {
    $tool, $arguments = $args
    & $tool @arguments
    if ($LASTEXITCODE -ne 0) { throw "$tool exited with code $LASTEXITCODE." }
}

Invoke-Check 'PowerShell syntax' {
    foreach ($dir in 'scripts','src','tests') {
        foreach ($file in Get-ChildItem (Join-Path $root $dir) -File -Recurse -Filter '*.ps1') {
            $errors = $null
            [void][Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$errors)
            if ($errors) { throw "$($file.Name) $errors" }
        }
    }
}
Invoke-Check 'Offline release safeguards' { & "$tests\Test-ReleaseChecks.ps1" }
if ($Tag) {
    Invoke-Check 'Release version' { & "$PSScriptRoot\Test-ReleaseVersion.ps1" -Tag $Tag }
}
if ($CheckGitHub) {
    Invoke-Check 'GitHub review' { & "$PSScriptRoot\Review-Security.ps1" }
} else {
    Invoke-Check 'GitHub review' -Skip 'Use -CheckGitHub with an authorized gh CLI.'
}
if ($mode -eq 'Client') {
    Invoke-Check 'Signed packages and Defender' {
        & "$tests\Test-WindowsClient.ps1" -ReleaseDirectory $ReleaseDirectory -Tag $Tag -SignerThumbprint $SignerThumbprint
    }
} else {
    Invoke-Check 'C# analysis' {
        Invoke-Tool dotnet restore $project --source $root
        Invoke-Tool dotnet build $project --no-restore
    }
    Invoke-Check 'C# whitespace' { Invoke-Tool dotnet format whitespace $project --verify-no-changes --no-restore } -Needs 'C# analysis'
    Invoke-Check 'Signed packages and Defender' -Skip 'Use signed client mode on Windows 10 and 11.'
}
if ($mode -eq 'Managed') {
    Invoke-Check 'Microphone transitions' { & "$tests\Test-Microphone.ps1" -AssemblyPath $AssemblyPath }
    Invoke-Check 'External translations' { & "$tests\Test-Localization.ps1" -AssemblyPath $AssemblyPath }
    Invoke-Check 'Embedded translations' { & "$tests\Test-Localization.ps1" -AssemblyPath $AssemblyPath -Embedded }
}
if ($mode -eq 'Windows') {
    $requirements = @('PowerShell syntax','Offline release safeguards','C# analysis','C# whitespace')
    if ($Tag) { $requirements += 'Release version' }
    if ($CheckGitHub) { $requirements += 'GitHub review' }
    Invoke-Check 'Script build and verification' {
        if ($env:OS -ne 'Windows_NT' -or $PSVersionTable.PSEdition -ne 'Desktop') {
            throw 'Run with Windows PowerShell 5.1.'
        }
        # Keep the two Add-Type compilations in separate processes.
        Invoke-Tool powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$PSScriptRoot\Build.ps1"
    } -Needs $requirements
    Invoke-Check 'EXE build and verification' {
        & "$PSScriptRoot\Build-Executable.ps1" -OutputDirectory $work -Version '0.0.1'
    } -Needs 'Script build and verification'
    Invoke-Check 'Tray startup and duplicate launches' {
        & "$tests\Test-Windows.ps1" -Executable (Join-Path $work 'MicIndicator.exe')
    } -Needs 'EXE build and verification'
    Invoke-Check 'MSI build and payload' {
        & "$PSScriptRoot\Build-Installer.ps1" -OutputDirectory $work
        & "$tests\Test-Installer.ps1" -OutputDirectory $work
    } -Needs 'EXE build and verification'
    if ($KeepTestInstaller) {
        Invoke-Check 'Retain unsigned test installer' {
            $msi = Join-Path $root 'dist\MicIndicator-0.0.1-unsigned-test.msi'
            Copy-Item -LiteralPath (Join-Path $work 'MicIndicator.msi') -Destination $msi
            Write-Host "Unsigned test MSI SHA-256 $((Get-FileHash -LiteralPath $msi).Hash)"
        } -Needs 'MSI build and payload','Tray startup and duplicate launches'
    }
} else {
    Invoke-Check 'Windows builds and tray startup' -Skip 'Use the default Windows validation mode.'
}
if ($IncludeMsiLifecycle) {
    Invoke-Check 'MSI lifecycle' {
        & "$tests\Test-MsiLifecycle.ps1" -BuildDirectory $work -AllowInstallation
    } -Needs 'MSI build and payload','Tray startup and duplicate launches'
} else {
    Invoke-Check 'MSI lifecycle' -Skip 'Requires approval and -IncludeMsiLifecycle on a disposable Windows account.'
}
Invoke-Check 'Physical microphones, sleep and SmartScreen' -Skip 'Record interactive results in tests/WINDOWS.md.'
if (Test-Path -LiteralPath $work) {
    if ($checks['MSI lifecycle'].Status -eq 'Failed') {
        Write-Warning "Test packages and MSI logs retained in $work for troubleshooting."
    } else {
        Invoke-Check 'Test directory cleanup' { Remove-Item -LiteralPath $work -Recurse -Force }
    }
}
$summary = [ordered]@{ Passed = 0; Failed = 0; Skipped = 0 }
foreach ($result in $checks.Values) { $summary[$result.Status]++ }
$commit = $null
if (Get-Command git -ErrorAction SilentlyContinue) {
    $commit = git -C $root rev-parse HEAD
    if ($LASTEXITCODE -ne 0) { $commit = $null }
}
$data = [ordered]@{
    Mode = $mode; StartedUtc = $started.ToString('o'); Commit = $commit; Tag = $Tag
    Platform = [Environment]::OSVersion.VersionString; Summary = $summary; Checks = $checks
}
[void][IO.Directory]::CreateDirectory((Split-Path $report -Parent))
$data | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $report -Encoding UTF8
Write-Host "Report $report ($($summary.Passed) passed, $($summary.Failed) failed, $($summary.Skipped) skipped)"
if ($summary.Failed -or -not $summary.Passed) { throw 'Validation failed. See the JSON report.' }
