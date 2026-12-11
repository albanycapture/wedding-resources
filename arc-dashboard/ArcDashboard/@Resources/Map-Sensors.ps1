<#
  Map-Sensors.ps1 - links the dashboard to HWiNFO's Gadget (registry) values.

  HWiNFO writes each value you mark "Report value in Gadget" to
  HKCU\Software\HWiNFO64\VSB as Sensor<n>, Label<n>, Value<n>, ValueRaw<n>.
  The <n> numbers can shift when sensors change, so this script remembers
  each metric by its sensor name + label and re-finds the number.

  Run with no switch : interactive setup (pick sensors, saves sensors.json)
  Run with -Quiet    : silent re-check (used by the skin every 2 minutes)
#>
param([switch]$Quiet)

$ErrorActionPreference = 'Stop'
$res     = Split-Path -Parent $MyInvocation.MyCommand.Path
$mapFile = Join-Path $res 'sensors.json'
$incFile = Join-Path $res 'Indices.inc'
$vsbPath = 'HKCU:\Software\HWiNFO64\VSB'
$config  = 'ArcDashboard'

# Metrics the dashboard needs. Patterns are regular expressions.
$targets = @(
  @{ Key='GpuLoad';  Name='B60 GPU load (%)';            Gpu=$true;  Sensor='Arc|B60|Intel'; Label='GPU (Total )?(Usage|Load|Utili)|GPU Core Load'; Unit='%' },
  @{ Key='GpuPower'; Name='B60 Total Board Power (W)';   Gpu=$true;  Sensor='Arc|B60|Intel'; Label='Total Board Power|TBP';                          Unit='^W$' },
  @{ Key='GpuVram';  Name='B60 VRAM in use (MB/GB)';      Gpu=$true;  Sensor='Arc|B60|Intel'; Label='GPU (D3D )?Memory (Allocated|Used|Dedicated)';   Unit='B$' },
  @{ Key='GpuTemp';  Name='B60 core temperature (C)';    Gpu=$true;  Sensor='Arc|B60|Intel'; Label='GPU (Core )?Temperature';                         Unit='C$' },
  @{ Key='GpuClock'; Name='B60 core clock (MHz)';        Gpu=$true;  Sensor='Arc|B60|Intel'; Label='GPU (Core )?Clock';                               Unit='MHz' },
  @{ Key='CpuPower'; Name='Ryzen CPU package power (W)'; Gpu=$false; Sensor='CPU|Ryzen';     Label='CPU Package Power';                               Unit='^W$' },
  @{ Key='CpuTemp';  Name='Ryzen CPU temperature (C)';   Gpu=$false; Sensor='CPU|Ryzen';     Label='Tctl|Tdie|CPU Die';                               Unit='C$' },
  @{ Key='UpsLoad';  Name='UPS load (W)';                Gpu=$false; Sensor='UPS|Battery|APC|CyberPower|Eaton|Tripp'; Label='Load|Power|Output';      Unit='^W$' }
)

function Get-Unit([string]$v) { return ($v -replace '^[\s\-\d\.,]+', '').Trim() }

function Get-Vsb {
  if (-not (Test-Path $vsbPath)) { return @() }
  $p = Get-ItemProperty -Path $vsbPath
  $rows = @{}
  foreach ($prop in $p.PSObject.Properties) {
    if ($prop.Name -match '^(Sensor|Label|Value|ValueRaw)(\d+)$') {
      $field = $Matches[1]; $i = [int]$Matches[2]
      if (-not $rows.ContainsKey($i)) {
        $rows[$i] = [ordered]@{ Index=$i; Sensor=''; Label=''; Value=''; ValueRaw='' }
      }
      $rows[$i][$field] = [string]$prop.Value
    }
  }
  return @($rows.Keys | Sort-Object | ForEach-Object { [pscustomobject]$rows[$_] })
}

