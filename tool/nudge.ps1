$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
[DllImport("user32.dll")] public static extern bool RedrawWindow(IntPtr h, IntPtr rgn, IntPtr hrgnUpdate, uint flags);
public const uint SWP_NOZORDER = 0x0004, SWP_NOACTIVATE = 0x0010, SWP_NOSIZE = 0x0001;
public const uint RDW_INVALIDATE = 0x0001, RDW_UPDATENOW = 0x0100, RDW_ALLCHILDREN = 0x0080, RDW_FRAME = 0x0400;
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@ -Name U32n -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
$h = $p.MainWindowHandle
$r = New-Object WinU32.U32n+RECT
[WinU32.U32n]::GetWindowRect($h, [ref]$r) | Out-Null
# nudge: move 1px right then back, forces DWM/compositor repaint of the client surface
[WinU32.U32n]::SetWindowPos($h, [IntPtr]::Zero, $r.L, $r.T, $r.R - $r.L + 40, $r.B - $r.T, 0x0004 -bor 0x0010) | Out-Null
Start-Sleep -Milliseconds 400
[WinU32.U32n]::SetWindowPos($h, [IntPtr]::Zero, $r.L, $r.T, $r.R - $r.L, $r.B - $r.T, 0x0004 -bor 0x0010) | Out-Null
Start-Sleep -Milliseconds 400
[WinU32.U32n]::SetWindowPos($h, [IntPtr]::Zero, $r.L + 1, $r.T, 0, 0,
  ([WinU32.U32n]::SWP_NOZORDER -bor [WinU32.U32n]::SWP_NOACTIVATE -bor [WinU32.U32n]::SWP_NOSIZE)) | Out-Null
Start-Sleep -Milliseconds 150
[WinU32.U32n]::SetWindowPos($h, [IntPtr]::Zero, $r.L, $r.T, 0, 0,
  ([WinU32.U32n]::SWP_NOZORDER -bor [WinU32.U32n]::SWP_NOACTIVATE -bor [WinU32.U32n]::SWP_NOSIZE)) | Out-Null
Start-Sleep -Milliseconds 150
[WinU32.U32n]::RedrawWindow($h, [IntPtr]::Zero, [IntPtr]::Zero,
  ([WinU32.U32n]::RDW_INVALIDATE -bor [WinU32.U32n]::RDW_UPDATENOW -bor [WinU32.U32n]::RDW_ALLCHILDREN -bor [WinU32.U32n]::RDW_FRAME)) | Out-Null
Write-Output "NUDGED rect=$($r.L),$($r.T)"