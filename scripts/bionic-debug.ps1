# PocketHarness - launch LM Studio Bionic with a local CDP port.
#
# Bionic only exposes the DevTools protocol (CDP) when it starts with
# --remote-debugging-port=<port>. When the port is already taken (for example
# by a stale adb.exe that inherited an old Bionic socket) Electron silently
# runs without CDP, which is why the phone reported "port 9222 is not active".
# This script checks the port, clears the usual culprits, restarts a running
# Bionic that has no CDP (only with -Restart or after a confirmation) and waits
# until CDP actually answers.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts\bionic-debug.ps1
#   powershell -ExecutionPolicy Bypass -File scripts\bionic-debug.ps1 -Port 9223 -Restart
#   powershell -ExecutionPolicy Bypass -File scripts\bionic-debug.ps1 -Json
#
# Exit codes: 0 = CDP is ready, 2 = Bionic must be restarted to enable CDP,
# 3 = the port is held by another program, 4 = Bionic.exe was not found,
# 5 = Bionic was started but CDP did not answer in time, 1 = other error.
[CmdletBinding(PositionalBinding = $false)]
param(
  [int]$Port = 9222,
  [string]$Exe = '',
  [switch]$Restart,
  [switch]$Json,
  [switch]$Quiet,
  [int]$TimeoutSec = 30,
  [Parameter(ValueFromRemainingArguments = $true)][string[]]$Extra = @()
)

$ErrorActionPreference = 'Stop'

# Backward compatibility with start-bionic-debug.cmd ["C:\path\to\Bionic.exe"].
if (-not $Exe -and $Extra.Count -gt 0) {
  $cand = [string]$Extra[0]
  if ($cand -and (Test-Path -LiteralPath $cand)) { $Exe = $cand }
}

function Write-Line([string]$text) {
  if (-not $Json -and -not $Quiet) { Write-Host $text }
}

function Get-CdpInfo([int]$p) {
  $url = "http://127.0.0.1:$p/json/version"
  try {
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.Proxy = $null
    $req.Timeout = 1500
    $req.ReadWriteTimeout = 1500
    $resp = $req.GetResponse()
    try {
      $reader = New-Object System.IO.StreamReader($resp.GetResponseStream())
      $body = $reader.ReadToEnd()
    } finally {
      $resp.Close()
    }
    if ($body -match 'webSocketDebuggerUrl|"Browser"') {
      try { return ($body | ConvertFrom-Json) } catch { return [pscustomobject]@{ Browser = 'unknown' } }
    }
  } catch { }
  return $null
}

function Get-CdpPageCount([int]$p) {
  # A page target means a Bionic window is open; the browser endpoint alone can
  # answer while every window is closed (tray) or the page is still loading.
  $url = "http://127.0.0.1:$p/json"
  try {
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.Proxy = $null
    $req.Timeout = 1500
    $req.ReadWriteTimeout = 1500
    $resp = $req.GetResponse()
    try {
      $reader = New-Object System.IO.StreamReader($resp.GetResponseStream())
      $body = $reader.ReadToEnd()
    } finally {
      $resp.Close()
    }
    return ([regex]::Matches($body, '"type"\s*:\s*"page"')).Count
  } catch { return 0 }
}

function Get-PortListener([int]$p) {
  try {
    return Get-NetTCPConnection -State Listen -LocalPort $p -ErrorAction SilentlyContinue | Select-Object -First 1
  } catch { return $null }
}

function Get-ProcLabel([int]$procId) {
  try {
    $pr = Get-Process -Id $procId -ErrorAction Stop
    return $pr.ProcessName
  } catch { return 'unknown' }
}

function Find-BionicExe {
  $candidates = @()
  if ($Exe) { $candidates += $Exe }
  if ($env:BIONIC_EXE_DEFAULT) { $candidates += $env:BIONIC_EXE_DEFAULT }
  $candidates += 'D:\LM Studio Bionic\Bionic.exe'
  if ($env:LOCALAPPDATA) {
    $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\LM Studio Bionic\Bionic.exe')
    $candidates += (Join-Path $env:LOCALAPPDATA 'LM Studio Bionic\Bionic.exe')
    $candidates += (Join-Path $env:LOCALAPPDATA 'Programs\Bionic\Bionic.exe')
  }
  if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'LM Studio Bionic\Bionic.exe') }
  foreach ($c in $candidates) {
    if ($c -and (Test-Path -LiteralPath $c)) { return (Resolve-Path -LiteralPath $c).Path }
  }
  return $null
}

