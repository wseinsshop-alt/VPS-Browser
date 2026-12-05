@echo off
setlocal
if not exist "%~dp0connect.ps1" (
    echo Extract the archive and run this file from the extracted folder.
    pause
    exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0connect.ps1" -Install %*
set "VPS_BROWSER_EXIT=%ERRORLEVEL%"
if not "%VPS_BROWSER_EXIT%"=="0" pause
exit /b %VPS_BROWSER_EXIT%
