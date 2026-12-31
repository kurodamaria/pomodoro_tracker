$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
'@ -Name U32 -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
[WinU32.U32]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
Start-Sleep -Milliseconds 600
[System.Windows.Forms.SendKeys]::SendWait(' ')
Start-Sleep -Milliseconds 800
Write-Output "SPACE_SENT pid=$($p.Id)"
