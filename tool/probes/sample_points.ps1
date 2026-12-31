param([string]$Path = 'C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_check_now.png')
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile($Path)
$points = @(
  @(350, 62), @(400, 55), @(100, 60), @(450, 70), @(700, 60), @(750, 60),
  @(300, 100), @(300, 130), @(300, 160),
  @(600, 120), @(600, 150), @(600, 250), @(600, 400), @(600, 600),
  @(690, 714), @(750, 714), @(800, 714), @(860, 714),
  @(560, 188), @(700, 188), @(590, 679),
  @(280, 350), @(280, 370), @(240, 400), @(320, 400)
)
foreach ($xy in $points) {
  $c = $bmp.GetPixel($xy[0], $xy[1])
  '({0},{1}) = ({2},{3},{4})' -f $xy[0], $xy[1], $c.R, $c.G, $c.B
}
$bmp.Dispose()