param([string]$Out = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_fullscreen.png')
Add-Type -AssemblyName System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class CapV {
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
}
"@
$p = Get-Process pomodoro_tracker -ErrorAction Stop
$r = New-Object CapV+RECT
[CapV]::GetWindowRect($p.MainWindowHandle, [ref]$r) | Out-Null
Write-Output ("pomodoro window RECT: L={0} T={1} R={2} B={3} (W={4} H={5})" -f $r.L, $r.T, $r.R, $r.B, ($r.R - $r.L), ($r.B - $r.T))
Add-Type -AssemblyName System.Windows.Forms
$vs = [System.Windows.Forms.SystemInformation]::VirtualScreen
Write-Output ("VirtualScreen: X={0} Y={1} W={2} H={3}" -f $vs.X, $vs.Y, $vs.Width, $vs.Height)
$bmp = New-Object System.Drawing.Bitmap $vs.Width, $vs.Height
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($vs.X, $vs.Y, 0, 0, [System.Drawing.Size]::new($vs.Width, $vs.Height))
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output "SAVED fullscreen"