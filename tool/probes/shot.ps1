param(
  [Parameter(Mandatory=$true)][string]$Out,
  [string]$Proc = 'pomodoro_tracker',
  [int]$X = -1, [int]$Y = -1, [int]$W = -1, [int]$H = -1
)
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class Cap3 {
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
}
"@
if ($X -lt 0) {
  $p = Get-Process $Proc -ErrorAction Stop
  $r = New-Object Cap3+RECT
  [Cap3]::GetWindowRect($p.MainWindowHandle, [ref]$r) | Out-Null
  $X = $r.L; $Y = $r.T; $W = $r.R - $r.L; $H = $r.B - $r.T
}
$bmp = New-Object System.Drawing.Bitmap $W, $H
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($X, $Y, 0, 0, [System.Drawing.Size]::new($W, $H))
$g.Dispose()
$dir = Split-Path $Out -Parent
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("SAVED=" + $Out + " RECT=" + $X + "," + $Y + "," + $W + "," + $H)
