param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
Write-Output "=== bright text rows (lum>170) y=60..719, x=0..879: row -> count + x-extent ==="
foreach ($y in 60..719) {
  $cnt = 0; $minx = 9999; $maxx = 0
  for ($x = 0; $x -le 879; $x++) {
    $c = $bmp.GetPixel($x, $y)
    if (($c.R + $c.G + $c.B) / 3 -gt 170) { $cnt++; if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x } }
  }
  if ($cnt -gt 8) { Write-Output ("y={0} n={1} x {2}-{3}" -f $y, $cnt, $minx, $maxx) }
}
$bmp.Dispose()