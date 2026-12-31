param([int]$X = 200, [int]$Y = 240, [string]$Button = 'right')
$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr h, EnumChildProc cb, IntPtr lParam);
[DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, System.Text.StringBuilder s, int n);
public delegate bool EnumChildProc(IntPtr hWnd, IntPtr lParam);
[DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint msg, IntPtr w, IntPtr l);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@ -Name U32s -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
$top = $p.MainWindowHandle
$tr = New-Object WinU32.U32s+RECT
[WinU32.U32s]::GetWindowRect($top, [ref]$tr) | Out-Null
$script:child = [IntPtr]::Zero
$cb = [WinU32.U32s+EnumChildProc]{
  param($h, $l)
  $cn = New-Object System.Text.StringBuilder 256
  [WinU32.U32s]::GetClassName($h, $cn, 256) | Out-Null
  if ($cn.ToString() -eq 'FLUTTERVIEW') { $script:child = $h }
  return $true
}
[WinU32.U32s]::EnumChildWindows($top, $cb, [IntPtr]::Zero) | Out-Null
$child = $script:child
if ($child -eq [IntPtr]::Zero) { throw "no FLUTTERVIEW child" }
$cr = New-Object WinU32.U32s+RECT
[WinU32.U32s]::GetWindowRect($child, [ref]$cr) | Out-Null
$cx = $X - $cr.L
$cy = $Y - $cr.T
$lparam = [IntPtr](($cy -shl 16) -bor ($cx -band 0xFFFF))
if ($Button -eq 'right') {
  [WinU32.U32s]::PostMessage($child, 0x0204, [IntPtr]0, $lparam) | Out-Null  # WM_RBUTTONDOWN
  Start-Sleep -Milliseconds 80
  [WinU32.U32s]::PostMessage($child, 0x0205, [IntPtr]0, $lparam) | Out-Null  # WM_RBUTTONUP
} else {
  [WinU32.U32s]::PostMessage($child, 0x0201, [IntPtr]1, $lparam) | Out-Null  # WM_LBUTTONDOWN
  Start-Sleep -Milliseconds 80
  [WinU32.U32s]::PostMessage($child, 0x0202, [IntPtr]0, $lparam) | Out-Null  # WM_LBUTTONUP
}
Write-Output "SENT $Button to child=$child client=($cx,$cy)"
