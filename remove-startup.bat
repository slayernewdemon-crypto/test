@echo off
setlocal

set "TASK_NAME=Laptop Security Lock"
set "SHORTCUT=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\LaptopSecurityLock.lnk"
set "OLD_SHORTCUT=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup\SimpleDesktopApp.lnk"

set "REMOVED=0"

schtasks /Query /TN "%TASK_NAME%" >nul 2>&1
if not errorlevel 1 (
  schtasks /Delete /TN "%TASK_NAME%" /F >nul 2>&1
  echo Removed scheduled task: %TASK_NAME%
  set "REMOVED=1"
)

if exist "%SHORTCUT%" (
  del "%SHORTCUT%"
  echo Removed Startup shortcut.
  set "REMOVED=1"
)

if exist "%OLD_SHORTCUT%" (
  del "%OLD_SHORTCUT%"
  echo Removed old Startup shortcut.
  set "REMOVED=1"
)

if "%REMOVED%"=="0" (
  echo Nothing to remove — auto-start was not enabled.
)

echo.
pause
exit /b 0
