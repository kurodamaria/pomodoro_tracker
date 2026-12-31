param()
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png'
Write-Output ("p2_check_now size: " + $bmp.Width + "x" + $bmp.Height)
foreach ($x in 840, 848, 852, 856, 860, 868, 872, 876) {
  $line = "x=$x"
  foreach ($y in 680, 690, 700, 710, 715, 719) {
    $c = $bmp.GetPixel($x, $y)
    $line += ("  y$y=(" + $c.R + "," + $c.G + "," + $c.B + ")")
  }
  Write-Output $line
}
$bmp.Dispose()