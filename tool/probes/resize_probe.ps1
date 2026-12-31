param(
  [int]$Hwnd = 0,
  [string]$WindowTitle = "Pomodoro Tracker",
  [int]$Steps = 16,
  [int]$StepPx = 15,
  [int]$IntervalMs = 50
)
Add-Type @"
using System;
using System.Runtime.InteropServices;
public struct RECT { public int left, top, right, bottom; }
public class W {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, IntPtr extra);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
  [DllImport("user32.dll")] public static extern IntPtr FindWindowW(string cls, string title);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern IntPtr GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool attach);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  public struct POINT { public int x, y; }
}
"@
$h = [IntPtr]$Hwnd
if ($h -eq [IntPtr]::Zero) { $h = [W]::FindWindowW("FLUTTER_RUNNER_WIN32_WINDOW", $null) }
if ($h -eq [IntPtr]::Zero) { Write-Output "NOWIN"; exit 1 }
[W]::SetForegroundWindow($h) | Out-Null
for ($a = 0; $a -lt 6; $a++) {
  $fg = [W]::GetForegroundWindow()
  $tid = [W]::GetCurrentThreadId()
  $ftid = 0
  [W]::GetWindowThreadProcessId($fg, [ref]$ftid) | Out-Null
  [W]::AttachThreadInput($tid, $ftid, $true) | Out-Null
  [W]::SetForegroundWindow($h) | Out-Null
  [W]::SetFocus($h) | Out-Null
  [W]::AttachThreadInput($tid, $ftid, $false) | Out-Null
  if ([W]::GetForegroundWindow() -eq $h) { break }
  Start-Sleep -Milliseconds 150
}
Write-Output ("FOREGROUND_OK=" + ([W]::GetForegroundWindow() -eq $h))
Start-Sleep -Milliseconds 400
$r = New-Object RECT
[W]::GetWindowRect($h, [ref]$r) | Out-Null
$edgeX = $r.right - 2
$midY = ($r.top + $r.bottom) / 2
[W]::SetCursorPos($edgeX, $midY) | Out-Null
Start-Sleep -Milliseconds 200
[W]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero)  # left down
Start-Sleep -Milliseconds 250
$rows = @()
for ($i = 0; $i -lt $Steps; $i++) {
  $p = New-Object W+POINT
  [W]::GetCursorPos([ref]$p) | Out-Null
  $cx0 = $p.x
  [W]::SetCursorPos($cx0 + $StepPx, $midY) | Out-Null
  $t0 = Get-Date
  Start-Sleep -Milliseconds $IntervalMs
  [W]::GetWindowRect($h, [ref]$r) | Out-Null
  $rows += ("{0} cursor={1} winRight={2} gap={3}" -f $i, ($cx0 + $StepPx), $r.right, ($r.right - ($cx0 + $StepPx)))
}
# release and watch catch-up
[W]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)  # left up
$t0 = Get-Date
for ($k = 0; $k -lt 6; $k++) {
  Start-Sleep -Milliseconds 100
  [W]::GetWindowRect($h, [ref]$r) | Out-Null
  $p = New-Object W+POINT
  [W]::GetCursorPos([ref]$p) | Out-Null
  $rows += ("post{0} cursor={1} winRight={2} gap={3}" -f $k, $p.x, $r.right, ($r.right - $p.x))
}
$rows | ForEach-Object { Write-Output $_ }
