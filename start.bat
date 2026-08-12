@echo off
setlocal

set "APP_DIR=%~dp0"
set "LOCK_PS1=%APP_DIR%lock.ps1"
set "TASK_NAME=Laptop Security Lock"
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"

if not exist "%LOCK_PS1%" (
  echo lock.ps1 not found.
  pause
  exit /b 1
)

REM Prefer scheduled task (clear name, no .vbs) — survives unlock
schtasks /Delete /TN "%TASK_NAME%" /F >nul 2>&1
schtasks /Create /TN "%TASK_NAME%" /TR "\"%PS%\" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"%LOCK_PS1%\"" /SC ONLOGON /RL LIMITED /F >nul 2>&1
if errorlevel 1 (
  echo Task create failed — using Startup shortcut instead.
  set "STARTUP_DIR=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
  set "SHORTCUT=%STARTUP_DIR%\LaptopSecurityLock.lnk"
  powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$s=(New-Object -ComObject WScript.Shell).CreateShortcut($env:SHORTCUT); $s.TargetPath=$env:PS; $s.Arguments='-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"'+$env:LOCK_PS1+'\"'; $s.WorkingDirectory=(Split-Path -Parent $env:LOCK_PS1); $s.WindowStyle=7; $s.Description='Laptop Security Lock'; $s.Save()"
)

echo.
echo Security lock enabled.
echo - Runs at Windows sign-in
echo - Correct password does NOT remove auto-start
echo - To disable: remove-startup.bat
echo.

start "" "%PS%" -NoProfile -ExecutionPolicy Bypass -File "%LOCK_PS1%"
exit /b 0
