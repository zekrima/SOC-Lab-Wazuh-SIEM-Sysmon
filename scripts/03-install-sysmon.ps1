<#
.SYNOPSIS
    Pasang Sysmon64 dengan profil SwiftOnSecurity.

.DESCRIPTION
    Mengunduh Sysmon (Sysinternals) dan konfigurasi komunitas, lalu memasang
    service Sysmon64 dan memverifikasi bahwa event benar-benar tercatat.

.PARAMETER WorkDir
    Direktori kerja (default C:\Sysmon).

.PARAMETER ConfigUrl
    URL profil Sysmon. Default: SwiftOnSecurity/sysmon-config.

.EXAMPLE
    .\03-install-sysmon.ps1
#>
[CmdletBinding()]
param(
    [string] $WorkDir = 'C:\Sysmon',
    [string] $ConfigUrl = 'https://raw.githubusercontent.com/SwiftOnSecurity/sysmon-config/master/sysmonconfig-export.xml'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$id = [Security.Principal.WindowsIdentity]::GetCurrent()
$pr = New-Object Security.Principal.WindowsPrincipal($id)
if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Jalankan PowerShell sebagai Administrator.'
}

New-Item -ItemType Directory -Force -Path $WorkDir | Out-Null
Set-Location $WorkDir

# ------------------------------------------------------------- 1. Unduh Sysmon
$zip = Join-Path $WorkDir 'Sysmon.zip'
if (-not (Test-Path (Join-Path $WorkDir 'Sysmon64.exe'))) {
    Write-Host '[INFO] Mengunduh Sysmon...' -ForegroundColor Cyan
    Invoke-WebRequest -Uri 'https://download.sysinternals.com/files/Sysmon.zip' -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $WorkDir -Force
}

# ------------------------------------------------------------- 2. Unduh config
$cfg = Join-Path $WorkDir 'sysmonconfig.xml'
Write-Host '[INFO] Mengunduh profil SwiftOnSecurity...' -ForegroundColor Cyan
Invoke-WebRequest -Uri $ConfigUrl -OutFile $cfg

# ------------------------------------------------------------- 3. Pasang
Write-Host '[INFO] Memasang Sysmon64...' -ForegroundColor Cyan
& (Join-Path $WorkDir 'Sysmon64.exe') -accepteula -i $cfg
if ($LASTEXITCODE -ne 0) { throw "Instalasi Sysmon gagal (exit $LASTEXITCODE)" }

# ------------------------------------------------------------- 4. Verifikasi
Write-Host "`n[INFO] Status service:" -ForegroundColor Cyan
Get-Service Sysmon64 | Format-Table -AutoSize

Write-Host '[INFO] 3 event Sysmon terakhir:' -ForegroundColor Cyan
Get-WinEvent -LogName 'Microsoft-Windows-Sysmon/Operational' -MaxEvents 3 |
    Select-Object TimeCreated, Id, @{n = 'Ringkas'; e = { ($_.Message -split "`n")[0] } } |
    Format-Table -AutoSize

Write-Host "`nSelesai. Pastikan agent Wazuh membaca channel:" -ForegroundColor Green
Write-Host '  Microsoft-Windows-Sysmon/Operational (lihat configs/windows-endpoints-agent.conf)'
