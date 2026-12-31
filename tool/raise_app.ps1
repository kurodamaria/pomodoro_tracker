param([int]$Hwnd)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class Raise {
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
}
"@
[Raise]::ShowWindow([IntPtr]$Hwnd, 9) | Out-Null
[Raise]::SetForegroundWindow([IntPtr]$Hwnd) | Out-Null
Write-Output "raised $Hwnd"
