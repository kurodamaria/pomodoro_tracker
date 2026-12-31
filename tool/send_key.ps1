param([string]$Key = 'm')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
'@ -Name U32k -Namespace WinU32
$p = Get-Process pomodoro_tracker -ErrorAction Stop
[WinU32.U32k]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
Start-Sleep -Milliseconds 600
[System.Windows.Forms.SendKeys]::SendWait($Key)
Start-Sleep -Milliseconds 800
Write-Output "KEY_SENT $Key pid=$($p.Id)"
