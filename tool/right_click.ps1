param([int]$X, [int]$Y)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern void mouse_event(uint dwFlags, uint dx, uint dy, uint dwData, IntPtr dwExtraInfo);
'@ -Name U32b -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
[DllImport("user32.dll")] public static extern IntPtr AttachThreadInput(uint a, uint b, bool attach);
[DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
[DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
'@ -Name U32f -Namespace WinU32
$fg = [WinU32.U32f]::GetForegroundWindow()
$fgPid = 0
[WinU32.U32f]::GetWindowThreadProcessId($fg, [ref]$fgPid) | Out-Null
$fgTid = [WinU32.U32f]::GetWindowThreadProcessId($fg, [ref]$fgPid)
$myTid = [WinU32.U32f]::GetCurrentThreadId()
[WinU32.U32f]::AttachThreadInput($myTid, $fgTid, $true) | Out-Null
[WinU32.U32b]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
[WinU32.U32f]::BringWindowToTop($p.MainWindowHandle) | Out-Null
[WinU32.U32f]::AttachThreadInput($myTid, $fgTid, $false) | Out-Null
Start-Sleep -Milliseconds 500
[WinU32.U32b]::SetCursorPos($X, $Y) | Out-Null
Start-Sleep -Milliseconds 200
[WinU32.U32b]::mouse_event(0x0001, 0, 0, 0, [IntPtr]::Zero)  # MOVE
Start-Sleep -Milliseconds 120
[WinU32.U32b]::mouse_event(0x0008, 0, 0, 0, [IntPtr]::Zero)  # RIGHTDOWN
Start-Sleep -Milliseconds 80
[WinU32.U32b]::mouse_event(0x0010, 0, 0, 0, [IntPtr]::Zero)  # RIGHTUP
Start-Sleep -Milliseconds 600
Write-Output "RIGHTCLICK at $X,$Y pid=$($p.Id)"