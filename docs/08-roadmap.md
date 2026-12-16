# 08 · Phase 2 & 3 Roadmap

Phase 1 is complete: the SIEM is running, the firewall is active, and the endpoint is monitored. Phase 2 detection engineering is in progress: 7 of 10 custom rules are proven to have triggered an alert. Known gaps are still recorded honestly, including the remaining rules that have not yet triggered and Suricata still using a single NIC without a mirror. This document contains verifiable completion criteria, not just a wish list.

---

## Phase 2 — Network Visibility and Detection Engineering (in progress)

### 2.1 Deploy `ubuntu-suricata` — ✅ installed & proven (both directions)

Implementation details: **[11 · Suricata Network Sensor & Linux Agent](11-suricata-linux-sensor.md)**.

| Step | Command / Action | Completion Criteria | Status |
| :--- | :--- | :--- | :---: |
| VM provisioning | Ubuntu Server, 2 vCPU / 2 GB, 2 NICs (management and mirror) | `ip a` shows two interfaces | ⚠️ 2 CPUs proven (`suricata -T`); only `ens33` (+`lo`) is visible — mirror NIC not yet proven |
| Install Suricata | Suricata `8.0.8 RELEASE` | Version proven from `suricata -T` output | ✅ (no screenshot of the installation command) |
| Ruleset update | `sudo suricata-update` | Ruleset written & active | ✅ 69,727 loaded, **53,745 active** |
| Interface configuration | `interface: ens33` in `/etc/suricata/suricata.yaml` (`sed eth0→ens33`) | `suricata -T -c ...` is valid | ✅ configuration test passed, 0 rules failed |
| Run the service | `sudo systemctl enable --now suricata` | `active (running)` | ✅ `active (running)` since 07:37:13 UTC, PID 27865 |
| Verify EVE | `tail -f /var/log/suricata/eve.json` | `flow`/`alert` events appear | ✅ Flow events proven through to the dashboard (`100207`/`100208` + `86601`); the `tail` command is outside the screenshot frame |

### 2.2 Wazuh Integration — ✅ COMPLETE

Target reference copy: [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf) (actual group name: `linux-sensor`, singular).

```xml
<!-- /var/ossec/etc/shared/linux-sensor/agent.conf -->
<agent_config>
  <localfile>
    <log_format>json</log_format>
    <location>/var/log/suricata/eve.json</location>
  </localfile>
  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/auth.log</location>
  </localfile>
</agent_config>
```

Completion criteria: a Suricata alert appears in the dashboard with `decoder.name: json` and a Suricata rule ID. **Met in both directions**: a 12 MB transfer via `scp` triggered `100207` (outbound, level 12) and `100208` (inbound, level 10) from agent `002` — see [11 §7](11-suricata-linux-sensor.md).

### 2.3 Custom Rules (`local_rules.xml`) — ✅ COMPLETE

10 rules (`100201`–`100210`) are loaded on the manager and documented in **[10 · Custom Rules](10-custom-detection-rules.md)**.

| Rule | Technique | Source | Status |
| :--- | :--- | :--- | :--- |
| `100201` Logon outside working hours | T1078 | Security `60106` | ✅ alert triggered (proven, level 10) |
| `100209` CLI transfer utility | T1105 | Sysmon ID 1 | ✅ alert triggered (proven) |
| `100210` Encoded PowerShell | T1059.001 | Sysmon ID 1 | ✅ alert triggered (proven) |
| `100202` Weekend logon | T1078 | Security `60106` | ⏳ `<weekday>` condition; test on Saturday/Sunday |
| `100206` File > 10 MB (FIM) | T1105 | syscheck `554` | ⚠️ parent rule `554` proven; this rule has not yet triggered |
| `100203` Successful SSH outside working hours | T1078 | sshd `5715` | ✅ alert triggered 2026-12-16 09:51 WIB (proven, level 10) |
| `100204` Failed login outside working hours | T1110 | `authentication_failed` | ✅ alert triggered ×2 on 2026-12-16 09:50 WIB (proven, level 8) |
| `100205` Brute force ≥ 5 / 2 min outside working hours | T1110.001 | `100204` correlation | ⏳ needs ≥ 5 `100204` within 120 s; the test made only 2 failed attempts |
| `100207` Outbound upload > 10 MB | T1048 | Suricata flow `86600` | ✅ alert triggered ×2 from a 12 MB `scp` transfer (level 12) |
| `100208` Inbound download > 10 MB | T1105 | Suricata flow `86600` | ✅ alert triggered (level 10, 15:28:02) |

