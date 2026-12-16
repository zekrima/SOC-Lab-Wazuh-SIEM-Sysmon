# Indeks Bukti (Capture)

Screenshot diambil pada 15–16 Desember 2026 dari lingkungan lab. Nama file mengikuti urutan kronologis pengerjaan.

| Berkas | Isi | Dipakai di |
| :--- | :--- | :--- |
| `01-install-wazuh-start.png` | Unduh `wazuh-install.sh` dan mulai instalasi all-in-one | [02](../docs/02-instalasi-wazuh-server.md) |
| `02-install-wazuh-indexer-manager.png` | Progres instalasi indexer & manager | [02](../docs/02-instalasi-wazuh-server.md) |
| `03-install-wazuh-log-progress.png` | Log instalasi berjalan | [02](../docs/02-instalasi-wazuh-server.md) |
| `04-precheck-konektivitas-dan-disk.png` | `curl -I`, `free -h`, percobaan `tail` log | [02](../docs/02-instalasi-wazuh-server.md) |
| `05-install-gagal-no-space.png` | Kegagalan dashboard → rollback installer | [03](../docs/03-troubleshooting-lvm.md) |
| `06-reinstall-setelah-cleanup.png` | `apt clean` + `rm wazuh-install-files.tar` + instalasi ulang | [03](../docs/03-troubleshooting-lvm.md) |
| `07-install-services-selesai.png` | Indexer, manager, filebeat, dashboard selesai | [02](../docs/02-instalasi-wazuh-server.md) |
| `08-dashboard-service-started.png` | Service dashboard aktif | [02](../docs/02-instalasi-wazuh-server.md) |
| `09-ufw-rules-applied.png` | Penerapan rule UFW + reload | [04](../docs/04-hardening-ufw.md) |
| `10-ufw-status-numbered.png` | `ufw status numbered` (5 rule, IPv4+IPv6) | [04](../docs/04-hardening-ufw.md) |
| `11-service-wazuh-indexer.png` | `wazuh-indexer` active | [02](../docs/02-instalasi-wazuh-server.md) |
| `12-service-wazuh-manager.png` | `wazuh-manager` active | [02](../docs/02-instalasi-wazuh-server.md) |
| `13-service-wazuh-dashboard.png` | `wazuh-dashboard` active | [02](../docs/02-instalasi-wazuh-server.md) |
| `14-dashboard-overview.png` | Overview dashboard, 319 alert/24 jam | [02](../docs/02-instalasi-wazuh-server.md) |
| `15-dashboard-menu.png` | Navigasi dashboard (agents, MITRE, dll.) | [02](../docs/02-instalasi-wazuh-server.md) |
| `17-agent-windows-active.png` | Agent `001` Windows 11 active | [06](../docs/06-windows-sysmon-agent.md) |
| `18-custom-rules-list.png` | 10 custom rule termuat (`100201`–`100210`) | [10](../docs/10-custom-detection-rules.md) |
| `19-custom-rule-alerts.png` | Alert `100209`, `100210`, `92213` di dashboard | [10](../docs/10-custom-detection-rules.md) |
| `20-threat-hunting-agent.png` | Threat Hunting filter `agent.id: 001` | [10](../docs/10-custom-detection-rules.md) |
| `21-fim-events-downloads.png` | FIM `Downloads`: event `550`/`553`/`554` pada agent | [10](../docs/10-custom-detection-rules.md) |
| `22-rule-100201-logon-alert.png` | Rule `100201` menyala — logon type 2 `soc_lab_test` | [10](../docs/10-custom-detection-rules.md) |
| `23-custom-rules-timeline.png` | `100210` + `92213` menyala lintas waktu | [10](../docs/10-custom-detection-rules.md) |
| `24-suricata-rules-update.png` | `suricata-update`: 69.727 rule termuat, 53.745 enabled; `ip -br a` (`ens33`) | [11](../docs/11-suricata-linux-sensor.md) |
| `25-suricata-config-test-ens33.png` | `suricata -T` lolos di `ens33` (8.0.8, 53.745 rules), lalu `enable --now` | [11](../docs/11-suricata-linux-sensor.md) |
| `26-wazuh-agent-linux-active.png` | `wazuh-agent` 4.14.11-1 `active (running)` pada sensor Linux | [11](../docs/11-suricata-linux-sensor.md) |
| `27-agents-suricata-active.png` | Dashboard: agent `001` ThinkBook + `002` suricata (`linux-sensor`), keduanya active | [11](../docs/11-suricata-linux-sensor.md) |
| `28-suricata-service-active.png` | `suricata.service` `active (running)` sejak 07:37:13 UTC, PID 27865 | [11](../docs/11-suricata-linux-sensor.md) |
| `29-suricata-eve-config-active.png` | Config `alert`/`flow` pada `suricata.yaml`; `is-active` suricata + wazuh-agent = active/active | [11](../docs/11-suricata-linux-sensor.md) |
| `30-suricata-scp-12mb-transfer-test.png` | Uji transfer 12 MB sensor→manager & balik via `scp` (dd + scp 100%) | [11](../docs/11-suricata-linux-sensor.md) |
| `31-rule-100207-outbound-alert.png` | Rule `100207` ×2 (level 12) + `86601` + PAM/sudo dari agent `suricata` | [11](../docs/11-suricata-linux-sensor.md) |
| `32-verify-agent-conf-ok.png` | `verify-agent-conf` OK: default, windows-endpoints, linux-sensor | [05](../docs/05-agent-groups-dan-telemetri.md) |
| `33-windows-endpoints-agent-conf.png` | Isi `windows-endpoints/agent.conf`: Security + Sysmon + PowerShell (+ FIM) | [10](../docs/10-custom-detection-rules.md) |
| `34-brute-force-sshd-alerts.png` | Dashboard agent `002`: `5763`/`5551` brute-force + `5760`/`5503` per attempt | [11](../docs/11-suricata-linux-sensor.md) |
| `35-brute-force-alerts-zoom.png` | Zoom baris teratas capture `34` | [11](../docs/11-suricata-linux-sensor.md) |
| `36-thinkbook-agent-restart-events.png` | Events ThinkBook: agent stopped→started 16:02 (restart pasca-sentralisasi Security) | [10](../docs/10-custom-detection-rules.md) |
| `37-rule-100208-inbound-alert.png` | `100208` inbound (level 10, 15:28:02) + `100207` dari agent `suricata` | [11](../docs/11-suricata-linux-sensor.md) |
| `38-brute-force-alerts-detail.png` | Detail baris brute-force `5763`/`5551`/`5760`/`5503` | [11](../docs/11-suricata-linux-sensor.md) |
| `39-rule-100201-logon-recheck.png` | Logon interaktif `Zekrima` 09:17 WIB: `100201` ×2 + `67023`/`67028` — revalidasi channel `Security` pasca-restart agent | [10](../docs/10-custom-detection-rules.md) |
| `40-rule-100203-100204-ssh-alerts.png` | `100203` (level 10) + `100204` ×2 (level 8) dari agent `suricata`; PAM `5501`/`5502`, sudo `5402`, `86601` | [11](../docs/11-suricata-linux-sensor.md) |
| `41-custom-soc-dashboard.png` | Dashboard `Hybrid SOC Lab - Detection Overview`: count (1.456), stacked per-agent, top detections, donut MITRE | [13](../docs/13-custom-dashboard.md) |
| `42-custom-dashboard-by-agent.png` | Panel `SOC - Alerts by Endpoint & Sensor`: bar bertumpuk per `agent.name` (`ThinkBook`, `suricata`, `endpointserver`) | [13](../docs/13-custom-dashboard.md) |
| `43-custom-dashboard-alert-feed.png` | Panel `SOC - Custom Alert Feed`: tabel `agent.name` / `rule.id` / `level` / `description` / `mitre.id` | [13](../docs/13-custom-dashboard.md) |
| `44-custom-dashboard-alerts-count.png` | Panel `SOC - Custom Alerts Count`: metric **1.461** (counter live) | [13](../docs/13-custom-dashboard.md) |
| `45-custom-dashboard-mitre.png` | Panel `SOC - MITRE ATT&CK Techniques`: donut T1078 / T1059.001 / T1048 / T1110 / T1105 | [13](../docs/13-custom-dashboard.md) |
| `reference/referensi-diagram-soc-lab.jpeg` | Diagram referensi topologi 4 VM | [01](../docs/01-arsitektur-dan-spesifikasi.md) |

