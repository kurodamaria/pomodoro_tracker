param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
foreach ($y in 200..218) {
  $runs = New-Object System.Collections.ArrayList
  $start = -1; $prev = -9
  for ($x = 130; $x -le 460; $x++) {
    $c = $bmp.GetPixel($x, $y)
    $bright = ($c.R -gt 90 -and $c.G -gt 80 -and $c.B -gt 80)
    if ($bright -and $start -lt 0) { $start = $x }
    if (-not $bright -and $start -ge 0) { [void]$runs.Add("$start-$($x-1)"); $start = -1 }
  }
  if ($start -ge 0) { [void]$runs.Add("$start-460") }
  Write-Output ("y={0}: {1}" -f $y, ($runs -join ' '))
}
$bmp.Dispose()