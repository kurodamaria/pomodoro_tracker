$ErrorActionPreference = 'Stop'
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(IntPtr p);
[DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
[DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
[DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr h);
[StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
'@ -Name U32d -Namespace WinU32
function Title($h) {
  $sb = New-Object System.Text.StringBuilder 256
  [WinU32.U32d]::GetWindowText($h, $sb, 256) | Out-Null
  $pid2 = 0
  [WinU32.U32d]::GetWindowThreadProcessId($h, [ref]$pid2) | Out-Null
  return "$($sb.ToString()) pid=$pid2"
}
$fg = [WinU32.U32d]::GetForegroundWindow()
Write-Output "FOREGROUND: $(Title $fg)"
$h = [WinU32.U32d]::WindowFromPoint([IntPtr](200 -bor (303 -shl 16)))
# walk up to top-level parent
while ($true) {
  $r = New-Object WinU32.U32d+RECT
  [WinU32.U32d]::GetWindowRect($h, [ref]$r) | Out-Null
  $parent = [WinU32.U32d]::GetParent($h)
  if ($parent -eq [IntPtr]::Zero) { break }
  $h = $parent
}
Write-Output "WINDOWFROMPOINT(200,303): $(Title $h) rect=$($r.L),$($r.T),$($r.R),$($r.B)"