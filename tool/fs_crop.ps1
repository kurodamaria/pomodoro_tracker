param()
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_fullscreen.png')
function Crop([int]$x, [int]$y, [int]$w, [int]$h, [string]$out, [int]$scale) {
  $crop = New-Object System.Drawing.Bitmap ($w * $scale), ($h * $scale)
  $g = [System.Drawing.Graphics]::FromImage($crop)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $dest = [System.Drawing.Rectangle]::new(0, 0, $w * $scale, $h * $scale)
  $src = [System.Drawing.Rectangle]::new($x, $y, $w, $h)
  $g.DrawImage($bmp, $dest, $src, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $crop.Save("C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\$out")
  $crop.Dispose()
  Write-Output "saved $out"
}
# fullscreen offset: virtual X=-1920, so screen x + 1920 = fs x. Window at screen (100,80)-(980,800) -> fs (2020,80)-(2900,800).
# Bottom strip + below-window area: fs x 1950-3000, y 700-900
Crop 1950 700 1050 200 '_fs_bottom.png' 1
# Orange strip zone at 2x: fs (2080,730)-(2920,820)
Crop 2080 730 840 90 '_fs_strip2x.png' 2
$bmp.Dispose()