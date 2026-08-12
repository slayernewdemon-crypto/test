# One-command installer for Laptop Security Lock
# Simple (recommended — download then run, less AV noise than irm|iex):
#   irm https://raw.githubusercontent.com/YOURUSER/simple-desktop-app/main/install.ps1 -OutFile install.ps1
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
#
# Or set zip URL first:
#   $env:LOCK_ZIP_URL = "https://github.com/YOURUSER/simple-desktop-app/archive/refs/heads/main.zip"

$ErrorActionPreference = "Stop"

$DefaultZipUrl = if ($env:LOCK_ZIP_URL) {
    $env:LOCK_ZIP_URL
} else {
    # CHANGE THIS after you push to GitHub:
    "https://github.com/YOURUSER/simple-desktop-app/archive/refs/heads/main.zip"
}

$InstallDir = if ($env:LOCK_INSTALL_DIR) {
    $env:LOCK_INSTALL_DIR
} else {
    Join-Path $env:LOCALAPPDATA "LaptopSecurityLock"
}

$TaskName = "Laptop Security Lock"

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " Laptop Security Lock - Setup"
Write-Host "========================================" -ForegroundColor Cyan
Write-Host " This is a legitimate screen-lock tool."
Write-Host " It is NOT malware. Source is open on GitHub."
Write-Host ""
Write-Host " Install folder: $InstallDir"
Write-Host " Download URL:   $DefaultZipUrl"
Write-Host ""

if ($DefaultZipUrl -match "YOURUSER") {
    Write-Host "ERROR: Set your real GitHub zip URL in install.ps1" -ForegroundColor Red
    Write-Host "or: `$env:LOCK_ZIP_URL = 'https://github.com/USER/REPO/archive/refs/heads/main.zip'" -ForegroundColor Red
    exit 1
}

$tempRoot = Join-Path $env:TEMP ("lock-install-" + [guid]::NewGuid().ToString("N"))
$zipPath = Join-Path $tempRoot "app.zip"
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

try {
    Write-Host "[1/4] Downloading app files..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $DefaultZipUrl -OutFile $zipPath -UseBasicParsing

    Write-Host "[2/4] Installing to LocalAppData..."
    Expand-Archive -Path $zipPath -DestinationPath $tempRoot -Force

    $extracted = Get-ChildItem -Path $tempRoot -Directory | Where-Object {
        Test-Path (Join-Path $_.FullName "lock.ps1")
    } | Select-Object -First 1

    if (-not $extracted) {
        $hit = Get-ChildItem -Path $tempRoot -Recurse -Filter "lock.ps1" -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($hit) { $extracted = $hit.Directory }
    }

    if (-not $extracted -or -not (Test-Path (Join-Path $extracted.FullName "lock.ps1"))) {
        throw "lock.ps1 not found in zip. Check LOCK_ZIP_URL."
    }

    if (Test-Path $InstallDir) {
        Remove-Item -Path $InstallDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    Copy-Item -Path (Join-Path $extracted.FullName "*") -Destination $InstallDir -Recurse -Force

    $lockPs1 = Join-Path $InstallDir "lock.ps1"
    if (-not (Test-Path $lockPs1)) { throw "Install failed: lock.ps1 missing." }

    Write-Host "[3/4] Creating sign-in task (no .vbs / no hidden dropper)..."
    # Prefer a named Scheduled Task — clearer to Windows / AV than a Startup .vbs
    $psExe = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
    $tr = "`"$psExe`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$lockPs1`""

    schtasks /Delete /TN $TaskName /F 2>$null | Out-Null
    $create = schtasks /Create /TN $TaskName /TR $tr /SC ONLOGON /RL LIMITED /F
    if ($LASTEXITCODE -ne 0) {
        # Fallback: Startup folder shortcut (still no VBS)
        Write-Host " Scheduled task unavailable — using Startup shortcut instead."
        $startupDir = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\Startup"
        $shortcut = Join-Path $startupDir "LaptopSecurityLock.lnk"
        $shell = New-Object -ComObject WScript.Shell
        $lnk = $shell.CreateShortcut($shortcut)
        $lnk.TargetPath = $psExe
        $lnk.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$lockPs1`""
        $lnk.WorkingDirectory = $InstallDir
        $lnk.WindowStyle = 7
        $lnk.Description = "Laptop Security Lock - screen lock at sign-in"
        $lnk.Save()
    } else {
        Write-Host " Task created: $TaskName"
    }

    Write-Host "[4/4] Antivirus note (important)..." -ForegroundColor Yellow
    Write-Host " Keyboard lock tools look similar to malware to antivirus."
    Write-Host " Recommended: allow this folder in Windows Defender."
    Write-Host " Folder: $InstallDir"
    Write-Host ""
    $ans = Read-Host "Add Windows Defender exclusion for this folder now? (Y/N)"
    if ($ans -match '^[Yy]') {
        try {
            Start-Process powershell.exe -Verb RunAs -Wait -ArgumentList @(
                "-NoProfile",
                "-ExecutionPolicy", "Bypass",
                "-Command",
                "Add-MpPreference -ExclusionPath '$InstallDir'; Write-Host 'Exclusion added.' -ForegroundColor Green; Start-Sleep -Seconds 2"
            )
        } catch {
            Write-Host " Could not add exclusion automatically. Add it manually:" -ForegroundColor Yellow
            Write-Host " Windows Security → Virus & threat protection → Exclusions → Add folder"
            Write-Host " $InstallDir"
        }
    } else {
        Write-Host " Skipped. If Defender blocks it later, add that folder as an exclusion."
    }

    Write-Host ""
    Write-Host "Done." -ForegroundColor Green
    Write-Host " - Auto-starts at Windows sign-in"
    Write-Host " - Correct password unlocks this session only (startup stays)"
    Write-Host " - To disable: run remove-startup.bat in the install folder"
    Write-Host "   or: schtasks /Delete /TN `"$TaskName`" /F"
    Write-Host ""

    Start-Process -FilePath $psExe -ArgumentList @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $lockPs1
    )
} finally {
    if (Test-Path $tempRoot) {
        Remove-Item -Path $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
