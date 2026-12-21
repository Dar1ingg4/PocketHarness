@echo off
rem Start LM Studio Bionic with a local CDP port (127.0.0.1:9222) so PocketHarness
rem can send prompts / pick models through the app UI.
rem Fully quit Bionic first (tray icon -^> Quit), then run this script.
rem Usage: start-bionic-debug.cmd ["C:\path\to\Bionic.exe"]
set "BIONIC_EXE=%~1"
if "%BIONIC_EXE%"=="" set "BIONIC_EXE=%BIONIC_EXE_DEFAULT%"
if "%BIONIC_EXE%"=="" set "BIONIC_EXE=D:\LM Studio Bionic\Bionic.exe"
if not exist "%BIONIC_EXE%" (
  echo Bionic.exe not found: "%BIONIC_EXE%"
  echo Pass the full path as the first argument or set BIONIC_EXE_DEFAULT.
  exit /b 1
)
start "" "%BIONIC_EXE%" --remote-debugging-port=9222