function Get-BionicProcesses {
  $list = @()
  try { $list = @(Get-Process -Name 'Bionic' -ErrorAction SilentlyContinue) } catch { }
  return $list
}

function Stop-BionicForRestart {
  $procs = Get-BionicProcesses
  if ($procs.Count -eq 0) { return }
  Write-Line 'Closing Bionic...'
  $main = $procs | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($main) {
    try { [void]$main.CloseMainWindow() } catch { }
    $deadline = (Get-Date).AddSeconds(6)
    while ((Get-Date) -lt $deadline) {
      Start-Sleep -Milliseconds 300
      if (-not (Get-Process -Id $main.Id -ErrorAction SilentlyContinue)) { break }
    }
  }
  $left = Get-BionicProcesses
  if ($left.Count -gt 0) {
    Write-Line 'Bionic did not close by itself, stopping its processes...'
    foreach ($p in $left) {
      try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }
    }
    Start-Sleep -Milliseconds 900
  }
}

function Try-ReleaseAdb([int]$p) {
  $ls = Get-PortListener $p
  if (-not $ls) { return $false }
  $name = Get-ProcLabel ([int]$ls.OwningProcess)
  if ($name -ne 'adb') { return $false }
  Write-Line "Port $p is held by adb.exe (PID $($ls.OwningProcess)) - stopping the adb server..."
  $adb = $null
  try {
    $cmd = Get-Command adb.exe -ErrorAction SilentlyContinue
    if ($cmd) { $adb = $cmd.Source }
  } catch { }
  if (-not $adb -and (Test-Path -LiteralPath 'D:\AndroidSDK\Android\Sdk\platform-tools\adb.exe')) {
    $adb = 'D:\AndroidSDK\Android\Sdk\platform-tools\adb.exe'
  }
  if ($adb) {
    try { & $adb kill-server 2>$null | Out-Null } catch { }
    Start-Sleep -Milliseconds 900
  }
  return $true
}

function Emit-Result($result, [int]$code) {
  if ($Json) {
    $result.exitCode = $code
    Write-Output ($result | ConvertTo-Json -Compress -Depth 6)
  } elseif (-not $Quiet) {
    if ($result.state -eq 'ready') {
      Write-Line "CDP is active at http://127.0.0.1:$($result.port) ($($result.browser))"
    } elseif ($result.state -eq 'needs_restart') {
      Write-Line "Bionic is running without CDP (PID $($result.bionicPids -join ', '))."
      Write-Line 'CDP only starts when Bionic is launched again with --remote-debugging-port (-Restart).'
      if ($result.message) { Write-Line $result.message }
    } elseif ($result.state -eq 'cancelled') {
      Write-Line 'Restart cancelled. CDP is still off.'
    } elseif ($result.state -eq 'port_busy') {
      Write-Line "Port $($result.port) is busy: $($result.holderName) (PID $($result.holderPid)) is not a CDP endpoint."
      Write-Line "Stop that program (or close it) and run this script again. Another option: -Port <free port> and start the gateway with --cdp-port <free port>."
    } elseif ($result.state -eq 'exe_not_found') {
      Write-Line 'Bionic.exe not found. Pass the full path as the first argument or set BIONIC_EXE_DEFAULT.'
    } elseif ($result.state -eq 'timeout') {
      Write-Line "Bionic was started but CDP did not answer on 127.0.0.1:$($result.port) within $($result.timeoutSec)s."
      if ($result.message) { Write-Line $result.message }
    } else {
      Write-Line ($(if ($result.message) { $result.message } else { 'Bionic debug launch failed.' }))
    }
  }
  exit $code
}

$exePath = Find-BionicExe
if (-not $exePath) {
  Emit-Result @{ ok = $false; state = 'exe_not_found'; port = $Port } 4
}

