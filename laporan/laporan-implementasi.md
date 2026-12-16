# LAPORAN IMPLEMENTASI PROYEK

## Hybrid SOC Lab — Wazuh SIEM + Sysmon (Phase 1 & 2)

**Disusun oleh:** Zekrima Rizka · [github.com/zekrima](https://github.com/zekrima)
**Tanggal:** 15 Desember 2026
**Lingkungan:** Wazuh `4.14.11` · Ubuntu Server `24.04 LTS` · Windows 11 + Sysmon64 · Suricata `8.0.8` · UFW

---

## 1. Ringkasan Eksekutif

Proyek ini membangun infrastruktur *Security Operations Center* (SOC) skala laboratorium dengan pendekatan **hybrid**: telemetri host/endpoint dari Windows 11 dipusatkan ke satu platform SIEM/XDR **Wazuh 4.14.11** yang berjalan di Ubuntu Server 24.04 LTS.

Fokus Phase 1 adalah membangun fondasi yang benar: server SIEM yang stabil, firewall yang membatasi permukaan serangan, kredensial yang sudah dirotasi, serta endpoint yang benar-benar mengirim event — bukan sekadar service yang menyala.

**Hasil utama:**

| Indikator | Capaian |
| :--- | :--- |
| Komponen SIEM aktif | 3/3 service `active (running)` |
| Kapasitas storage | Root LVM 24 GB → **48 GB** (live, tanpa reboot) |
| Firewall | UFW aktif, 5 rule IPv4 + IPv6 |
| Endpoint terpantau | 2 agent `active` (Windows 11 `001` + sensor Linux `002`) |
| Network sensor | Suricata 8.0.8 `active (running)`; 53.745 rule enabled, config test lolos di `ens33`; rule `100207` & `100208` terbukti firing |
| Alert 24 jam pertama | 319 event (131 medium, 188 low) |
| Waktu penyelesaian | ± 1 hari kerja (termasuk troubleshooting) |

---

## 2. Arsitektur Sistem

```text
+-------------------------------------------------------------------+
|                   ATTACKER LAYER (Host CLI) — Phase 3             |
|                        OpenCode AI Agent                          |
+---------------------------------+---------------------------------+
                                  |
          +-----------------------+-----------------------+
          v                                               v
+-------------------------+                     +-------------------------+
|   NETWORK GUARD NODE    |                     |   ENDPOINT VICTIM NODE  |
|   ubuntu-suricata       |                     |   Windows_sysmon        |
|   (host: suricata)      |                     |   Windows 11 + Sysmon   |
|   Ubuntu 24.04.5 +      |                     |                         |
|   Suricata 8.0.8 +      |                     |                         |
|   Agent 002             |                     |                         |
+------------+------------+                     +------------+------------+
             |                                               |
             +-----------------------+-----------------------+
                                     v
                   +-----------------------------------+
                   |     CENTRAL SIEM & XDR MANAGER    |
                   |     endpointserver (Wazuh 4.14.11)|
                   +-----------------------------------+
```

### Spesifikasi Node

| Nama Host | Sistem Operasi | Alamat IP | Peran & Layanan Utama |
| :--- | :--- | :--- | :--- |
| **endpointserver** | Ubuntu Server 24.04 LTS | `SIEM-IP` | Wazuh Manager, Indexer, Filebeat, Dashboard; LVM 48 GB; UFW |
| **Windows_sysmon** | Windows 11 Home 26300 | `AGENT-IP` | Wazuh Agent 4.14.11, Sysmon64 (SwiftOnSecurity), PowerShell Operational |
| **ubuntu-suricata** | Ubuntu 24.04.5 LTS (hostname `suricata`) | `SENSOR-IP` | Suricata 8.0.8 `active (running)` (53.745 rule enabled, `ens33`), Wazuh Agent `002` grup `linux-sensor` — forwarding `eve.json` kedua arah terbukti (`100207`/`100208`) |
| **Host CLI** | Host OS | — | OpenCode AI CLI sebagai red team otomatis (Phase 3) |

---

## 3. Metodologi

1. **Persiapan & verifikasi** — memastikan resource (RAM, disk, konektivitas repositori) memenuhi syarat sebelum instalasi.
2. **Deployment** — instalasi Wazuh all-in-one menggunakan *Installation Assistant* resmi.
3. **Hardening** — aktivasi firewall, pembatasan port, rotasi kredensial default.
4. **Instrumentasi endpoint** — pemasangan Sysmon dan agent, registrasi ke manager.
5. **Verifikasi** — pembuktian berlapis: service → koneksi agent → event di dashboard.

Setiap tahap didokumentasikan beserta bukti capture dan, bila terjadi kegagalan, akar penyebabnya.

---

## 4. Rincian Pelaksanaan

### 4.1 Instalasi Core Wazuh SIEM Server

```bash
sudo apt update && sudo apt upgrade -y
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
sudo bash ./wazuh-install.sh -a
```

Installer memasang empat komponen: `wazuh-indexer`, `wazuh-manager`, `filebeat`, dan `wazuh-dashboard`, sekaligus membuat sertifikat internal dan kredensial admin.

![Progres instalasi indexer dan manager](../images/02-install-wazuh-indexer-manager.png)

*Gambar 4.1 — Progres instalasi Wazuh Indexer dan Manager.*

---

### 4.2 Troubleshooting Kapasitas Disk & Ekspansi LVM

**Gejala.** Instalasi berhenti pada tahap dashboard:

```text
15/12/2026 02:40:41 INFO: Starting Wazuh dashboard installation.
15/12/2026 02:40:41 ERROR: Wazuh dashboard installation failed.
15/12/2026 02:41:47 INFO: --- Removing existing Wazuh installation ---
```

**Diagnosis.** Log verbose (`/var/log/wazuh-install.log`) menunjukkan `Error writing to file - write (28: No space left on device)`. Pemeriksaan `df -h`, `lsblk`, dan `vgdisplay` menemukan virtual disk 50 GB, tetapi LVM default hanya mengalokasikan 24 GB ke root dan menyisakan ±24 GB sebagai free extent.

![Instalasi gagal karena disk penuh](../images/05-install-gagal-no-space.png)

*Gambar 4.2 — Installer melakukan rollback setelah kegagalan dashboard.*

**Perbaikan.**

```bash
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
```

Root menjadi **48 GB** dengan ±36 GB tersedia. Instalasi ulang berjalan tuntas.

![Instalasi ulang](../images/06-reinstall-setelah-cleanup.png)

*Gambar 4.3 — Instalasi ulang setelah cleanup dan ekspansi LVM.*

---

### 4.3 Konfigurasi Firewall (UFW) & Rotasi Kredensial

```bash
sudo ufw allow 443/tcp     # Dashboard
sudo ufw allow 1514/tcp    # Agent → Manager
sudo ufw allow 1515/tcp    # Enrollment agent
sudo ufw reload
sudo ufw status numbered
```

![Rule UFW](../images/09-ufw-rules-applied.png)

*Gambar 4.4 — Penerapan rule UFW.*

Hasil akhir: status `active` dengan 5 rule (22/tcp, 123/udp, 443/tcp, 1514/tcp, 1515/tcp) berlaku untuk IPv4 dan IPv6.

**Rotasi kredensial.**

```bash
sudo /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh \
  -u admin -p '<password-baru>'
```

Kendala yang ditemui: tool menolak password yang mengandung `@` atau `$` karena validasinya hanya menerima simbol `.*+?-`. Setelah menyesuaikan himpunan simbol, rotasi berhasil dan arsip `wazuh-install-files.tar` dihapus.

> Catatan: capture terminal untuk langkah ini memuat password dalam bentuk plaintext sehingga tidak disertakan pada repositori publik. Transkrip lengkap tersedia pada dokumentasi teknis.

---

### 4.4 Centralized Agent Groups

```bash
sudo /var/ossec/bin/agent_groups -a -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -a -g linux-sensor -q
sudo /var/ossec/bin/verify-agent-conf
```

Kebijakan telemetri untuk grup `windows-endpoints` menarik dua channel:

- `Microsoft-Windows-Sysmon/Operational`
- `Microsoft-Windows-PowerShell/Operational`

Tujuannya memastikan event process creation (Sysmon ID 1) dan script block logging (PowerShell 4104) tersedia untuk deteksi teknik `T1059.001`.

**Status:** konfigurasi telah disusun dan divalidasi — `verify-agent-conf` melaporkan OK untuk ketiga grup (`default`, `windows-endpoints`, `linux-sensor`). Dashboard kini menunjukkan `ThinkBook` pada `default` + `windows-endpoints` dan sensor `suricata` pada `linux-sensor` (keduanya `active`); bukti formal `agent_groups -s/-l` masih menyusul. Channel `Security` kini termasuk dalam kebijakan terpusat `windows-endpoints`.

---

### 4.5 Instrumentasi Endpoint Windows 11

**Sysmon64.**

```powershell
.\Sysmon64.exe -accepteula -i .\sysmonconfig.xml   # profil SwiftOnSecurity
```

**Wazuh Agent.**

```powershell
msiexec.exe /i wazuh-agent-4.14.11-1.msi /q `
  WAZUH_MANAGER="SIEM-IP" `
  WAZUH_AGENT_NAME="Windows_sysmon" `
  WAZUH_AGENT_GROUP="windows-endpoints"
```

**Kendala.** Service `WazuhSvc` gagal berjalan dengan pesan:

```text
ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)
```

Penyebabnya adalah `ossec.conf` kosong/ter-encode UTF-16 BOM. Perbaikan: menulis ulang konfigurasi dengan `Set-Content -Encoding ascii`, lalu registrasi ulang:

```powershell
& "C:\Program Files (x86)\ossec-agent\agent-auth.exe" -f -m SIEM-IP -A Windows_sysmon -G windows-endpoints
Start-Service WazuhSvc
```

**Hasil.** Agent berstatus `active` di dashboard, dengan top MITRE tactic *Defense Evasion* dan compliance PCI DSS 10.6.1/10.6.2 terdeteksi.

![Agent Windows aktif](../images/17-agent-windows-active.png)

*Gambar 4.5 — Agent Windows 11 terdaftar dan aktif di Wazuh Dashboard.*

---

### 4.6 Custom Detection Rules & Endpoint Policy (Phase 2)

Sepuluh rule deteksi kustom (`100201`–`100210`) disusun untuk tiga pola ancaman: aktivitas login di luar jam kerja, brute force, serta pemindahan data besar (> 10 MB) baik di endpoint maupun jaringan.

```xml
<group name="local,soc_lab,custom_rules,">
  <rule id="100210" level="12">
    <if_sid>61603</if_sid>
    <field name="win.eventdata.image" type="pcre2">(?i)powershell\.exe$</field>
    <field name="win.eventdata.commandLine" type="pcre2">(?i)(-enc|-encodedcommand|-w\s+hidden|-windowstyle\s+hidden)</field>
    <description>SOC Critical: Encoded or Hidden PowerShell Execution on $(win.system.computer)</description>
    <mitre><id>T1059.001</id></mitre>
  </rule>
