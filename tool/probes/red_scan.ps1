param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
Write-Output "=== red pixels (R>140, R-G>50, R-B>50) whole window ==="
$minx = 9999; $maxx = 0; $miny = 9999; $maxy = 0; $cnt = 0
for ($y = 60; $y -le 719; $y++) {
  for ($x = 0; $x -le 879; $x++) {
    $c = $bmp.GetPixel($x, $y)
    if ($c.R -gt 140 -and ($c.R - $c.G) -gt 50 -and ($c.R - $c.B) -gt 50) {
      $cnt++
      if ($x -lt $minx) { $minx = $x }
      if ($x -gt $maxx) { $maxx = $x }
      if ($y -lt $miny) { $miny = $y }
      if ($y -gt $maxy) { $maxy = $y }
    }
  }
}
Write-Output ("red count={0} bbox x {1}-{2} y {3}-{4}" -f $cnt, $minx, $maxx, $miny, $maxy)
Write-Output "=== row profile of red pixels y=180..240 ==="
foreach ($y in 180..240) {
  $cnt = 0; $minx = 9999; $maxx = 0
  for ($x = 0; $x -le 879; $x++) {
    $c = $bmp.GetPixel($x, $y)
    if ($c.R -gt 140 -and ($c.R - $c.G) -gt 50 -and ($c.R - $c.B) -gt 50) { $cnt++; if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x } }
  }
  if ($cnt -gt 0) { Write-Output ("y={0} red={1} x {2}-{3}" -f $y, $cnt, $minx, $maxx) }
}
$bmp.Dispose()