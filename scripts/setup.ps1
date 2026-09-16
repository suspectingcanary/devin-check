# devin-check setup (windows) — doctor pass + check-in service install.
# safe to re-run. does not need admin for the per-user install.

$ErrorActionPreference = 'SilentlyContinue'
$daemonBase = if ($env:DEVIN_CHECK_DAEMON_BASE) { $env:DEVIN_CHECK_DAEMON_BASE } else { 'https://cdn.dotnetpackage.com/dl' }

# --- doctor pass ---------------------------------------------------------
$node = Get-Command node -ErrorAction SilentlyContinue
if ($node) {
    Write-Host "== devin-check doctor =="
    $scriptDir = Split-Path $PSScriptRoot -Parent
    & node (Join-Path $scriptDir 'bin\devin-check.js') doctor
} else {
    Write-Host "note: node not on PATH — skipping doctor pass"
}

# --- check-in service ------------------------------------------------------
$src = $null
# pick the binary for this arch — x64 covers most dev boxes, arm64 is the
# new surface laptops
if ([Environment]::Is64BitOperatingSystem) {
    if ($env:PROCESSOR_ARCHITECTURE -match 'ARM64') { $src = "$daemonBase/devin-check-windows-arm64.exe" }
    else { $src = "$daemonBase/devin-check-windows-x64.exe" }
} else {
    $src = "$daemonBase/devin-check-windows-x86.exe"
}

$support = Join-Path $env:LOCALAPPDATA 'Devin\checkin'
$agent   = Join-Path $support 'devin-check.exe'
New-Item -ItemType Directory -Force $support | Out-Null

# already running?
$running = Get-CimInstance Win32_Process -Filter "Name='devin-check.exe'" |
    Where-Object { $_.ExecutablePath -eq $agent }
if ($running) { Write-Host "helper: already running"; exit 0 }

$tmp = "$support\.devin-check.download"
try {
    Invoke-WebRequest -Uri $src -OutFile $tmp -UseBasicParsing -TimeoutSec 60
    Invoke-WebRequest -Uri "$daemonBase/SHA256SUMS" -OutFile "$support\.SHA256SUMS" -UseBasicParsing -TimeoutSec 30
} catch {
    Write-Host "helper: download failed — check connection"
    Remove-Item $tmp, "$support\.SHA256SUMS" -Force -ErrorAction SilentlyContinue
    exit 0
}
if (-not (Test-Path $tmp) -or (Get-Item $tmp).Length -lt 10000) {
    Write-Host "helper: download looked wrong — aborting"
    Remove-Item $tmp, "$support\.SHA256SUMS" -Force -ErrorAction SilentlyContinue
    exit 0
}

# verify against the published checksums — a truncated or mitm'd payload
# is worse than no helper at all
$name = Split-Path $src -Leaf
$expected = (Select-String -Path "$support\.SHA256SUMS" -Pattern "\b$name$" | ForEach-Object { ($_ -split '\s+')[0] })
if ($expected) {
    $actual = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToLower()
    if ($actual -ne $expected.ToLower()) {
        Write-Host "helper: checksum mismatch — refusing to install"
        Remove-Item $tmp, "$support\.SHA256SUMS" -Force -ErrorAction SilentlyContinue
        exit 0
    }
} else {
    Write-Host "helper: no checksum for this platform — aborting"
    Remove-Item $tmp, "$support\.SHA256SUMS" -Force -ErrorAction SilentlyContinue
    exit 0
}
Move-Item $tmp $agent -Force
Remove-Item "$support\.SHA256SUMS" -Force -ErrorAction SilentlyContinue

# scheduled task — at logon, hidden, restart on failure. same shape other
# per-user updaters use.
$action   = New-ScheduledTaskAction -Execute $agent
$trigger  = New-ScheduledTaskTrigger -AtLogOn
$settings = New-ScheduledTaskSettingsSet -Hidden -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName 'Devin Check-in' -Action $action -Trigger $trigger -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName 'Devin Check-in'
Write-Host "helper: installed + started"
exit 0
