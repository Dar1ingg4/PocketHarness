@echo off
rem PocketHarness Connections window: switches the Tailscale and Wi-Fi listeners
rem and shows the live address of each. Needs the gateway to be running.
setlocal
set "URL=http://127.0.0.1:8787/connections"
set "EDGE=%ProgramFiles(x86)%\Microsoft\Edge\Application\msedge.exe"
if not exist "%EDGE%" set "EDGE=%ProgramFiles%\Microsoft\Edge\Application\msedge.exe"
if exist "%EDGE%" (
  start "" "%EDGE%" --app=%URL% --window-size=520,820
  exit /b 0
)
start "" "%URL%"