</group>
```

Kebijakan endpoint (`windows-endpoints/agent.conf`) diperluas dengan FIM real-time pada `Downloads` dan `Public`:

```xml
<syscheck>
  <disabled>no</disabled>
  <directories check_all="yes" realtime="yes">C:\Users\*\Downloads</directories>
  <directories check_all="yes" realtime="yes">C:\Users\Public</directories>
</syscheck>
```

**Validasi dan penerapan.**

```bash
sudo chown wazuh:wazuh /var/ossec/etc/rules/local_rules.xml \
                        /var/ossec/etc/shared/windows-endpoints/agent.conf
sudo /var/ossec/bin/wazuh-analysisd -t
sudo /var/ossec/bin/verify-agent-conf
sudo systemctl restart wazuh-manager
```

**Simulasi pengujian** dari endpoint Windows 11:

```powershell
fsutil file createnew "$env:USERPROFILE\Downloads\confidential_export_12MB.zip" 12582912
curl.exe -I https://example.com
$payload = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("Write-Output 'SOC-Lab-Validation-Test'"))
powershell.exe -EncodedCommand $payload
```

**Hasil.** Dua rule kustom menyala pada percobaan pertama:

| Waktu | Rule | Level | Deskripsi |
| :--- | :-: | :-: | :--- |
| 13:39:09 | `92213` | 15 | Executable file dropped in folder commonly used by malware |
| 13:39:09 | `100210` | 12 | Encoded or Hidden PowerShell Execution |
| 13:38:56 | `100209` | 10 | File Transfer Utility Executed (`curl.exe`) |

Rule `92213` adalah ruleset bawaan Wazuh yang hanya dapat menyala jika event Sysmon *file create* benar-benar diterima manager — bukti bahwa pipeline telemetri endpoint berjalan end-to-end.

![Daftar custom rules](../images/18-custom-rules-list.png)

*Gambar 4.6 — Sepuluh custom rule termuat dengan pemetaan MITRE.*

![Alert custom rules](../images/19-custom-rule-alerts.png)

*Gambar 4.7 — Alert nyata dari simulasi terkendali.*

**Pengujian rule `100201`.** Rule ini membutuhkan event `4624` asli, sehingga pengujian dilakukan dari sisi endpoint: channel `Security` diaktifkan pada `ossec.conf` agent, lalu dibuat logon interaktif sungguhan memakai user sementara (`soc_lab_test`) yang langsung dihapus setelahnya. Tidak ada perubahan rule atau injeksi event di server.

```powershell
New-LocalUser -Name 'soc_lab_test' -Password (ConvertTo-SecureString $pass -AsPlainText -Force)
$cred = New-Object System.Management.Automation.PSCredential($user, (ConvertTo-SecureString $pass -AsPlainText -Force))
Start-Process -FilePath "$env:windir\System32\cmd.exe" -ArgumentList '/c','ping -n 15 127.0.0.1 >nul' -Credential $cred
```

Hasil: event `4624` dengan `LogonType=2` pada 14:15:45 WIB (07:15 UTC, di dalam jendela `18:00–07:59` versi manager) memicu alert level 10.

| Waktu (WIB) | Rule | Level | Deskripsi |
| :--- | :-: | :-: | :--- |
| 14:15:45 | `100201` | 10 | Windows Interactive/RDP Login Outside Working Hours by soc_lab_test on ThinkBook |
| 14:15:57 | `60111` | 8 | User account disabled or deleted |
| 14:15:57 | `60160` | 5 | Domain Users Group Changed |

![Rule 100201 alert](../images/22-rule-100201-logon-alert.png)

*Gambar 4.8 — Alert `100201` dari logon interaktif asli.*

**FIM real-time.** Event `550`, `553`, dan `554` muncul pada `C:\Users\Zekrima\Downloads` — membuktikan blok `<syscheck>` dari `agent.conf` grup benar-benar diterapkan pada endpoint. Rule `100206` belum match karena berkas uji berukuran 41 KB, di bawah ambang 10 MB.

![FIM events](../images/21-fim-events-downloads.png)

*Gambar 4.9 — FIM real-time pada folder Downloads.*

---

### 4.7 Network Sensor — Suricata & Linux Agent (Phase 2)

VM sensor Linux (hostname `suricata`, Ubuntu 24.04.5 LTS) dipasangi Suricata dan Wazuh Agent sebagai fondasi visibilitas jaringan.

**Ruleset.**

```bash
sudo suricata-update
```

Hasil capture: 69.727 rule distribusi termuat; setelah rule bawaan yang dinonaktifkan dan dependensi flowbit, **53.745 rule enabled** tertulis ke `/var/lib/suricata/rules/suricata.rules`. Interface diarahkan ke NIC aktual VM:

```bash
ip -br a   # lo + ens33 (SENSOR-IP)
sudo sed -i 's/interface: eth0/interface: ens33/g' /etc/suricata/suricata.yaml
```

**Validasi & aktivasi.**

```bash
sudo suricata -T -c /etc/suricata/suricata.yaml -v
sudo systemctl enable --now suricata
```

Output test membuktikan: Suricata `8.0.8 RELEASE` mode `SYSTEM`/IDS, 2 CPU, `fast.log`/`eve.json`/`stats.log` terinisialisasi, `53745 rules successfully loaded, 0 rules failed`. Status service kemudian terkonfirmasi `active (running)` sejak 07:37:13 UTC (PID 27865, ±437 MB).

![Suricata config test](../images/25-suricata-config-test-ens33.png)

*Gambar 4.10 — Config test Suricata di ens33 lolos; service di-enable.*

![Service Suricata active](../images/28-suricata-service-active.png)

*Gambar 4.11 — `suricata.service` active (running).*

**Agent Linux.**

```bash
sudo systemctl daemon-reload
sudo systemctl enable wazuh-agent
sudo systemctl start wazuh-agent
sudo systemctl status wazuh-agent   # active (running), 4.14.11-1
```

![Wazuh agent Linux](../images/26-wazuh-agent-linux-active.png)

*Gambar 4.12 — Wazuh Agent pada sensor Linux aktif.*

Dashboard kini menampilkan dua agent `active`: `001 ThinkBook` (`default` + `windows-endpoints`) dan `002 suricata` (`linux-sensor`, Ubuntu 24.04.5 LTS).

![Dua agent aktif](../images/27-agents-suricata-active.png)

*Gambar 4.13 — Dua agent aktif di dashboard.*

**Uji pipeline EVE.** Transfer berkas 12 MB via `scp` dari sensor ke manager memicu rule kustom `100207` (level 12) dua kali, disertai rule bawaan Suricata `86601` dan alert telemetri auth Linux (PAM `5501`/`5502`, sudo `5402`) — bukti `eve.json` terkoleksi agent `002` dan di-match manager untuk arah outbound:

![Rule 100207 menyala](../images/31-rule-100207-outbound-alert.png)

*Gambar 4.14 — Rule `100207` menyala dari agent sensor.*

**Arah inbound (`100208`).** Alert transfer balik 12 MB tercatat pukul 15:28:02 — sedetik setelah capture Gambar 4.14 diambil (15:28:01), karena itu baru terlihat pada penyaringan ulang. Rule `100208` (level 10) dengan demikian terbukti untuk arah inbound, melengkapi `100207`:

![Rule 100208 menyala](../images/37-rule-100208-inbound-alert.png)

*Gambar 4.15 — Rule `100208` (inbound) menyala.*

> **Batas klaim.** Forwarding `eve.json` kedua arah terbukti. Yang belum terbukti: mode mirror/span (hanya `ens33` yang terlihat) dan isi aktual `linux-sensor/agent.conf` yang di-cat langsung di manager (keberadaan & validitasnya terbukti via `verify-agent-conf`). Detail: dokumentasi teknis `11-suricata-linux-sensor.md`.

**Uji brute-force SSH.** Delapan attempt login gagal terkendali ke sensor menghasilkan alert bawaan `5763` (*sshd: brute force*, level 10) dan `5551` (PAM *multiple failed logins*, level 10) dari agent sensor — telemetri `auth.log` terbukti dikenali ruleset. Rule kustom `100204`/`100205` belum menyala pada uji ini karena dilakukan di luar jendela `<time>` manager (UTC); pengujian ulang di dalam jendela dibahas setelah gambar berikut.

![Alert brute force sshd](../images/34-brute-force-sshd-alerts.png)

*Gambar 4.16 — Alert brute-force bawaan dari sensor Linux.*

**Revalidasi `100201` dan rule SSH kustom (`100203`/`100204`).** Pada 16 Desember 2026 pukul 09:17 WIB, logon interaktif pengguna reguler di `ThinkBook` kembali memicu `100201` (level 10) dua kali — memastikan channel `Security` tetap terkoleksi setelah restart agent pasca-sentralisasi `agent.conf`. Uji SSH berikutnya pada pukul 09:50–09:51 WIB, di dalam jendela `<time>` manager, memicu `100204` dua kali (level 8) dan `100203` sekali (level 10) dari agent `002`; rule `100205` belum menyala karena baru dua kegagalan, di bawah ambang korelasi 5 kegagalan dalam 120 detik.

![Revalidasi 100201](../images/39-rule-100201-logon-recheck.png)

*Gambar 4.17 — Revalidasi `100201` setelah restart agent, 09:17 WIB.*

![Rule SSH 100203 dan 100204](../images/40-rule-100203-100204-ssh-alerts.png)

*Gambar 4.18 — Rule `100203`/`100204` menyala dari telemetri SSH asli (alamat sumber disamarkan).*

---

## 5. Verifikasi

### 5.1 Status Layanan

```bash
sudo systemctl status wazuh-indexer wazuh-manager wazuh-dashboard --no-pager
```

| Service | Status | Memori |
| :--- | :--- | :--- |
| `wazuh-indexer` | active (running) | ±1.4 GB |
| `wazuh-manager` | active (running) | ±1.1 GB |
| `wazuh-dashboard` | active (running) | ±167 MB |

![Service indexer](../images/11-service-wazuh-indexer.png)
![Service manager](../images/12-service-wazuh-manager.png)
![Service dashboard](../images/13-service-wazuh-dashboard.png)

*Gambar 5.1–5.3 — Status ketiga service inti.*

### 5.2 Dashboard

![Dashboard overview](../images/14-dashboard-overview.png)

*Gambar 5.4 — Overview dashboard: 319 alert dalam 24 jam pertama.*

### 5.3 Firewall

![UFW numbered](../images/10-ufw-status-numbered.png)

*Gambar 5.5 — Daftar rule UFW aktif.*

---

## 6. Matriks Kendala & Solusi

| No | Permasalahan | Akar Penyebab | Tindakan Penyelesaian |
| :-: | :--- | :--- | :--- |
| 1 | `HTTP/2 403` saat mengunduh installer | Nama berkas keliru (`wazuh-installer.sh`) | Menggunakan URL resmi `wazuh-install.sh` |
| 2 | `No space left on device` | LVM default hanya 24 GB dari 50 GB | `lvextend -l +100%FREE` + `resize2fs` → 48 GB |
| 3 | Password ditolak tool rotasi | Validasi hanya menerima simbol `.*+?-` | Menyesuaikan himpunan simbol pada password baru |
| 4 | `WazuhSvc` gagal start, `(1226) line 0` | `ossec.conf` kosong / UTF-16 BOM | Menulis ulang dengan `-Encoding ascii`, registrasi ulang `agent-auth -f` |
| 5 | Log installer tidak ditemukan | Log verbose dibuat setelah tahap awal | Menunggu hingga installer mencetak pesan redirect log |

---

## 7. Keterbatasan

1. Arsitektur **single-node** — tidak ada redundansi manager/indexer.
2. Sertifikat dashboard masih **self-signed**.
3. Rule UFW masih `ALLOW IN Anywhere`; pembatasan per-subnet direkomendasikan.
4. Keanggotaan grup agent kini terlihat di dashboard (`windows-endpoints` + `linux-sensor`); bukti formal `agent_groups -s/-l` belum di-capture.
5. Rule yang belum terbukti menyala: `100202` (gate `<weekday>`, belum diuji pada akhir pekan) dan `100205` (korelasi 5 kegagalan/120 detik belum terpenuhi; `100204` sudah terbukti). Rule `100201`, `100203`, `100204`, `100207`, dan `100208` sudah terbukti.
6. Rule `100206` (file > 10 MB) belum terbukti menyala; baru parent rule `554` yang terpicu.
7. Channel `Security` kini dikoleksi terpusat via `agent.conf`; penghapusan blok lokal duplikat di endpoint masih perlu dipastikan (potensi `WARNING (1958)` bila keduanya aktif).
8. Sensor jaringan baru memperlihatkan satu NIC (`ens33`); mode mirror/span dan simulasi serangan belum dibuktikan.

---

## 8. Rencana Lanjutan

1. **Phase 2 (lanjutan)** — Ulangi uji gagal login minimal lima kali dalam dua menit pada jendela waktu manager (01:00–14:59 WIB) untuk membuktikan rule korelasi `100205`; pastikan blok lokal channel `Security` di endpoint benar-benar terhapus agar tidak ganda dengan konfigurasi terpusat.
2. **Phase 3** — Simulasi serangan terkendali menggunakan OpenCode AI CLI dan korelasi alert lintas layer.
3. **Technical debt** — capture formal `agent_groups -s/-l`, pembatasan UFW per-subnet, backup konfigurasi manager, bukti alert `100202` pada akhir pekan, picu `100206` dengan berkas > 10 MB, dan bukti lalu lintas ter-mirror pada sensor.

---

## 9. Kesimpulan

Phase 1 berhasil membangun fondasi SOC yang berfungsi: SIEM terpusat berjalan stabil, firewall aktif dengan port minimum, kredensial default telah dirotasi, dan endpoint Windows 11 mengirim telemetri yang terlihat sebagai alert di dashboard. Phase 2 menambahkan lapisan deteksi: sepuluh rule kustom bermitra MITRE yang dikompilasi di manager, dengan tujuh di antaranya (`100201`, `100203`, `100204`, `100207`, `100208`, `100209`, `100210`) terbukti menyala dari simulasi yang dijalankan di sisi endpoint/sensor, serta sensor jaringan Suricata 8.0.8 dan agent Linux `002` yang aktif dengan forwarding `eve.json` kedua arah terbukti.

Nilai teknis utama proyek ini bukan pada keberhasilan instalasi, melainkan pada dokumentasi kegagalan: alokasi LVM yang tidak memadai, validasi password yang tidak lazim, dan korupsi encoding konfigurasi Windows. Ketiganya merupakan kelas masalah yang paling sering ditemui saat deployment SIEM di lingkungan nyata.

---

## Lampiran — Daftar Bukti

| Kode | Berkas | Isi |
| :--- | :--- | :--- |
| A1 | `01-install-wazuh-start.png` | Unduh dan eksekusi installer |
| A2 | `02-install-wazuh-indexer-manager.png` | Progres instalasi indexer & manager |
| A3 | `03-install-wazuh-log-progress.png` | Log instalasi |
| A4 | `04-precheck-konektivitas-dan-disk.png` | Pre-check konektivitas & resource |
| A5 | `05-install-gagal-no-space.png` | Kegagalan disk penuh |
| A6 | `06-reinstall-setelah-cleanup.png` | Instalasi ulang |
| A7 | `07-install-services-selesai.png` | Seluruh service terpasang |
| A8 | `08-dashboard-service-started.png` | Dashboard service aktif |
| A9 | `09-ufw-rules-applied.png` | Penerapan rule UFW |
| A10 | `10-ufw-status-numbered.png` | Status UFW bernomor |
| A11 | `11-service-wazuh-indexer.png` | Service indexer |
| A12 | `12-service-wazuh-manager.png` | Service manager |
| A13 | `13-service-wazuh-dashboard.png` | Service dashboard |
| A14 | `14-dashboard-overview.png` | Overview dashboard |
| A15 | `15-dashboard-menu.png` | Navigasi dashboard |
| A16 | `17-agent-windows-active.png` | Agent Windows aktif |
| A17 | `18-custom-rules-list.png` | Daftar 10 custom rule + pemetaan MITRE |
| A18 | `19-custom-rule-alerts.png` | Alert `100209`, `100210`, `92213` |
| A19 | `20-threat-hunting-agent.png` | Threat Hunting per agent |
| A20 | `21-fim-events-downloads.png` | FIM real-time pada `Downloads` (event `550`/`553`/`554`) |
| A21 | `22-rule-100201-logon-alert.png` | Alert `100201` dari logon type 2 |
| A22 | `23-custom-rules-timeline.png` | `100210` + `92213` lintas waktu |
| A23 | `24-suricata-rules-update.png` | `suricata-update` (69.727 termuat, 53.745 enabled) + `ip -br a` |
| A24 | `25-suricata-config-test-ens33.png` | `suricata -T` lolos di `ens33`, service di-enable |
| A25 | `26-wazuh-agent-linux-active.png` | Wazuh Agent Linux `active (running)` |
| A26 | `27-agents-suricata-active.png` | Dashboard: agent `001` + `002` (`linux-sensor`) active |
| A27 | `28-suricata-service-active.png` | `suricata.service` `active (running)` |
| A28 | `29-suricata-eve-config-active.png` | Config `alert`/`flow` EVE + `is-active` kedua service |
| A29 | `30-suricata-scp-12mb-transfer-test.png` | Uji transfer 12 MB via `scp` dua arah |
| A30 | `31-rule-100207-outbound-alert.png` | Alert `100207` ×2 + `86601` + PAM/sudo dari sensor |
| A31 | `32-verify-agent-conf-ok.png` | `verify-agent-conf` OK untuk ketiga grup |
| A32 | `33-windows-endpoints-agent-conf.png` | Isi terpusat `windows-endpoints/agent.conf` (Security + Sysmon + PowerShell) |
| A33 | `34-brute-force-sshd-alerts.png` | Alert `5763`/`5551` brute-force dari agent `002` |
| A34 | `35-brute-force-alerts-zoom.png` | Zoom baris alert brute-force yang sama |
| A35 | `36-thinkbook-agent-restart-events.png` | Events ThinkBook di sekitar restart agent 16:02 (sentralisasi Security) |
| A36 | `37-rule-100208-inbound-alert.png` | Alert `100208` inbound (level 10) + `100207` dari sensor |
| A37 | `38-brute-force-alerts-detail.png` | Detail baris `5763`/`5551`/`5760`/`5503` brute-force |
| A38 | `39-rule-100201-logon-recheck.png` | Revalidasi `100201` ×2 dari logon interaktif 16 Desember 2026 09:17 WIB |
| A39 | `40-rule-100203-100204-ssh-alerts.png` | Rule `100203` (level 10) + `100204` ×2 (level 8) dari agent `002` |