## Catatan

- **Nomor 16 tidak ada.** Capture rotasi password memuat kredensial plaintext; file dihapus dari repositori. Langkah tersebut didokumentasikan sebagai transkrip teks di [04](../docs/04-hardening-ufw.md).
- Capture `18`–`20` berasal dari Phase 2 (custom detection rules) dan diambil pada 15 Desember 2026 pukul 13:36–13:43.
- Capture `21`–`23` diambil setelah pengujian dari sisi endpoint pada 15 Desember 2026 pukul 14:17–14:19 (rule `100201` menyala 14:15:45 WIB).
- Capture `24`–`27` berasal dari instalasi sensor jaringan pada 15 Desember 2026 (07:32–07:43 UTC / 14:32–14:46 WIB): ruleset Suricata, config test, agent Linux, dan daftar dua agent di dashboard.
- Capture `28`–`31` diambil setelah verifikasi service & pipeline EVE pada 15 Desember 2026 pukul 15:08–15:28 WIB (`100207` menyala pukul 15:25).
- Capture `32`–`35` diambil sesudahnya (16:00–16:04 WIB): validasi `agent.conf`, isi kebijakan terpusat, dan hasil uji brute-force SSH.
- Capture `36`–`38` diambil pada 15 Desember 2026 pukul 16:05 & 16:29–16:30 WIB: restart agent ThinkBook, bukti `100208` (peristiwa 15:28:02), dan detail alert brute-force.
- Capture `39`–`40` diambil pada 16 Desember 2026 pukul 09:17 dan 09:50–09:51 WIB: revalidasi rule `100201` setelah restart agent, serta bukti rule kustom SSH `100203`/`100204` menyala.
- Capture `41`–`45` diambil pada 16 Desember 2026 pukul 13:38–13:41 WIB dari dashboard `Hybrid SOC Lab - Detection Overview`. Capture `41` diredaksi pada deskripsi rule yang memuat nilai IP dinamis; tidak ada IP asli yang terlihat di `42`–`45`.
- Filter DQL pada capture dashboard menampilkan seluruh rentang rule kustom (`100201`–`100210`) + `86601`, tetapi baris alert yang benar-benar muncul hanya dari 7 rule yang terbukti.
- Seluruh IP sudah disamarkan: `SIEM-IP` (manager), `AGENT-IP` (endpoint Windows), `SENSOR-IP` (sensor Linux). Capture `14`, `15`, dan `17` diredaksi pada address bar dan kolom `IP address`; capture `24`, `25`, dan `27` diredaksi pada output `ip -br a` (termasuk link-local `fe80::…`) dan kolom `IP address`; capture `30` diredaksi pada semua kemunculan IP di perintah `scp`/`curl` dan fingerprint host SSH (`FP-REDACTED`); capture `31` diredaksi pada deskripsi rule; capture `34` diredaksi pada address bar browser; capture `37` diredaksi pada deskripsi rule (`100207`/`100208`); capture `40` diredaksi pada alamat sumber SSH di deskripsi rule `100203`.
