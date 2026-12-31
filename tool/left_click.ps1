param([int]$X, [int]$Y)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, IntPtr dwExtraInfo);
'@ -Name U32b -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
[WinU32.U32b]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
Start-Sleep -Milliseconds 500
[WinU32.U32b]::SetCursorPos($X, $Y) | Out-Null
Start-Sleep -Milliseconds 200
[WinU32.U32b]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero)  # RIGHTDOWN
Start-Sleep -Milliseconds 80
[WinU32.U32b]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)  # RIGHTUP
Start-Sleep -Milliseconds 600
Write-Output "LEFTCLICK at $X,$Y pid=$($p.Id)"