<#
  PocketHarness tray (Windows) - a small notification-area app for the gateway.

  - Live status: Tailscale / Wi-Fi listeners, their IP:PORT and the same numbered
    checklist of conditions as the Connections window.
  - Quick switches for the Tailscale and Wi-Fi listeners (left-click = status,
    right-click = menu).
  - Opens /pair (QR code + one-time code), /connections and /admin.
  - Incoming access requests pop up above the tray with Allow / Deny buttons
    (and "remember this device").

  No dependencies beyond Windows PowerShell 5.1 (.NET Framework WinForms).
  Started hidden by bridge\tray.cmd; single instance per desktop session.
  Talks to the local gateway only: http://127.0.0.1:<port> with the
  X-PocketHarness-Admin header (loopback-only, same as the admin page).

  Testing:  powershell -NoProfile -ExecutionPolicy Bypass -File bridge\tray.ps1 -SelfTest [-Port N] [-RenderOut file.png]
#>
param(
  [int]$Port = 0,
  [switch]$Tls,
  [switch]$SelfTest,
  [string]$RenderOut = ''
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if ($Port -le 0) {
  if ($env:BRIDGE_PORT -and [int]::TryParse($env:BRIDGE_PORT, [ref]$null)) { $Port = [int]$env:BRIDGE_PORT } else { $Port = 8787 }
}

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class PhTrayNative {
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
}
"@

Add-Type -ReferencedAssemblies 'System.Windows.Forms', 'System.Drawing' -TypeDefinition @"
using System;
using System.Drawing;
using System.Windows.Forms;

// Dark colours for the tray context menu (matches the app / Connections palette).
public class PhMenuColors : ProfessionalColorTable {
  static Color H(int r, int g, int b) { return Color.FromArgb(r, g, b); }
  static readonly Color Bg = H(0x1B, 0x20, 0x24);
  static readonly Color Hi = H(0x25, 0x2C, 0x31);
  static readonly Color Hi2 = H(0x2E, 0x37, 0x3D);
  static readonly Color Line = H(0x2A, 0x32, 0x38);
  static readonly Color Accent = H(0x2B, 0x7F, 0xFF);
  public override Color ToolStripDropDownBackground { get { return Bg; } }
  public override Color MenuBorder { get { return Line; } }
  public override Color MenuItemBorder { get { return Accent; } }
  public override Color MenuItemSelected { get { return Hi; } }
  public override Color MenuItemSelectedGradientBegin { get { return Hi; } }
  public override Color MenuItemSelectedGradientEnd { get { return Hi; } }
  public override Color MenuItemPressedGradientBegin { get { return Hi2; } }
  public override Color MenuItemPressedGradientEnd { get { return Hi2; } }
  public override Color ImageMarginGradientBegin { get { return Bg; } }
  public override Color ImageMarginGradientMiddle { get { return Bg; } }
  public override Color ImageMarginGradientEnd { get { return Bg; } }
  public override Color SeparatorDark { get { return Line; } }
  public override Color SeparatorLight { get { return Line; } }
  public override Color CheckBackground { get { return Bg; } }
  public override Color CheckSelectedBackground { get { return Hi; } }
  public override Color CheckPressedBackground { get { return Hi; } }
  public override Color ButtonSelectedHighlight { get { return Hi; } }
  public override Color ButtonSelectedBorder { get { return Accent; } }
}
"@

$script:Port = $Port
$script:Base = if ($Tls) { 'https://127.0.0.1:' + $Port } else { 'http://127.0.0.1:' + $Port }
$script:Headers = @{ 'X-PocketHarness-Admin' = '1' }
$script:Dot = [string][char]0x00B7
$script:ScopeNames = @{ view = 'View'; send = 'Control'; models = 'Model'; admin = 'Admin'; userFiles = 'User files'; hostFiles = 'Host files' }

# ---------------------------------------------------------------------------
# Palette, fonts, geometry helpers
# ---------------------------------------------------------------------------

function Hex-Color([string]$hex) {
  $h = $hex.TrimStart('#')
  return [System.Drawing.Color]::FromArgb(255, [Convert]::ToInt32($h.Substring(0, 2), 16), [Convert]::ToInt32($h.Substring(2, 2), 16), [Convert]::ToInt32($h.Substring(4, 2), 16))
}

$script:Col = @{
  bg = Hex-Color '14191D'; panel = Hex-Color '1B2024'; panelHi = Hex-Color '252C31'; panelHi2 = Hex-Color '2E373D'
  menuBg = Hex-Color '1B2024'; border = Hex-Color '2A3238'; borderHi = Hex-Color '3B464E'
  text = Hex-Color 'E7EBEE'; dim = Hex-Color '98A3AB'; muted = Hex-Color '68747D'
  accent = Hex-Color '2B7FFF'; accentHi = Hex-Color '4A91FF'; accentSoft = Hex-Color '8FBFFF'
  amber = Hex-Color 'F5A524'; red = Hex-Color 'E5484D'; redBg = Hex-Color '2A1C1D'; green = Hex-Color '46A758'
  white = [System.Drawing.Color]::White
}

$script:scale = 1.0
function S([double]$v) { return [int][Math]::Round($v * $script:scale) }

$script:fontCache = @{}
function Get-Font([double]$size, [bool]$bold = $false, [string]$family = 'Segoe UI') {
  $key = $family + '|' + $size + '|' + $bold
  if (-not $script:fontCache.ContainsKey($key)) {
    $style = if ($bold) { [System.Drawing.FontStyle]::Bold } else { [System.Drawing.FontStyle]::Regular }
    $script:fontCache[$key] = [System.Drawing.Font]::new($family, [single]$size, $style, [System.Drawing.GraphicsUnit]::Point)
  }
  return $script:fontCache[$key]
}

function New-RoundPath([System.Drawing.RectangleF]$r, [double]$radius) {
  $p = [System.Drawing.Drawing2D.GraphicsPath]::new()
  $d = [Math]::Min($radius * 2, [Math]::Min($r.Width, $r.Height))
  if ($d -le 0.5) { $p.AddRectangle($r); return $p }
  $p.AddArc([single]$r.X, [single]$r.Y, [single]$d, [single]$d, 180, 90)
  $p.AddArc([single]($r.Right - $d), [single]$r.Y, [single]$d, [single]$d, 270, 90)
  $p.AddArc([single]($r.Right - $d), [single]($r.Bottom - $d), [single]$d, [single]$d, 0, 90)
  $p.AddArc([single]$r.X, [single]($r.Bottom - $d), [single]$d, [single]$d, 90, 90)
  $p.CloseFigure()
  return $p
}

function Fill-Round($g, [double]$x, [double]$y, [double]$w, [double]$h, [double]$radius, $color) {
  $path = New-RoundPath ([System.Drawing.RectangleF]::new([single]$x, [single]$y, [single]$w, [single]$h)) $radius
  $br = [System.Drawing.SolidBrush]::new($color)
  $g.FillPath($br, $path)
  $br.Dispose(); $path.Dispose()
}

function Stroke-Round($g, [double]$x, [double]$y, [double]$w, [double]$h, [double]$radius, $color, [double]$width = 1) {
  $path = New-RoundPath ([System.Drawing.RectangleF]::new([single]$x, [single]$y, [single]$w, [single]$h)) $radius
  $pen = [System.Drawing.Pen]::new($color, [single]$width)
  $g.DrawPath($pen, $path)
  $pen.Dispose(); $path.Dispose()
}

function Get-LineH($g, $font) {
  return [double]$g.MeasureString('Ag', $font).Height
}

function Measure-Wrap($g, [string]$text, $font, [double]$width) {
  if (-not $text) { return (Get-LineH $g $font) }
  $sz = $g.MeasureString($text, $font, [System.Drawing.SizeF]::new([single][Math]::Max(10, $width), [single]4000))
  return [double]$sz.Height + 2.0
}

function Draw-Text($g, [string]$text, $font, $color, [double]$x, [double]$y, [double]$w, [double]$h, [string]$align = 'Near') {
  $br = [System.Drawing.SolidBrush]::new($color)
  $fmt = [System.Drawing.StringFormat]::new()
  $fmt.Alignment = [System.Drawing.StringAlignment]$align
  $fmt.LineAlignment = [System.Drawing.StringAlignment]::Near
  $fmt.Trimming = [System.Drawing.StringTrimming]::EllipsisCharacter
  $fmt.FormatFlags = [System.Drawing.StringFormatFlags]::NoWrap
  $g.DrawString($text, $font, $br, [System.Drawing.RectangleF]::new([single]$x, [single]$y, [single]$w, [single]$h), $fmt)
  $fmt.Dispose(); $br.Dispose()
}

function Draw-WrapText($g, [string]$text, $font, $color, [double]$x, [double]$y, [double]$w, [double]$h = 0) {
  $br = [System.Drawing.SolidBrush]::new($color)
  if ($h -le 0) { $h = Measure-Wrap $g $text $font $w }
  $fmt = [System.Drawing.StringFormat]::new()
  $g.DrawString($text, $font, $br, [System.Drawing.RectangleF]::new([single]$x, [single]$y, [single]$w, [single]($h + 2)), $fmt)
  $fmt.Dispose(); $br.Dispose()
}

function Draw-Check($g, [double]$x, [double]$y, [double]$size, $color) {
  $pen = [System.Drawing.Pen]::new($color, [single][Math]::Max(1.5, $size * 0.17))
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
  $pts = [System.Drawing.PointF[]]@(
    [System.Drawing.PointF]::new([single]($x + $size * 0.08), [single]($y + $size * 0.55)),
    [System.Drawing.PointF]::new([single]($x + $size * 0.40), [single]($y + $size * 0.86)),
    [System.Drawing.PointF]::new([single]($x + $size * 0.94), [single]($y + $size * 0.16))
  )
  $g.DrawLines($pen, $pts)
  $pen.Dispose()
}

function Draw-Cross($g, [double]$x, [double]$y, [double]$size, $color) {
  $pen = [System.Drawing.Pen]::new($color, [single][Math]::Max(1.5, $size * 0.17))
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawLine($pen, [single]($x + $size * 0.14), [single]($y + $size * 0.14), [single]($x + $size * 0.86), [single]($y + $size * 0.86))
  $g.DrawLine($pen, [single]($x + $size * 0.86), [single]($y + $size * 0.14), [single]($x + $size * 0.14), [single]($y + $size * 0.86))
  $pen.Dispose()
}

function Set-DoubleBuffered($ctrl) {
  $prop = $ctrl.GetType().GetProperty('DoubleBuffered', [System.Reflection.BindingFlags]'Instance,NonPublic')
  if ($prop) { $prop.SetValue($ctrl, $true) }
}

# ---------------------------------------------------------------------------
# Logging / notices
# ---------------------------------------------------------------------------

function Write-TrayLog([string]$msg, [bool]$debugOnly = $false) {
  if ($debugOnly -and $env:PH_TRAY_DEBUG -ne '1') { return }
  try {
    $dir = Join-Path $env:USERPROFILE '.pocketharness'
    if (-not (Test-Path $dir)) { $null = New-Item -ItemType Directory -Path $dir -Force }
    $line = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' ' + $msg + "`r`n"
    [System.IO.File]::AppendAllText((Join-Path $dir 'tray.log'), $line, [System.Text.Encoding]::UTF8)
  } catch { }
}

function Set-Notice([string]$text, [bool]$err) {
  $script:notice = @{ Text = $text; Err = $err; Until = (Get-Date).AddSeconds(7) }
  if ($err) { Write-TrayLog ('notice error: ' + $text) }
  try { if ($script:popup -and $script:popup.Visible) { Update-PopupSize; $script:popup.Invalidate() } } catch { }
}

# ---------------------------------------------------------------------------
# Tray icons (drawn at runtime, stored as 32-bit ICO files in %TEMP%)
# ---------------------------------------------------------------------------

function New-IconBitmap($color, [int]$size = 32) {
  $bmp = [System.Drawing.Bitmap]::new($size, $size, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
  $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
  $m = [single]($size * 0.045)
  $path = New-RoundPath ([System.Drawing.RectangleF]::new($m, $m, [single]($size - 2 * $m), [single]($size - 2 * $m))) ($size * 0.24)
  $br = [System.Drawing.SolidBrush]::new($color)
  $g.FillPath($br, $path)
  $br.Dispose(); $path.Dispose()
  $font = [System.Drawing.Font]::new('Consolas', [single]($size * 0.33), [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Point)
  $sf = [System.Drawing.StringFormat]::new()
  $sf.Alignment = [System.Drawing.StringAlignment]::Center
  $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
  $tb = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::White)
  $g.DrawString('>_', $font, $tb, [System.Drawing.RectangleF]::new(0, [single](-$size * 0.015), $size, $size), $sf)
  $tb.Dispose(); $sf.Dispose(); $font.Dispose(); $g.Dispose()
  return $bmp
}

function ConvertTo-IcoBytes([System.Drawing.Bitmap]$bmp) {
  $w = $bmp.Width; $h = $bmp.Height
  $rect = [System.Drawing.Rectangle]::new(0, 0, $w, $h)
  $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $stride = $data.Stride
  $raw = [byte[]]::new($stride * $h)
  [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $raw, 0, $raw.Length)
  $bmp.UnlockBits($data)
  $xorSize = $w * $h * 4
  $andSize = [int]([Math]::Ceiling($w / 32.0) * 4) * $h
  $imgSize = 40 + $xorSize + $andSize
  $ms = [System.IO.MemoryStream]::new()
  $bw = [System.IO.BinaryWriter]::new($ms)
  $bw.Write([uint16]0); $bw.Write([uint16]1); $bw.Write([uint16]1)
  $bw.Write([byte]$w); $bw.Write([byte]$h); $bw.Write([byte]0); $bw.Write([byte]0)
  $bw.Write([uint16]1); $bw.Write([uint16]32)
  $bw.Write([uint32]$imgSize); $bw.Write([uint32]22)
  $bw.Write([uint32]40); $bw.Write([int32]$w); $bw.Write([int32]($h * 2)); $bw.Write([uint16]1); $bw.Write([uint16]32)
  $bw.Write([uint32]0); $bw.Write([uint32]($xorSize + $andSize)); $bw.Write([int32]0); $bw.Write([int32]0); $bw.Write([uint32]0); $bw.Write([uint32]0)
  for ($row = $h - 1; $row -ge 0; $row--) { $bw.Write($raw, $row * $stride, $w * 4) }
  $bw.Write([byte[]]::new($andSize))
  $bw.Flush()
  $bytes = $ms.ToArray()
  $bw.Dispose(); $ms.Dispose()
  return $bytes
}

function New-TrayIconFromColor($color, [string]$name) {
  $script:icoDir = Join-Path ([System.IO.Path]::GetTempPath()) 'pocketharness-tray'
  if (-not (Test-Path $script:icoDir)) { $null = New-Item -ItemType Directory -Path $script:icoDir -Force }
  $bmp = New-IconBitmap $color 32
  $bytes = ConvertTo-IcoBytes $bmp
  $bmp.Dispose()
  $icoPath = Join-Path $script:icoDir ('ph-' + $name + '.ico')
  [System.IO.File]::WriteAllBytes($icoPath, $bytes)
  return [System.Drawing.Icon]::new($icoPath)
}

# ---------------------------------------------------------------------------
# State snapshot (from the background poller)
# ---------------------------------------------------------------------------

function Get-Snap {
  $s = $script:sync
  $online = $false; $net = $null; $ov = $null; $updatedAt = [DateTime]::MinValue; $err = ''
  try {
    $online = [bool]$s.Online
    $net = $s.Net
    $ov = $s.Overview
    $updatedAt = [DateTime]$s.UpdatedAt
    if ($s.Error) { $err = [string]$s.Error }
  } catch { }
  $variants = @()
  if ($net -and $net.variants) { $variants = @($net.variants) }
  $pending = @()
  if ($online -and $ov -and $ov.pending) { $pending = @($ov.pending | Where-Object { $_.status -eq 'pending' }) }
  $version = ''
  if ($net -and $net.version) { $version = [string]$net.version } elseif ($ov -and $ov.version) { $version = [string]$ov.version }
  $hostname = ''
  if ($net -and $net.hostname) { $hostname = [string]$net.hostname } elseif ($ov -and $ov.hostname) { $hostname = [string]$ov.hostname }
  return @{
    Online = $online; Err = $err; Net = $net; Overview = $ov; Variants = $variants; Pending = $pending
    UpdatedAt = $updatedAt; Version = $version; Hostname = $hostname
    ServerTime = if ($ov -and $ov.serverTime) { [double]$ov.serverTime } else { 0.0 }
  }
}

function Get-RemainingMs($snap, $p) {
  if (-not $p.expiresAt) { return 0.0 }
  $elapsed = 0.0
  $upd = [DateTime]$snap.UpdatedAt
  if ([double]$snap.ServerTime -gt 0 -and $upd -ne [DateTime]::MinValue) { $elapsed = ([DateTime]::UtcNow - $upd).TotalMilliseconds }
  return ([double]$p.expiresAt - ([double]$snap.ServerTime + $elapsed))
}

function Get-IconKey($snap) {
  if (-not $snap.Online) { return 'red' }
  if ($snap.Pending.Count -gt 0) { return 'amber' }
  if (@($snap.Variants | Where-Object { $_.available }).Count -gt 0) { return 'blue' }
  return 'gray'
}

function Get-Tooltip($snap) {
  if (-not $snap.Online) {
    $t = 'PocketHarness ' + $script:Dot + ' gateway not running'
  } else {
    $parts = @()
    if ($snap.Pending.Count -gt 0) {
      $w = if ($snap.Pending.Count -eq 1) { 'access request' } else { 'access requests' }
      $parts += ([string]$snap.Pending.Count + ' ' + $w)
    }
    $av = @($snap.Variants | Where-Object { $_.available -and $_.hostPort })
    if ($av.Count -gt 0) {
      $parts += ([string]$av[0].label + ' ' + [string]$av[0].hostPort)
      if ($av.Count -gt 1) { $parts += ('+' + ($av.Count - 1)) }
    } elseif ($parts.Count -eq 0) {
      $parts += 'no listeners'
    }
    $t = 'PocketHarness ' + $script:Dot + ' ' + ($parts -join (' ' + $script:Dot + ' '))
  }
  if ($t.Length -gt 63) { $t = $t.Substring(0, 62) + [string][char]0x2026 }
  return $t
}

function Get-VariantMenuText($v) {
  $label = [string]$v.label
  if (-not $v.enabled) { return $label + '  ' + $script:Dot + '  off' }
  if ($v.available -and $v.hostPort) { return $label + '  ' + $script:Dot + '  ' + [string]$v.hostPort }
  return $label + '  ' + $script:Dot + '  unavailable'
}

function Get-VariantTooltip($v, [bool]$legacy) {
  if ($legacy) { return 'The gateway was started with a fixed --host; restart it without --host to switch listeners here.' }
  if (-not $v.enabled) { return 'Listener is turned off - click to enable it.' }
  $bad = @($v.conditions | Where-Object { -not $_.ok })
  if ($bad.Count -eq 0) { return 'Listening on ' + [string]$v.hostPort }
  return (($bad | ForEach-Object { '- ' + [string]$_.text }) -join "`n")
}

function Get-ReqScopes([string]$rid) {
  if ($script:reqScopes.ContainsKey($rid)) { return @($script:reqScopes[$rid]) }
  return @('view', 'send', 'models')
}

function Get-ReqRemember([string]$rid) {
  if ($script:reqRemember.ContainsKey($rid)) { return [bool]$script:reqRemember[$rid] }
  return $true
}

# ---------------------------------------------------------------------------
# Popup layout & painting (owner-drawn dark card)
# ---------------------------------------------------------------------------

function Draw-Popup {
  param($g, [bool]$draw, $snap)
  if ($draw) { $script:hits.Clear() }
  $W = S 380
  $Pad = S 16
  $CW = $W - 2 * $Pad
  $x = $Pad
  $y = S 14
  $hits = $script:hits
  $col = $script:Col

  $fTitle = Get-Font 11.5 $true
  $fSub = Get-Font 8.5
  $fStatus = Get-Font 8.5 $true
  $fBan = Get-Font 9
  $fCap = Get-Font 8.5 $true
  $fSmall = Get-Font 8.5
  $fDev = Get-Font 11 $true
  $fChk = Get-Font 9
  $fBtn = Get-Font 9 $true
  $fLab = Get-Font 10.5 $true
  $fAddr = Get-Font 10 $true 'Consolas'
  $fSt = Get-Font 8.5
  $fCond = Get-Font 8.5
  $fNum = Get-Font 8.5

  # ---- header ----
  $stText = if ($snap.Online) { 'Online' } else { 'Offline' }
  $stColor = if ($snap.Online) { $col.green } else { $col.red }
  $stW = [int][Math]::Ceiling($g.MeasureString($stText, $fStatus).Width)
  $pillW = $stW + (S 24)
  $pillH = S 20
  $pillX = $W - $Pad - $pillW
  $pillY = $y + (S 5)
  $logo = S 30

  if ($draw) {
    $g.DrawImage($script:logoBmp, [System.Drawing.Rectangle]::new($x, $y, $logo, $logo))
    $tx = $x + $logo + (S 10)
    $titleW = [Math]::Max((S 60), $pillX - $tx - (S 8))
    Draw-Text $g 'PocketHarness' $fTitle $col.text $tx ($y - (S 1)) $titleW (S 20)
    $sub = if ($snap.Version) { 'v' + $snap.Version } else { 'gateway' }
    if ($snap.Hostname) { $sub = $sub + ' ' + $script:Dot + ' ' + $snap.Hostname }
    Draw-Text $g $sub $fSub $col.dim $tx ($y + (S 17)) $titleW (S 16)
    Fill-Round $g $pillX $pillY $pillW $pillH (S 10) $col.panel
    $dot = S 6
    $br = [System.Drawing.SolidBrush]::new($stColor)
    $g.FillEllipse($br, [single]($pillX + (S 8)), [single]($pillY + ($pillH - $dot) / 2), [single]$dot, [single]$dot)
    $br.Dispose()
    Draw-Text $g $stText $fStatus $stColor ($pillX + (S 18)) ($pillY + (S 3)) ($pillW - (S 20)) (S 16)
  }
  $y += [Math]::Max($logo, (S 5) + $pillH) + (S 10)

  # ---- offline banner ----
  if (-not $snap.Online) {
    $msg = 'Gateway is not running at ' + $script:Base + '. Start it with bridge\start-bridge.cmd - the tray reconnects by itself.'
    $tw = $CW - (S 24)
    $th = Measure-Wrap $g $msg $fBan $tw
    $bh = $th + (S 18)
    if ($draw) {
      Fill-Round $g $x $y $CW $bh (S 10) $col.redBg
      Stroke-Round $g $x $y $CW $bh (S 10) $col.red 1
      Draw-WrapText $g $msg $fBan $col.text ($x + (S 12)) ($y + (S 8)) $tw $th
    }
    $y += $bh + (S 10)
  }

  # ---- pending access requests ----
  $reqs = @($snap.Pending)
  if ($snap.Online -and $reqs.Count -gt 0) {
    $shown = 0
    foreach ($req in $reqs) {
      if ($shown -ge 2) { break }
      $shown++
      $rid = [string]$req.id
      $pad = S 12
      $iw = $CW - 2 * $pad
      $remMs = Get-RemainingMs $snap $req
      $remText = 'expired'
      if ($remMs -gt 0) {
        $sec = [int][Math]::Ceiling($remMs / 1000)
        $remText = ('expires in {0}:{1:00}' -f [int][Math]::Floor($sec / 60), ($sec % 60))
      }
      $scopes = Get-ReqScopes $rid
      $names = @($scopes | ForEach-Object { if ($script:ScopeNames.ContainsKey($_)) { $script:ScopeNames[$_] } else { [string]$_ } })
      $scopeText = 'Permissions: ' + ($names -join (' ' + $script:Dot + ' '))
      $hCap = Get-LineH $g $fCap
      $hDev = Get-LineH $g $fDev
      $hMeta = Get-LineH $g $fSmall
      $hRem = S 20
      $hScopes = Measure-Wrap $g $scopeText $fSmall $iw
      $hBtns = S 30
      $cardH = (S 10) + $hCap + (S 2) + $hDev + $hMeta + (S 8) + $hRem + (S 2) + $hScopes + (S 8) + $hBtns + (S 10)
      if ($draw) {
        Fill-Round $g $x $y $CW $cardH (S 10) $col.panel
        Stroke-Round $g $x $y $CW $cardH (S 10) $col.amber 1
        $cy = $y + (S 10)
        $cx = $x + $pad
        Draw-Text $g 'ACCESS REQUEST' $fCap $col.amber $cx $cy ($iw - (S 90)) $hCap
        Draw-Text $g $remText $fSmall $col.dim $cx $cy $iw $hCap 'Far'
        $cy += $hCap + (S 2)
        Draw-Text $g ([string]$req.deviceName) $fDev $col.text $cx $cy $iw $hDev
        $cy += $hDev
        $plat = if ($req.platform) { [string]$req.platform } else { 'unknown' }
        $ipTxt = if ($req.ip) { [string]$req.ip } else { 'unknown' }
        $meta = 'from ' + $ipTxt + ' ' + $script:Dot + ' ' + $plat
        Draw-Text $g $meta $fSmall $col.dim $cx $cy $iw $hMeta
        $cy += $hMeta + (S 8)
        # remember checkbox
        $cb = S 16
        $checked = Get-ReqRemember $rid
        $cbX = $cx
        $cbY = $cy + [int](($hRem - $cb) / 2)
        if ($script:hoverKey -eq ('remember|' + $rid)) { Fill-Round $g ($cbX - (S 3)) ($cbY - (S 3)) ($cb + (S 6)) ($cb + (S 6)) (S 6) $col.panelHi }
        if ($checked) {
          Fill-Round $g $cbX $cbY $cb $cb (S 4) $col.accent
          $pen = [System.Drawing.Pen]::new([System.Drawing.Color]::White, [single][Math]::Max(1.5, (S 2)))
          $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
          $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
          $g.DrawLines($pen, [System.Drawing.PointF[]]@(
            [System.Drawing.PointF]::new([single]($cbX + $cb * 0.24), [single]($cbY + $cb * 0.52)),
            [System.Drawing.PointF]::new([single]($cbX + $cb * 0.43), [single]($cbY + $cb * 0.72)),
            [System.Drawing.PointF]::new([single]($cbX + $cb * 0.77), [single]($cbY + $cb * 0.30))
          ))
          $pen.Dispose()
        } else {
          Fill-Round $g $cbX $cbY $cb $cb (S 4) $col.bg
          Stroke-Round $g $cbX $cbY $cb $cb (S 4) $col.borderHi 1
        }
        Draw-Text $g 'Remember this device' $fChk $col.text ($cbX + $cb + (S 8)) ($cbY - (S 2)) ($iw - $cb - (S 8)) (S 18)
        $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]$cx, [single]$cy, [single]$iw, [single]$hRem); Kind = 'remember'; Arg = $rid })
        $cy += $hRem + (S 2)
        Draw-WrapText $g $scopeText $fSmall $col.dim $cx $cy $iw $hScopes
        $cy += $hScopes + (S 8)
        # buttons
        $allowW = S 78; $denyW = S 66; $gap = S 8
        $aX = $x + $CW - $pad - $allowW
        $aCol = if ($script:hoverKey -eq ('approve|' + $rid)) { $col.accentHi } else { $col.accent }
        Fill-Round $g $aX $cy $allowW $hBtns (S 8) $aCol
        Draw-Text $g 'Allow' $fBtn $col.white $aX ($cy + (S 7)) $allowW (S 16) 'Center'
        $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]$aX, [single]$cy, [single]$allowW, [single]$hBtns); Kind = 'approve'; Arg = $rid })
        $dX = $aX - $gap - $denyW
        $dCol = if ($script:hoverKey -eq ('deny|' + $rid)) { $col.panelHi2 } else { $col.panelHi }
        Fill-Round $g $dX $cy $denyW $hBtns (S 8) $dCol
        Stroke-Round $g $dX $cy $denyW $hBtns (S 8) $col.borderHi 1
        Draw-Text $g 'Deny' $fBtn $col.text $dX ($cy + (S 7)) $denyW (S 16) 'Center'
        $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]$dX, [single]$cy, [single]$denyW, [single]$hBtns); Kind = 'deny'; Arg = $rid })
      }
      $y += $cardH + (S 10)
    }
    if ($reqs.Count -gt 2) {
      $more = 'And ' + ($reqs.Count - 2) + ' more pending - open the Admin page'
      $mh = Measure-Wrap $g $more $fSmall $CW
      if ($draw) {
        Draw-WrapText $g $more $fSmall $col.amber $x $y $CW $mh
        $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]$x, [single]$y, [single]$CW, [single]$mh); Kind = 'page'; Arg = 'admin' })
      }
      $y += $mh + (S 6)
    }
  }

  # ---- Tailscale / Wi-Fi cards ----
  if ($snap.Online -and $snap.Variants.Count -gt 0) {
    foreach ($v in $snap.Variants) {
      $vid = [string]$v.id
      $pad = S 12
      $iw = $CW - 2 * $pad
      $togW = S 40; $togH = S 22
      $hLab = Get-LineH $g $fLab
      $row1H = [Math]::Max($hLab, $togH)
      $avail = [bool]$v.available -and [bool]$v.hostPort
      $addrText = ''
      $addrColor = $col.dim
      $addrFont = $fSt
      if ($avail) { $addrText = [string]$v.hostPort; $addrColor = $col.accentSoft; $addrFont = $fAddr }
      elseif (-not $v.enabled) { $addrText = 'Off - listener is disabled' }
      else { $addrText = 'Unavailable - see conditions below'; $addrColor = $col.amber }
      $hAddr = Get-LineH $g $addrFont
      $condInfo = @()
      $condsH = 0
      $idx = 0
      foreach ($cond in @($v.conditions)) {
        $idx++
        $ok = [bool]$cond.ok
        $ctext = [string]$cond.text
        $tw = $iw - (S 30)
        $th = Measure-Wrap $g $ctext $fCond $tw
        $ch = [Math]::Max((Get-LineH $g $fCond), $th)
        $fix = ([string]$cond.fix -eq 'firewall') -and (-not $ok)
        $fixH = if ($fix) { S 28 } else { 0 }
        $condInfo += @{ N = [string]$idx + '.'; Ok = $ok; Text = $ctext; H = $ch; Fix = $fix; FixH = $fixH; TW = $tw }
        $condsH += $ch + $fixH + (S 2)
      }
      $cardH = (S 10) + $row1H + (S 2) + $hAddr + (S 4) + $condsH + (S 8)
      if ($draw) {
        Fill-Round $g $x $y $CW $cardH (S 10) $col.panel
        $bcol = if ($v.enabled -and -not $avail) { $col.borderHi } else { $col.border }
        Stroke-Round $g $x $y $CW $cardH (S 10) $bcol 1
        $cx = $x + $pad
        $cy = $y + (S 10)
        Draw-Text $g ([string]$v.label) $fLab $col.text $cx $cy ($iw - $togW - (S 8)) $hLab
        # toggle
        $tX = $x + $CW - $pad - $togW
        $tY = $cy + [int](($row1H - $togH) / 2)
        $on = [bool]$v.enabled
        $hover = ($script:hoverKey -eq ('toggle|' + $vid))
        $pill = if ($on) { if ($hover) { $col.accentHi } else { $col.accent } } else { if ($hover) { $col.panelHi2 } else { $col.panelHi } }
        Fill-Round $g $tX $tY $togW $togH (S 11) $pill
        if (-not $on) { Stroke-Round $g $tX $tY $togW $togH (S 11) $col.borderHi 1 }
        $knob = $togH - (S 4)
        $kX = if ($on) { $tX + $togW - $knob - (S 2) } else { $tX + (S 2) }
        $kY = $tY + (S 2)
        $kColor = if ($on) { [System.Drawing.Color]::White } else { $col.dim }
        $br = [System.Drawing.SolidBrush]::new($kColor)
        $g.FillEllipse($br, [single]$kX, [single]$kY, [single]$knob, [single]$knob)
        $br.Dispose()
        $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]($tX - (S 6)), [single]($tY - (S 4)), [single]($togW + (S 12)), [single]($togH + (S 8))); Kind = 'toggle'; Arg = $vid })
        $cy += $row1H + (S 2)
        Draw-Text $g $addrText $addrFont $addrColor $cx $cy $iw $hAddr
        $cy += $hAddr + (S 4)
        foreach ($ci in $condInfo) {
          Draw-Text $g $ci.N $fNum $col.muted $cx $cy (S 14) $ci.H
          $mx = $cx + (S 15)
          $my = $cy + [double](($ci.H - (S 10)) / 2)
          $mcol = if ($ci.Ok) { $col.green } else { $col.red }
          if ($ci.Ok) { Draw-Check $g $mx $my (S 10) $mcol } else { Draw-Cross $g $mx $my (S 10) $mcol }
          $tcol = if ($ci.Ok) { $col.dim } else { $col.text }
          Draw-WrapText $g $ci.Text $fCond $tcol ($cx + (S 30)) $cy $ci.TW $ci.H
          $cy += $ci.H
          if ($ci.Fix) {
            $fw = S 74; $fh = S 22
            $fx = $cx + (S 30); $fy = $cy + (S 2)
            $hov2 = ($script:hoverKey -eq 'fixfirewall|')
            Fill-Round $g $fx $fy $fw $fh (S 7) $(if ($hov2) { $col.panelHi2 } else { $col.panelHi })
            Stroke-Round $g $fx $fy $fw $fh (S 7) $col.borderHi 1
            Draw-Text $g 'Allow...' $fSmall $col.text $fx ($fy + (S 3)) $fw (S 15) 'Center'
            $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]$fx, [single]$fy, [single]$fw, [single]$fh); Kind = 'fixfirewall'; Arg = '' })
            $cy += $ci.FixH
          }
          $cy += (S 2)
        }
      }
      $y += $cardH + (S 10)
    }
  }

  # ---- footer ----
  if ($snap.Online) {
    $sepY = $y - (S 2)
    if ($draw) {
      $pen = [System.Drawing.Pen]::new($col.border, 1)
      $g.DrawLine($pen, [single]$x, [single]$sepY, [single]($W - $Pad), [single]$sepY)
      $pen.Dispose()
    }
    $y = $sepY + (S 10)
    if ($script:notice -and (Get-Date) -lt $script:notice.Until) {
      $nt = [string]$script:notice.Text
      $nc = if ($script:notice.Err) { $col.red } else { $col.green }
      $nh = Measure-Wrap $g $nt $fSmall $CW
      if ($draw) { Draw-WrapText $g $nt $fSmall $nc $x $y $CW $nh }
      $y += $nh + (S 4)
    }
    $bH = S 32
    $gap = S 8
    $bW = [int][Math]::Floor(($CW - 2 * $gap) / 3)
    $bx = $x
    $btns = @(
      @{ id = 'pair'; text = 'Pair phone...'; key = 'page|pair' },
      @{ id = 'connections'; text = 'Connections'; key = 'page|connections' },
      @{ id = 'admin'; text = 'Admin'; key = 'page|admin' }
    )
    foreach ($b in $btns) {
      if ($draw) {
        $hov = ($script:hoverKey -eq $b.key)
        if ($b.id -eq 'pair') {
          Fill-Round $g $bx $y $bW $bH (S 8) $(if ($hov) { $col.accentHi } else { $col.accent })
          Draw-Text $g $b.text $fBtn $col.white $bx ($y + (S 8)) $bW (S 16) 'Center'
        } else {
          Fill-Round $g $bx $y $bW $bH (S 8) $(if ($hov) { $col.panelHi2 } else { $col.panelHi })
          Stroke-Round $g $bx $y $bW $bH (S 8) $col.borderHi 1
          Draw-Text $g $b.text $fBtn $col.text $bx ($y + (S 8)) $bW (S 16) 'Center'
        }
        $hits.Add(@{ Rect = [System.Drawing.RectangleF]::new([single]$bx, [single]$y, [single]$bW, [single]$bH); Kind = 'page'; Arg = $b.id })
      }
      $bx += $bW + $gap
    }
    $y += $bH
  }
  $y += (S 14)
  $H = [int][Math]::Ceiling($y)
  if ($draw) { Stroke-Round $g 0.5 0.5 ($W - 1) ($H - 1) (S 14) $col.border 1 }
  return $H
}