function Find-Rainmeter {
  $dir = (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Rainmeter' -ErrorAction SilentlyContinue).'(default)'
  if ($dir -and (Test-Path (Join-Path $dir 'Rainmeter.exe'))) { return (Join-Path $dir 'Rainmeter.exe') }
  $fallback = Join-Path $env:ProgramFiles 'Rainmeter\Rainmeter.exe'
  if (Test-Path $fallback) { return $fallback }
  return $null
}

function Write-Indices($rows) {
  $map = @{}
  if (Test-Path $mapFile) {
    $json = Get-Content $mapFile -Raw | ConvertFrom-Json
    foreach ($p in $json.PSObject.Properties) { $map[$p.Name] = $p.Value }
  }
  $lines = @('; Written by Map-Sensors.ps1 - do not edit by hand', '[Variables]')
  foreach ($t in $targets) {
    $idx = -1; $div = 1
    $m = $map[$t.Key]
    if ($m) {
      $hit = $rows | Where-Object { $_.Sensor -eq $m.Sensor -and $_.Label -eq $m.Label } | Select-Object -First 1
      if ($hit) {
        $idx = $hit.Index
        if ($t.Key -eq 'GpuVram' -and (Get-Unit $hit.Value) -match '^MB$') { $div = 1024 }
      }
    }
    $lines += "Idx$($t.Key)=$idx"
    if ($t.Key -eq 'GpuVram') { $lines += "VramDivisor=$div" }
  }
  $new = ($lines -join "`r`n") + "`r`n"
  $old = if (Test-Path $incFile) { Get-Content $incFile -Raw } else { '' }
  if ($new -ne $old) {
    [IO.File]::WriteAllText($incFile, $new, [Text.Encoding]::ASCII)
    $rm = Find-Rainmeter
    if ($rm -and (Get-Process Rainmeter -ErrorAction SilentlyContinue)) { & $rm '!Refresh' $config }
    return $true
  }
  return $false
}

$rows = Get-Vsb

if ($Quiet) {
  # HWiNFO not running yet (or Gadget reporting off): leave the last good numbers alone.
  if ($rows.Count -eq 0) { exit 0 }
  [void](Write-Indices $rows)
  exit 0
}

# ---------------- interactive setup ----------------
if ($rows.Count -eq 0) {
  Write-Host ''
  Write-Host 'No HWiNFO Gadget values found in the registry.' -ForegroundColor Yellow
  Write-Host 'In HWiNFO: open Sensors > Settings (gear) > HWiNFO Gadget tab,'
  Write-Host 'tick "Enable reporting to Gadget", then tick "Report value in Gadget"'
  Write-Host 'for each sensor listed in the README. Leave HWiNFO running and run this again.'
  exit 1
}

Write-Host ''
Write-Host "Found $($rows.Count) HWiNFO Gadget values." -ForegroundColor Cyan
$saved = [ordered]@{}

foreach ($t in $targets) {
  $cands = @($rows | Where-Object {
    $u = Get-Unit $_.Value
    ($_.Sensor -match $t.Sensor) -and ($_.Label -match $t.Label) -and
    ((-not $u) -or ($u -match $t.Unit)) -and
    (-not ($t.Gpu -and $_.Sensor -match 'Radeon'))
  })

  if ($cands.Count -eq 1) {
    $pick = $cands[0]
    Write-Host ("  {0,-30} -> {1} / {2}  ({3})" -f $t.Name, $pick.Sensor, $pick.Label, $pick.Value) -ForegroundColor Green
  } else {
    $list = if ($cands.Count -gt 1) { $cands } else { $rows }
    Write-Host ''
    if ($cands.Count -gt 1) { Write-Host "$($t.Name): more than one match - pick one:" -ForegroundColor Yellow }
    else { Write-Host "$($t.Name): no automatic match - pick from everything HWiNFO reports:" -ForegroundColor Yellow }
    for ($i = 0; $i -lt $list.Count; $i++) {
      Write-Host ("   [{0}] {1} / {2}  ({3})" -f ($i + 1), $list[$i].Sensor, $list[$i].Label, $list[$i].Value)
    }
    $hint = if ($cands.Count -gt 1) { 'Enter = 1, s = skip' } else { 'Enter = skip' }
    $ans = Read-Host "   Number ($hint)"
    $pick = $null
    if ($ans -match '^\d+$' -and [int]$ans -ge 1 -and [int]$ans -le $list.Count) { $pick = $list[[int]$ans - 1] }
    elseif ($ans -eq '' -and $cands.Count -gt 1) { $pick = $list[0] }
  }
  if ($pick) { $saved[$t.Key] = @{ Sensor = $pick.Sensor; Label = $pick.Label } }
  else { Write-Host "  $($t.Name) skipped - the dashboard will show --" -ForegroundColor DarkGray }
}

$saved | ConvertTo-Json | Set-Content -Path $mapFile -Encoding UTF8
[void](Write-Indices $rows)
Write-Host ''
Write-Host 'Sensor mapping saved.' -ForegroundColor Cyan
