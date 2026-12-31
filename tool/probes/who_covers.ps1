param()
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class CapR {
  [DllImport("gdi32.dll")] public static extern IntPtr CreateDC(string driver, string device, string port, IntPtr devMode);
  [DllImport("gdi32.dll")] public static extern int SetDCBrushColor(IntPtr hdc, int color);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
}
"@
# Fresh screen capture of region around window bottom: screen (100,700)-(1000,880)
$x = 100; $y = 700; $w = 900; $h = 180
$bmp = New-Object System.Drawing.Bitmap ($w * 2), ($h * 2)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$dest = [System.Drawing.Rectangle]::new(0, 0, $w * 2, $h * 2)
$srcBmp = New-Object System.Drawing.Bitmap $w, $h
$gSrc = [System.Drawing.Graphics]::FromImage($srcBmp)
$gSrc.CopyFromScreen($x, $y, 0, 0, [System.Drawing.Size]::new($w, $h))
$gSrc.Dispose()
$src = [System.Drawing.Rectangle]::new(0, 0, $w, $h)
$g.DrawImage($srcBmp, $dest, $src, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $srcBmp.Dispose()
$bmp.Save('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_fresh_bottom2x.png')
$bmp.Dispose()
# Also list top-level windows overlapping screen region (100,700)-(1000,880)
Add-Type @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class WinEnum {
  public delegate bool EnumProc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out CapR.RECT r);
  [DllImport("user32.dll")] public static extern int GetWindowTextLength(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int max);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
}
"@
$hits = New-Object System.Collections.ArrayList
$cb = [WinEnum+EnumProc]{
  param($hWnd, $lParam)
  $r = New-Object CapR+RECT
  [WinEnum]::GetWindowRect($hWnd, [ref]$r) | Out-Null
  # overlap with (100,700)-(1000,880)?
  if ($r.L -lt 1000 -and $r.R -gt 100 -and $r.T -lt 880 -and $r.B -gt 700) {
    $len = [WinEnum]::GetWindowTextLength($hWnd)
    $sb = New-Object System.Text.StringBuilder 256
    [WinEnum]::GetWindowText($hWnd, $sb, 256) | Out-Null
    $pid = 0
    [WinEnum]::GetWindowThreadProcessId($hWnd, [ref]$pid) | Out-Null
    $vis = [WinEnum]::IsWindowVisible($hWnd)
    [void]$hits.Add(("hwnd={0} vis={1} pid={2} rect=({3},{4})-({5},{6}) title='{7}'" -f $hWnd, $vis, $pid, $r.L, $r.T, $r.R, $r.B, $sb.ToString()))
  }
  return $true
}
[WinEnum]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
$hits | ForEach-Object { Write-Output $_ }