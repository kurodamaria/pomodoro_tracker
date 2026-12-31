$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@ -Name U32c -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
$r = New-Object WinU32.U32c+RECT
[WinU32.U32c]::GetWindowRect($p.MainWindowHandle, [ref]$r) | Out-Null
Write-Output "RECT=$($r.L),$($r.T),$($r.R),$($r.B) pid=$($p.Id)"