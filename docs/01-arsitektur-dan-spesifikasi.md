# 01 · Lab Architecture & Specifications

This document describes the design, node roles, data flow, and environment constraints of this hybrid SOC lab.

---

## 1. Design Goals

| Goal | Approach |
| :--- | :--- |
| **Host/endpoint** visibility | Sysmon64 on Windows 11 → Wazuh Agent → Manager |
| **Network** visibility | Suricata IDS on a Linux VM → EVE JSON → Manager *(both directions proven via `100207`/`100208` — [11](11-suricata-linux-sensor.md))* |
| Centralized correlation | A single Wazuh Manager as the *single source of truth* for alerts |
| Resource efficiency | No Kali Linux VM; attack simulation via the OpenCode AI CLI *(Phase 3)* |
| Operational realism | Firewall active, credentials rotated, agents managed per group |

---

## 2. Topology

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
             | EVE JSON (1514/TCP) ✅ both directions              | EventChannel (1514/TCP)
             +-----------------------+-----------------------+
                                     v
                   +-----------------------------------+
                   |     CENTRAL SIEM & XDR MANAGER    |
                   |     endpointserver (Wazuh 4.14.11)|
                   |  Manager + Indexer + Dashboard    |
                   |  Active Response & Custom Rules   |
                   +-----------------------------------+
```

> Inspiration source diagram: [SOC Lab reference](../images/reference/referensi-diagram-soc-lab.jpeg) — condensed version: [node list](../images/reference/referensi-diagram-soc-lab-crop.jpeg).

---

## 3. Node Specifications

### 3.1 `endpointserver` — Centralized SIEM and XDR

| Item | Value |
| :--- | :--- |
| OS | Ubuntu Server 24.04 LTS |
| IP | `SIEM-IP` |
| vCPU / RAM | 4 vCPU / 8 GB (`7.8Gi` total detected, `4.0Gi` swap) |
| Disk | 50 GB virtual, root LVM **48 GB** after remediation |
| Wazuh | 4.14.11 all-in-one (Indexer, Manager, Filebeat, Dashboard) |
| Firewall | UFW active — 22/tcp, 123/udp, 443/tcp, 1514/tcp, 1515/tcp |
| Dashboard | `https://SIEM-IP` (self-signed certificate) |

Wazuh components:

- **wazuh-indexer** — event storage & search (OpenSearch fork), Java, ±1.4 GB RSS.
- **wazuh-manager** — decoders, ruleset, analysis, API, agent enrollment.
- **filebeat** — ships alerts from the manager to the indexer.
- **wazuh-dashboard** — web interface (Node.js).

### 3.2 `Windows_sysmon` — Target Endpoint

| Item | Value |
| :--- | :--- |
| OS | Windows 11 Home Single Language `10.0.26300` |
| IP | `AGENT-IP` (different segment from the manager — see the note in §5) |
| Agent | Wazuh Agent 4.14.11, enrolled as `ThinkBook` (ID `001`) |
| Telemetry | Security (4624/4625) + Sysmon64 + `Microsoft-Windows-PowerShell/Operational` (centralized via `windows-endpoints/agent.conf`) |
| Status | `active`, last keep-alive recorded in the dashboard |

### 3.3 `ubuntu-suricata` — Network Guard *(Phase 2, installed)*

| Item | Value |
| :--- | :--- |
| Hostname | `suricata` (user: `suricata`) |
| OS | Ubuntu 24.04.5 LTS |
| IP | `SENSOR-IP` (different segment — see the note in §5) |
| Interface | Single `ens33` (+ `lo`) visible in `ip -br a` |
| Suricata | `8.0.8 RELEASE`, IDS mode, `active (running)`; `suricata-update`: 69,727 rules loaded, **53,745 enabled**; `suricata -T` passed on `ens33` |
| Agent | Wazuh Agent 4.14.11, ID `002`, `linux-sensor` group, status `active` |
| Forwarding | `/var/log/suricata/eve.json` → manager **proven in both directions** (rules `100207` outbound & `100208` inbound triggered) — see [11 §7](11-suricata-linux-sensor.md) |

The original two-NIC plan (management and mirror/span) is not yet proven by the available screenshots (only `ens33` is visible) — see [11 · Suricata Network Sensor](11-suricata-linux-sensor.md).

### 3.4 Host CLI — Autonomous Red Team *(Phase 3)*

The OpenCode AI CLI runs from the host, executes controlled MITRE ATT&CK playbooks against the endpoint victim, and the results are then correlated in the dashboard.

---

## 4. Data Flow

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

## 5. Network Notes

- The manager is on `SUBNET-MANAGER` and the Windows agent on `SUBNET-ENDPOINT`. This is a consequence of the VM network modes (different NAT/bridged setups) and remains valid as long as the agent can reach the manager on `1514/tcp`.
- The Linux sensor (`SENSOR-IP`, interface `ens33`) is on yet another virtual network segment. The `ip -br a` screenshot shows only one non-loopback interface — mirror/span mode for observing traffic between other VMs is not yet proven.
- For a cleaner lab, placing all nodes on a single host-only segment (e.g. `192.168.56.0/24`) is recommended so firewall rules can be restricted per subnet.

> **Address masking.** `SIEM-IP`, `AGENT-IP`, `SENSOR-IP`, `SUBNET-MANAGER`, and `SUBNET-ENDPOINT` are placeholders. The real lab addresses were replaced so the repository is safe to share; the screenshots that show them ([`14`](../images/14-dashboard-overview.png), [`15`](../images/15-dashboard-menu.png), [`17`](../images/17-agent-windows-active.png), [`24`](../images/24-suricata-rules-update.png), [`25`](../images/25-suricata-config-test-ens33.png), [`27`](../images/27-agents-suricata-active.png)) have been masked.

---

## 6. Lab Threat Model

| Asset | Simulated Threat | Detection Source |
| :--- | :--- | :--- |
| Windows endpoint | Encoded PowerShell execution (T1059.001) | Sysmon Event ID 1, PowerShell 4104 |
| Windows endpoint | System command discovery (T1082) | Sysmon Event ID 1 |
| Network | Port scanning / service discovery (T1046), large data transfer (T1048/T1105) | Suricata + EVE *(both directions `100207`/`100208` proven)* |
| SIEM server | Unauthorized dashboard access | UFW + auth logs |

---

## 7. Limitations

- Single-node (not a cluster) — no redundancy.
- Self-signed dashboard certificate (normal for a lab).
- Alerts in the first 24 hours came from administrative activity, not targeted attacks.
- No VLAN segmentation; isolation relies on the host virtual network.

---

⬅️ [Back to README](../README.md) · ➡️ [02 · Wazuh Server Installation](02-instalasi-wazuh-server.md)
