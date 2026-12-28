@echo off
rem Start LM Studio Bionic with a local CDP port (127.0.0.1:9222) so PocketHarness
rem can send prompts / pick models through the app UI.
rem
rem What it does: checks that CDP really answers on the port; clears a stale
rem adb server that may hold the port; asks before restarting a Bionic that is
rem already running without CDP; waits until CDP is up.
rem
rem Usage: start-bionic-debug.cmd ["C:\path\to\Bionic.exe"] [-Port 9222] [-Restart]
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0bionic-debug.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
if "%RC%"=="0" (
  echo CDP is ready. Start the PocketHarness gateway ^(bridge\start-bridge.cmd^) or use the desktop app.
) else (
  echo Bionic debug launch finished with code %RC%.
)
pause
exit /b %RC%
