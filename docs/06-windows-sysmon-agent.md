# 06 · Instrumentasi Endpoint: Windows 11 + Sysmon + Wazuh Agent

Endpoint victim adalah sumber sinyal paling kaya di lab ini. Dokumen ini mencakup pemasangan Sysmon, pemasangan agent, dan perbaikan kegagalan yang paling sering terjadi pada Windows.

---

## 1. Pemasangan Sysmon64

```powershell
# Siapkan direktori kerja
New-Item -ItemType Directory -Force -Path C:\Sysmon | Out-Null
Set-Location C:\Sysmon

# Unduh Sysmon (Sysinternals) dan profil SwiftOnSecurity
# https://learn.microsoft.com/sysinternals/downloads/sysmon
# https://github.com/SwiftOnSecurity/sysmon-config

# Instal service + konfigurasi
.\Sysmon64.exe -accepteula -i .\sysmonconfig.xml
```

Verifikasi:

```powershell
Get-Service Sysmon64
Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational" -MaxEvents 5 |
  Select-Object TimeCreated, Id, Message
```

Profil SwiftOnSecurity dipilih karena:

- Sudah memetakan event penting (process create, network, image load) dengan noise yang wajar.
- Menyertakan filter untuk proses bawaan Windows yang tidak relevan.
- Menjadi baseline umum di komunitas blue team sehingga hasil deteksi mudah dibandingkan.

---

## 2. Pemasangan Wazuh Agent

```powershell
msiexec.exe /i wazuh-agent-4.14.11-1.msi /q `
  WAZUH_MANAGER="192.168.2.145" `
  WAZUH_AGENT_NAME="Windows_sysmon" `
  WAZUH_AGENT_GROUP="windows-endpoints"
```

Atau instalasi interaktif (GUI) lalu lanjut ke langkah registrasi manual di bawah.

---

## 3. Kegagalan Umum: `ossec.conf` Rusak

Gejala:

```text
NET HELPMSG 3534
ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)
```

`WazuhSvc` berhenti segera setelah start.

**Penyebab:** `ossec.conf` kosong, terpotong, atau tersimpan dengan **UTF-16 BOM** — parser XML agent membacanya sebagai karakter tak valid pada byte pertama sehingga dilaporkan sebagai `line 0`.

**Perbaikan** — tulis ulang konfigurasi sebagai ASCII murni:

```powershell
$conf = @'
<ossec_config>
  <client>
    <server>
      <address>192.168.2.145</address>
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
'@

Set-Content -Path 'C:\Program Files (x86)\ossec-agent\ossec.conf' `
  -Value $conf -Encoding ascii
```

> Kunci: `-Encoding ascii`. Menggunakan `Out-File` default (UTF-16LE) akan mengulang masalah yang sama.

---

## 4. Registrasi Ulang Agent

```powershell
& "C:\Program Files (x86)\ossec-agent\agent-auth.exe" `
  -f -m 192.168.2.145 -A Windows_sysmon -G windows-endpoints

Start-Service WazuhSvc
Get-Service WazuhSvc
```

Parameter:

| Flag | Arti |
| :--- | :--- |
| `-f` | Paksa registrasi ulang meski `client.keys` sudah ada |
| `-m` | Alamat manager |
| `-A` | Nama agent |
| `-G` | Grup agent |

Verifikasi dari sisi manager:

```bash
sudo /var/ossec/bin/agent_control -l
```

Keluaran yang diharapkan: agent berstatus **Active**.

---

## 5. Verifikasi End-to-End

| Lapisan | Perintah / Lokasi | Hasil |
| :--- | :--- | :--- |
| Sysmon menulis event | `Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational"` | Event muncul |
| Agent berjalan | `Get-Service WazuhSvc` | `Running` |
| Agent terdaftar | `agent_control -l` di manager | `Active` |
| Dashboard | Agents management | Agent `001` aktif |

![Agent Windows aktif di dashboard](../images/17-agent-windows-active.png)

Dashboard menampilkan:

- Agent `001` · `active` · Windows 11 `10.0.26300`
- Top MITRE tactic: **Defense Evasion**
- Compliance PCI DSS `10.6.1`, `10.6.2`

Itu bukti bahwa rantai **Sysmon → Agent → Manager → Indexer → Dashboard** bekerja, bukan hanya service yang menyala.

---

## 6. Catatan Identitas Agent

Capture menunjukkan agent terdaftar dengan nama **`ThinkBook`** dan grup **`default`**, bukan `Windows_sysmon` / `windows-endpoints`.

Dua kemungkinan:

1. Agent didaftarkan lewat GUI installer (nama diambil dari hostname) dan registrasi `agent-auth -A ... -G ...` belum dijalankan ulang.
2. Registrasi manual berhasil membuat entri baru, tetapi dashboard yang dibuka menampilkan entri lama.

Langkah penyelesaian:

```bash
# di manager
sudo /var/ossec/bin/agent_groups -a -i 001 -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -s -i 001
```

```powershell
# di endpoint
Restart-Service WazuhSvc
```

Status ini dicatat jujur di [09 · Evidence Matrix](09-evidence-matrix.md).

---

## 7. Pelajaran

- Encoding file konfigurasi adalah penyebab kegagalan yang tidak terlihat — error `line 0` hampir selalu berarti BOM/encoding, bukan sintaks XML.
- `-f` pada `agent-auth` diperlukan jika `client.keys` sudah ada tetapi tidak valid.
- Nama agent, grup, dan IP adalah tiga hal berbeda; verifikasi ketiganya secara terpisah.

---

⬅️ [05 · Agent Groups](05-agent-groups-dan-telemetri.md) · ➡️ [07 · Troubleshooting](07-troubleshooting.md)