# ---------------------------------------------------------------------------
# Popup window
# ---------------------------------------------------------------------------

function Get-PopupHeight($snap) {
  $h = Draw-Popup $script:MeasureG $false $snap
  $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
  $maxH = $wa.Height - (S 24)
  if ($h -gt $maxH) { $h = $maxH }
  return [int]$h
}

function Update-PopupSize {
  if (-not $script:popup) { return }
  $snap = Get-Snap
  $W = S 380
  $h = Get-PopupHeight $snap
  $wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
  $nx = $wa.Right - $W - (S 12)
  $ny = $wa.Bottom - $h - (S 12)
  if ($script:popup.Width -ne $W -or $script:popup.Height -ne $h -or $script:popup.Left -ne $nx -or $script:popup.Top -ne $ny) {
    $script:popup.Bounds = [System.Drawing.Rectangle]::new($nx, $ny, $W, $h)
    $old = $script:popup.Region
    $script:popup.Region = [System.Drawing.Region]::new((New-RoundPath ([System.Drawing.RectangleF]::new(0, 0, $W, $h)) (S 14)))
    if ($old) { $old.Dispose() }
  }
}

function Show-Popup {
  $script:hiddenAt = [DateTime]::MinValue
  Update-PopupSize
  if (-not $script:popup.Visible) { $script:popup.Show() }
  $script:popup.Activate()
  [void][PhTrayNative]::SetForegroundWindow($script:popup.Handle)
  $script:popup.Refresh()
  $script:popup.Invalidate()
  if ($env:PH_TRAY_DEBUG -eq '1') {
    $r = $script:popup.Bounds
    Write-TrayLog ('show popup bounds=' + $r.X + ',' + $r.Y + ',' + $r.Width + ',' + $r.Height) $true
    foreach ($h in $script:hits) {
      Write-TrayLog ('hit=' + $h.Kind + '|' + $h.Arg + '@' + [int]$h.Rect.X + ',' + [int]$h.Rect.Y + ',' + [int]$h.Rect.Width + ',' + [int]$h.Rect.Height) $true
    }
  }
}

