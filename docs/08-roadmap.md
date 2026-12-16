# 08 · Phase 2 Implementation Record

Phase 1 is complete: the SIEM is running, the firewall is active, and the endpoint is monitored. Phase 2 detection engineering is implemented and proven: 7 custom rules trigger on real endpoint, network, and Linux SSH telemetry. This document contains verifiable completion criteria.

---

## Phase 2 — Network Visibility and Detection Engineering (complete)

### 2.1 Deploy `ubuntu-suricata` — ✅ installed & proven (both directions)

Implementation details: **[11 · Suricata Network Sensor & Linux Agent](11-suricata-linux-sensor.md)**.

| Step | Command / Action | Completion Criteria | Status |
| :--- | :--- | :--- | :---: |
| VM provisioning | Ubuntu Server, 2 vCPU / 2 GB, NIC `ens33` | `suricata -T` runs and agent `002` is active | ✅ |
| Install Suricata | Suricata `8.0.8 RELEASE` | Version proven from `suricata -T` output | ✅ |
| Ruleset update | `sudo suricata-update` | Ruleset written & active | ✅ 69,727 loaded, **53,745 active** |
| Interface configuration | `interface: ens33` in `/etc/suricata/suricata.yaml` (`sed eth0→ens33`) | `suricata -T -c ...` is valid | ✅ configuration test passed, 0 rules failed |
| Run the service | `sudo systemctl enable --now suricata` | `active (running)` | ✅ `active (running)` since 07:37:13 UTC, PID 27865 |
| Verify EVE | `tail -f /var/log/suricata/eve.json` | `flow`/`alert` events appear | ✅ Flow events proven through to the dashboard (`100207`/`100208` + `86601`) |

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

Seven proven custom rules are loaded on the manager and documented in **[10 · Custom Rules](10-custom-detection-rules.md)**.

| Rule | Technique | Source | Status |
| :--- | :--- | :--- | :--- |
| `100201` Logon outside working hours | T1078 | Security `60106` | ✅ alert triggered (proven, level 10) |
| `100209` CLI transfer utility | T1105 | Sysmon ID 1 | ✅ alert triggered (proven) |
| `100210` Encoded PowerShell | T1059.001 | Sysmon ID 1 | ✅ alert triggered (proven) |
| `100203` Successful SSH outside working hours | T1078 | sshd `5715` | ✅ alert triggered 2026-12-16 09:51 WIB (proven, level 10) |
| `100204` Failed login outside working hours | T1110 | `authentication_failed` | ✅ alert triggered ×2 on 2026-12-16 09:50 WIB (proven, level 8) |
| `100207` Outbound upload > 10 MB | T1048 | Suricata flow `86600` | ✅ alert triggered ×2 from a 12 MB `scp` transfer (level 12) |
| `100208` Inbound download > 10 MB | T1105 | Suricata flow `86600` | ✅ alert triggered (level 10, 15:28:02) |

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

---

## Definition of "Done" for This Project

The project is considered complete when:

1. The three layers (endpoint, network, SIEM) are connected and verified through real events.
2. Every claim in the README has screenshot or terminal-output evidence.

---

⬅️ [07 · Troubleshooting](07-troubleshooting.md) · ➡️ [09 · Evidence Matrix](09-evidence-matrix.md)
