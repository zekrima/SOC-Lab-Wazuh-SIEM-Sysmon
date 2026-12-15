# 05 · Centralized Agent Groups & Telemetry Policy

Goal: separate log collection policy between **Windows endpoints** and the **Linux sensor**, so configuration does not need to be touched individually on each agent.

---

## 1. Concept

Wazuh supports *centralized configuration*: the `agent.conf` file inside a group directory is pushed to all agents that belong to that group. Changes on the manager take effect immediately, without logging in to the endpoint.

```text
/var/ossec/etc/shared/
├── default/agent.conf
├── windows-endpoints/agent.conf
└── linux-sensor/agent.conf   # nama aktual di dashboard: tunggal, bukan linux-sensors
```

---

## 2. Creating the Groups

```bash
sudo /var/ossec/bin/agent_groups -a -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -a -g linux-sensor -q
sudo /var/ossec/bin/agent_groups -l
```

Verify the directories were created:

```bash
ls -l /var/ossec/etc/shared/
```

---

## 3. `windows-endpoints` Policy

File: `/var/ossec/etc/shared/windows-endpoints/agent.conf`

```xml
<agent_config>
  <!-- Windows Security Event Log (Logon/Logoff 4624, Failed Logon 4625) -->
  <localfile>
    <location>Security</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <!-- Sysmon Operational Telemetry (SwiftOnSecurity Config):
       Event ID 1, 3, 11, 12/13, 22 -->
  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <!-- PowerShell Operational Logging: script block 4104 (T1059.001) -->
  <localfile>
    <location>Microsoft-Windows-PowerShell/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <syscheck>
    <disabled>no</disabled>
    <directories check_all="yes" realtime="yes">C:\Users\*\Downloads</directories>
    <directories check_all="yes" realtime="yes">C:\Users\Public</directories>
  </syscheck>
</agent_config>
```

Ready-to-use copy (matching the actual content on the manager, screenshot [`33`](../images/33-windows-endpoints-agent-conf.png)): [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf). The history of the `Security` channel — from local override to centralized configuration — is documented in [10 §4.1](10-custom-detection-rules.md).

Why these channels:

| Channel | Detection value |
| :--- | :--- |
| Security | Events 4624 (logon) / 4625 (failed logon) — source for custom rules `100201`/`100202` |
| Sysmon/Operational | Event ID 1 (process creation), 3 (network), 11 (file creation), 12/13 (registry), 22 (DNS query) |
| PowerShell/Operational | Event ID 4104 (script block) — key to detecting encoded payloads |

### 3.1 `linux-sensor` Policy

File: `/var/ossec/etc/shared/linux-sensor/agent.conf` — reference copy: [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf).

```xml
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

> The actual group name is **`linux-sensor`** (singular), as shown in the dashboard — the initial documentation wrote `linux-sensors`. Forwarding of `eve.json` is **proven to occur** (the `100207` alert was triggered from agent `002`), and this shared file is proven to exist and be valid on the manager (`verify-agent-conf: OK` for all three groups, screenshot [`32`](../images/32-verify-agent-conf-ok.png)). The `auth.log` block is the PAM/sshd telemetry source proven in the brute-force test — see [11 §7](11-suricata-linux-sensor.md).

---

## 4. Syntax Validation

```bash
sudo /var/ossec/bin/verify-agent-conf
```

Expected output:

```text
verify-agent-conf: Verifying [etc/shared/default/agent.conf]
verify-agent-conf: Verifying [etc/shared/windows-endpoints/agent.conf]
verify-agent-conf: Verifying [etc/shared/linux-sensor/agent.conf]
verify-agent-conf: OK
```

If there is an XML error, the tool points to the file and line — always run it before restarting the manager. The output above is now **proven in practice** (screenshot [`32`](../images/32-verify-agent-conf-ok.png)), including validation of the `linux-sensor` group.

---

## 5. Applying to Agents

At enrollment, specify the group:

```powershell
agent-auth.exe -m SIEM-IP -A Windows_sysmon -G windows-endpoints
```

Or move an already-registered agent:

```bash
sudo /var/ossec/bin/agent_groups -a -i 001 -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -s -i 001
```

After a group change, restart the agent on the Windows side so the new `agent.conf` is pulled:

```powershell
Restart-Service WazuhSvc
```

---

## 6. Verification Status (Important)

In the Phase 1 screenshot, agent `001` (`ThinkBook`) was still recorded in the **`default`** group:

![Active agent, default group](../images/17-agent-windows-active.png)

However, in Phase 2 there is strong evidence that the group policy **did reach** the endpoint: real-time FIM on `C:\Users\*\Downloads` reported events `550`/`553`/`554`, even though the `<syscheck>` block exists only in `windows-endpoints/agent.conf` — not in the agent's local `ossec.conf`.

![FIM events in Downloads](../images/21-fim-events-downloads.png)

**Next update:** the agent list in the dashboard now shows `ThinkBook` (ID `001`) in the `default` **and** `windows-endpoints` groups, and the `suricata` sensor (ID `002`) in the `linux-sensor` group — both `active`:

![Two active agents with groups](../images/27-agents-suricata-active.png)

This closes the substance of the membership gap: the intended groups are genuinely in use. The only remaining item is formal evidence from the manager CLI:

```bash
sudo /var/ossec/bin/agent_groups -s -i 001
sudo /var/ossec/bin/agent_groups -s -i 002
```

Expected result: `001` → `windows-endpoints`, `002` → `linux-sensor`. The formal status remains ⚠️ until a screenshot of this command exists — see [09 · Evidence Matrix](09-evidence-matrix.md).

> Do not claim completion before the output of the command above actually shows the intended group. This principle applies to all documentation in this repo — see [09 · Evidence Matrix](09-evidence-matrix.md).

**Note on the `Security` channel.** This channel was initially enabled locally in the endpoint's `ossec.conf` so event `4624` could be tested. It is now centralized in the `windows-endpoints` group's `agent.conf`. The history of that change is documented in [10 · Custom Rules §4.1](10-custom-detection-rules.md).

---

## 7. Lessons Learned

- `agent.conf` does **not** automatically apply to an agent that is only in the `default` group.
- `verify-agent-conf` prevents the manager from failing to restart because of one incorrect XML tag.
- A group change ≠ an agent name change. Name (`ThinkBook`, `suricata`) and group (`windows-endpoints`, `linux-sensor`) are two different attributes in the dashboard. An agent can also belong to more than one group at the same time (`001` is now in `default` + `windows-endpoints`).
- The group name spelling must match the registration exactly: the initial documentation wrote `linux-sensors`; the actual registration uses `linux-sensor`.

---

⬅️ [04 · UFW](04-hardening-ufw.md) · ➡️ [06 · Windows & Sysmon](06-windows-sysmon-agent.md)
