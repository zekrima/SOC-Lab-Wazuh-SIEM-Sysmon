# 01 · Arsitektur & Spesifikasi Lab

Dokumen ini menjelaskan desain, pembagian peran node, alur data, dan batasan lingkungan dari lab SOC hybrid ini.

---

## 1. Tujuan Desain

| Tujuan | Pendekatan |
| :--- | :--- |
| Visibilitas **host/endpoint** | Sysmon64 pada Windows 11 → Wazuh Agent → Manager |
| Visibilitas **jaringan** | Suricata IDS pada VM Linux → EVE JSON → Manager *(outbound terbukti via `100207`; inbound `100208` pending — [11](11-suricata-linux-sensor.md))* |
| Korelasi terpusat | Satu Wazuh Manager sebagai *single source of truth* alert |
| Efisiensi resource | Tanpa VM Kali Linux; simulasi serangan via OpenCode AI CLI *(Phase 3)* |
| Realisme operasional | Firewall aktif, kredensial dirotasi, agent dikelola per-grup |

---

## 2. Topologi

```text
+-------------------------------------------------------------------+
|                   ATTACKER LAYER (Host CLI)  · Phase 3            |
|                        OpenCode AI Agent                          |
|     (Automated MITRE ATT&CK Reconnaissance & Execution Playbooks)  |
+---------------------------------+---------------------------------+
                                  |
                 Attack Traffic   |   Simulated Payloads
          +-----------------------+-----------------------+
          v                                               v
+-------------------------+                     +-------------------------+
|   NETWORK GUARD NODE    |                     |   ENDPOINT VICTIM NODE  |
|   ubuntu-suricata       |                     |   Windows_sysmon        |
|   (host: suricata)      |                     |   Windows 11 +          |
|   Ubuntu 24.04.5 +      |                     |   Sysmon + Agent        |
|   Suricata 8.0.8 +      |                     |                         |
|   Agent (002)           |                     |                         |
+------------+------------+                     +------------+------------+
             |                                               |
             | EVE JSON (1514/TCP) ✅ outbound                 | EventChannel (1514/TCP)
             +-----------------------+-----------------------+
                                     v
                   +-----------------------------------+
                   |     CENTRAL SIEM & XDR MANAGER    |
                   |     endpointserver (Wazuh 4.14.11)|
                   |  Manager + Indexer + Dashboard    |
                   |  Active Response & Custom Rules   |
                   +-----------------------------------+
```

> Diagram sumber inspirasi: [referensi SOC Lab](../images/reference/referensi-diagram-soc-lab.jpeg) — versi ringkas: [daftar node](../images/reference/referensi-diagram-soc-lab-crop.jpeg).

---

## 3. Spesifikasi Node

### 3.1 `endpointserver` — Central SIEM & XDR

| Item | Nilai |
| :--- | :--- |
| OS | Ubuntu Server 24.04 LTS |
| IP | `SIEM-IP` |
| vCPU / RAM | 4 vCPU / 8 GB (terbaca `7.8Gi` total, swap `4.0Gi`) |
| Disk | 50 GB virtual, root LVM **48 GB** setelah perbaikan |
| Wazuh | 4.14.11 All-in-One (Indexer, Manager, Filebeat, Dashboard) |
| Firewall | UFW aktif — 22/tcp, 123/udp, 443/tcp, 1514/tcp, 1515/tcp |
| Dashboard | `https://SIEM-IP` (sertifikat self-signed) |

Komponen Wazuh:

- **wazuh-indexer** — penyimpanan & pencarian event (OpenSearch fork), Java, ±1.4 GB RSS.
- **wazuh-manager** — decoder, ruleset, analisis, API, pendaftaran agent.
- **filebeat** — pengirim alert dari manager ke indexer.
- **wazuh-dashboard** — antarmuka web (Node.js).

### 3.2 `Windows_sysmon` — Endpoint Victim

| Item | Nilai |
| :--- | :--- |
| OS | Windows 11 Home Single Language `10.0.26300` |
| IP | `AGENT-IP` (segmen berbeda dari manager — lihat catatan §5) |
| Agent | Wazuh Agent 4.14.11, terdaftar sebagai `ThinkBook` (ID `001`) |
| Telemetri | Security (4624/4625) + Sysmon64 + `Microsoft-Windows-PowerShell/Operational` (terpusat via `windows-endpoints/agent.conf`) |
| Status | `active`, last keep alive tercatat di dashboard |

### 3.3 `ubuntu-suricata` — Network Guard *(Phase 2, terpasang)*

