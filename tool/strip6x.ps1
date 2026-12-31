param()
Add-Type -AssemblyName System.Drawing
# Fresh 4x capture of screen (900,690)-(1010,810) — covers right-edge strip zone + below-window
$x = 900; $y = 690; $w = 110; $h = 120
$srcBmp = New-Object System.Drawing.Bitmap $w, $h
$gSrc = [System.Drawing.Graphics]::FromImage($srcBmp)
$gSrc.CopyFromScreen($x, $y, 0, 0, [System.Drawing.Size]::new($w, $h))
$gSrc.Dispose()
$bmp = New-Object System.Drawing.Bitmap ($w * 6), ($h * 6)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$dest = [System.Drawing.Rectangle]::new(0, 0, $w * 6, $h * 6)
$src = [System.Drawing.Rectangle]::new(0, 0, $w, $h)
$g.DrawImage($srcBmp, $dest, $src, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $srcBmp.Dispose()
$bmp.Save('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\_strip6x.png')
$bmp.Dispose()
Write-Output "saved _strip6x.png (screen 900,690 - 1010,810 @6x)"