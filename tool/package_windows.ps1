#Requires -Version 5.1
<#
.SYNOPSIS
  Repeatable zero-dependency Windows release packaging for Pomodoro Tracker.

.DESCRIPTION
  Parses the version from pubspec.yaml, runs analyze + tests + a release
  Windows build, verifies the release bundle, stages a portable directory,
  zips it with a SHA-256 checksum file, and (when Inno Setup is available)
  compiles tool/installer.iss into dist/. Pure PowerShell: no extra tools.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File tool/package_windows.ps1
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $repoRoot

# --- 1. Version -------------------------------------------------------------
$pubspec = Get-Content (Join-Path $repoRoot 'pubspec.yaml') -Raw
if ($pubspec -match '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)') {
  $version = $Matches[1]
  Write-Host "VERSION=$version"
} else {
  throw 'Could not parse version from pubspec.yaml'
}

# --- 2. Verify --------------------------------------------------------------
Write-Host '== flutter analyze =='
& flutter analyze
if ($LASTEXITCODE -ne 0) { throw "flutter analyze failed ($LASTEXITCODE)" }

Write-Host '== flutter test =='
& flutter test
if ($LASTEXITCODE -ne 0) { throw "flutter test failed ($LASTEXITCODE)" }

Write-Host '== flutter build windows --release =='
& flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($LASTEXITCODE)" }

$releaseDir = Join-Path $repoRoot 'build\windows\x64\runner\Release'
$exePath = Join-Path $releaseDir 'pomodoro_tracker.exe'
$dataDir = Join-Path $releaseDir 'data'
if (-not (Test-Path $exePath)) { throw "Missing release exe: $exePath" }
if (-not (Test-Path $dataDir)) { throw "Missing release data dir: $dataDir" }

# --- 3. Stage portable bundle ----------------------------------------------
$distDir = Join-Path $repoRoot 'dist'
if (-not (Test-Path $distDir)) { New-Item -ItemType Directory -Path $distDir | Out-Null }

$stageName = "PomodoroTracker-v$version-windows-x64"
$stageDir = Join-Path $distDir $stageName
if (Test-Path $stageDir) { Remove-Item $stageDir -Recurse -Force }
New-Item -ItemType Directory -Path $stageDir | Out-Null
Copy-Item (Join-Path $releaseDir '*') $stageDir -Recurse -Force

$readmeTxt = @'
Pomodoro Tracker vVERSIONPORT - Windows portable build
------------------------------------------------------

LOCAL-FIRST: no account, no cloud, no telemetry. All tasks, stats, settings
and backups live in files on this machine only. Settings > Application >
DATA & BACKUP exports the full state as schema-v1 JSON (clipboard) and
restores it from a pasted backup.

KEYBOARD SHORTCUTS (ignored while typing in a text field)
  Space   Start / pause / resume the timer
  S       Stop the current pomodoro
  M       Toggle Mini Mode (compact always-on-top card)

MINI MODE
  300x180 always-on-top countdown card. Window resizing and maximize are
  locked while it is active; exiting Mini Mode restores the previous window
  size.

TRAY
  Closing the window hides it to the system tray. Use the tray icon menu to
  show the window or quit. The timer keeps running while hidden.

RUN
  Double-click pomodoro_tracker.exe (or launch from a terminal). The whole
  runtime bundle ships in this directory; nothing else is required.
'@
$readmeTxt = $readmeTxt.Replace('VERSIONPORT', "v$version")
Set-Content -Path (Join-Path $stageDir 'README.txt') -Value $readmeTxt -Encoding UTF8

# --- 4. Zip + checksum -------------------------------------------------------
$zipPath = Join-Path $distDir "$stageName.zip"
if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path (Join-Path $stageDir '*') -DestinationPath $zipPath -Force

$hashStream = [System.IO.File]::OpenRead($zipPath)
$hash = ([System.Security.Cryptography.SHA256]::Create().ComputeHash($hashStream) |
  ForEach-Object { $_.ToString('x2') }) -join ''
$hashStream.Dispose()
$shaPath = "$zipPath.sha256"
Set-Content -Path $shaPath -Value "$hash  $stageName.zip" -Encoding ASCII

$zipSize = (Get-Item $zipPath).Length
Write-Host "ZIP=$zipPath SIZE=$zipSize"
Write-Host "SHA256=$hash"

# --- 5. Optional Inno Setup installer ---------------------------------------
$iscc = Get-Command 'ISCC.exe' -ErrorAction SilentlyContinue
if (-not $iscc) {
  foreach ($candidate in @(
      (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
      (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe'),
      (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe')
    )) {
    if (Test-Path $candidate) { $iscc = $candidate; break }
  }
}
if ($iscc) {
  Write-Host "== ISCC found: $iscc =="
  & $iscc "/DMyAppVersion=$version" (Join-Path $repoRoot 'tool\installer.iss')
  if ($LASTEXITCODE -ne 0) { throw "ISCC failed ($LASTEXITCODE)" }
} else {
  Write-Host 'INFO: Inno Setup (ISCC.exe) not found; skipping installer build.'
  Write-Host '      Install Inno Setup 6 and re-run to produce the setup exe.'
}

Write-Host 'PACKAGE OK'
exit 0