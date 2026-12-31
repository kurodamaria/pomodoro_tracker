param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
Write-Output "=== horizontal hairline lines (pill borders) x=140..430, y=60..300 ==="
foreach ($y in 60..300) {
  $cnt = 0
  for ($x = 140; $x -le 430; $x++) {
    $c = $bmp.GetPixel($x, $y)
    # hairline-ish: gray, lum 30-70, low saturation
    $lum = ($c.R + $c.G + $c.B) / 3
    $sat = [Math]::Max($c.R, [Math]::Max($c.G, $c.B)) - [Math]::Min($c.R, [Math]::Min($c.G, $c.B))
    if ($lum -ge 28 -and $lum -le 75 -and $sat -le 14) { $cnt++ }
  }
  if ($cnt -gt 200) { Write-Output ("y={0} hairlineCount={1}" -f $y, $cnt) }
}
Write-Output "=== ring track: pixels matching track color on circle, find circle extent ==="
# scan for the ring's leftmost/rightmost/topmost/bottommost track pixels (dark-gray circle on surface)
$minx = 9999; $maxx = 0; $miny = 9999; $maxy = 0
for ($y = 150; $y -le 500; $y++) {
  for ($x = 100; $x -le 500; $x++) {
    $c = $bmp.GetPixel($x, $y)
    $lum = ($c.R + $c.G + $c.B) / 3
    if ($lum -ge 36 -and $lum -le 62) {
      if ($x -lt $minx) { $minx = $x }
      if ($x -gt $maxx) { $maxx = $x }
      if ($y -lt $miny) { $miny = $y }
      if ($y -gt $maxy) { $maxy = $y }
    }
  }
}
Write-Output ("track-ish bbox: x {0}-{1} y {2}-{3}" -f $minx, $maxx, $miny, $maxy)
$bmp.Dispose()