Remaining detection engineering work:

- [x] The `Security` channel is now centralized in the `windows-endpoints` group `agent.conf` (screenshot [`33`](../images/33-windows-endpoints-agent-conf.png)); remaining: confirm the local block on the endpoint is actually removed to avoid duplication
- [ ] Evidence of a `100202` alert from a weekend logon
- [x] Evidence of `100204` — triggered ×2 (level 8) on 2026-12-16 at 09:50 WIB inside the manager time window
- [ ] Evidence of `100205` — repeat ≥ 5 failed logins within 2 minutes between 01:00–14:59 WIB (the manager time window in UTC)
- [ ] Trigger `100206` with a file > 10 MB
- [ ] *System Discovery* (T1082) and *Network Service Discovery* (T1046) rules
- [x] Test the successful-Linux-SSH rule (`100203`) — triggered 2026-12-16 09:51 WIB (level 10) from agent `002`
- [ ] Use `wazuh-logtest` as a ruleset unit test before deployment

The real implementation (not an example) is in [`configs/local_rules.xml`](../configs/local_rules.xml):

```xml
<rule id="100210" level="12">
  <if_sid>61603</if_sid>
  <field name="win.eventdata.image" type="pcre2">(?i)powershell\.exe$</field>
  <field name="win.eventdata.commandLine" type="pcre2">(?i)(-enc|-encodedcommand|-w\s+hidden|-windowstyle\s+hidden)</field>
  <description>SOC Critical: Encoded or Hidden PowerShell Execution on $(win.system.computer)</description>
  <mitre><id>T1059.001</id></mitre>
</rule>
```

### 2.4 Dashboard and Reporting

- [ ] Custom dashboard: top rules, agent health, MITRE heat map
- [ ] Scheduled daily report (PDF) via Wazuh reporting
- [ ] Alert delivery to email/Slack for level ≥ 12

---

## Phase 3 — Purple Team Automation (Planned)

### 3.1 Autonomous Attack Simulation

Replace the Kali Linux VM with the **OpenCode AI CLI** on the host:

| Aspect | Plan |
| :--- | :--- |
| Playbook | Recon → Discovery → Execution → Persistence (controlled) |
| Targets | `Windows_sysmon` (endpoint) and `ubuntu-suricata` (network) |
| Guardrails | All execution only to lab IPs; no outbound internet access |
| Output | Execution log + timestamps for correlation with Wazuh alerts |

Completion criteria: one scenario generates alerts from **two** sources (Sysmon + Suricata) with close timestamps, proven in the dashboard.

### 3.2 Detection Coverage Matrix

- [ ] Map simulated MITRE techniques → rules that triggered an alert
- [ ] Calculate *coverage percentage* per tactic
- [ ] Document gaps (techniques without rules)

### 3.3 Active Response

- [ ] Isolate the endpoint via `firewall-drop` on a high-level rule
- [ ] Verify that isolation does not break the management path

---

## Remaining Technical Work (Phase 1 Debt)

| Item | Priority | Notes |
| :--- | :--- | :--- |
| Re-verify the `windows-endpoints` agent group | Medium | The dashboard now shows `windows-endpoints` + `linux-sensor`; no formal `agent_groups -s/-l` screenshot yet |
| Screenshots of `agent_groups -l` and `verify-agent-conf` | High | Completes the Stage 4 evidence |
| Screenshots of `df -h` before & after LVM | Medium | Quantitative evidence of the resize |
| Restrict UFW rules to the lab subnet | Medium | Currently `ALLOW IN Anywhere` |
| Dashboard certificate from an internal CA | Low | Removes the browser warning |
| Manager configuration backup (`/var/ossec/etc`) | Medium | No backup strategy yet |

---

## Definition of "Done" for This Project

The project is considered complete when:

1. The three layers (endpoint, network, SIEM) are connected and verified through real events.
2. Every claim in the README has screenshot or terminal-output evidence.
3. At least one end-to-end attack scenario is fully documented: execution → alert → analysis → response.

---

⬅️ [07 · Troubleshooting](07-troubleshooting.md) · ➡️ [09 · Evidence Matrix](09-evidence-matrix.md)
