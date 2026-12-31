param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
Write-Output "=== orange-pixel map, window coords x=60..880 step 4, y=660..720 step 2 (O=orange, o=warm-dim, .=other) ==="
foreach ($y in 660..720) {
  $line = ''
  for ($x = 60; $x -le 880; $x += 4) {
    $c = $bmp.GetPixel($x, $y)
    if ($c.R -gt 140 -and $c.G -gt 50 -and $c.G -lt 150 -and $c.B -lt 90 -and ($c.R - $c.G) -gt 60) { $line += 'O' }
    elseif ($c.R -gt 60 -and ($c.R - $c.B) -gt 15 -and ($c.R - $c.G) -gt 8) { $line += 'o' }
    else { $line += '.' }
  }
  Write-Output ("y={0}: {1}" -f $y, $line)
}
$bmp.Dispose()