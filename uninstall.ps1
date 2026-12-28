# Remove OrcaBridge and the files it created on Windows. OrcaSlicer is untouched.
$ErrorActionPreference = "SilentlyContinue"
foreach ($Scheme in @("bambustudio", "bambustudioopen")) {
    $Base = "HKCU:\Software\Classes\$Scheme"
    if (Test-Path -LiteralPath $Base) { Remove-Item -LiteralPath $Base -Recurse -Force }
}
$InstallDir = Join-Path $env:LOCALAPPDATA "Programs\OrcaBridge"
if (Test-Path -LiteralPath $InstallDir) { Remove-Item -LiteralPath $InstallDir -Recurse -Force }
$State = Join-Path $env:LOCALAPPDATA "OrcaBridge"
if (Test-Path -LiteralPath $State) { Remove-Item -LiteralPath $State -Recurse -Force }
Write-Host "OrcaBridge uninstalled."