function Hide-Popup {
  if ($script:popup -and $script:popup.Visible) { $script:popup.Hide() }
  $script:hoverKey = ''
}

function New-PopupForm {
  $f = [System.Windows.Forms.Form]::new()
  $f.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
  $f.ShowInTaskbar = $false
  $f.TopMost = $true
  $f.StartPosition = [System.Windows.Forms.FormStartPosition]::Manual
  $f.BackColor = $script:Col.bg
  $f.KeyPreview = $true
  $f.Text = 'PocketHarness'
  Set-DoubleBuffered $f

  $f.Add_Paint({
    param($sender, $e)
    try {
      $g = $e.Graphics
      $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
      $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
      $snap = Get-Snap
      [void](Draw-Popup $g $true $snap)
    } catch {
      Write-TrayLog ('paint: ' + $_.Exception.Message)
    }
  })

  $f.Add_MouseMove({
    param($sender, $e)
    $key = ''
    $pt = [System.Drawing.PointF]::new([single]$e.X, [single]$e.Y)
    foreach ($h in $script:hits) {
      if ($h.Rect.Contains($pt)) { $key = [string]$h.Kind + '|' + [string]$h.Arg; break }
    }
    if ($key -ne $script:hoverKey) {
      $script:hoverKey = $key
      if ($key) { $sender.Cursor = [System.Windows.Forms.Cursors]::Hand } else { $sender.Cursor = [System.Windows.Forms.Cursors]::Default }
      $sender.Invalidate()
    }
  })

  $f.Add_MouseLeave({
    param($sender, $e)
    if ($script:hoverKey) {
      $script:hoverKey = ''
      $sender.Cursor = [System.Windows.Forms.Cursors]::Default
      $sender.Invalidate()
    }
  })

  $f.Add_MouseClick({
    param($sender, $e)
    if ($e.Button -ne [System.Windows.Forms.MouseButtons]::Left) { return }
    $pt = [System.Drawing.PointF]::new([single]$e.X, [single]$e.Y)
    foreach ($h in $script:hits) {
      if ($h.Rect.Contains($pt)) {
        Write-TrayLog ('click ' + [string]$h.Kind + ' ' + [string]$h.Arg) $true
        try { Invoke-Hit $h } catch { Set-Notice ([string]$_.Exception.Message) $true }
        break
      }
    }
  })

  $f.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq [System.Windows.Forms.Keys]::Escape) { Hide-Popup }
  })

  $f.Add_Deactivate({
    param($sender, $e)
    if ($script:exiting) { return }
    if ($sender.Visible) {
      $script:hiddenAt = [DateTime]::UtcNow
      $script:hoverKey = ''
      $sender.Hide()
    }
  })

  $f.Add_FormClosing({
    param($sender, $e)
    if (-not $script:exiting) { $e.Cancel = $true; Hide-Popup }
  })

  return $f
}

# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

function Get-ApiError($err) {
  try {
    $resp = $err.Exception.Response
    if ($resp) {
      $sr = [System.IO.StreamReader]::new($resp.GetResponseStream())
      $txt = $sr.ReadToEnd()
      $sr.Dispose()
      $j = $txt | ConvertFrom-Json
      if ($j -and $j.error -and $j.error.message) { return [string]$j.error.message }
    }
  } catch { }
  return [string]$err.Exception.Message
}

function Invoke-PhPost([string]$path, $body) {
  $json = ($body | ConvertTo-Json -Compress)
  return Invoke-RestMethod -Uri ($script:Base + $path) -Method Post -Headers $script:Headers -ContentType 'application/json' -Body $json -TimeoutSec 30
}

function Refresh-OverviewSync {
  try {
    $ov = Invoke-RestMethod -Uri ($script:Base + '/api/admin/overview') -Headers $script:Headers -TimeoutSec 5
    $script:sync.Overview = $ov
  } catch { }
  $script:sync.Wake = $true
}

function Update-AfterChange {
  try { Update-Tray } catch { }
  try {
    if ($script:popup -and $script:popup.Visible) { Update-PopupSize; $script:popup.Invalidate() }
  } catch { }
}

# ---- Autostart with Windows (HKCU Run: gateway + tray, hidden) -----------------
$script:AutostartRunKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
$script:AutostartName = 'PocketHarness'

