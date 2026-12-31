param([string]$Path)
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
Write-Output "=== red row profile y=60..300, x=100..500 ==="
foreach ($y in 60..300) {
  $cnt = 0; $minx = 9999; $maxx = 0
  for ($x = 100; $x -le 500; $x++) {
    $c = $bmp.GetPixel($x, $y)
    if ($c.R -gt 140 -and ($c.R - $c.G) -gt 50 -and ($c.R - $c.B) -gt 50) { $cnt++; if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x } }
  }
  if ($cnt -gt 3) { Write-Output ("y={0} red={1} x {2}-{3}" -f $y, $cnt, $minx, $maxx) }
}
Write-Output "=== right-edge red strip sample ==="
foreach ($y in @(100, 150, 200, 250)) {
  $out = @()
  for ($x = 860; $x -le 879; $x++) { $c = $bmp.GetPixel($x, $y); $out += ('{0}:({1},{2},{3})' -f $x, $c.R, $c.G, $c.B) }
  Write-Output ("y={0} {1}" -f $y, ($out -join ' '))
}
$bmp.Dispose()