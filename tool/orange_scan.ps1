param([string]$Dir = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots')
Add-Type -AssemblyName System.Drawing
foreach ($f in @('p2_check_now.png', 'p2_dark_880.png', 'p1_dark_880_running.png', 'p1_dark_880_idle.png')) {
  $path = Join-Path $Dir $f
  if (-not (Test-Path $path)) { Write-Output "$f : MISSING"; continue }
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  $cnt = 0; $minx = 99999; $maxx = 0; $miny = 99999; $maxy = 0
  for ($y = [Math]::Max(0, $bmp.Height - 60); $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $c = $bmp.GetPixel($x, $y)
      if ($c.R -gt 140 -and $c.G -gt 50 -and $c.G -lt 150 -and $c.B -lt 90 -and ($c.R - $c.G) -gt 60) {
        $cnt++
        if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
        if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
      }
    }
  }
  if ($cnt -gt 0) {
    Write-Output ("{0} ({1}x{2}): orange px={3} bbox x{4}-{5} y{6}-{7}" -f $f, $bmp.Width, $bmp.Height, $cnt, $minx, $maxx, $miny, $maxy)
  } else {
    Write-Output ("{0} ({1}x{2}): no orange" -f $f, $bmp.Width, $bmp.Height)
  }
  $bmp.Dispose()
}