function Get-PhAutostartCommand {
  $vbs = Join-Path $PSScriptRoot 'autostart.vbs'
  return 'wscript.exe "' + $vbs + '"'
}

function Test-PhAutostart {
  try {
    $v = (Get-ItemProperty -Path $script:AutostartRunKey -Name $script:AutostartName -ErrorAction Stop).$($script:AutostartName)
    return [bool]$v
  } catch { return $false }
}

function Invoke-ToggleAutostart {
  try {
    if (Test-PhAutostart) {
      Remove-ItemProperty -Path $script:AutostartRunKey -Name $script:AutostartName -ErrorAction Stop
      Set-Notice 'Autostart with Windows: off' $false
    } else {
      if (-not (Test-Path $script:AutostartRunKey)) { New-Item -Path $script:AutostartRunKey -Force | Out-Null }
      Set-ItemProperty -Path $script:AutostartRunKey -Name $script:AutostartName -Value (Get-PhAutostartCommand)
      Set-Notice 'Autostart with Windows: on' $false
    }
  } catch {
    Set-Notice ('Autostart: ' + $_.Exception.Message) $true
  }
  Update-Tray
}

function Invoke-ToggleVariant([string]$vid) {
  $snap = Get-Snap
  $v = $snap.Variants | Where-Object { $_.id -eq $vid } | Select-Object -First 1
  if (-not $v) { return }
  if ($snap.Net -and [string]$snap.Net.mode -eq 'legacy') {
    Set-Notice 'The gateway was started with --host; restart it without --host to switch connections here.' $true
    return
  }
  try {
    $resp = Invoke-PhPost '/api/admin/net' @{ variant = $vid; enabled = (-not [bool]$v.enabled) }
    $script:sync.Net = $resp
    $label = [string]$v.label
    if ($resp -and $resp.variants) {
      $nv = $resp.variants | Where-Object { $_.id -eq $vid } | Select-Object -First 1
      if ($nv) { $label = [string]$nv.label }
    }
    $word = if ($v.enabled) { 'off' } else { 'on' }
    Set-Notice ($label + ' listener ' + $word) $false
    $script:sync.Wake = $true
  } catch {
    Set-Notice (Get-ApiError $_) $true
  }
  Refresh-OverviewSync
  Update-AfterChange
}

