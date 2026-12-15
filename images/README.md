# Indeks Bukti (Capture)

Semua screenshot diambil pada 15 Desember 2026 dari lingkungan lab. Nama file mengikuti urutan kronologis pengerjaan.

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
| `reference/referensi-diagram-soc-lab.jpeg` | Diagram referensi topologi 4 VM | [01](../docs/01-arsitektur-dan-spesifikasi.md) |

## Catatan

- **Nomor 16 tidak ada.** Capture rotasi password memuat kredensial plaintext; file dihapus dari repositori. Langkah tersebut didokumentasikan sebagai transkrip teks di [04](../docs/04-hardening-ufw.md).
- Capture `18`–`20` berasal dari Phase 2 (custom detection rules) dan diambil pada 15 Desember 2026 pukul 13:36–13:43.
- Capture `21`–`23` diambil setelah pengujian dari sisi endpoint pada 15 Desember 2026 pukul 14:17–14:19 (rule `100201` menyala 14:15:45 WIB).
- Capture belum tersedia untuk: `df -h` setelah resize LVM, `agent_groups -l`, `verify-agent-conf`, status Sysmon64. Daftar lengkap ada di [09 · Evidence Matrix](../docs/09-evidence-matrix.md).
- Seluruh IP sudah disamarkan: `SIEM-IP` (manager) dan `AGENT-IP` (endpoint). Capture `14`, `15`, dan `17` diredaksi pada address bar dan kolom `IP address`.
