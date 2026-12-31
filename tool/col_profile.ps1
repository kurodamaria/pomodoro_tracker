param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
# Vertical profile: for each row y=155..235, count pixels brighter than various thresholds in x=140..430
foreach ($y in 155..235) {
  $cntBright = 0; $cntMid = 0; $cntFaint = 0
  $minx = 9999; $maxx = 0
  for ($x = 140; $x -le 430; $x++) {
    $c = $bmp.GetPixel($x, $y)
    $lum = ($c.R + $c.G + $c.B) / 3
    if ($lum -gt 120) { $cntBright++; if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x } }
    if ($lum -gt 60) { $cntMid++ }
    if ($lum -gt 35) { $cntFaint++ }
  }
  if ($cntBright -gt 0 -or $cntMid -gt 5) {
    Write-Output ("y={0} bright={1} mid={2} faint={3} brightX={4}-{5}" -f $y, $cntBright, $cntMid, $cntFaint, $minx, $maxx)
  }
}
$bmp.Dispose()