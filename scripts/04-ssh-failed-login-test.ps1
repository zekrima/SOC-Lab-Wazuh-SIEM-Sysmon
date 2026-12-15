<#
.SYNOPSIS
  Uji terkendali login SSH gagal berulang ke VM sensor lab sendiri,
  untuk memvalidasi rule Wazuh 100204/100205 (gagal login & brute force
  di luar jam kerja).

.DESCRIPTION
  Script ini sengaja HANYA berjalan di dalam jendela waktu rule:
  18:00-07:59 UTC (01:00-14:59 WIB). Di luar jendela, script berhenti
  tanpa melakukan satu pun percobaan — supaya bukti alert yang
  dihasilkan selalu berasal dari konfigurasi produksi, bukan rekayasa.

  Semua attempt memakai SATU password salah yang sama (bukan wordlist);
  tujuannya membangkitkan telemetri authentication_failed di sensor,
  yang kemudian dikorelasikan Wazuh menjadi 100204 lalu 100205.

.EXAMPLE
  powershell -File .\scripts\04-ssh-failed-login-test.ps1 -DryRun
  # Simulasi saja: tampilkan rencana tanpa koneksi jaringan.

.EXAMPLE
  powershell -File .\scripts\04-ssh-failed-login-test.ps1
  # Jalankan 8 attempt gagal (hanya di dalam jendela waktu).
#>
param(
    [string]$Target   = 'SENSOR-IP',  # placeholder; oper IP asli via parameter saat menjalankan
    [string]$User     = 'suricata',
    [string]$HostKey  = 'SHA256:6QCVMRAUKyJQVY1AmV6Ub2NaOQWXWxoYmR6JcuO1YZA',
    [string]$Password = 'WrongPass-TEST-123!',
    [int]$Attempts    = 8,
    [int]$DelaySec    = 3,
    [string]$Plink    = 'C:\Program Files\PuTTY\plink.exe',
    [switch]$DryRun
)

$ErrorActionPreference = 'Continue'
$logDir = 'C:\Users\Zekrima\AppData\Local\Temp\opencode'
$log    = Join-Path $logDir 'bruteforce-window-test.log'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }

function Log($m) {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss K')  $m"
    Add-Content -Path $log -Value $line -Encoding utf8
    Write-Host $line
}

# ---- gerbang jendela waktu (manager UTC: 18:00-07:59) ----
$utc      = [DateTime]::UtcNow
$inWindow = ($utc.TimeOfDay -ge [TimeSpan]'18:00') -or ($utc.TimeOfDay -lt [TimeSpan]'08:00')

if ($DryRun) {
    Log "[DRY-RUN] target=$User@$Target attempts=$Attempts delay=${DelaySec}s inWindowNow=$inWindow"
    Log "[DRY-RUN] rule yang ditarget: 100204 (per kegagalan) -> 100205 (>=5x/120s)"
    Log '[DRY-RUN] tidak ada koneksi jaringan yang dibuat.'
    exit 0
}

if (-not $inWindow) {
    Log "ABORT: sekarang $($utc.ToString('HH:mm')) UTC di luar jendela 18:00-07:59 UTC. Tidak ada attempt yang dilakukan."
    exit 2
}
if (-not (Test-Path $Plink)) {
    Log "ABORT: plink tidak ditemukan di $Plink"
    exit 3
}

Log "MULAI: $Attempts attempt password-salah ke $User@$Target (jendela UTC terpenuhi: $($utc.ToString('HH:mm')) UTC)"
for ($i = 1; $i -le $Attempts; $i++) {
    $out = & $Plink -ssh -P 22 -batch -hostkey $HostKey -pw $Password "$User@$Target" "exit" 2>&1
    $msg = (($out | Out-String).Trim() -split "`n")[-1].Trim()
    Log "attempt #$i -> $msg (exit=$LASTEXITCODE)"
    if ($i -lt $Attempts) { Start-Sleep -Seconds $DelaySec }
}
Log 'SELESAI. Cek dashboard: filter agent.id 002, rule.id 100204 / 100205 (15 menit terakhir).'
