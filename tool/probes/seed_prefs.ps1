param([string]$Theme = 'dark')
$ErrorActionPreference = 'Stop'
$f = 'C:\Users\kuro\AppData\Roaming\com.example\pomodoro_tracker\shared_preferences.json'
$j = Get-Content $f -Raw | ConvertFrom-Json
if ($null -eq $j.PSObject.Properties['flutter.pomodoro_onboarding_seen_v1']) {
  $j | Add-Member -NotePropertyName 'flutter.pomodoro_onboarding_seen_v1' -NotePropertyValue $true
} else {
  $j.'flutter.pomodoro_onboarding_seen_v1' = $true
}
$s = $j.'flutter.pomodoro_settings_v1' | ConvertFrom-Json
$s.themePreference = $Theme
$j.'flutter.pomodoro_settings_v1' = ($s | ConvertTo-Json -Depth 5 -Compress)
$j | ConvertTo-Json -Depth 5 -Compress | Set-Content $f -Encoding UTF8
Write-Output ("SEEDED theme=$Theme")
