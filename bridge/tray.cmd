@echo off
rem PocketHarness tray for Windows: live status, Tailscale / Wi-Fi switches,
rem QR pairing and access-request notifications with Allow / Deny.
rem Starts in the background without a console window; right-click the tray icon to quit.
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
start "" "%PS%" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "%~dp0tray.ps1" %*
