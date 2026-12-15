# 09 · Evidence Matrix

Setiap klaim di repositori ini dipetakan ke bukti yang bisa diperiksa. Tujuannya sederhana: pembaca tidak perlu percaya pada narasi — cukup lihat capture-nya.

Legenda status:

- ✅ **Verified** — ada capture yang menunjukkan hasil akhirnya.
- ⚠️ **Partial** — konfigurasi dibuat, tetapi bukti akhir belum ada / belum cocok.
- ⏳ **Planned** — roadmap, belum dikerjakan.

---

## Phase 1

| # | Klaim | Bukti | Status |
| :-: | :--- | :--- | :---: |
| 1 | Installer Wazuh 4.14 diunduh & dijalankan | [01-install-wazuh-start.png](../images/01-install-wazuh-start.png) | ✅ |
| 2 | Indexer & manager terpasang | [02-install-wazuh-indexer-manager.png](../images/02-install-wazuh-indexer-manager.png) | ✅ |
| 3 | Progres instalasi tercatat di log verbose | [03-install-wazuh-log-progress.png](../images/03-install-wazuh-log-progress.png) | ✅ |
| 4 | Pre-check konektivitas & kapasitas (RAM 7.8Gi) | [04-precheck-konektivitas-dan-disk.png](../images/04-precheck-konektivitas-dan-disk.png) | ✅ |
| 5 | Instalasi gagal karena disk penuh | [05-install-gagal-no-space.png](../images/05-install-gagal-no-space.png) | ✅ |
| 6 | Instalasi ulang setelah cleanup | [06-reinstall-setelah-cleanup.png](../images/06-reinstall-setelah-cleanup.png) | ✅ |
| 7 | Seluruh komponen selesai dipasang | [07-install-services-selesai.png](../images/07-install-services-selesai.png) | ✅ |
| 8 | Dashboard service berjalan | [08-dashboard-service-started.png](../images/08-dashboard-service-started.png) | ✅ |
| 9 | UFW diaktifkan + 3 port dibuka | [09-ufw-rules-applied.png](../images/09-ufw-rules-applied.png) | ✅ |
| 10 | Rule UFW bernomor (5 rule, IPv4+IPv6) | [10-ufw-status-numbered.png](../images/10-ufw-status-numbered.png) | ✅ |
| 11 | `wazuh-indexer` active | [11-service-wazuh-indexer.png](../images/11-service-wazuh-indexer.png) | ✅ |
| 12 | `wazuh-manager` active | [12-service-wazuh-manager.png](../images/12-service-wazuh-manager.png) | ✅ |
| 13 | `wazuh-dashboard` active | [13-service-wazuh-dashboard.png](../images/13-service-wazuh-dashboard.png) | ✅ |
| 14 | Dashboard dapat diakses & menampilkan alert | [14-dashboard-overview.png](../images/14-dashboard-overview.png) | ✅ |
| 15 | Navigasi dashboard (agents, MITRE, dll.) | [15-dashboard-menu.png](../images/15-dashboard-menu.png) | ✅ |
| 16 | Endpoint Windows 11 terdaftar & active | [17-agent-windows-active.png](../images/17-agent-windows-active.png) | ✅ |
| 17 | LVM root diperluas ke 48 GB | *tidak ada capture `df -h`* — hanya terlihat dari instalasi yang berhasil | ⚠️ |
| 18 | Grup `windows-endpoints` dibuat & dipakai | Agent `001` tercatat pada `default` + `windows-endpoints` di [27](../images/27-agents-suricata-active.png) | ✅ |
| 19 | `verify-agent-conf: OK` (default, windows-endpoints, linux-sensor) | [32-verify-agent-conf-ok.png](../images/32-verify-agent-conf-ok.png) | ✅ |
| 20 | Agent berada di grup `windows-endpoints` | Dashboard [27](../images/27-agents-suricata-active.png) menunjukkan `default` + `windows-endpoints`; capture formal `agent_groups -l` masih pending | ✅ |
| 21 | Sysmon64 terpasang & menghasilkan event | Terbukti tidak langsung: rule `92213` (Sysmon FileCreate) menyala pada [19](../images/19-custom-rule-alerts.png) | ✅ |
| 22 | Password admin dirotasi | Capture asli memuat password plaintext sehingga **dihapus** dari repo; bukti diganti transkrip teks di [04](04-hardening-ufw.md) | ⚠️ |
| 23 | `wazuh-install-files.tar` dihapus | Terlihat pada capture [06](../images/06-reinstall-setelah-cleanup.png) (`rm -f`) | ✅ |

