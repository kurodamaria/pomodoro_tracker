$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr h, EnumChildProc cb, IntPtr lParam);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
public delegate bool EnumChildProc(IntPtr hWnd, IntPtr lParam);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@ -Name U32c -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
$top = $p.MainWindowHandle
$script:out = @()
$cb = [WinU32.U32c+EnumChildProc]{
  param($h, $l)
  $cn = New-Object System.Text.StringBuilder 256
  [WinU32.U32c]::GetClassName($h, $cn, 256) | Out-Null
  $r = New-Object WinU32.U32c+RECT
  [WinU32.U32c]::GetWindowRect($h, [ref]$r) | Out-Null
  $script:out += "hwnd=$h vis=$([WinU32.U32c]::IsWindowVisible($h)) cls=$($cn.ToString()) rect=$($r.L),$($r.T),$($r.R),$($r.B)"
  return $true
}
[WinU32.U32c]::EnumChildWindows($top, $cb, [IntPtr]::Zero) | Out-Null
$script:out | ForEach-Object { Write-Output $_ }
