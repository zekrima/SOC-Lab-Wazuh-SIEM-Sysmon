# 🛡️ Hybrid SOC Lab — Wazuh SIEM + Sysmon (Phase 1 & 2)

> "Architected an end-to-end Security Operations Center (SOC) lab from scratch—featuring a centralized SIEM server on Ubuntu Server, deep Windows 11 endpoint telemetry via Sysmon, hardened firewall controls, and centralized agent group management—all running in a virtualized environment on a single laptop."

![Wazuh](https://img.shields.io/badge/Wazuh-4.14.11-3C6EB4)
![Ubuntu](https://img.shields.io/badge/Ubuntu_Server-24.04_LTS-E95420?logo=ubuntu&logoColor=white)
![Windows](https://img.shields.io/badge/Windows_11-Sysmon_64-0078D4?logo=windows&logoColor=white)
![Suricata](https://img.shields.io/badge/Suricata-8.0.8-E95420)
![Firewall](https://img.shields.io/badge/Firewall-UFW_5_rules-2E7D32)
![MITRE](https://img.shields.io/badge/MITRE_ATT%26CK-mapped-B71C1C)
![Phase](https://img.shields.io/badge/Phase_1-Completed-success)
![Phase 2](https://img.shields.io/badge/Phase_2-Detection_Engineering-blue)
![Rules](https://img.shields.io/badge/Custom_rules-10_live_%C2%B7_4_firing-B71C1C)
![License](https://img.shields.io/badge/License-MIT-yellow)

---

## 📌 Ringkasan (EN)

A hands-on, self-hosted SOC lab: a single-node **Wazuh 4.14.11** SIEM/XDR stack (Indexer + Manager + Filebeat + Dashboard) running on **Ubuntu Server 24.04 LTS**, hardened with **UFW**, and collecting host telemetry from a **Windows 11** endpoint instrumented with **Sysmon64** (SwiftOnSecurity profile) and the Wazuh agent.

The project focuses on the part of SOC engineering that is usually skipped in tutorials: **the failure modes**. Disk exhaustion during installation, a broken LVM layout, firewall port requirements, XML/BOM corruption on the Windows agent, and password-policy validation quirks are all documented with the actual commands and the resulting terminal output.

**Status:** Phase 1 complete and verified. Phase 2 (detection engineering) is in progress — custom rules are live and firing, the Suricata Linux sensor (agent `002`) is installed and registered, and outbound `eve.json` forwarding into Wazuh is proven (rule `100207` firing). AI-driven attack simulation remains scoped as Phase 3.

---

## 🎯 Hasil yang Terverifikasi

| Metrik | Nilai | Bukti |
| :--- | :--- | :--- |
| Stack SIEM berjalan | 3/3 service `active (running)` — Indexer, Manager, Dashboard | [capture](images/11-service-wazuh-indexer.png) |
| Waktu instalasi bersih (retry) | ± 45 menit (02:47 → 03:32) | [capture](images/07-install-services-selesai.png) |
| Storage root setelah perbaikan | 24 GB → **48 GB** (live, tanpa reboot) | ⚠️ [capture `df -h` belum ada](docs/09-evidence-matrix.md) |
| Port firewall dibuka | 5 rule (22, 123/udp, 443, 1514, 1515) + IPv6 | [capture](images/10-ufw-status-numbered.png) |
| Endpoint terpantau | 2 agent **active** — Windows 11 (`001`) + sensor Linux (`002`) | [capture](images/27-agents-suricata-active.png) |
| Network sensor (Suricata) | 8.0.8 `active (running)`, 53.745 rule enabled, config test lolos di `ens33`; rule `100207` terbukti firing | [capture](images/31-rule-100207-outbound-alert.png) |
| Uji brute-force SSH | 8× login gagal terkendali → alert bawaan `5763` + `5551` (level 10) dari agent `002` | [capture](images/34-brute-force-sshd-alerts.png) |
| Alert 24 jam pertama | 319 event (131 medium, 188 low) | [capture](images/14-dashboard-overview.png) |
| Custom detection rules | 10 rule live (`100201`–`100210`), 4 terbukti firing | [capture](images/31-rule-100207-outbound-alert.png) |
| File Integrity Monitoring | Real-time pada `Downloads` & `Public` (event `550`/`553`/`554`) | [capture](images/21-fim-events-downloads.png) |

---

## 🏗️ Arsitektur

```mermaid
flowchart TB
    subgraph ATK["🔴 Attacker Layer — Phase 3 (planned)"]
        AI["OpenCode AI CLI<br/>MITRE ATT&CK playbooks"]
    end

    subgraph NET["🟢 Network Guard — Phase 2 (installed · eve ✅ outbound)"]
        SUR["ubuntu-suricata (host: suricata)<br/>Ubuntu 24.04.5 + Suricata 8.0.8<br/>53.745 rules enabled · eve.json → 100207"]
    end

    subgraph END["🟠 Endpoint Victim — Phase 1 (done)"]
        WIN["Windows_sysmon<br/>Windows 11 + Sysmon64<br/>Wazuh Agent 4.14.11"]
    end

    subgraph SIEM["🔵 Central SIEM & XDR — Phase 1 (done)"]
        MGR["endpointserver · SIEM-IP<br/>Ubuntu Server 24.04 LTS<br/>Wazuh 4.14.11 All-in-One"]
    end

    AI -.->|"simulasi serangan"| END
    AI -.->|"simulasi serangan"| NET
    WIN ==>|"1514/tcp · eventchannel"| MGR
    SUR ==>|"1514/tcp · EVE JSON"| MGR
```

Legenda: garis **tebal** = sudah diimplementasikan & terverifikasi · garis **putus-putus** = roadmap Phase 2–3.

### Spesifikasi Node

| Node | OS | Peran | Stack | Status |
| :--- | :--- | :--- | :--- | :--- |
| **`endpointserver`**<br/>`SIEM-IP` | Ubuntu Server 24.04 LTS | Central SIEM & XDR | Wazuh 4.14.11 All-in-One, LVM 48 GB, UFW | ✅ Live |
| **`Windows_sysmon`**<br/>`AGENT-IP` | Windows 11 Home 26300 | Endpoint victim | Sysmon64 (SwiftOnSecurity), Wazuh Agent 4.14.11 | ✅ Active |
| **`ubuntu-suricata`**<br/>`SENSOR-IP` (hostname `suricata`) | Ubuntu 24.04.5 LTS | Network IDS | Suricata 8.0.8 (53.745 rule enabled, `ens33`), Wazuh Agent `002` grup `linux-sensor` | ✅ Active · eve outbound terbukti (`100208` ⏳) |
| **Host CLI** | Host OS | Autonomous red team | OpenCode AI CLI | ⏳ Phase 3 |

> `SIEM-IP`, `AGENT-IP`, dan `SENSOR-IP` adalah placeholder — alamat IP asli sudah disamarkan di seluruh dokumen dan pada capture yang menampilkannya.

> Topologi mengacu pada pola *"$0 SOC Lab — 4 VM, one laptop"* ([referensi](images/reference/referensi-diagram-soc-lab.jpeg)) yang dimodifikasi: VM Kali Linux digantikan OpenCode AI CLI untuk menghemat ±2 CPU / 4 GB RAM.

---

## 📁 Struktur Repositori

```text
.
├── README.md                     # Dokumen ini
├── docs/
│   ├── 01-arsitektur-dan-spesifikasi.md
│   ├── 02-instalasi-wazuh-server.md
│   ├── 03-troubleshooting-lvm.md
│   ├── 04-hardening-ufw.md
│   ├── 05-agent-groups-dan-telemetri.md
│   ├── 06-windows-sysmon-agent.md
│   ├── 07-troubleshooting.md     # Matriks kendala → solusi
│   ├── 08-roadmap.md
│   ├── 09-evidence-matrix.md     # Klaim ↔ bukti capture
│   ├── 10-custom-detection-rules.md  # Phase 2: 10 rule kustom
│   ├── 11-suricata-linux-sensor.md  # Phase 2: Suricata + agent Linux
│   └── arsip/                    # Dokumentasi versi awal
├── configs/
│   ├── local_rules.xml                # 10 custom detection rules
│   ├── windows-endpoints-agent.conf   # agent.conf terpusat + FIM
│   ├── linux-sensor-agent.conf        # eve.json outbound terbukti; 100208 pending
│   └── sysmon/README.md
├── scripts/
│   ├── 00-install-wazuh-server.sh
│   ├── 01-hardening-ufw.sh
│   ├── 02-enroll-windows-agent.ps1
│   ├── 03-install-sysmon.ps1
│   └── 04-ssh-failed-login-test.ps1  # uji 100204/100205 (gerbang jendela UTC)
├── laporan/
│   └── laporan-implementasi.md   # Format siap Word
├── images/                       # 34 bukti capture + 2 diagram referensi
├── LICENSE
└── .gitignore
```

---

## 🔧 Alur Implementasi

| # | Tahap | Ringkasan | Dokumentasi |
| :-: | :--- | :--- | :--- |
| 1 | **Instalasi Wazuh Server** | Deployment all-in-one `wazuh-indexer`, `wazuh-manager`, `filebeat`, `wazuh-dashboard` v4.14.11 | [docs/02](docs/02-instalasi-wazuh-server.md) |
| 2 | **Perbaikan Disk / LVM** | Instalasi gagal `No space left on device` → ekspansi LVM live 24 GB → 48 GB | [docs/03](docs/03-troubleshooting-lvm.md) |
| 3 | **Hardening UFW** | Buka 443/1514/1515, verifikasi rule, rotasi kredensial admin | [docs/04](docs/04-hardening-ufw.md) |
| 4 | **Agent Groups** | Grup `windows-endpoints` & `linux-sensor` + `agent.conf` terpusat | [docs/05](docs/05-agent-groups-dan-telemetri.md) |
| 5 | **Instrumentasi Endpoint** | Sysmon64 + Wazuh Agent di Windows 11, perbaikan `ossec.conf` rusak | [docs/06](docs/06-windows-sysmon-agent.md) |
| 6 | **Network Sensor (Suricata)** | Suricata 8.0.8 + ruleset 53.745 enabled di VM Linux (`ens33`), config test lolos | [docs/11](docs/11-suricata-linux-sensor.md) |
| 7 | **Linux Agent** | Wazuh Agent `002` pada sensor, grup `linux-sensor`, status `active` | [docs/11](docs/11-suricata-linux-sensor.md) |

### 1 · Instalasi Wazuh Server

```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
sudo bash ./wazuh-install.sh -a
```

![Instalasi Wazuh](images/02-install-wazuh-indexer-manager.png)

### 2 · Troubleshooting Disk — `No space left on device`

Instalasi berhenti di tahap dashboard: disk virtual 50 GB, tetapi LVM default Ubuntu hanya mengalokasikan **24 GB** ke root. Diperbaiki *live* tanpa reboot:

```bash
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
```

![Instalasi gagal karena disk penuh](images/05-install-gagal-no-space.png)

### 3 · Firewall & Hardening

```bash
sudo ufw allow 443/tcp    # Dashboard
sudo ufw allow 1514/tcp   # Agent → Manager
sudo ufw allow 1515/tcp   # Enrollment agent
sudo ufw reload && sudo ufw status numbered
```

![UFW rules](images/09-ufw-rules-applied.png)

### 4 · Telemetri Terpusat

`/var/ossec/etc/shared/windows-endpoints/agent.conf` menarik dua channel Windows yang paling kaya sinyal deteksi:

```xml
<agent_config>
  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>
  <localfile>
    <location>Microsoft-Windows-PowerShell/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>
</agent_config>
```

### 5 · Endpoint Windows 11

![Agent Windows aktif](images/17-agent-windows-active.png)

Agent `ThinkBook` (Windows 11) terdaftar dan **active**, mengirim event ke manager `SIEM-IP`. Dashboard mendeteksi taktik **Defense Evasion** pada 24 jam pertama — tanda pertama bahwa telemetri endpoint benar-benar sampai dan dianalisis oleh manager.

---

## 🔍 Phase 2 — Detection Engineering

Sepuluh rule kustom (`100201`–`100210`) dipetakan ke MITRE ATT&CK, ditambah kebijakan endpoint terpusat dengan FIM real-time. **Empat rule sudah terbukti menyala** — tiga dari simulasi di sisi endpoint Windows, satu (`100207`) dari sensor jaringan Suricata.

| ID | Level | Skenario | MITRE | Uji |
| :--- | :-: | :--- | :--- | :---: |
| `100201` | 10 | Windows Interactive/RDP login di luar jam kerja | T1078 | ✅ |
| `100202` | 10 | Windows Interactive/RDP login akhir pekan | T1078 | ⏳ |
| `100203` | 10 | Linux SSH login sukses di luar jam kerja | T1078 | ⏳ |
| `100204` | 8 | Login gagal tunggal di luar jam kerja | T1110 | ⏳ |
| `100205` | 12 | Brute force ≥ 5× / 2 menit | T1110.001 | ⏳ |
| `100206` | 10 | File baru > 10 MB di endpoint (FIM) | T1105 | ⚠️ |
| `100207` | 12 | Upload outbound > 10 MB (Suricata flow) | T1048 | ✅ |
| `100208` | 10 | Download inbound > 10 MB (Suricata flow) | T1105 | ⏳ |
| `100209` | 10 | Eksekusi `curl`/`wget`/`certutil`/`bitsadmin` | T1105 | ✅ |
| `100210` | 12 | PowerShell ter-encode / hidden window | T1059.001 | ✅ |

![Daftar custom rules](images/18-custom-rules-list.png)

**Bukti alert** — rule `100210` (level 12), `100209` (level 10), dan rule bawaan `92213` (level 15) menyala dari satu sesi simulasi:

![Alert custom rules](images/19-custom-rule-alerts.png)

> Alert `92213` penting: rule itu hanya bisa menyala jika event **Sysmon file create** benar-benar sampai ke manager — bukti pipeline end-to-end, bukan sekadar agent "active".

**Logon type 2 asli → `100201`.** Tidak ada injeksi event di server: channel `Security` diaktifkan di endpoint, lalu dibuat logon interaktif sungguhan (`LogonType=2`, user sementara yang langsung dihapus). Alert menyala pada 14:15:45 WIB — setara 07:15 UTC, di dalam jendela `18:00–07:59` versi manager:

![Rule 100201 alert](images/22-rule-100201-logon-alert.png)

**FIM real-time aktif.** Event `550`/`553`/`554` muncul pada `Downloads` tanpa konfigurasi tambahan di agent — tanda policy grup `windows-endpoints` sudah diterima. Rule `100206` sendiri belum match karena berkas uji 41 KB, jauh di bawah ambang 10 MB:

![FIM events](images/21-fim-events-downloads.png)

Implementasi, prosedur deployment, dan analisis keterbatasan: [docs/10-custom-detection-rules.md](docs/10-custom-detection-rules.md)

### 🛡️ Network Guard — Suricata + Linux Agent

VM sensor Linux (`suricata`, Ubuntu 24.04.5 LTS) kini menjalankan **Suricata 8.0.8** (`active (running)` sejak 07:37:13 UTC): `suricata-update` memuat 69.727 rule distribusi dengan **53.745 enabled**, interface diarahkan ke `ens33`, dan `suricata -T` lolos (0 rules failed). Pada VM yang sama, **Wazuh Agent 4.14.11** aktif sebagai agent `002` grup `linux-sensor` — dashboard sekarang menampilkan dua agent `active`.

![Suricata config test](images/25-suricata-config-test-ens33.png)

![Dua agent aktif](images/27-agents-suricata-active.png)

**Bukti pipeline EVE (outbound).** Uji transfer 12 MB via `scp` dari sensor ke manager memicu rule kustom `100207` (level 12) **dua kali**, berdampingan dengan rule bawaan Suricata `86601` — artinya event `eve.json` terbukti terkoleksi agent `002`, didecode manager, dan di-match ruleset:

![Rule 100207 menyala](images/31-rule-100207-outbound-alert.png)

> ⚠️ **Yang masih belum terbukti:** rule inbound `100208` tidak terlihat pada capture yang sama (transfer balik 12 MB juga dilakukan), dan hanya satu NIC (`ens33`) yang terlihat sehingga visibilitas trafiknya terbatas sampai mode mirror/span dibuktikan. Detail per lapis bukti di [docs/11](docs/11-suricata-linux-sensor.md).

**Uji brute-force SSH.** Delapan attempt login gagal terkendali ke sensor memicu alert bawaan `5763` (*sshd: brute force*, level 10) dan `5551` (PAM *multiple failed logins*, level 10) dari agent `002` — telemetri `auth.log` Linux terbukti sampai dan dikenali ruleset. Rule kustom `100204`/`100205` belum menyala karena uji dilakukan di luar jendela `<time>` manager (09:00 UTC):

![Alert brute force sshd](images/34-brute-force-sshd-alerts.png)

---

## 🧪 Matriks Troubleshooting

| # | Gejala | Akar Masalah | Solusi |
| :-: | :--- | :--- | :--- |
| 1 | `HTTP/2 403` saat unduh installer | Nama file salah (`wazuh-installer.sh`) | Pakai nama resmi `wazuh-install.sh` |
| 2 | `write (28: No space left on device)` | LVM default hanya 24 GB dari 50 GB disk | `lvextend -l +100%FREE` + `resize2fs` → 48 GB |
| 3 | Password admin ditolak skrip | Regex skrip hanya menerima simbol `.*+?-` (menolak `@`, `$`) | Ganti ke kombinasi simbol yang valid |
| 4 | `WazuhSvc` gagal start, `(1226) line 0` | `ossec.conf` kosong / ter-encode UTF-16 BOM | Tulis ulang dengan `-Encoding ascii`, daftar ulang via `agent-auth.exe` |

Detail lengkap beserta output terminal: [docs/07-troubleshooting.md](docs/07-troubleshooting.md)

---

## ⚠️ Known Gaps & Roadmap

Transparansi status lebih penting daripada klaim berlebihan:

- [x] SIEM server live + dashboard HTTPS
- [x] UFW aktif dengan 5 rule (IPv4 + IPv6)
- [x] Endpoint Windows 11 mengirim telemetri
- [x] **Custom detection rules** — 10 rule live, 4 terbukti firing (Phase 2)
- [x] **FIM real-time** pada `Downloads` & `Public` — policy grup diterima agent
- [x] **Channel `Security`** — aktif; rule `100201` terbukti menyala (level 10)
- [x] **Channel `Security` terpusat** — kini di `windows-endpoints/agent.conf` ([capture](images/33-windows-endpoints-agent-conf.png)); verifikasi `agent.conf` ketiga grup OK ([capture](images/32-verify-agent-conf-ok.png))
- [ ] **Rule `100202`** — butuh logon pada Sabtu/Minggu untuk bukti alert
- [ ] **Rule `100206`** — perlu berkas > 10 MB agar ambang FIM terlewati
- [ ] **Verifikasi formal grup agent** — dashboard sudah menunjukkan `ThinkBook` pada `default` + `windows-endpoints` dan `suricata` pada `linux-sensor` ([capture 27](images/27-agents-suricata-active.png)); output `agent_groups -s/-l` belum di-capture
- [x] **Suricata terpasang** — 8.0.8, 53.745 rule enabled, config test lolos di `ens33` (Phase 2)
- [x] **Linux agent `002`** — aktif, grup `linux-sensor`, terdaftar di dashboard (Phase 2)
- [x] **Forwarding `eve.json` (outbound)** — rule `100207` terbukti menyala dari agent `002` ([capture](images/31-rule-100207-outbound-alert.png))
- [ ] **Rule `100208` (inbound)** — transfer balik 12 MB dilakukan, tetapi alert-nya belum terlihat pada capture; perlu filter `rule.id: 100208`
- [ ] **Simulasi serangan** OpenCode AI CLI + korelasi alert lintas layer (Phase 3)

Detail: [docs/08-roadmap.md](docs/08-roadmap.md) · Status bukti per klaim: [docs/09-evidence-matrix.md](docs/09-evidence-matrix.md)

---

## 🚀 Reproduksi Cepat

```bash
# 1. Server (Ubuntu 24.04, min. 4 CPU / 8 GB RAM / 50 GB disk)
sudo bash scripts/00-install-wazuh-server.sh

# 2. Firewall
sudo bash scripts/01-hardening-ufw.sh

# 3. Windows 11 (PowerShell as Administrator)
powershell -ExecutionPolicy Bypass -File .\scripts\02-enroll-windows-agent.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\03-install-sysmon.ps1
```

> Skrip bersifat *reference implementation* untuk lab terisolasi — baca dulu sebelum dijalankan.

---

## 🧠 Skill yang Didemonstrasikan

`SIEM Deployment` · `Wazuh / XDR` · `Detection Engineering` · `MITRE ATT&CK Mapping` · `PCRE2 Rule Writing` · `Network IDS (Suricata)` · `EVE JSON Pipeline` · `Linux Administration (Ubuntu Server)` · `LVM & Storage Troubleshooting` · `Firewall Hardening (UFW)` · `Windows Event Telemetry` · `Sysmon Configuration` · `File Integrity Monitoring` · `Log Pipeline & Agent Management` · `Incident Documentation`

---

## ⚖️ Disclaimer

Disclaimer: All activities documented in this project were conducted strictly within an isolated, self-hosted lab environment using personally owned assets solely for educational and research purposes. All IP addresses, hostnames, and credentials visible in the screenshots belong exclusively to this internal lab and are neither valid nor applicable outside of this environment. **IP addresses have been masked** — `SIEM-IP`, `AGENT-IP`, and `SENSOR-IP` are placeholders, link-local addresses in captures were redacted, and the captures that showed them were redacted. Never test or execute these techniques on any system or network without explicit written authorization.

## 📄 Lisensi

[MIT](LICENSE) © 2026 Zekrima Rizka
