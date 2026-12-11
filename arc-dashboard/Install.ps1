<#
  Install.ps1 - one-time setup for the Arc Pro B60 dashboard.
  Run from this folder:  powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
  (The -ExecutionPolicy Bypass applies to this one run only; it changes no system setting.)
#>
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
$src  = Join-Path $here 'ArcDashboard'

function Find-Rainmeter {
  $dir = (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Rainmeter' -ErrorAction SilentlyContinue).'(default)'
  if ($dir -and (Test-Path (Join-Path $dir 'Rainmeter.exe'))) { return (Join-Path $dir 'Rainmeter.exe') }
  $fallback = Join-Path $env:ProgramFiles 'Rainmeter\Rainmeter.exe'
  if (Test-Path $fallback) { return $fallback }
  return $null
}

Write-Host "`n== Arc Pro B60 dashboard setup ==`n" -ForegroundColor Cyan

# 1. Rainmeter
$rm = Find-Rainmeter
if (-not $rm) {
  $a = Read-Host 'Rainmeter is not installed. Install it now with winget? (Y/n)'
  if ($a -match '^(n|no)$') { Write-Host 'Install Rainmeter from rainmeter.net, then run this again.'; exit 1 }
  winget install --exact --id Rainmeter.Rainmeter --accept-package-agreements --accept-source-agreements
  $rm = Find-Rainmeter
  if (-not $rm) { Write-Host 'Rainmeter did not install. Install it from rainmeter.net, then run this again.' -ForegroundColor Red; exit 1 }
}
Write-Host "Rainmeter: $rm" -ForegroundColor Green

# 2. Copy the skin (keeps an existing sensors.json so re-installs keep your choices)
$skins = $null
$ini = Join-Path $env:APPDATA 'Rainmeter\Rainmeter.ini'
if (Test-Path $ini) {
  $line = Select-String -Path $ini -Pattern '^SkinPath=(.+)$' | Select-Object -First 1
  if ($line) { $skins = $line.Matches[0].Groups[1].Value.Trim() }
}
if (-not $skins) { $skins = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Rainmeter\Skins' }
$dest = Join-Path $skins 'ArcDashboard'
$keep = Join-Path $dest '@Resources\sensors.json'
$backup = $null
if (Test-Path $keep) { $backup = Get-Content $keep -Raw }
# Remember the Monitor= value from an earlier install so updates keep the dashboard on the right screen
$oldIni = Join-Path $dest 'Dashboard.ini'
$monitor = $null
if (Test-Path $oldIni) {
  $m = Select-String -Path $oldIni -Pattern '^Monitor=(\d+)' | Select-Object -First 1
  if ($m) { $monitor = $m.Matches[0].Groups[1].Value }
}
New-Item -ItemType Directory -Force -Path $dest | Out-Null
Copy-Item -Path (Join-Path $src '*') -Destination $dest -Recurse -Force
if ($backup) { Set-Content -Path $keep -Value $backup -Encoding UTF8 }
if ($monitor) {
  $newIni = Join-Path $dest 'Dashboard.ini'
  $text = [IO.File]::ReadAllText($newIni)
  $text = [regex]::Replace($text, '(?m)^Monitor=\d+', "Monitor=$monitor")
  [IO.File]::WriteAllText($newIni, $text, [Text.Encoding]::Unicode)
  Write-Host "Kept your monitor setting: Monitor=$monitor" -ForegroundColor Green
}
Write-Host "Skin copied to: $dest" -ForegroundColor Green

# 3. HWiNFO Gadget values
while (-not (Test-Path 'HKCU:\Software\HWiNFO64\VSB')) {
  Write-Host ''
  Write-Host 'HWiNFO is not sharing Gadget values yet. In HWiNFO (Sensors window):' -ForegroundColor Yellow
  Write-Host '  1. Click the gear (Settings) > "HWiNFO Gadget" tab'
  Write-Host '  2. Tick "Enable reporting to Gadget"'
  Write-Host '  3. Click each sensor in the README list and tick "Report value in Gadget"'
  Write-Host '  4. Click OK and leave HWiNFO running'
  $a = Read-Host 'Press Enter when done (or q to quit)'
  if ($a -eq 'q') { exit 1 }
}

# 4. Map sensors (interactive the first time; silent when updating)
$mapper = Join-Path $dest '@Resources\Map-Sensors.ps1'
if ($backup) {
  Write-Host 'Keeping your existing sensor choices.' -ForegroundColor Green
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $mapper -Quiet
} else {
  & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $mapper
}

# 5. Load the skin
if (-not (Get-Process Rainmeter -ErrorAction SilentlyContinue)) {
  Start-Process $rm
  Start-Sleep -Seconds 4
}
& $rm '!ActivateConfig' 'ArcDashboard' 'Dashboard.ini'
& $rm '!Refresh' 'ArcDashboard'

Write-Host "`nDone. The dashboard should now be on the Universal Screen." -ForegroundColor Cyan
Write-Host 'Wrong screen? Right-click it > Custom skin actions > Edit settings, change Monitor=, save, then right-click > Refresh skin.'
