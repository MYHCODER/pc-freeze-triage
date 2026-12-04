@echo off
setlocal
set "CHROME=%ProgramFiles%\Google\Chrome\Application\chrome.exe"
if not exist "%CHROME%" set "CHROME=%ProgramFiles(x86)%\Google\Chrome\Application\chrome.exe"
if not exist "%CHROME%" set "CHROME=%LocalAppData%\Google\Chrome\Application\chrome.exe"
if not exist "%CHROME%" (
 echo Chrome wasn't found in the usual locations. Run it manually with a clean profile.
 pause
 exit /b 1
)
set "TESTPROFILE=%TEMP%\PC-Freeze-Chrome-Isolation"
echo Launching Chrome using a separate test profile with extensions disabled.
echo This does not remove or modify your usual Chrome profile.
echo The test profile is stored here: %TESTPROFILE%
echo You may need to sign in to sites separately. Close this test window when done.
start "" "%CHROME%" --user-data-dir="%TESTPROFILE%" --disable-extensions --no-first-run --no-default-browser-check "https://www.google.com"
echo If this version does not freeze under similar usage, test your normal extensions next.
pause
