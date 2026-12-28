# OrcaBridge installer for Windows 10/11 x64.
# Usage: irm https://raw.githubusercontent.com/seanmckenzie428/orca-bridge/main/install.ps1 | iex
# Optional environment overrides: ORCA_BRIDGE_VERSION (for example v1.0.0),
# ORCA_BRIDGE_LOCAL_ZIP (install from a downloaded zip; used by CI).
$ErrorActionPreference = "Stop"
$Version = if ($env:ORCA_BRIDGE_VERSION) { $env:ORCA_BRIDGE_VERSION } else { "latest" }
$LocalZip = if ($env:ORCA_BRIDGE_LOCAL_ZIP) { $env:ORCA_BRIDGE_LOCAL_ZIP } else { "" }
$Repo = "seanmckenzie428/orca-bridge"
$Asset = "OrcaBridge-windows-x64.zip"
$InstallDir = Join-Path $env:LOCALAPPDATA "Programs\OrcaBridge"
$Exe = Join-Path $InstallDir "orca-bridge.exe"
$Tmp = Join-Path ([System.IO.Path]::GetTempPath()) ("orcabridge-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $Tmp -Force | Out-Null
try {
    $Zip = Join-Path $Tmp $Asset
    if ($LocalZip) {
        Copy-Item -LiteralPath $LocalZip -Destination $Zip -Force
    } else {
        if ($Version -eq "latest") {
            $Url = "https://github.com/$Repo/releases/latest/download/$Asset"
        } else {
            $Url = "https://github.com/$Repo/releases/download/$Version/$Asset"
        }
        Write-Host "Downloading $Asset ($Version)..."
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $Url -OutFile $Zip -UseBasicParsing
    }
    Expand-Archive -LiteralPath $Zip -DestinationPath (Join-Path $Tmp "unpack") -Force
    $Found = Get-ChildItem -LiteralPath (Join-Path $Tmp "unpack") -Recurse -Filter "orca-bridge.exe" | Select-Object -First 1
    if (-not $Found) { throw "archive did not contain orca-bridge.exe" }
    if (Test-Path -LiteralPath $InstallDir) { Remove-Item -LiteralPath $InstallDir -Recurse -Force }
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    Copy-Item -LiteralPath $Found.FullName -Destination $Exe -Force
    Unblock-File -LiteralPath $Exe -ErrorAction SilentlyContinue

    foreach ($Scheme in @("bambustudio", "bambustudioopen")) {
        $Base = "HKCU:\Software\Classes\$Scheme"
        New-Item -Path $Base -Force | Out-Null
        Set-ItemProperty -Path $Base -Name "(default)" -Value "URL:OrcaBridge MakerWorld slicer link"
        New-ItemProperty -Path $Base -Name "URL Protocol" -Value "" -PropertyType String -Force | Out-Null
        $Cmd = "$Base\shell\open\command"
        New-Item -Path $Cmd -Force | Out-Null
        Set-ItemProperty -Path $Cmd -Name "(default)" -Value "`"$Exe`" `"%1`""
    }
    $State = Join-Path $env:LOCALAPPDATA "OrcaBridge"
    Write-Host "Installed $Exe"
    Write-Host "Log:    $(Join-Path $State 'OrcaBridge.log')"
    Write-Host "Models: $(Join-Path $State 'models')"
    Write-Host "Click 'Open in Bambu Studio' on MakerWorld; OrcaBridge will handle it."
    Write-Host "Make sure OrcaSlicer is installed, or set ORCA_BRIDGE_ORCA_APP to orca-slicer.exe."
} finally {
    Remove-Item -LiteralPath $Tmp -Recurse -Force -ErrorAction SilentlyContinue
}
