@echo off
setlocal
cd /d "%~dp0"
title PC Freeze Triage v1.1 - Read Only
cls
echo ============================================================
echo     PC FREEZE TRIAGE v1.1 - FIXED EVENT METADATA
echo ============================================================
echo.
echo This v1.1 launcher avoids LevelDisplayName provider metadata errors.
echo No UAC prompt, repairs, deletion, or automatic upload.
echo Working folder: %~dp0
echo.
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Focused-Triage.ps1"
set "RESULT=%ERRORLEVEL%"
echo.
if "%RESULT%"=="0" (
  echo V1.1 SCAN COMPLETE. Open Reports and review PC-Freeze-Triage-*.zip locally.
) else (
  echo V1.1 SCAN FAILED. Find Reports\Triage-...\Error.txt and Progress.txt
  echo Send the newest Error.txt and Progress.txt if possible.
)
echo.
echo Press any key to close this window.
pause >nul
exit /b %RESULT%
