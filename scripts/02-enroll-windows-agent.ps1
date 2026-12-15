<#
.SYNOPSIS
    Pasang Wazuh Agent di Windows dan daftarkan ke manager.

.DESCRIPTION
    - Menulis ossec.conf dengan encoding ASCII (menghindari error "(1226) line 0"
      akibat BOM UTF-16).
    - Mendaftarkan agent ke manager via agent-auth dengan nama & grup eksplisit.
    - Menjalankan service WazuhSvc.

.PARAMETER Manager
    IP/hostname Wazuh Manager.

.PARAMETER AgentName
    Nama agent yang tampil di dashboard.

.PARAMETER Group
    Grup agent (default: windows-endpoints).

.PARAMETER MsiPath
    Path ke wazuh-agent-4.14.11-1.msi. Jika kosong, hanya konfigurasi + registrasi.

.EXAMPLE
    .\02-enroll-windows-agent.ps1 -Manager 192.168.2.145 -AgentName Windows_sysmon
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)] [string] $Manager,
    [Parameter(Mandatory = $true)] [string] $AgentName,
    [string] $Group  = 'windows-endpoints',
    [string] $MsiPath
)

$ErrorActionPreference = 'Stop'

function Assert-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    if (-not $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Jalankan PowerShell sebagai Administrator.'
    }
}
Assert-Admin

$agentDir = 'C:\Program Files (x86)\ossec-agent'
$confPath = Join-Path $agentDir 'ossec.conf'

# ---------------------------------------------------------------- 1. Instalasi
if ($MsiPath) {
    if (-not (Test-Path $MsiPath)) { throw "MSI tidak ditemukan: $MsiPath" }
    Write-Host "[INFO] Memasang agent..." -ForegroundColor Cyan
    Start-Process msiexec.exe -Wait -ArgumentList @(
        '/i', "`"$MsiPath`"", '/q',
        "WAZUH_MANAGER=$Manager",
        "WAZUH_AGENT_NAME=$AgentName",
        "WAZUH_AGENT_GROUP=$Group"
    )
}

if (-not (Test-Path $agentDir)) { throw "Direktori agent tidak ada: $agentDir" }

# ------------------------------------------------------- 2. Tulis ulang konfigurasi
Write-Host "[INFO] Menulis ossec.conf (ASCII, tanpa BOM)..." -ForegroundColor Cyan

$conf = @"
<ossec_config>
  <client>
    <server>
      <address>$Manager</address>
      <port>1514</port>
      <protocol>tcp</protocol>
    </server>
    <config-profile>windows, windows11</config-profile>
    <notify_time>10</notify_time>
    <time-reconnect>60</time-reconnect>
    <auto_restart>yes</auto_restart>
  </client>

  <client_buffer>
    <disabled>no</disabled>
    <queue_size>5000</queue_size>
  </client_buffer>

  <logging>
    <log_format>plain</log_format>
  </logging>
</ossec_config>
"@

# -Encoding ascii -> tanpa BOM. Inilah kunci perbaikan error (1226) line 0.
Set-Content -Path $confPath -Value $conf -Encoding ascii

# ------------------------------------------------------- 3. Registrasi agent
Write-Host "[INFO] Mendaftarkan agent '$AgentName' ke grup '$Group'..." -ForegroundColor Cyan
& (Join-Path $agentDir 'agent-auth.exe') -f -m $Manager -A $AgentName -G $Group
if ($LASTEXITCODE -ne 0) { throw "agent-auth gagal (exit $LASTEXITCODE)" }

# ------------------------------------------------------- 4. Jalankan service
Write-Host "[INFO] Menjalankan WazuhSvc..." -ForegroundColor Cyan
Set-Service -Name WazuhSvc -StartupType Automatic
Restart-Service -Name WazuhSvc -Force
Get-Service -Name WazuhSvc | Format-Table -AutoSize

# ------------------------------------------------------- 5. Verifikasi cepat
Write-Host "`n[INFO] 10 baris log agent terakhir:" -ForegroundColor Cyan
Get-Content (Join-Path $agentDir 'ossec.log') -Tail 10

Write-Host "`nSelesai. Verifikasi di manager:" -ForegroundColor Green
Write-Host "  sudo /var/ossec/bin/agent_control -l"
Write-Host "  sudo /var/ossec/bin/agent_groups -s -i <ID>"
