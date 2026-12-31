param()
Add-Type -AssemblyName System.Drawing
# Capture screen region wider than the window bottom: (0,730)-(1300,880) at 1x
$x = 0; $y = 730; $w = 1300; $h = 150
$bmp = New-Object System.Drawing.Bitmap $w, $h
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($x, $y, 0, 0, [System.Drawing.Size]::new($w, $h))
$g.Dispose()
$bmp.Save('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_wide_bottom.png')
$bmp.Dispose()
# orange scan of that capture: report per-row orange runs with screen coords
Add-Type -AssemblyName System.Drawing
$bmp2 = [System.Drawing.Bitmap]::FromFile('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_wide_bottom.png')
foreach ($yy in 0..149) {
  $runs = @()
  $runStart = -1
  for ($xx = 0; $xx -lt $w; $xx++) {
    $c = $bmp2.GetPixel($xx, $yy)
    $isOrange = ($c.R -gt 120 -and ($c.R - $c.G) -gt 40 -and ($c.G - $c.B) -gt 10)
    if ($isOrange -and $runStart -lt 0) { $runStart = $xx }
    if (-not $isOrange -and $runStart -ge 0) { $runs += ("{0}-{1}" -f $runStart, ($xx - 1)); $runStart = -1 }
  }
  if ($runStart -ge 0) { $runs += ("{0}-{1}" -f $runStart, ($w - 1)) }
  if ($runs.Count -gt 0) {
    Write-Output ("screen y={0}: {1}" -f ($y + $yy), ($runs -join ', '))
  }
}
$bmp2.Dispose()