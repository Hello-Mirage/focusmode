# DeepFocus Administrative Installer
# This script deploys DeepFocus to Program Files, sets up registry run keys,
# and creates Desktop and Start Menu Shortcuts.

$ErrorActionPreference = "Stop"

# Auto-Elevation check
$IsAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $IsAdmin) {
    Write-Host "[-] Requesting administrative privileges for folder installation..." -ForegroundColor Yellow
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

Clear-Host
Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host "           FOCUSMODE WINDOWS INSTALLER SYSTEM" -ForegroundColor Magenta
Write-Host "=========================================================" -ForegroundColor Cyan
Write-Host "Deploying files to your system..." -ForegroundColor Gray

# Define target paths
$InstallPath = "C:\Program Files\DeepFocus"
$AppInstallPath = Join-Path $InstallPath "app"
$DaemonInstallPath = Join-Path $InstallPath "daemon"
$ExtInstallPath = Join-Path $InstallPath "extension"

# Stop any running processes to prevent file locks
Write-Host "[+] Terminating any active DeepFocus processes..." -ForegroundColor Gray
Stop-Process -Name "deepfocus_flutter" -ErrorAction SilentlyContinue | Out-Null
Stop-Process -Name "deepfocus_daemon" -ErrorAction SilentlyContinue | Out-Null
Start-Sleep -Seconds 1

# Create Target Folders
New-Item -ItemType Directory -Force -Path $AppInstallPath | Out-Null
New-Item -ItemType Directory -Force -Path $DaemonInstallPath | Out-Null
New-Item -ItemType Directory -Force -Path $ExtInstallPath | Out-Null

# Copy Assets to Program Files
$CurrentDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ZipFile = Join-Path $CurrentDir "deepfocus_files.zip"

if (Test-Path $ZipFile) {
    Write-Host "[+] Extracting application files to C:\Program Files\DeepFocus..." -ForegroundColor Gray
    # Native extraction of ZIP archive preserving subfolders
    Expand-Archive -Path $ZipFile -DestinationPath $InstallPath -Force
} else {
    Write-Host "[+] Copying application files to C:\Program Files\DeepFocus..." -ForegroundColor Gray
    Copy-Item -Path (Join-Path $CurrentDir "app\*") -Destination $AppInstallPath -Recurse -Force
    Copy-Item -Path (Join-Path $CurrentDir "daemon\*") -Destination $DaemonInstallPath -Recurse -Force
    Copy-Item -Path (Join-Path $CurrentDir "extension\*") -Destination $ExtInstallPath -Recurse -Force
}

# Create Desktop Shortcut using WScript.Shell
Write-Host "[+] Creating Desktop and Start Menu shortcuts..." -ForegroundColor Gray
$WshShell = New-Object -ComObject WScript.Shell

# Desktop shortcut
$DesktopPath = [System.IO.Path]::Combine([Environment]::GetFolderPath("Desktop"), "DeepFocus.lnk")
$Shortcut = $WshShell.CreateShortcut($DesktopPath)
$Shortcut.TargetPath = Join-Path $AppInstallPath "deepfocus_flutter.exe"
$Shortcut.WorkingDirectory = $AppInstallPath
$Shortcut.Description = "Launch DeepFocus Dashboard"
$Shortcut.Save()

# Start Menu shortcut
$StartMenuPath = [System.IO.Path]::Combine([Environment]::GetFolderPath("CommonStartMenu"), "Programs")
$FocusStartMenuPath = [System.IO.Path]::Combine($StartMenuPath, "DeepFocus.lnk")
$ShortcutSM = $WshShell.CreateShortcut($FocusStartMenuPath)
$ShortcutSM.TargetPath = Join-Path $AppInstallPath "deepfocus_flutter.exe"
$ShortcutSM.WorkingDirectory = $AppInstallPath
$ShortcutSM.Description = "Launch DeepFocus Dashboard"
$ShortcutSM.Save()

# Register the Rust background daemon as a Startup application on Windows Logon
Write-Host "[+] Registering Rust Daemon as Windows startup program..." -ForegroundColor Gray
$RegistryPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run"
$DaemonExe = Join-Path $DaemonInstallPath "deepfocus_daemon.exe"
Set-ItemProperty -Path $RegistryPath -Name "DeepFocusDaemon" -Value "`"$DaemonExe`"" -Force

# Start background daemon immediately in background
Write-Host "[+] Launching Rust daemon in background..." -ForegroundColor Gray
Start-Process $DaemonExe -WindowStyle Hidden -ErrorAction SilentlyContinue

# Guide user on Chrome Extension deployment
Write-Host "`n================================────────────────=========" -ForegroundColor Green
Write-Host "       CHROME EXTENSION INSTALLATION INSTRUCTIONS" -ForegroundColor Green
Write-Host "=========================================================" -ForegroundColor Green
Write-Host "To complete the setup, please install the browser companion extension:" -ForegroundColor Gray
Write-Host "1. Chrome has been opened directly to your extension management console." -ForegroundColor White
Write-Host "2. Enable 'Developer Mode' using the toggle in the upper-right corner." -ForegroundColor White
Write-Host "3. Click the 'Load unpacked' button in the upper-left." -ForegroundColor White
Write-Host "4. Navigate and select this directory:" -ForegroundColor White
Write-Host "   $ExtInstallPath" -ForegroundColor Yellow
Write-Host "=========================================================" -ForegroundColor Green

# Open Chrome Extensions Console
Start-Process "chrome.exe" "chrome://extensions/" -ErrorAction SilentlyContinue

# Ask user to start app
Write-Host "`n[✓] DeepFocus installation complete!" -ForegroundColor Green
$StartApp = Read-Host "Would you like to start DeepFocus now? (Y/N)"
if ($StartApp -eq "Y" -or $StartApp -eq "y") {
    Start-Process (Join-Path $AppInstallPath "deepfocus_flutter.exe") -WorkingDirectory $AppInstallPath
}
