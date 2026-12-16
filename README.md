# 🛡️ Hybrid SOC Lab — Wazuh SIEM + Sysmon (Phase 1 & 2)

> A Security Operations Center (SOC) lab built from scratch: a centralized SIEM server on Ubuntu Server, deep Windows 11 endpoint telemetry through Sysmon, hardened firewall controls, and centralized agent group management. Everything runs in a virtual environment on a single laptop.

![Wazuh](https://img.shields.io/badge/Wazuh-4.14.11-3C6EB4)
![Ubuntu](https://img.shields.io/badge/Ubuntu_Server-24.04_LTS-E95420?logo=ubuntu&logoColor=white)
![Windows](https://img.shields.io/badge/Windows_11-Sysmon_64-0078D4?logo=windows&logoColor=white)
![Suricata](https://img.shields.io/badge/Suricata-8.0.8-E95420)
![Firewall](https://img.shields.io/badge/Firewall-UFW_5_rules-2E7D32)
![MITRE](https://img.shields.io/badge/MITRE_ATT%26CK-mapped-B71C1C)
![Phase](https://img.shields.io/badge/Phase_1-Completed-success)
![Phase 2](https://img.shields.io/badge/Phase_2-Detection_Engineering-blue)
![Rules](https://img.shields.io/badge/Custom_rules-10_live_%C2%B7_7_firing-B71C1C)
![License](https://img.shields.io/badge/License-MIT-yellow)

---

## 📌 Summary

A self-built SOC lab with a single **Wazuh 4.14.11** node (Indexer, Manager, Filebeat, and Dashboard) on **Ubuntu Server 24.04 LTS**. The server is hardened with **UFW** and collects host telemetry from a **Windows 11** endpoint running **Sysmon64** (SwiftOnSecurity profile) and the Wazuh agent.

This project focuses on the part of SOC engineering that tutorials often skip: **failure modes**. A disk filling up during installation, a problematic LVM layout, firewall port requirements, XML/BOM corruption on the Windows agent, and password policy validation quirks are all documented, together with the commands actually run and their terminal output.

**Status:** Phase 1 is complete and verified. Phase 2 (detection engineering) is in progress: 10 custom rules are live and 7 of them are proven to trigger, the Linux Suricata sensor (agent `002`) is active, and `eve.json` forwarding to Wazuh is proven in both directions through rules `100207` and `100208`. The custom SSH rules `100203`/`100204` are now also proven on real `auth.log` telemetry. Known gaps remain documented: `100202`, `100205`, and `100206` are not yet triggered, and Suricata still uses a single NIC without a mirror. AI-based attack simulation remains in scope for Phase 3.

---

## 🎯 Verified Results

| Metric | Value | Evidence |
| :--- | :--- | :--- |
| SIEM stack running | 3/3 services `active (running)` — Indexer, Manager, Dashboard | [screenshot](images/11-service-wazuh-indexer.png) |
| Clean installation time (retry) | ± 45 minutes (02:47 → 03:32) | [screenshot](images/07-install-services-selesai.png) |
| Root storage after remediation | 24 GB → **48 GB** (live, without reboot) | ⚠️ [`df -h` screenshot not yet available](docs/09-evidence-matrix.md) |
| Firewall ports opened | 5 rules (22, 123/udp, 443, 1514, 1515) + IPv6 | [screenshot](images/10-ufw-status-numbered.png) |
| Endpoints monitored | 2 **active** agents — Windows 11 (`001`) + Linux sensor (`002`) | [screenshot](images/27-agents-suricata-active.png) |
| Network sensor (Suricata) | 8.0.8 `active (running)`, 53,745 rules enabled, configuration test passed on `ens33`; rules `100207`/`100208` proven to trigger | [screenshot](images/37-rule-100208-inbound-alert.png) |
| SSH brute-force test | 8× controlled failed logins → built-in alerts `5763` + `5551` (level 10) from agent `002` | [screenshot](images/34-brute-force-sshd-alerts.png) |
| Alerts in the first 24 hours | 319 events (131 medium, 188 low) | [screenshot](images/14-dashboard-overview.png) |
| Custom detection rules | 10 rules live (`100201`–`100210`), 7 proven to trigger | [screenshot](images/40-rule-100203-100204-ssh-alerts.png) |
| File Integrity Monitoring | Real-time on `Downloads` & `Public` (events `550`/`553`/`554`) | [screenshot](images/21-fim-events-downloads.png) |

---

## 🏗️ Architecture

```mermaid
flowchart TB
    subgraph ATK["🔴 Attacker Layer — Phase 3 (planned)"]
        AI["OpenCode AI CLI<br/>MITRE ATT&CK playbooks"]
    end

    subgraph NET["🟢 Network Guard — Phase 2 (installed · eve ✅)"]
        SUR["ubuntu-suricata (host: suricata)<br/>Ubuntu 24.04.5 + Suricata 8.0.8<br/>53.745 rules enabled · eve.json → 100207/100208"]
    end

    subgraph END["🟠 Endpoint Victim — Phase 1 (done)"]
        WIN["Windows_sysmon<br/>Windows 11 + Sysmon64<br/>Wazuh Agent 4.14.11"]
    end

    subgraph SIEM["🔵 Central SIEM & XDR — Phase 1 (done)"]
        MGR["endpointserver · SIEM-IP<br/>Ubuntu Server 24.04 LTS<br/>Wazuh 4.14.11 All-in-One"]
    end

    AI -.->|"attack simulation"| END
    AI -.->|"attack simulation"| NET
    WIN ==>|"1514/tcp · eventchannel"| MGR
    SUR ==>|"1514/tcp · EVE JSON"| MGR
```

Legend: **solid** lines = implemented & verified · **dashed** lines = Phase 2–3 roadmap.

### Node Specifications

| Node | OS | Role | Stack | Status |
| :--- | :--- | :--- | :--- | :--- |
| **`endpointserver`**<br/>`SIEM-IP` | Ubuntu Server 24.04 LTS | Centralized SIEM and XDR | Wazuh 4.14.11 all-in-one, 48 GB LVM, UFW | ✅ Active |
| **`Windows_sysmon`**<br/>`AGENT-IP` | Windows 11 Home 26300 | Endpoint victim | Sysmon64 (SwiftOnSecurity), Wazuh Agent 4.14.11 | ✅ Active |
| **`ubuntu-suricata`**<br/>`SENSOR-IP` (hostname `suricata`) | Ubuntu 24.04.5 LTS | Network IDS | Suricata 8.0.8 (53,745 rules enabled, `ens33`), Wazuh Agent `002` in group `linux-sensor` | ✅ Active · EVE proven both directions |
| **Host CLI** | Host OS | Autonomous red team | OpenCode AI CLI | ⏳ Phase 3 |

> `SIEM-IP`, `AGENT-IP`, and `SENSOR-IP` are placeholders — the real IP addresses have been masked throughout the documentation and in the screenshots that show them.

> The topology follows the *"$0 SOC Lab — 4 VM, one laptop"* pattern ([reference](images/reference/referensi-diagram-soc-lab.jpeg)), modified: the Kali Linux VM is replaced by the OpenCode AI CLI to save ±2 CPU / 4 GB RAM.

---

## 📁 Repository Structure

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
│   ├── linux-sensor-agent.conf        # eve.json proven both directions (100207/100208)
│   └── sysmon/README.md
├── scripts/
│   ├── 00-install-wazuh-server.sh
│   ├── 01-hardening-ufw.sh
│   ├── 02-enroll-windows-agent.ps1
│   ├── 03-install-sysmon.ps1
│   └── 04-ssh-failed-login-test.ps1  # uji 100204/100205 (gerbang jendela UTC)
├── laporan/
│   └── laporan-implementasi.md   # Format siap Word
├── images/                       # 37 screenshots + 2 reference diagrams
├── LICENSE
└── .gitignore
```

---

## 🔧 Implementation Flow

| # | Stage | Summary | Documentation |
| :-: | :--- | :--- | :--- |
| 1 | **Wazuh Server Installation** | All-in-one deployment of `wazuh-indexer`, `wazuh-manager`, `filebeat`, `wazuh-dashboard` v4.14.11 | [docs/02](docs/02-instalasi-wazuh-server.md) |
| 2 | **Disk / LVM Remediation** | Installation failed with `No space left on device` → live LVM expansion 24 GB → 48 GB | [docs/03](docs/03-troubleshooting-lvm.md) |
| 3 | **UFW Hardening** | Open 443/1514/1515, verify rules, rotate admin credentials | [docs/04](docs/04-hardening-ufw.md) |
| 4 | **Agent Groups** | `windows-endpoints` & `linux-sensor` groups + centralized `agent.conf` | [docs/05](docs/05-agent-groups-dan-telemetri.md) |
| 5 | **Endpoint Instrumentation** | Sysmon64 + Wazuh Agent on Windows 11, corrupted `ossec.conf` repaired | [docs/06](docs/06-windows-sysmon-agent.md) |
| 6 | **Network Sensor (Suricata)** | Suricata 8.0.8 + 53,745-rule ruleset enabled on the Linux VM (`ens33`), configuration test passed | [docs/11](docs/11-suricata-linux-sensor.md) |
| 7 | **Linux Agent** | Wazuh Agent `002` on the sensor, `linux-sensor` group, status `active` | [docs/11](docs/11-suricata-linux-sensor.md) |

### 1 · Wazuh Server Installation

```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
sudo bash ./wazuh-install.sh -a
```

![Wazuh installation](images/02-install-wazuh-indexer-manager.png)

### 2 · Disk Troubleshooting — `No space left on device`

Installation stopped at the dashboard stage: the virtual disk was 50 GB, but Ubuntu's default LVM allocated only **24 GB** to root. This was fixed live, without a reboot:

```bash
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
```

![Installation failed due to a full disk](images/05-install-gagal-no-space.png)

### 3 · Firewall & Hardening

```bash
sudo ufw allow 443/tcp    # Dashboard
sudo ufw allow 1514/tcp   # Agent → Manager
sudo ufw allow 1515/tcp   # Enrollment agent
sudo ufw reload && sudo ufw status numbered
```

![UFW rules](images/09-ufw-rules-applied.png)

### 4 · Centralized Telemetry

`/var/ossec/etc/shared/windows-endpoints/agent.conf` collects the two Windows channels with the richest detection signal:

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

### 5 · Windows 11 Endpoint

![Windows agent active](images/17-agent-windows-active.png)

Agent `ThinkBook` (Windows 11) is enrolled and **active**, sending events to the manager at `SIEM-IP`. The dashboard detected **Defense Evasion** tactics within the first 24 hours — the first sign that endpoint telemetry was actually reaching the manager and being analyzed.

---

## 🔍 Phase 2 — Detection Engineering

Ten custom rules (`100201`-`100210`) are mapped to MITRE ATT&CK. A centralized endpoint policy with real-time FIM is also in place. **Seven rules are proven to trigger**: three from simulations on the Windows endpoint (`100201`, `100209`, `100210`), two from the Suricata network sensor (`100207`, `100208`), and two Linux SSH rules (`100203`, `100204`). The remaining rules are not yet triggered, and their status is recorded in the table below.

| ID | Level | Scenario | MITRE | Test |
| :--- | :-: | :--- | :--- | :---: |
| `100201` | 10 | Windows Interactive/RDP login outside working hours | T1078 | ✅ |
| `100202` | 10 | Windows Interactive/RDP login on a weekend | T1078 | ⏳ |
| `100203` | 10 | Successful Linux SSH login outside working hours | T1078 | ✅ |
| `100204` | 8 | Single failed login outside working hours | T1110 | ✅ |
| `100205` | 12 | Brute force ≥ 5× / 2 minutes | T1110.001 | ⏳ |
| `100206` | 10 | New file > 10 MB on the endpoint (FIM) | T1105 | ⚠️ |
| `100207` | 12 | Outbound upload > 10 MB (Suricata flow) | T1048 | ✅ |
| `100208` | 10 | Inbound download > 10 MB (Suricata flow) | T1105 | ✅ |
| `100209` | 10 | Execution of `curl`/`wget`/`certutil`/`bitsadmin` | T1105 | ✅ |
| `100210` | 12 | Encoded PowerShell / hidden window | T1059.001 | ✅ |

![Custom rules list](images/18-custom-rules-list.png)

**Alert evidence** — rule `100210` (level 12), rule `100209` (level 10), and built-in rule `92213` (level 15) triggered from a single simulation session:

![Custom rule alerts](images/19-custom-rule-alerts.png)

> Alert `92213` matters: that rule can only trigger if **Sysmon file-creation** events actually reach the manager — proof of the end-to-end processing pipeline, not merely an "active" agent.

**Real Logon Type 2 → `100201`.** No event injection on the server: the `Security` channel was enabled on the endpoint, then a genuine interactive logon was performed (`LogonType=2`, with a temporary user deleted immediately afterwards). The alert triggered at 14:15:45 WIB — equivalent to 07:15 UTC, inside the manager's `18:00–07:59` window:

![Rule 100201 alert](images/22-rule-100201-logon-alert.png)

**Re-validated after the policy change.** On 16 December 2026 at 09:17 WIB a genuine interactive logon by the regular user on `ThinkBook` triggered `100201` twice (alongside `67023`/`67028`), confirming that the centralized `Security` channel still delivers `4624` events after the agent restart:

![Rule 100201 recheck](images/39-rule-100201-logon-recheck.png)

**Real-time FIM is active.** Events `550`/`553`/`554` appear on `Downloads` with no additional agent configuration — a sign that the `windows-endpoints` group policy has been received. Rule `100206` itself did not match because the test file was 41 KB, far below the 10 MB threshold:

![FIM events](images/21-fim-events-downloads.png)

Implementation, deployment procedure, and limitations analysis: [docs/10-custom-detection-rules.md](docs/10-custom-detection-rules.md)

### 🛡️ Network Guard — Suricata + Linux Agent

The Linux sensor VM (`suricata`, Ubuntu 24.04.5 LTS) now runs **Suricata 8.0.8** (`active (running)` since 07:37:13 UTC). `suricata-update` loaded 69,727 distribution rules with **53,745 enabled**. The interface points to `ens33`, and `suricata -T` passed (0 failed rules). On the same VM, **Wazuh Agent 4.14.11** is active as agent `002` in the `linux-sensor` group — the dashboard now shows two `active` agents.

![Suricata configuration test](images/25-suricata-config-test-ens33.png)

![Two active agents](images/27-agents-suricata-active.png)

**EVE pipeline evidence (outbound).** A 12 MB `scp` transfer test from the sensor to the manager triggered custom rule `100207` (level 12) **twice**, alongside built-in Suricata rule `86601` — meaning `eve.json` events are proven to be collected by agent `002`, decoded by the manager, and matched against the ruleset:

![Rule 100207 triggered](images/31-rule-100207-outbound-alert.png)

**Inbound direction too.** The return transfer triggered `100208` (level 10) at 15:28:02 — one second *after* the screenshot above was taken (15:28:01), so it only became visible on a later re-filter:

![Rule 100208 triggered](images/37-rule-100208-inbound-alert.png)

> ⚠️ **Note:** only one NIC (`ens33`) is visible on the sensor, so traffic visibility is limited until mirror/span mode is proven. Layer-by-layer evidence details are in [docs/11](docs/11-suricata-linux-sensor.md).

**SSH brute-force test.** Eight controlled failed login attempts against the sensor triggered built-in alerts `5763` (*sshd: brute force*, level 10) and `5551` (PAM *repeated login failures*, level 10) from agent `002` — Linux `auth.log` telemetry is proven to arrive and be recognized by the ruleset. That first test ran outside the manager's `<time>` window (09:00 UTC), so the custom rules stayed silent:

![sshd brute-force alerts](images/34-brute-force-sshd-alerts.png)

**Custom SSH rules proven.** The test was repeated on 16 December 2026 at 09:50–09:51 WIB, inside the `18:00–07:59` UTC window: two failed logins triggered `100204` (level 8) and one successful login triggered `100203` (level 10) from agent `002`. `100205` did not fire because it requires at least five `100204` events within 120 seconds, and only two failures were made:

![Linux SSH rules 100203 and 100204 triggered](images/40-rule-100203-100204-ssh-alerts.png)

---

## 🧪 Troubleshooting Matrix

| # | Symptom | Root Cause | Solution |
| :-: | :--- | :--- | :--- |
| 1 | `HTTP/2 403` when downloading the installer | Wrong filename (`wazuh-installer.sh`) | Use the official name `wazuh-install.sh` |
| 2 | `write (28: No space left on device)` | Default LVM allocated only 24 GB of the 50 GB disk | `lvextend -l +100%FREE` + `resize2fs` → 48 GB |
| 3 | Admin password rejected by the script | The script's regex only accepts the symbols `.*+?-` (rejects `@`, `$`) | Switch to a valid symbol combination |
| 4 | `WazuhSvc` fails to start, `(1226) line 0` | `ossec.conf` empty / UTF-16 BOM encoded | Rewrite with `-Encoding ascii`, re-enroll via `agent-auth.exe` |

Full details with terminal output: [docs/07-troubleshooting.md](docs/07-troubleshooting.md)

---

## ⚠️ Known Gaps and Roadmap

Transparent status matters more than exaggerated claims:

- [x] SIEM server active + HTTPS dashboard
- [x] UFW active with 5 rules (IPv4 + IPv6)
- [x] Windows 11 endpoint sending telemetry
- [x] **Custom detection rules** — 10 rules live, 7 proven to trigger (Phase 2)
- [x] **Real-time FIM** on `Downloads` & `Public` — group policy received by the agent
- [x] **`Security` channel** — active; rule `100201` proven to trigger (level 10)
- [x] **Centralized `Security` channel** — now in `windows-endpoints/agent.conf` ([screenshot](images/33-windows-endpoints-agent-conf.png)); `agent.conf` verification for all three groups OK ([screenshot](images/32-verify-agent-conf-ok.png))
- [ ] **Rule `100202`** — needs a Saturday/Sunday logon for alert evidence
- [ ] **Rule `100205`** — needs ≥ 5 failed logins within 2 minutes inside the manager time window; `100204` is proven
- [ ] **Rule `100206`** — needs a file > 10 MB to cross the FIM threshold
- [ ] **Formal agent group verification** — the dashboard already shows `ThinkBook` in `default` + `windows-endpoints` and `suricata` in `linux-sensor` ([screenshot 27](images/27-agents-suricata-active.png)); `agent_groups -s/-l` output has no screenshot yet
- [x] **Suricata installed** — 8.0.8, 53,745 rules enabled, configuration test passed on `ens33` (Phase 2)
- [x] **Linux agent `002`** — active, `linux-sensor` group, enrolled in the dashboard (Phase 2)
- [x] **`eve.json` forwarding (both directions)** — rules `100207` (outbound) and `100208` (inbound) proven to trigger from agent `002` ([screenshot](images/37-rule-100208-inbound-alert.png))
- [ ] **Attack simulation** with the OpenCode AI CLI + cross-layer alert correlation (Phase 3)

Details: [docs/08-roadmap.md](docs/08-roadmap.md) · Evidence status per claim: [docs/09-evidence-matrix.md](docs/09-evidence-matrix.md)

---

## 🚀 Quick Reproduction

```bash
# 1. Server (Ubuntu 24.04, min. 4 CPU / 8 GB RAM / 50 GB disk)
sudo bash scripts/00-install-wazuh-server.sh

# 2. Firewall
sudo bash scripts/01-hardening-ufw.sh

# 3. Windows 11 (PowerShell as Administrator)
powershell -ExecutionPolicy Bypass -File .\scripts\02-enroll-windows-agent.ps1
powershell -ExecutionPolicy Bypass -File .\scripts\03-install-sysmon.ps1
```

> The scripts are a *reference implementation* for an isolated lab — read them before running them.

---

## 🧠 Skills Demonstrated

`SIEM Deployment` · `Wazuh / XDR` · `Detection Engineering` · `MITRE ATT&CK Mapping` · `PCRE2 Rule Writing` · `Network IDS (Suricata)` · `EVE JSON Pipeline` · `Linux Administration (Ubuntu Server)` · `LVM & Storage Troubleshooting` · `Firewall Hardening (UFW)` · `Windows Event Telemetry` · `Sysmon Configuration` · `File Integrity Monitoring` · `Log Pipeline & Agent Management` · `Incident Documentation`

---

## ⚖️ Disclaimer

All activity in this project was carried out in a self-managed, isolated lab environment, using personally owned assets, solely for educational and research purposes. The IP addresses, hostnames, and credentials visible in the screenshots are valid only within this internal lab and are neither valid nor applicable outside it. **IP addresses have been masked**: `SIEM-IP`, `AGENT-IP`, and `SENSOR-IP` are placeholders, link-local addresses in the screenshots have been masked, and the screenshots showing them have likewise been masked. Never test or run these techniques against any system or network without explicit written permission.

## 📄 License

[MIT](LICENSE) © 2026 Zekrima Rizka