function Invoke-ApproveRequest([string]$rid) {
  $snap = Get-Snap
  $p = $snap.Pending | Where-Object { $_.id -eq $rid } | Select-Object -First 1
  if (-not $p) { return }
  try {
    $scopes = Get-ReqScopes $rid
    $remember = Get-ReqRemember $rid
    $r = Invoke-PhPost '/api/admin/approve' @{ id = $rid; scopes = $scopes; remember = $remember }
    $script:reqScopes.Remove($rid)
    $script:reqRemember.Remove($rid)
    if ($r.remembered) { Set-Notice ('Approved - ' + [string]$p.deviceName + ' is remembered') $false }
    else { Set-Notice ('Approved - ' + [string]$p.deviceName + ' (session only)') $false }
  } catch {
    Set-Notice (Get-ApiError $_) $true
  }
  Refresh-OverviewSync
  Update-AfterChange
}

function Invoke-DenyRequest([string]$rid) {
  $snap = Get-Snap
  $p = $snap.Pending | Where-Object { $_.id -eq $rid } | Select-Object -First 1
  if (-not $p) { return }
  try {
    Invoke-PhPost '/api/admin/deny' @{ id = $rid } | Out-Null
    $script:reqScopes.Remove($rid)
    $script:reqRemember.Remove($rid)
    Set-Notice ('Denied - ' + [string]$p.deviceName) $false
  } catch {
    Set-Notice (Get-ApiError $_) $true
  }
  Refresh-OverviewSync
  Update-AfterChange
}

function Invoke-FirewallFix {
  $script:sync.FixFirewall = $true
  Set-Notice 'Windows will ask for permission (UAC) on this PC...' $false
}

function Open-PhPage([string]$which) {
  $path = '/admin'
  $size = '980,900'
  if ($which -eq 'pair') { $path = '/pair'; $size = '560,880' }
  elseif ($which -eq 'connections') { $path = '/connections'; $size = '520,820' }
  $url = $script:Base + $path
  $edges = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe')
  )
  $edge = $edges | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
  try {
    if ($edge) {
      Start-Process -FilePath $edge -ArgumentList @(('--app=' + $url), ('--window-size=' + $size)) | Out-Null
    } else {
      Start-Process $url | Out-Null
    }
  } catch {
    Set-Notice ('Could not open the browser: ' + [string]$_.Exception.Message) $true
  }
}

function Invoke-Hit($h) {
  if (-not $h) { return }
  switch ([string]$h.Kind) {
    'toggle' { Invoke-ToggleVariant ([string]$h.Arg) }
    'approve' { Invoke-ApproveRequest ([string]$h.Arg) }
    'deny' { Invoke-DenyRequest ([string]$h.Arg) }
    'remember' {
      $id = [string]$h.Arg
      $script:reqRemember[$id] = -not (Get-ReqRemember $id)
      if ($script:popup -and $script:popup.Visible) { $script:popup.Invalidate() }
    }
    'fixfirewall' { Invoke-FirewallFix }
    'page' { Open-PhPage ([string]$h.Arg) }
  }
}

# ---------------------------------------------------------------------------
# Tray icon + context menu
# ---------------------------------------------------------------------------

function Update-Tray {
  if (-not $script:notify) { return }
  $snap = Get-Snap
  $key = Get-IconKey $snap
  if ($script:iconKey -ne $key) {
    $script:iconKey = $key
    $script:notify.Icon = $script:icons[$key]
  }
  $tip = Get-Tooltip $snap
  if ($script:lastTip -ne $tip) {
    $script:lastTip = $tip
    $script:notify.Text = $tip
  }
  # menu: header & gateway
  $hdr = 'PocketHarness'
  if ($snap.Version) { $hdr = $hdr + ' ' + $snap.Version }
  if ($snap.Hostname) { $hdr = $hdr + ' ' + $script:Dot + ' ' + $snap.Hostname }
  if ($script:menuHeader.Text -ne $hdr) { $script:menuHeader.Text = $hdr }
  $gw = if ($snap.Online) { 'Gateway online ' + $script:Dot + ' ' + $script:Base } else { 'Gateway not running ' + $script:Dot + ' ' + $script:Base }
  if ($script:menuGateway.Text -ne $gw) { $script:menuGateway.Text = $gw }
  if ($script:menuAutostart) {
    $autoOn = Test-PhAutostart
    if ($script:menuAutostart.Checked -ne $autoOn) { $script:menuAutostart.Checked = $autoOn }
  }
  # variant items
  $legacy = ($snap.Net -and [string]$snap.Net.mode -eq 'legacy')
  $pairs = @(
    @{ item = $script:menuTailscale; id = 'tailscale'; fallback = 'Tailscale' },
    @{ item = $script:menuWifi; id = 'wifi'; fallback = 'Wi-Fi' }
  )
  foreach ($pr in $pairs) {
    $mi = $pr.item
    $v = $snap.Variants | Where-Object { $_.id -eq $pr.id } | Select-Object -First 1
    if ($v) {
      $txt = Get-VariantMenuText $v
      if ($mi.Text -ne $txt) { $mi.Text = $txt }
      if ($mi.Checked -ne [bool]$v.enabled) { $mi.Checked = [bool]$v.enabled }
      $en = $snap.Online -and -not $legacy
      if ($mi.Enabled -ne $en) { $mi.Enabled = $en }
      $tt = Get-VariantTooltip $v $legacy
      if ($mi.ToolTipText -ne $tt) { $mi.ToolTipText = $tt }
    } else {
      $txt = $pr.fallback + '  ' + $script:Dot + '  -'
      if ($mi.Text -ne $txt) { $mi.Text = $txt }
      $mi.Enabled = $false
    }
  }
  # pending requests
  $pend = @($snap.Pending)
  if ($pend.Count -gt 0) {
    $txt = 'Access request: ' + [string]$pend[0].deviceName
    if ($pend.Count -gt 1) { $txt = 'Access requests (' + $pend.Count + '): ' + [string]$pend[0].deviceName }
    if ($script:menuRequest.Text -ne $txt) { $script:menuRequest.Text = $txt }
    if (-not $script:menuRequest.Visible) { $script:menuRequest.Visible = $true }
  } elseif ($script:menuRequest.Visible) {
    $script:menuRequest.Visible = $false
  }
  # new pending -> notify
  $nowIds = @{}
  $isNew = $false
  foreach ($p in $pend) {
    $id = [string]$p.id
    $nowIds[$id] = $true
    if (-not $script:seenPending.ContainsKey($id)) {
      $script:seenPending[$id] = $true
      $isNew = $true
    }
  }
  foreach ($k in @($script:seenPending.Keys)) {
    if (-not $nowIds.ContainsKey($k)) { $script:seenPending.Remove($k) }
  }
  if ($isNew -and $snap.Online) {
    try { [System.Media.SystemSounds]::Exclamation.Play() } catch { }
    try { Show-Popup } catch { Write-TrayLog ('notify popup: ' + $_.Exception.Message) }
  }
}

