# Instalează automat addon-urile LevelGuide și EnemyCDs în jocul Warmane (WoW 3.3.5).
$ErrorActionPreference = "Stop"
$url = "https://codeload.github.com/eddyqqqq/github-slideshow/zip/refs/heads/claude/keen-ramanujan-fi7her"
$addons = @("LevelGuide", "EnemyCDs")

Write-Host ""
Write-Host "Caut jocul Warmane (Wow.exe versiunea 3.3.5)... poate dura un minut." -ForegroundColor Cyan
$found = New-Object System.Collections.ArrayList
foreach ($drive in Get-PSDrive -PSProvider FileSystem) {
  if (-not $drive.Root -or -not (Test-Path $drive.Root)) { continue }
  Get-ChildItem -Path $drive.Root -Filter "Wow.exe" -Recurse -Depth 4 -Force -ErrorAction SilentlyContinue | ForEach-Object {
    $vi = $_.VersionInfo
    if ($vi.FileMajorPart -eq 3 -and $vi.FileMinorPart -eq 3) { [void]$found.Add($_.DirectoryName) }
  }
}

if ($found.Count -eq 0) {
  Write-Host "Nu l-am găsit automat." -ForegroundColor Yellow
  $p = Read-Host "Lipește aici calea folderului jocului (folderul în care e Wow.exe) și apasă Enter"
  $p = $p.Trim('"', ' ')
  if (-not (Test-Path (Join-Path $p "Wow.exe"))) { Write-Host "Nu există Wow.exe în $p" -ForegroundColor Red; return }
  [void]$found.Add($p)
}

$wow = $found[0]
if ($found.Count -gt 1) {
  Write-Host "Am găsit mai multe jocuri:" -ForegroundColor Cyan
  for ($i = 0; $i -lt $found.Count; $i++) { Write-Host ("  " + ($i + 1) + ") " + $found[$i]) }
  $n = Read-Host "Scrie numărul celui de Warmane și apasă Enter"
  $wow = $found[[int]$n - 1]
}
Write-Host ("Jocul: " + $wow) -ForegroundColor Green

$tmp = Join-Path $env:TEMP ("wow-addons-" + (Get-Random))
New-Item $tmp -ItemType Directory | Out-Null
$zip = Join-Path $tmp "addons.zip"
Write-Host "Descarc addon-urile..." -ForegroundColor Cyan
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest $url -OutFile $zip -UseBasicParsing
Expand-Archive $zip (Join-Path $tmp "x") -Force
$src = (Get-ChildItem (Join-Path $tmp "x") -Directory | Select-Object -First 1).FullName

$dest = Join-Path $wow "Interface\AddOns"
New-Item $dest -ItemType Directory -Force | Out-Null
foreach ($a in $addons) {
  $target = Join-Path $dest $a
  if (Test-Path $target) { Remove-Item $target -Recurse -Force }
  Copy-Item (Join-Path $src $a) $dest -Recurse -Force
  Write-Host ("  instalat: " + $a) -ForegroundColor Green
}
Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "GATA! Repornește jocul (închide-l complet dacă era deschis)." -ForegroundColor Green
Write-Host "În joc: /lg pentru ghidul de leveling, /ecd test pentru cooldown-uri și stun-uri." -ForegroundColor Green
