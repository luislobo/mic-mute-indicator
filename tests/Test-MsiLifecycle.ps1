# Only run against fresh test builds in a disposable, non-elevated Windows account.
param(
    [Parameter(Mandatory)][string]$BuildDirectory,
    [switch]$AllowInstallation
)
$ErrorActionPreference = 'Stop'
if (-not $AllowInstallation) { throw 'MSI installation requires explicit approval.' }
if ($env:OS -ne 'Windows_NT' -or $PSVersionTable.PSEdition -ne 'Desktop') {
    throw 'Use Windows PowerShell 5.1.'
}
$user = [Security.Principal.WindowsPrincipal]::new([Security.Principal.WindowsIdentity]::GetCurrent())
if ($user.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Use a disposable standard account without elevation.'
}

$installPath = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'MicIndicator'
$shortcut = Join-Path ([Environment]::GetFolderPath('Programs')) 'Microphone Mute Indicator.lnk'
$registry = 'HKCU:\Software\MicIndicator'
$installedExe = Join-Path $installPath 'MicIndicator.exe'
$installer = New-Object -ComObject WindowsInstaller.Installer
$upgradeCode = '{08D9D723-0DE9-478B-A133-9239B91029D3}'
function Assert-EmptyProfile {
    if ($installer.RelatedProducts($upgradeCode).Count -ne 0) { throw 'An indicator product is registered.' }
    foreach ($path in $installPath, $shortcut, $registry) {
        if (Test-Path -LiteralPath $path) { throw "Unexpected existing path: $path" }
    }
}

function Get-ProductCode([string]$Folder) {
    $database = $installer.OpenDatabase((Join-Path $Folder 'MicIndicator.msi'), 0)
    $view = $database.OpenView("SELECT ``Value`` FROM ``Property`` WHERE ``Property`` = 'ProductCode'")
    $view.Execute()
    $code = $view.Fetch().StringData(1)
    $view.Close()
    if (-not $code) { throw 'Missing MSI product code.' }
    return $code
}

function Invoke-Msi([string]$Action, [string]$Folder, [string]$LogName) {
    $path = Join-Path $Folder 'MicIndicator.msi'
    $log = Join-Path $BuildDirectory "$LogName.log"
    $arguments = "$Action `"$path`" /qn /norestart /L*v `"$log`""
    $process = Start-Process -FilePath "$env:SystemRoot\System32\msiexec.exe" -ArgumentList $arguments -Wait -PassThru
    if ($LogName -eq 'downgrade') {
        # An unrelated installer failure must never count as a successful rejection.
        if ($process.ExitCode -ne 1603 -or
            -not (Select-String -LiteralPath $log -SimpleMatch 'A newer version of Microphone Mute Indicator is already installed.' -Quiet)) {
            throw "Downgrade was not explicitly rejected (exit $($process.ExitCode))."
        }
    } elseif ($process.ExitCode -ne 0) {
        throw "$LogName failed with MSI exit code $($process.ExitCode)."
    }
}

function Assert-Installed([string]$Folder, [string]$Version) {
    if ($installer.RelatedProducts($upgradeCode).Count -ne 1) { throw 'Expected exactly one installed product.' }
    if ((Get-ItemProperty -LiteralPath $registry -Name Version).Version -ne $Version) {
        throw "Expected registered version $Version."
    }
    $expected = Get-FileHash -LiteralPath (Join-Path $Folder 'MicIndicator.exe')
    if ((Get-FileHash -LiteralPath $installedExe).Hash -ne $expected.Hash) { throw 'Installed EXE differs from build.' }
    if (-not (Test-Path -LiteralPath $shortcut -PathType Leaf)) { throw 'Start menu shortcut is missing.' }
    $shell = New-Object -ComObject WScript.Shell
    if ($shell.CreateShortcut($shortcut).TargetPath -ne $installedExe) { throw 'Unexpected shortcut target.' }
}

Assert-EmptyProfile
$scripts = Join-Path (Split-Path $PSScriptRoot -Parent) 'scripts'
$upgrade = Join-Path $BuildDirectory 'upgrade'
& "$scripts\Build-Executable.ps1" -OutputDirectory $upgrade -Version '0.0.2'
& "$scripts\Build-Installer.ps1" -OutputDirectory $upgrade
Assert-EmptyProfile
$marker = Join-Path $installPath ([guid]::NewGuid().ToString() + '.txt')
$oldProductCode = Get-ProductCode $BuildDirectory
$newProductCode = Get-ProductCode $upgrade
if ($oldProductCode -eq $newProductCode) { throw 'The upgrade needs a distinct product code.' }
$createdMarker = $false
try {
    Invoke-Msi /i $BuildDirectory 'install'
    Assert-Installed $BuildDirectory '0.0.1'
    [IO.File]::WriteAllText($marker, 'unrelated file')
    $createdMarker = $true
    Invoke-Msi /i $upgrade 'upgrade'
    Assert-Installed $upgrade '0.0.2'
    Invoke-Msi /i $BuildDirectory 'downgrade'
    Assert-Installed $upgrade '0.0.2'
} finally {
    # Uninstall by the exact test MSI, never by a display name or broad product search.
    # INSTALLSTATE_DEFAULT (5) means installed for the current user.
    if ($installer.ProductState($newProductCode) -eq 5) { Invoke-Msi /x $upgrade 'uninstall-upgrade' }
    if ($installer.ProductState($oldProductCode) -eq 5) { Invoke-Msi /x $BuildDirectory 'uninstall-original' }
    if ($createdMarker) {
        if (-not (Test-Path -LiteralPath $marker)) { throw 'Installer deleted an unrelated file.' }
        if ([IO.File]::ReadAllText($marker) -ne 'unrelated file') { throw 'Installer modified an unrelated file.' }
        Remove-Item -LiteralPath $marker
        # Remove only the empty test directory left behind by the preservation check.
        [IO.Directory]::Delete($installPath, $false)
    }
}
Assert-EmptyProfile
Write-Host 'Per-user install, upgrade, downgrade rejection and uninstall passed.'
