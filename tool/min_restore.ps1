$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
'@ -Name U32m -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
$h = $p.MainWindowHandle
[WinU32.U32m]::ShowWindow($h, 6) | Out-Null   # SW_MINIMIZE
Start-Sleep -Milliseconds 400
[WinU32.U32m]::ShowWindow($h, 9) | Out-Null   # SW_RESTORE
[WinU32.U32m]::SetForegroundWindow($h) | Out-Null
Write-Output "MIN_RESTORED"