# 1. CDP already answers with an open Bionic window - nothing to do.
$cdp = Get-CdpInfo $Port
if ($cdp) {
  $ver = ''
  try { $ver = [string]$cdp.Browser } catch { }
  if (-not $ver) { $ver = 'CDP' }
  $pages = Get-CdpPageCount $Port
  if ($pages -gt 0) {
    Emit-Result @{ ok = $true; state = 'ready'; already = $true; port = $Port; browser = $ver; pages = $pages; exe = $exePath } 0
  }
  # The browser endpoint answers but there is no page: no window is open
  # (Bionic sits in the tray, or the page is still loading). A restart opens one.
  if (-not $Restart) {
    $interactive = -not $Json -and -not $Quiet
    $doRestart = $false
    if ($interactive) {
      Write-Host "CDP answers on port $Port, but Bionic has no open window."
      Write-Host 'Restarting Bionic closes it and starts it again with an open window.'
      $answer = Read-Host "Restart Bionic now? [y/N]"
      $doRestart = ($answer -match '^(y|yes|d|da)$')
      if (-not $doRestart) {
        Emit-Result @{ ok = $false; state = 'cancelled'; port = $Port; bionicRunning = $true; exe = $exePath } 2
      }
    }
    if (-not $doRestart) {
      Emit-Result @{
        ok = $false; state = 'needs_restart'; reason = 'no_page'; port = $Port; browser = $ver; pages = 0;
        bionicRunning = ((Get-BionicProcesses).Count -gt 0); bionicPids = @(); exe = $exePath;
        message = 'CDP answers on the port, but Bionic has no open window. Restart Bionic to open one.';
      } 2
    }
  }
  Stop-BionicForRestart
}

# 2. A leftover adb server can inherit an old Bionic socket and keep the port busy.
[void](Try-ReleaseAdb $Port)
$cdp = Get-CdpInfo $Port
if ($cdp) {
  $ver = ''
  try { $ver = [string]$cdp.Browser } catch { }
  $pages = Get-CdpPageCount $Port
  if ($pages -gt 0) {
    Emit-Result @{ ok = $true; state = 'ready'; already = $true; port = $Port; browser = $ver; pages = $pages; exe = $exePath; freedFrom = 'adb' } 0
  }
}

$listener = Get-PortListener $Port
$bionic = Get-BionicProcesses
$bionicPids = @($bionic | ForEach-Object { $_.Id })

if ($listener) {
  $holderPid = [int]$listener.OwningProcess
  $holderName = Get-ProcLabel $holderPid
  if ($holderName -eq 'Bionic' -and $bionic.Count -gt 0) {
    # Bionic owns the port but CDP does not answer: treat as a stale Bionic.
    if (-not $Restart) {
      Emit-Result @{
        ok = $false; state = 'needs_restart'; reason = 'bionic_port_stale'; port = $Port;
        bionicRunning = $true; bionicPids = $bionicPids; holderPid = $holderPid; holderName = $holderName;
        exe = $exePath; message = '';
      } 2
    }
  } else {
    Emit-Result @{
      ok = $false; state = 'port_busy'; port = $Port; holderPid = $holderPid; holderName = $holderName;
      bionicRunning = ($bionic.Count -gt 0); bionicPids = $bionicPids; exe = $exePath;
    } 3
  }
}

