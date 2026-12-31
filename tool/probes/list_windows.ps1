Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public class EnumWin {
  public delegate bool Proc(IntPtr hWnd, IntPtr lParam);
  [DllImport("user32.dll")] public static extern bool EnumWindows(Proc proc, IntPtr lParam);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int count);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder text, int count);
}
"@
$sb = New-Object System.Text.StringBuilder 256
$cb = [EnumWin+Proc] {
  param($h, $l)
  $t = New-Object System.Text.StringBuilder 256
  [EnumWin]::GetWindowText($h, $t, 256) | Out-Null
  $c = New-Object System.Text.StringBuilder 256
  [EnumWin]::GetClassName($h, $c, 256) | Out-Null
  if ($t.Length -gt 0) {
    Write-Output ("{0}`t{1}`t{2}" -f $h, $c.ToString(), $t.ToString())
  }
  return $true
}
[EnumWin]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