---

## Phase 2 — Detection Engineering

| # | Klaim | Bukti | Status |
| :-: | :--- | :--- | :---: |
| 24 | 10 rule kustom (`100201`–`100210`) termuat di manager | [18-custom-rules-list.png](../images/18-custom-rules-list.png) | ✅ |
| 25 | Rule `100209` (transfer utility) menyala | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 26 | Rule `100210` (encoded PowerShell) menyala, level 12 | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 27 | Rule bawaan `92213` (level 15) menyala → pipeline Sysmon utuh | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 28 | Threat Hunting per agent (`agent.id: 001`) | [20-threat-hunting-agent.png](../images/20-threat-hunting-agent.png) | ✅ |
| 29 | `wazuh-analysisd -t` & `verify-agent-conf` OK | `verify-agent-conf` ✅ pada [32](../images/32-verify-agent-conf-ok.png); capture `wazuh-analysisd -t` belum ada | ⚠️ |
| 30 | Channel `Security` terkoleksi endpoint & event `4624` LogonType 2 sampai ke manager | [22-rule-100201-logon-alert.png](../images/22-rule-100201-logon-alert.png) | ✅ |
| 31 | Rule `100201` (logon di luar jam kerja) menyala, level 10 | [22-rule-100201-logon-alert.png](../images/22-rule-100201-logon-alert.png) | ✅ |
| 32 | Rule `100202` (logon akhir pekan) menyala | Gate `<weekday>`; hari uji = Selasa | ⏳ |
| 33 | FIM real-time aktif (`550`/`553`/`554` pada `Downloads`) | [21-fim-events-downloads.png](../images/21-fim-events-downloads.png) | ✅ |
| 34 | Policy grup `windows-endpoints` diterima agent (FIM tanpa config lokal) | [21-fim-events-downloads.png](../images/21-fim-events-downloads.png) | ✅ |
| 35 | Rule `100206` (file > 10 MB) menyala | Parent `554` terbukti, ambang 10 MB belum terlewati | ⚠️ |
| 36 | Channel `Security` terkelola terpusat via `agent.conf` | `cat windows-endpoints/agent.conf` memuat `Security` pada [33](../images/33-windows-endpoints-agent-conf.png); blok lokal dinyatakan dihapus di dokumentasi Part 2 (capture `ossec.log` belum ada) | ✅ |
| 37 | Rule `100203`–`100205` aktif | Agent Linux `002` kini ada ([27](../images/27-agents-suricata-active.png)); picu SSH belum diuji | ⏳ |
| 38 | Rule `100207` (outbound > 10 MB) menyala, level 12 | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 39 | Suricata 8.0.8 terpasang, config test lolos di `ens33` | [25-suricata-config-test-ens33.png](../images/25-suricata-config-test-ens33.png) | ✅ |
| 40 | `suricata-update`: 69.727 rule termuat, 53.745 enabled tertulis | [24-suricata-rules-update.png](../images/24-suricata-rules-update.png) | ✅ |
| 41 | Interface sensor `ens33` terkonfigurasi (`eth0→ens33`) | [25-suricata-config-test-ens33.png](../images/25-suricata-config-test-ens33.png) | ✅ |
| 42 | Service Suricata `active (running)` sejak 07:37:13 UTC | [28-suricata-service-active.png](../images/28-suricata-service-active.png) | ✅ |
| 43 | Output `eve.json` terisi & konfigurasi `alert`/`flow` aktif | [29-suricata-eve-config-active.png](../images/29-suricata-eve-config-active.png) + alert di [31](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 44 | Wazuh Agent Linux 4.14.11-1 aktif via systemd | [26-wazuh-agent-linux-active.png](../images/26-wazuh-agent-linux-active.png) | ✅ |
| 45 | Agent `002` `suricata` (Ubuntu 24.04.5, `linux-sensor`) terdaftar `active` | [27-agents-suricata-active.png](../images/27-agents-suricata-active.png) | ✅ |
| 46 | Forwarding `eve.json` → manager & match flow (`86601` + `100207`) | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 47 | Rule `100208` (inbound > 10 MB) menyala | Transfer balik 12 MB dilakukan ([30](../images/30-suricata-scp-12mb-transfer-test.png)); alert `100208` tidak terlihat pada [31](../images/31-rule-100207-outbound-alert.png) | ⏳ |
| 48 | Telemetri auth Linux sensor sampai manager (PAM `5501`/`5502`, sudo `5402`) | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 49 | Uji brute-force SSH → alert bawaan `5763` (level 10) + `5551` (PAM multiple failed, level 10) dari agent `002` | [34-brute-force-sshd-alerts.png](../images/34-brute-force-sshd-alerts.png), zoom [35](../images/35-brute-force-alerts-zoom.png) | ✅ |
| 50 | Rule kustom `100204`/`100205` menyala | Telemetri parent `5760`/`5503` terbukti pada [34](../images/34-brute-force-sshd-alerts.png); gate `<time>` manager (UTC) tertutup saat tes pukul 09:00 UTC | ⏳ |

---

## Phase 3 (belum dikerjakan)

| # | Klaim | Status |
| :-: | :--- | :---: |
| 51 | Simulasi serangan via OpenCode AI CLI | ⏳ |
| 52 | Korelasi alert lintas layer (endpoint + network) | ⏳ |

---

## Capture yang Perlu Ditambahkan

Untuk menutup gap di atas, cukup tambahkan screenshot berikut (tanpa perlu mengulang instalasi):

| Kebutuhan | Perintah |
| :--- | :--- |
| Kapasitas disk setelah resize | `df -h / && sudo vgdisplay` |
| Daftar grup agent | `sudo /var/ossec/bin/agent_groups -l` |
| Validasi ruleset & `agent.conf` | `sudo /var/ossec/bin/wazuh-analysisd -t && sudo /var/ossec/bin/verify-agent-conf` |
| Keanggotaan agent | `sudo /var/ossec/bin/agent_control -l` |
| Status Sysmon | `Get-Service Sysmon64` + `Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational" -MaxEvents 3` |
| Rotasi password (aman) | Jalankan ulang dengan password disamarkan, atau gunakan transkrip teks |
| Trigger FIM > 10 MB | `fsutil file createnew "$env:USERPROFILE\Downloads\test_12MB.zip" 12582912` lalu tunggu alert `100206` |
| Rule `100202` pada akhir pekan | Jalankan ulang skrip logon sementara pada Sabtu/Minggu, lalu screenshot alert `100202` |
| Event Sysmon masuk ke Wazuh | Dashboard → Threat Hunting → filter `rule.groups: sysmon` |
| Rule `100208` (inbound flow) | Transfer balik > 10 MB, lalu Dashboard filter `rule.id: 100208` |
| Rule `100204`/`100205` (brute kustom) | Ulangi 5–8× login gagal pada pukul 01:00–14:59 WIB (jendela 18:00–07:59 UTC manager), filter `rule.id: 100204` |
| Rule SSH Linux (100203–100205) | Login SSH sukses/gagal dari endpoint ke sensor, verifikasi parent `5715`/`100204` |
| Topologi sensor (NIC mirror) | `ip -br a` + bukti trafik ter-mirror (`tcpdump -i ens33`) |

Setelah capture ditambahkan, ubah status ⚠️ menjadi ✅ di tabel ini dan di README.

---

## Catatan Keamanan Repositori

- Tidak ada password, kunci privat, atau `client.keys` yang disertakan.
- IP pada dokumen diganti placeholder (`SIEM-IP`, `AGENT-IP`, `SENSOR-IP`, `SUBNET-*`); capture yang menampilkannya sudah diredaksi (termasuk alamat link-local `fe80::…` pada capture sensor).
- Sertifikat dan kredensial Wazuh **tidak** di-commit. Jika ingin membagikan konfigurasi, gunakan placeholder.
- Sebelum push, jalankan pemeriksaan:

```bash
git grep -nEi 'password|secret|token|BEGIN (RSA|OPENSSH) PRIVATE KEY'
```

---

⬅️ [08 · Roadmap](08-roadmap.md) · 🏠 [README](../README.md)