# 3. Bionic is running without CDP: Electron will not bind the port on the fly.
if ($bionic.Count -gt 0) {
  if ($Restart) {
    Stop-BionicForRestart
    $listener = Get-PortListener $Port
    if ($listener) {
      $holderPid = [int]$listener.OwningProcess
      $holderName = Get-ProcLabel $holderPid
      if ($holderName -eq 'adb') {
        [void](Try-ReleaseAdb $Port)
        Start-Sleep -Milliseconds 500
        $listener = Get-PortListener $Port
      }
      if ($listener) {
        Emit-Result @{
          ok = $false; state = 'port_busy'; port = $Port; holderPid = [int]$listener.OwningProcess;
          holderName = (Get-ProcLabel ([int]$listener.OwningProcess)); bionicRunning = $false; bionicPids = @(); exe = $exePath;
        } 3
      }
    }
  } else {
    $interactive = -not $Json -and -not $Quiet
    $doRestart = $false
    if ($interactive) {
      Write-Host "Bionic is already running without CDP (PID $($bionicPids -join ', '))."
      Write-Host 'To enable CDP it must be closed and started again with --remote-debugging-port.'
      Write-Host 'Active agent replies in Bionic will be interrupted.'
      $answer = Read-Host "Restart Bionic now? [y/N]"
      $doRestart = ($answer -match '^(y|yes|d|da)$')
      if (-not $doRestart) {
        Emit-Result @{ ok = $false; state = 'cancelled'; port = $Port; bionicRunning = $true; bionicPids = $bionicPids; exe = $exePath } 2
      }
    }
    if (-not $doRestart) {
      Emit-Result @{
        ok = $false; state = 'needs_restart'; reason = 'bionic_running'; port = $Port;
        bionicRunning = $true; bionicPids = $bionicPids; exe = $exePath;
        message = 'Run this script with -Restart (or answer y) to close Bionic and start it with CDP.';
      } 2
    }
    Stop-BionicForRestart
    $listener = Get-PortListener $Port
    if ($listener) {
      Emit-Result @{
        ok = $false; state = 'port_busy'; port = $Port; holderPid = [int]$listener.OwningProcess;
        holderName = (Get-ProcLabel ([int]$listener.OwningProcess)); bionicRunning = $false; bionicPids = @(); exe = $exePath;
      } 3
    }
  }
}

# 4. Start Bionic with CDP and wait until the endpoint answers.
Write-Line "Starting Bionic with CDP: $exePath --remote-debugging-port=$Port"
try {
  Start-Process -FilePath $exePath -ArgumentList "--remote-debugging-port=$Port" | Out-Null
} catch {
  Emit-Result @{ ok = $false; state = 'error'; port = $Port; exe = $exePath; message = "Could not start Bionic: $($_.Exception.Message)" } 1
}

$deadline = (Get-Date).AddSeconds([Math]::Max(5, $TimeoutSec))
$cdp = $null
$pages = 0
$started = $false
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 400
  $cdp = Get-CdpInfo $Port
  if ($cdp) {
    $pages = Get-CdpPageCount $Port
    if ($pages -gt 0) { $started = $true; break }
  }
  $alive = @(Get-BionicProcesses)
  if ($alive.Count -eq 0 -and ((Get-Date) -gt $deadline.AddSeconds(-$TimeoutSec + 3))) {
    # Bionic exited right away: check the port once more, then report.
  }
}

if ($cdp -and $pages -gt 0) {
  $ver = ''
  try { $ver = [string]$cdp.Browser } catch { }
  if (-not $ver) { $ver = 'CDP' }
  Emit-Result @{ ok = $true; state = 'ready'; already = $false; startRequested = $started; port = $Port; browser = $ver; pages = $pages; exe = $exePath } 0
}

$listener = Get-PortListener $Port
if ($listener -and (Get-ProcLabel ([int]$listener.OwningProcess)) -ne 'Bionic') {
  $holderPid = [int]$listener.OwningProcess
  Emit-Result @{
    ok = $false; state = 'port_busy'; port = $Port; holderPid = $holderPid;
    holderName = (Get-ProcLabel $holderPid); exe = $exePath;
  } 3
}

if ($cdp) {
  Emit-Result @{
    ok = $false; state = 'timeout'; port = $Port; exe = $exePath; timeoutSec = $TimeoutSec;
    bionicRunning = ((Get-BionicProcesses).Count -gt 0); pages = 0;
    message = 'CDP answers on the port, but Bionic did not open a window in time. Open Bionic from the tray or restart it.';
  } 5
}

Emit-Result @{
  ok = $false; state = 'timeout'; port = $Port; exe = $exePath; timeoutSec = $TimeoutSec;
  bionicRunning = ((Get-BionicProcesses).Count -gt 0);
  message = 'Bionic is running but did not open CDP. A leftover process or security software may be blocking the port.';
} 5
