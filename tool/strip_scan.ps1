param()
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_strip6x.png'
Write-Output ("size: " + $bmp.Width + "x" + $bmp.Height)
# Columns of interest (screen x -> image x = (sx-900)*6):
#   952-956 -> 312-336 ; 972-976 -> 432-456 ; 980+ -> 480+
# Rows of interest (screen y -> image y = (sy-690)*6): 731-791 -> 246-606
for ($sx = 940; $sx -le 1000; $sx += 4) {
  $ix = ($sx - 900) * 6
  $line = "x=$sx"
  foreach ($sy in 720, 731, 750, 770, 790, 800, 805) {
    $iy = ($sy - 690) * 6
    if ($iy -ge 0 -and $iy -lt $bmp.Height -and $ix -ge 0 -and $ix -lt $bmp.Width) {
      $c = $bmp.GetPixel($ix, $iy)
      $line += ("  y$sy=(" + $c.R + "," + $c.G + "," + $c.B + ")")
    }
  }
  Write-Output $line
}
$bmp.Dispose()