function Check-PollerResults {
  $fr = $null
  try { $fr = $script:sync.FixResult } catch { }
  if ($fr) {
    try { $script:sync.FixResult = $null } catch { }
    if ([string]$fr -eq 'ok') { Set-Notice 'Firewall rule requested - check the prompt on the PC' $false }
    else { Set-Notice ([string]$fr) $true }
    $script:sync.Wake = $true
    Update-AfterChange
  }
}

function New-MenuItem([string]$text, $onClick, [bool]$checkable = $false) {
  $mi = [System.Windows.Forms.ToolStripMenuItem]::new($text)
  $mi.ForeColor = $script:Col.text
  if ($checkable) { $mi.CheckOnClick = $false }
  if ($onClick) { $mi.Add_Click($onClick) }
  return $mi
}

function New-Sep() {
  $s = [System.Windows.Forms.ToolStripSeparator]::new()
  return $s
}

function New-TrayMenu {
  $menu = [System.Windows.Forms.ContextMenuStrip]::new()
  $renderer = [System.Windows.Forms.ToolStripProfessionalRenderer]::new([PhMenuColors]::new())
  $renderer.RoundedEdges = $false
  $menu.Renderer = $renderer
  $menu.BackColor = $script:Col.menuBg
  $menu.ForeColor = $script:Col.text
  $menu.ShowImageMargin = $false
  $menu.ShowCheckMargin = $true
  $menu.ShowItemToolTips = $true
  $menu.Font = Get-Font 9

  $script:menuHeader = New-MenuItem 'PocketHarness' $null
  $script:menuHeader.Enabled = $false
  $script:menuGateway = New-MenuItem 'Gateway' $null
  $script:menuGateway.Enabled = $false
  $script:menuRequest = New-MenuItem 'Access request' { Show-Popup }
  $script:menuRequest.ForeColor = $script:Col.amber
  $script:menuRequest.Font = Get-Font 9 $true
  $script:menuRequest.Visible = $false
  $script:menuTailscale = New-MenuItem 'Tailscale' { Invoke-ToggleVariant 'tailscale' } $true
  $script:menuWifi = New-MenuItem 'Wi-Fi' { Invoke-ToggleVariant 'wifi' } $true
  $script:menuPair = New-MenuItem 'Pair a phone...' { Open-PhPage 'pair' }
  $script:menuConnections = New-MenuItem 'Open Connections' { Open-PhPage 'connections' }
  $script:menuAdmin = New-MenuItem 'Open admin page' { Open-PhPage 'admin' }
  $script:menuAutostart = New-MenuItem 'Start with Windows (gateway + tray)' { Invoke-ToggleAutostart } $true
  $script:menuRefresh = New-MenuItem 'Refresh now' { $script:sync.Wake = $true; Update-Tray }
  $script:menuExit = New-MenuItem 'Quit PocketHarness tray' { $script:exiting = $true; [System.Windows.Forms.Application]::Exit() }

  $items = [System.Windows.Forms.ToolStripItem[]]@(
    $script:menuHeader, $script:menuGateway, $script:menuRequest, (New-Sep),
    $script:menuTailscale, $script:menuWifi, (New-Sep),
    $script:menuPair, $script:menuConnections, $script:menuAdmin, (New-Sep),
    $script:menuAutostart, $script:menuRefresh, $script:menuExit
  )
  $menu.Items.AddRange($items)
  return $menu
}

# ---------------------------------------------------------------------------
# Background poller (runspace)
# ---------------------------------------------------------------------------

function Start-Poller {
  $script:rs = [runspacefactory]::CreateRunspace()
  $script:rs.ApartmentState = [System.Threading.ApartmentState]::MTA
  $script:rs.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
  $script:rs.Open()
  $script:poller = [powershell]::Create()
  $script:poller.Runspace = $script:rs
  $body = {
    param($sync, $base)
    $headers = @{ 'X-PocketHarness-Admin' = '1' }
    $i = 0
    while (-not $sync.Stop) {
      try {
        $ov = Invoke-RestMethod -Uri ($base + '/api/admin/overview') -Headers $headers -TimeoutSec 5
        $sync.Overview = $ov
        $sync.UpdatedAt = [DateTime]::UtcNow
        $sync.Online = $true
        $sync.Error = ''
        if (($i % 3) -eq 0 -or $null -eq $sync.Net -or $sync.Wake) {
          $sync.Wake = $false
          try {
            $net = Invoke-RestMethod -Uri ($base + '/api/admin/net') -Headers $headers -TimeoutSec 25
            $sync.Net = $net
          } catch { $sync.NetError = [string]$_.Exception.Message }
        }
      } catch {
        $sync.Online = $false
        $sync.Error = [string]$_.Exception.Message
        $sync.UpdatedAt = [DateTime]::UtcNow
      }
      if ($sync.FixFirewall) {
        $sync.FixFirewall = $false
        try {
          Invoke-RestMethod -Uri ($base + '/api/admin/net/firewall') -Method Post -Headers $headers -ContentType 'application/json' -Body '{}' -TimeoutSec 240 | Out-Null
          $sync.FixResult = 'ok'
        } catch {
          $sync.FixResult = 'Firewall: ' + [string]$_.Exception.Message
        }
        $sync.Wake = $true
      }
      $i++
      Start-Sleep -Milliseconds 1200
    }
  }
  $null = $script:poller.AddScript($body).AddArgument($script:sync).AddArgument($script:Base)
  $script:pollHandle = $script:poller.BeginInvoke()
}

function Stop-Poller {
  try { $script:sync.Stop = $true } catch { }
  try { if ($script:poller) { $script:poller.Stop() } } catch { }
  try { if ($script:poller -and $script:pollHandle) { [void]$script:poller.EndInvoke($script:pollHandle) } } catch { }
  try { if ($script:poller) { $script:poller.Dispose() } } catch { }
  try { if ($script:rs) { $script:rs.Close(); $script:rs.Dispose() } } catch { }
}

# ---------------------------------------------------------------------------
# Shared state (must exist before any helper reads it)
# ---------------------------------------------------------------------------

$script:sync = [hashtable]::Synchronized(@{
  Stop = $false; Online = $false; Error = ''; NetError = ''
  Net = $null; Overview = $null; UpdatedAt = [DateTime]::MinValue; Wake = $false
  FixFirewall = $false; FixResult = $null
})
$script:hits = [System.Collections.ArrayList]::new()
$script:hoverKey = ''
$script:notice = $null
$script:hiddenAt = [DateTime]::MinValue
$script:exiting = $false
$script:started = $false
$script:seenPending = @{}
$script:reqScopes = @{}
$script:reqRemember = @{}
$script:iconKey = ''
$script:lastTip = ''
$script:icons = @{}
$script:icoDir = ''

