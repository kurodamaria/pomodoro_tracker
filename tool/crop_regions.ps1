param(
  [string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png'
)
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
function Crop2x([int]$x, [int]$y, [int]$w, [int]$h, [string]$out) {
  $dw = $w * 4; $dh = $h * 4
  $crop = New-Object System.Drawing.Bitmap $dw, $dh
  $g = [System.Drawing.Graphics]::FromImage($crop)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $dest = [System.Drawing.Rectangle]::new(0, 0, $dw, $dh)
  $src = [System.Drawing.Rectangle]::new($x, $y, $w, $h)
  $g.DrawImage($bmp, $dest, $src, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $crop.Save("C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\$out")
  $crop.Dispose()
  Write-Output "saved $out ($($dw)x$($dh))"
}
Crop2x 540 170 340 40 '_rail_head.png'
Crop2x 540 660 340 45 '_rail_foot.png'
Crop2x 640 695 240 25 '_corner.png'
Crop2x 30 40 700 45 '_topbar.png'
$bmp.Dispose()