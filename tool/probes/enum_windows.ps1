$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
[DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@ -Name U32e -Namespace WinU32
$target = (Get-Process pomodoro_tracker -ErrorAction Stop).Id
$script:out = @()
$cb = [WinU32.U32e+EnumWindowsProc]{
  param($h, $l)
  $pid2 = 0
  [WinU32.U32e]::GetWindowThreadProcessId($h, [ref]$pid2) | Out-Null
  if ($pid2 -eq $target) {
    $sb = New-Object System.Text.StringBuilder 256
    [WinU32.U32e]::GetWindowText($h, $sb, 256) | Out-Null
    $cn = New-Object System.Text.StringBuilder 256
    [WinU32.U32e]::GetClassName($h, $cn, 256) | Out-Null
    $r = New-Object WinU32.U32e+RECT
    [WinU32.U32e]::GetWindowRect($h, [ref]$r) | Out-Null
    $script:out += "hwnd=$h vis=$([WinU32.U32e]::IsWindowVisible($h)) cls=$($cn.ToString()) title='$($sb.ToString())' rect=$($r.L),$($r.T),$($r.R),$($r.B)"
  }
  return $true
}
[WinU32.U32e]::EnumWindows($cb, [IntPtr]::Zero) | Out-Null
$script:out | ForEach-Object { Write-Output $_ }