# Offscreen graphics used to measure text without a window.
$script:MeasureBmp = [System.Drawing.Bitmap]::new(8, 8, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$script:MeasureG = [System.Drawing.Graphics]::FromImage($script:MeasureBmp)
$script:MeasureG.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

# ---------------------------------------------------------------------------
# Self-test (headless): prints a JSON snapshot, optionally renders the popup
# ---------------------------------------------------------------------------

function Invoke-SelfTest {
  try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
  Start-Poller
  $deadline = (Get-Date).AddSeconds(25)
  while ((Get-Date) -lt $deadline) {
    $u = [DateTime]$script:sync.UpdatedAt
    if ($u -ne [DateTime]::MinValue) {
      if (-not [bool]$script:sync.Online) { break }
      if ($script:sync.Net -and $script:sync.Overview) { break }
    }
    Start-Sleep -Milliseconds 150
  }
  $snap = Get-Snap
  $iconKey = Get-IconKey $snap
  $tip = Get-Tooltip $snap
  $result = [ordered]@{
    ok = [bool]$snap.Online
    error = $snap.Err
    base = $script:Base
    version = $snap.Version
    hostname = $snap.Hostname
    icon = $iconKey
    tooltip = $tip
    tooltipLength = $tip.Length
    pending = @($snap.Pending | ForEach-Object { [ordered]@{ id = [string]$_.id; deviceName = [string]$_.deviceName; platform = [string]$_.platform; ip = [string]$_.ip } })
    variants = @($snap.Variants | ForEach-Object {
      [ordered]@{
        id = [string]$_.id; label = [string]$_.label; enabled = [bool]$_.enabled; available = [bool]$_.available; state = [string]$_.state
        address = $_.address; hostPort = $_.hostPort; menuText = (Get-VariantMenuText $_)
        conditions = @($_.conditions | ForEach-Object { [ordered]@{ ok = [bool]$_.ok; text = [string]$_.text; fix = [string]$_.fix } })
      }
    })
    rendered = ''
    renderedHeight = 0
    hits = @()
  }
  if ($RenderOut) {
    $W = S 380
    $tall = S 900
    $bmp = [System.Drawing.Bitmap]::new($W, $tall, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
    # The popup height is computed by the same layout pass; draw on a tall canvas first, then crop.
    $probe = Draw-Popup $g $false $snap
    $g.Clear([System.Drawing.Color]::Transparent)
    [void](Draw-Popup $g $true $snap)
    $g.Dispose()
    $h = [int]$probe
    $outBmp = [System.Drawing.Bitmap]::new($W, $h, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g2 = [System.Drawing.Graphics]::FromImage($outBmp)
    $g2.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    # rounded background + border, clipped by the rounded path
    $path = New-RoundPath ([System.Drawing.RectangleF]::new(0, 0, $W, $h)) (S 14)
    $g2.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $br = [System.Drawing.SolidBrush]::new($script:Col.bg)
    $g2.FillPath($br, $path)
    $br.Dispose()
    $g2.SetClip($path)
    $g2.DrawImageUnscaled($bmp, 0, 0)
    $g2.ResetClip()
    $pen = [System.Drawing.Pen]::new($script:Col.border, 1)
    $g2.DrawPath($pen, $path)
    $pen.Dispose(); $path.Dispose(); $g2.Dispose(); $bmp.Dispose()
    $outBmp.Save($RenderOut, [System.Drawing.Imaging.ImageFormat]::Png)
    $outBmp.Dispose()
    $result.rendered = $RenderOut
    $result.renderedHeight = $h
    $result.hits = @($script:hits | ForEach-Object { [ordered]@{ kind = [string]$_.Kind; arg = [string]$_.Arg; x = [int]$_.Rect.X; y = [int]$_.Rect.Y; w = [int]$_.Rect.Width; h = [int]$_.Rect.Height } })
  }
  Stop-Poller
  Write-Output ($result | ConvertTo-Json -Depth 7)
}

# ---------------------------------------------------------------------------
# Entry point
# ---------------------------------------------------------------------------

try {
  [void][PhTrayNative]::SetProcessDPIAware()
  $gdpi = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero)
  $script:scale = [double]$gdpi.DpiX / 96.0
  $gdpi.Dispose()

  $script:logoBmp = New-IconBitmap $script:Col.accent 32

  if ($SelfTest) {
    Invoke-SelfTest
    exit 0
  }

  # Single instance per desktop session.
  $createdNew = $false
  $script:mutex = [System.Threading.Mutex]::new($true, 'Local\PocketHarnessTray', [ref]$createdNew)
  if (-not $createdNew) { exit 0 }
  $script:started = $true

  $script:icoDir = Join-Path ([System.IO.Path]::GetTempPath()) 'pocketharness-tray'
  if (Test-Path $script:icoDir) { Remove-Item $script:icoDir -Recurse -Force -ErrorAction SilentlyContinue }

  $script:icons = @{
    blue = New-TrayIconFromColor $script:Col.accent 'blue'
    amber = New-TrayIconFromColor $script:Col.amber 'amber'
    red = New-TrayIconFromColor $script:Col.red 'red'
    gray = New-TrayIconFromColor ([System.Drawing.Color]::FromArgb(255, 0x68, 0x74, 0x7D)) 'gray'
  }

  [System.Windows.Forms.Application]::EnableVisualStyles()
  [System.Windows.Forms.Application]::SetCompatibleTextRenderingDefault($false)

  $script:popup = New-PopupForm
  $menu = New-TrayMenu

  $script:notify = [System.Windows.Forms.NotifyIcon]::new()
  $script:notify.Icon = $script:icons.gray
  $script:notify.Text = 'PocketHarness'
  $script:notify.ContextMenuStrip = $menu
  $script:notify.Visible = $true
  $script:notify.Add_MouseClick({
    param($sender, $e)
    if ($e.Button -ne [System.Windows.Forms.MouseButtons]::Left) { return }
    if ($script:popup.Visible) { Hide-Popup; return }
    if (([DateTime]::UtcNow - [DateTime]$script:hiddenAt).TotalMilliseconds -lt 350) { return }
    try { Show-Popup } catch { Write-TrayLog ('show popup: ' + $_.Exception.Message) }
  })

  $script:timer = [System.Windows.Forms.Timer]::new()
  $script:timer.Interval = 400
  $script:timer.Add_Tick({
    try {
      Check-PollerResults
      Update-Tray
      if ($script:popup.Visible) {
        Update-PopupSize
        $script:popup.Invalidate()
      }
    } catch {
      Write-TrayLog ('tick: ' + $_.Exception.Message)
    }
  })

  Write-TrayLog ('started pid=' + $PID + ' base=' + $script:Base)
  Start-Poller
  $script:timer.Start()
  Update-Tray

  [System.Windows.Forms.Application]::Run()
}
catch {
  Write-TrayLog ('fatal: ' + $_.Exception.ToString())
  if ($SelfTest) { Write-Output ('{"ok":false,"error":' + (ConvertTo-Json ([string]$_.Exception.Message)) + ',"stack":' + (ConvertTo-Json ([string]$_.ScriptStackTrace)) + '}'); exit 1 }
  try {
    [void][System.Windows.Forms.MessageBox]::Show('PocketHarness tray error: ' + $_.Exception.Message, 'PocketHarness', [System.Windows.Forms.MessageBoxButtons]::OK, [System.Windows.Forms.MessageBoxIcon]::Error)
  } catch { }
  exit 1
}
finally {
  $script:exiting = $true
  try { if ($script:timer) { $script:timer.Stop(); $script:timer.Dispose() } } catch { }
  try { if ($script:notify) { $script:notify.Visible = $false; $script:notify.Dispose() } } catch { }
  try { if ($script:popup) { $script:popup.Dispose() } } catch { }
  try { if ($menu) { $menu.Dispose() } } catch { }
  try { foreach ($ic in $script:icons.Values) { $ic.Dispose() } } catch { }
  try { foreach ($f in $script:fontCache.Values) { $f.Dispose() } } catch { }
  try { if ($script:logoBmp) { $script:logoBmp.Dispose() } } catch { }
  try { if ($script:MeasureG) { $script:MeasureG.Dispose() } } catch { }
  try { if ($script:MeasureBmp) { $script:MeasureBmp.Dispose() } } catch { }
  try { Stop-Poller } catch { }
  try { if ($script:icoDir -and (Test-Path $script:icoDir)) { Remove-Item $script:icoDir -Recurse -Force -ErrorAction SilentlyContinue } } catch { }
  try { if ($script:mutex -and $createdNew) { $script:mutex.ReleaseMutex() } } catch { }
  try { if ($script:mutex) { $script:mutex.Dispose() } } catch { }
  if (-not $SelfTest -and $script:started) { Write-TrayLog 'stopped' }
}
