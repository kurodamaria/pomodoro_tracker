param()
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class WinEnum2 {
  public struct RECT { public int L, T, R, B; }
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int max);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int idx);
}
"@
$script:hits = New-Object System.Collections.ArrayList
$cb = [WinEnum2+EnumProc]{
  param($hWnd, $lParam)
  $r = New-Object WinEnum2+RECT
  [WinEnum2]::GetWindowRect($hWnd, [ref]$r) | Out-Null
  if ($r.L -lt 1000 -and $r.R -gt 100 -and $r.T -lt 880 -and $r.B -gt 700) {
    $len = [WinEnum2]::GetWindowTextLength($hWnd)
    $sb = New-Object System.Text.StringBuilder 256
    [WinEnum2]::GetWindowText($hWnd, $sb, 256) | Out-Null
    $pid2 = 0
    [WinEnum2]::GetWindowThreadProcessId($hWnd, [ref]$pid2) | Out-Null
    $vis = [WinEnum2]::IsWindowVisible($hWnd)
    $proc = ''
    try { $proc = (Get-Process -Id $pid2 -ErrorAction Stop).ProcessName } catch { $proc = '?' }
    [void]$script:hits.Add(("hwnd={0} vis={1} proc={2} pid={3} rect=({4},{5})-({6},{7}) title='{8}'" -f $hWnd, $vis, $proc, $pid2, $r.L, $r.T, $r.R, $r.B, $sb.ToString()))
  }
  return $true
}
[WinEnum2]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
$script:hits | ForEach-Object { Write-Output $_ }