| Item | Nilai |
| :--- | :--- |
| Hostname | `suricata` (user: `suricata`) |
| OS | Ubuntu 24.04.5 LTS |
| IP | `SENSOR-IP` (segmen berbeda — lihat catatan §5) |
| Interface | `ens33` tunggal (+ `lo`) terlihat pada `ip -br a` |
| Suricata | `8.0.8 RELEASE`, mode IDS, `active (running)`; `suricata-update`: 69.727 rule termuat, **53.745 enabled**; `suricata -T` lolos di `ens33` |
| Agent | Wazuh Agent 4.14.11, ID `002`, grup `linux-sensor`, status `active` |
| Forwarding | `/var/log/suricata/eve.json` → manager **terbukti outbound** (rule `100207` menyala); inbound `100208` belum terlihat — lihat [11 §7](11-suricata-linux-sensor.md) |

Rencana awal dua NIC (management + mirror/span) belum terbukti dari capture yang ada (hanya `ens33` yang terlihat) — lihat [11 · Suricata Network Sensor](11-suricata-linux-sensor.md).

### 3.4 Host CLI — Autonomous Red Team *(Phase 3)*

OpenCode AI CLI dijalankan dari host, mengeksekusi playbook MITRE ATT&CK terkendali terhadap endpoint victim, lalu hasilnya dikorelasikan di dashboard.

---

## 4. Alur Data

```mermaid
sequenceDiagram
    participant W as Windows 11 (Sysmon)
    participant A as Wazuh Agent
    participant M as Wazuh Manager
    participant F as Filebeat
    participant I as Indexer
    participant D as Dashboard

    W->>W: Sysmon mencatat proses/network/file event
    W->>A: EventChannel Microsoft-Windows-Sysmon/Operational
    A->>M: 1514/tcp (terenkripsi, terautentikasi)
    M->>M: Decode → rule matching → MITRE mapping
    M->>F: alerts.json
    F->>I: index wazuh-alerts-*
    D->>I: query (Kibana/OpenSearch Dashboards)
    I-->>D: visualisasi & alert
```

---

## 5. Catatan Jaringan

- Manager berada di `SUBNET-MANAGER`, agent Windows di `SUBNET-ENDPOINT`. Ini konsekuensi dari mode jaringan VM (NAT/bridged berbeda) dan tetap valid selama agent dapat menjangkau `1514/tcp` manager.
- Sensor Linux (`SENSOR-IP`, interface `ens33`) berada pada segmen jaringan virtual yang berbeda lagi. Capture `ip -br a` hanya menunjukkan satu interface non-loopback — mode mirror/span untuk melihat trafik antar-VM lain belum dibuktikan.
- Untuk lab yang lebih bersih, disarankan menempatkan seluruh node pada satu segmen host-only (mis. `192.168.56.0/24`) agar rule firewall bisa dibatasi per-subnet.

> **Redaksi alamat.** `SIEM-IP`, `AGENT-IP`, `SENSOR-IP`, `SUBNET-MANAGER`, dan `SUBNET-ENDPOINT` adalah placeholder. Alamat asli laboratorium diganti agar repositori tetap aman dibagikan; capture yang menampilkannya ([`14`](../images/14-dashboard-overview.png), [`15`](../images/15-dashboard-menu.png), [`17`](../images/17-agent-windows-active.png), [`24`](../images/24-suricata-rules-update.png), [`25`](../images/25-suricata-config-test-ens33.png), [`27`](../images/27-agents-suricata-active.png)) sudah diredaksi.

---

## 6. Model Ancaman Lab

| Aset | Ancaman yang disimulasikan | Sumber deteksi |
| :--- | :--- | :--- |
| Endpoint Windows | Eksekusi PowerShell ter-encode (T1059.001) | Sysmon Event ID 1, PowerShell 4104 |
| Endpoint Windows | Discovery perintah sistem (T1082) | Sysmon Event ID 1 |
| Jaringan | Port scanning / service discovery (T1046), transfer data besar (T1048/T1105) | Suricata + EVE *(outbound `100207` terbukti; inbound `100208` pending)* |
| Server SIEM | Akses tidak sah ke dashboard | UFW + log auth |

---

## 7. Batasan

- Single-node (bukan cluster) — tidak ada redundansi.
- Sertifikat dashboard self-signed (normal untuk lab).
- Alert yang muncul pada 24 jam pertama berasal dari aktivitas administratif, bukan serangan terarah.
- Tidak ada segmentasi VLAN; isolasi bergantung pada virtual network host.

---

⬅️ [Kembali ke README](../README.md) · ➡️ [02 · Instalasi Wazuh Server](02-instalasi-wazuh-server.md)
