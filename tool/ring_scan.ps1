Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile('C:\Users\kuro\Desktop\projects\pomodoro_tracker\screenshots\p2_dark_880.png')
function IsTrack($c) {
  return [Math]::Abs($c.R - 46) -le 6 -and [Math]::Abs($c.G - 39) -le 6 -and [Math]::Abs($c.B - 41) -le 6
}
# Collect track pixels in a generous window, then fit circle via extremes on
# the left/right halves only (avoids text anti-aliasing noise near center).
$hits = New-Object System.Collections.ArrayList
for ($y = 160; $y -le 560; $y++) {
  for ($x = 160; $x -le 560; $x++) {
    if (IsTrack $bmp.GetPixel($x, $y)) { [void]$hits.Add(@($x, $y)) }
  }
}
Write-Output ("count=" + $hits.Count)
if ($hits.Count -eq 0) { $bmp.Dispose(); exit }
$xs = @($hits | ForEach-Object { $_[0] })
$ys = @($hits | ForEach-Object { $_[1] })
$minx = ($xs | Measure-Object -Minimum).Minimum
$maxx = ($xs | Measure-Object -Maximum).Maximum
$miny = ($ys | Measure-Object -Minimum).Minimum
$maxy = ($ys | Measure-Object -Maximum).Maximum
Write-Output ("bbox x {0}-{1} y {2}-{3}" -f $minx, $maxx, $miny, $maxy)
# For each y row, record leftmost and rightmost track pixel -> circle center
# from symmetry of left/right edges.
$rows = @{}
foreach ($h in $hits) {
  $y = $h[1]; $x = $h[0]
  if (-not $rows.ContainsKey($y)) { $rows[$y] = @($x, $x) }
  else {
    if ($x -lt $rows[$y][0]) { $rows[$y][0] = $x }
    if ($x -gt $rows[$y][1]) { $rows[$y][1] = $x }
  }
}
# Use rows where both edges exist and row span > 200 (the ring diameter region)
$candidates = @()
foreach ($y in $rows.Keys) {
  $l = $rows[$y][0]; $r = $rows[$y][1]
  if (($r - $l) -gt 200) { $candidates += [pscustomobject]@{ Y = $y; L = $l; R = $r } }
}
Write-Output ("rows_with_wide_span=" + $candidates.Count)
if ($candidates.Count -gt 0) {
  $midY = ($candidates | Measure-Object -Property Y -Average).Average
  $midRow = $candidates | Where-Object { [Math]::Abs($_.Y - $midY) -lt 3 } | Select-Object -First 1
  if ($midRow) {
    $cx = ($midRow.L + $midRow.R) / 2.0
    $rad = ($midRow.R - $midRow.L) / 2.0
    Write-Output ("ring center x={0} at y={1}, radius~{2}" -f $cx, $midRow.Y, $rad)
    # Now find vertical extent at cx: scan column cx for track pixels
    $colHits = @()
    for ($y = 100; $y -le 620; $y++) {
      $c = $bmp.GetPixel([int]$cx, $y)
      if (IsTrack $c) { $colHits += $y }
    }
    if ($colHits.Count -gt 0) {
      $top = ($colHits | Measure-Object -Minimum).Minimum
      $bot = ($colHits | Measure-Object -Maximum).Maximum
      Write-Output ("column at cx: track y {0}-{1}, center y={2}, r={3}" -f $top, $bot, (($top + $bot) / 2.0), (($bot - $top) / 2.0))
      # Sample brightness around fitted circle
      $cy2 = ($top + $bot) / 2.0
      $r2 = ($bot - $top) / 2.0
      for ($a = 0; $a -lt 360; $a += 5) {
        $x = [int]($cx + $r2 * [Math]::Cos($a * [Math]::PI / 180))
        $y = [int]($cy2 + $r2 * [Math]::Sin($a * [Math]::PI / 180))
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $bmp.Width -or $y -ge $bmp.Height) { continue }
        $c = $bmp.GetPixel($x, $y)
        $lum = [int](($c.R + $c.G + $c.B) / 3)
        if ($lum -gt 60) { Write-Output ("ang={0} ({1},{2}) #{3:X2}{4:X2}{5:X2} lum={6}" -f $a, $x, $y, $c.R, $c.G, $c.B, $lum) }
      }
    }
  }
}
$bmp.Dispose()
