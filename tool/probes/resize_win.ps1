param([int]$W = 880, [int]$H = 720, [int]$X = 100, [int]$Y = 80)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class WinMove {
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int w, int ht, uint f);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
  [DllImport("user32.dll")] public static extern IntPtr FindWindow(string c, string t);
}
'@
$hwnd = [WinMove]::FindWindow($null, 'Pomodoro Tracker')
if ($hwnd -eq [IntPtr]::Zero) {
  $p = Get-Process pomodoro_tracker -ErrorAction Stop
  $hwnd = $p.MainWindowHandle
}
[WinMove]::ShowWindow($hwnd, 9) | Out-Null  # SW_RESTORE
[WinMove]::SetWindowPos($hwnd, [IntPtr]::Zero, $X, $Y, $W, $H, 0x0040) | Out-Null  # SWP_NOZORDER
Write-Output ("RESIZED hwnd=$hwnd to ${W}x${H}")
