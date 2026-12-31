param()
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png'
# Crop top strip y0-80, 2x
$w = 880; $h = 80
$c = New-Object System.Drawing.Bitmap ($w * 2), ($h * 2)
$g = [System.Drawing.Graphics]::FromImage($c)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.DrawImage($bmp, (New-Object System.Drawing.Rectangle(0, 0, $w * 2, $h * 2)), (New-Object System.Drawing.Rectangle(0, 0, $w, $h)), [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose()
$c.Save('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_top2x.png')
$c.Dispose()
# Sample top rows
foreach ($y in 2, 8, 16, 24, 32, 40, 48, 56) {
  $line = "y=$y"
  foreach ($x in 4, 100, 300, 500, 700, 820, 850, 866, 874, 878) {
    $p = $bmp.GetPixel($x, $y)
    $line += ("  x$x=(" + $p.R + "," + $p.G + "," + $p.B + ")")
  }
  Write-Output $line
}
$bmp.Dispose()
Write-Output "saved _top2x.png"