# 10 · Custom Detection Rules & Endpoint Policy (Phase 2)

Ten custom detection rules are mapped to MITRE ATT&CK. A centralized endpoint policy is also applied through Sysmon, PowerShell, and real-time FIM. All rules have been compiled and are run by `wazuh-analysisd` 4.14.11. Seven rules are proven to generate real alerts; the remaining rules have not yet triggered. On that basis, Phase 2 detection engineering is in progress, with the known gaps still recorded.

---

## 1. Summary

| Aspect | Value |
| :--- | :--- |
| Number of rules | 10 (`100201`–`100210`) |
| Levels | 8 – 12 |
| MITRE techniques | T1078, T1110, T1110.001, T1105, T1048, T1059.001 |
| Telemetry sources | Windows Security, sshd, FIM/syscheck, Suricata EVE, Sysmon Event ID 1 |
| Rule location | `/var/ossec/etc/rules/local_rules.xml` |
| Endpoint policy | `/var/ossec/etc/shared/windows-endpoints/agent.conf` |
| Files in the repo | [`configs/local_rules.xml`](../configs/local_rules.xml) · [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf) |

The detection themes were chosen around **three exfiltration/initial access patterns** that are realistic in a small lab:

1. **Activity outside working hours** — interactive/RDP/SSH logins outside 18:00–07:59 and on weekends.
2. **Brute force** — repeated failed logins, correlated within a time window.
3. **Large data movement** — files > 10 MB on the endpoint and flows > 10 MB on the network, plus CLI transfer utilities and encoded PowerShell.

---

## 2. Rule Matrix

| ID | Level | Scenario | Source | MITRE | Test status |
| :--- | :-: | :--- | :--- | :--- | :--- |
| `100201` | 10 | Windows Interactive/RDP login outside working hours | `60106` (Security 4624) | T1078 | ✅ **proven** |
| `100202` | 10 | Windows Interactive/RDP login on a weekend | `60106` | T1078 | ⏳ `<weekday>` condition; test day = Tuesday |
| `100203` | 10 | Successful Linux SSH login outside working hours | `5715` (sshd) | T1078 | ✅ **proven** — 2026-12-16 09:51 WIB, level 10 |
| `100204` | 8 | Single failed login outside working hours | `authentication_failed` group | T1110 | ✅ **proven** — ×2 on 2026-12-16 09:50 WIB, level 8 |
| `100205` | 12 | Brute force ≥ 5 failures / 2 minutes outside working hours | `100204` correlation | T1110.001 | ⏳ requires ≥ 5 `100204` in 120 s; the test only made 2 failed attempts |
| `100206` | 10 | New file > 10 MB on the endpoint (FIM) | `554` (syscheck) | T1105 | ⚠️ parent rule `554` proven, rule not yet triggered |
| `100207` | 12 | Outbound upload > 10 MB | `86600` (Suricata flow) | T1048 | ✅ **proven** |
| `100208` | 10 | Inbound download > 10 MB | `86600` (Suricata flow) | T1105 | ✅ **proven** |
| `100209` | 10 | Execution of `curl`/`wget`/`certutil`/`bitsadmin` | `61603` (Sysmon ID 1) | T1105 | ✅ **proven** |
| `100210` | 12 | Encoded PowerShell / hidden window | `61603` (Sysmon ID 1) | T1059.001 | ✅ **proven** |

> "Proven" means an alert with that rule ID actually appeared in the dashboard — see [§6](#6-simulation--verification-results).

---

## 3. Rule Design

### 3.1 PCRE2, not the default regex engine

Every field that uses regex is given `type="pcre2"`:

```xml
<field name="win.eventdata.commandLine" type="pcre2">(?i)(-enc|-encodedcommand|-w\s+hidden|-windowstyle\s+hidden)</field>
```

The reason: the `wazuh-analysisd` engine recompiles the ruleset at startup. POSIX regex (the default) does not support *lookaround*, `\s`, or inline flags such as `(?i)` the way PCRE does. Without `type="pcre2"`, a rule can pass `verify-agent-conf` but will never match.

### 3.2 Correlation, not just single-event matching

Rule `100205` does not search for a pattern in the log; it **counts occurrences of another rule**:

```xml
<rule id="100205" level="12" frequency="5" timeframe="120">
  <if_matched_sid>100204</if_matched_sid>
</rule>
```

This separates a *signal* (one failed login, level 8) from an *incident* (brute force, level 12) — the same pattern used by Wazuh's built-in ruleset, so alerts do not flood the analyst.

### 3.3 Time context as a signal enhancer

`<time>18:00 - 07:59</time>` and `<weekday>weekends</weekday>` raise the alert level only at suspicious times. The same login during working hours does not generate an alert.

> **Important note:** `<time>` is evaluated using the **manager's** timezone, not the endpoint's. If the manager runs on UTC while lab activity is in WIB (UTC+7), the 18:00–07:59 window shifts by 7 hours. Verify with `timedatectl` before relying on time-based rules.

---

## 4. Centralized Endpoint Policy

`/var/ossec/etc/shared/windows-endpoints/agent.conf`:

```xml
<agent_config>
  <!-- Windows Security Event Log (Logon/Logoff 4624, Failed Logon 4625) -->
  <localfile>
    <location>Security</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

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

Real-time FIM (`realtime="yes"`) on `Downloads` and `Public` was chosen because both directories are common paths for *droppers* and user downloads. `check_all="yes"` is required so the size attribute is reported — rule `100206` matches the `Size: <number>` string from the syscheck event.

### 4.1 The `Security` Channel: From Local Override to Centralized

Initially, the `agent.conf` block above did **not** collect the `Security` channel, so event `4624` never reached the manager and rules `100201`/`100202` could not trigger. The channel was therefore first enabled directly in the endpoint's `ossec.conf` (`C:\Program Files (x86)\ossec-agent\ossec.conf`) as a local *override* — and that is how rule `100201` was proven to trigger (§6.2):

```xml
<localfile>
  <location>Security</location>
  <log_format>eventchannel</log_format>
</localfile>
```

Local override procedure run on the endpoint (elevated):

```powershell
Copy-Item "C:\Program Files (x86)\ossec-agent\ossec.conf" `
          "C:\Program Files (x86)\ossec-agent\ossec.conf.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
# tambahkan blok <localfile>Security</localfile> sebelum </ossec_config>
Restart-Service WazuhSvc
```

Two technical notes from the real deployment:

1. **Write the file as ASCII without a BOM.** The Wazuh agent rejects a BOM-marked `ossec.conf` with `ERROR: (1226): Error reading XML file ... line 0`. `Out-File`/`Set-Content` in PowerShell 5.1 write a UTF-8 BOM by default — use `[IO.File]::WriteAllText($path, $xml, [Text.ASCIIEncoding]::new())`.
2. **A local override is technical debt, not the final solution.** Local configuration is not centrally managed and will be lost if the agent is reinstalled.

**Current status: centralized.** The manager's `windows-endpoints/agent.conf` now contains the `Security` block as its first entry (screenshot [`33`](../images/33-windows-endpoints-agent-conf.png); full contents in [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf)), and `verify-agent-conf` reports OK for all three groups (screenshot [`32`](../images/32-verify-agent-conf-ok.png)). The Part 2 documentation states that the duplicate `Security` entry in the ThinkBook's local `ossec.conf` has been removed to eliminate `WARNING: (1958): Log file 'Security' is duplicated`, and the agent was indeed recorded as *stopped → started* at 16:02 after the policy change (screenshot [`36`](../images/36-thinkbook-agent-restart-events.png)) — the removal itself has not been proven with an `ossec.log` screenshot, so if the duplication warning appears again, check the local block first.

Verification that the channel is actually being read (`C:\Program Files (x86)\ossec-agent\ossec.log`):

```text
INFO: (1951): Analyzing event log: 'Security'
```

---

## 5. Deployment Procedure

```bash
# 1. Backup konfigurasi lama
sudo cp /var/ossec/etc/rules/local_rules.xml /var/ossec/etc/rules/local_rules.xml.bak
sudo cp /var/ossec/etc/shared/windows-endpoints/agent.conf \
        /var/ossec/etc/shared/windows-endpoints/agent.conf.bak

# 2. Pastikan kepemilikan file
sudo chown wazuh:wazuh /var/ossec/etc/rules/local_rules.xml \
                        /var/ossec/etc/shared/windows-endpoints/agent.conf

# 3. Validasi sintaks ruleset dan shared config
sudo /var/ossec/bin/wazuh-analysisd -t
sudo /var/ossec/bin/verify-agent-conf

# 4. Muat ulang manager
sudo systemctl restart wazuh-manager
sudo systemctl status wazuh-manager --no-pager
```

This order matters: `wazuh-analysisd -t` compiles the entire ruleset **before** the service is restarted. If one tag is wrong, validation fails and the manager keeps running with the old ruleset — rather than going down entirely.

---

## 6. Simulation & Verification Results

All testing was performed **from the endpoint side**, on the Windows 11 endpoint (`ThinkBook`) — no event injection or rule changes on the Wazuh server were used to elicit alerts.

### 6.1 Sysmon Simulation → `100209` / `100210`

```powershell
# 1. File 12 MB di folder Downloads -> target rule 100206
fsutil file createnew "$env:USERPROFILE\Downloads\confidential_export_12MB.zip" 12582912

# 2. Utilitas transfer CLI -> target rule 100209
curl.exe -I https://example.com

# 3. PowerShell ter-encode -> target rule 100210
$payload = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("Write-Output 'SOC-Lab-Validation-Test'"))
powershell.exe -EncodedCommand $payload
```

**Rules loaded on the manager** — 10 rules in the `local,soc_lab,custom_rules` groups, all tagged with MITRE:

![Custom rules list](../images/18-custom-rules-list.png)

**Real alerts in the dashboard** — 8 events, including two custom rules and one built-in level 15 rule:

![Custom rule alerts](../images/19-custom-rule-alerts.png)

| Time | Rule | Level | Description | Source |
| :--- | :-: | :-: | :--- | :--- |
| 13:39:09 | `92213` | 15 | Executable file dropped in folder commonly used by malware | Sysmon FileCreate |
| 13:39:09 | `100210` | 12 | SOC Critical: Encoded or Hidden PowerShell Execution | Sysmon ID 1 |
| 13:38:56 | `100209` | 10 | SOC Alert: File Transfer Utility Executed (`curl.exe`) | Sysmon ID 1 |
| 13:38:05 | `503` | 3 | Wazuh agent started | — |

**Threat Hunting per agent** — filter `agent.id: 001`:

![Threat hunting by agent](../images/20-threat-hunting-agent.png)

**Repeat testing** — the `rule.id: 100210` filter shows the alert triggered consistently on every execution, alongside `92213` (level 15) and `92058`:

![Custom rules timeline](../images/23-custom-rules-timeline.png)

### 6.2 Interactive Logon Simulation → `100201`

Rule `100201` cannot be triggered artificially by writing a log entry, because `if_sid 60106` only reacts to a real `4624` event from Windows Security. What was done:

```powershell
# user sementara + logon interaktif nyata (CreateProcessWithLogonW -> LogonType 2)
New-LocalUser -Name 'soc_lab_test' -Password (ConvertTo-SecureString $pass -AsPlainText -Force)
$cred = New-Object System.Management.Automation.PSCredential($user, (ConvertTo-SecureString $pass -AsPlainText -Force))
Start-Process -FilePath "$env:windir\System32\cmd.exe" -ArgumentList '/c','ping -n 15 127.0.0.1 >nul' -Credential $cred -WindowStyle Hidden
```

Event generated (read directly from the `Security` channel): `4624`, `LogonType=2`, `targetUserName=soc_lab_test`, `SourceIP=::1` at **14:15:45 WIB**.

Because the manager runs on **UTC**, that time is equivalent to **07:15 UTC** — still inside the `<time>18:00 - 07:59</time>` window. The alert therefore appeared:

![Rule 100201 alert](../images/22-rule-100201-logon-alert.png)

| Time (WIB) | Rule | Level | Description |
| :--- | :-: | :-: | :--- |
| 14:15:45 | `100201` | 10 | SOC Alert: Windows Interactive/RDP Login Outside Working Hours by soc_lab_test on ThinkBook |
| 14:15:57 | `60111` | 8 | User account disabled or deleted |
| 14:15:57 | `60160` | 5 | Domain Users Group Changed |

> The last two alerts are the expected *noise* from creating and then deleting the temporary user. This shows that `Security` channel collection works in full, not just for one event ID.

After the screenshot was taken, the `soc_lab_test` user was deleted and `ossec.conf.bak-*` was kept as a rollback path to the original state.

**Re-check after centralization.** Once the `Security` block was managed centrally and the agent restarted (16:02), a genuine interactive logon on **2026-12-16 at 09:17 WIB** again triggered `100201` twice (alongside `67023`/`67028`), confirming that `4624` events still reach the manager ([`39`](../images/39-rule-100201-logon-recheck.png)).

### 6.3 Real-Time FIM → Parent Rule `554`

The `windows-endpoints` group `agent.conf` has been received by the endpoint: FIM reports activity in `Downloads` with no additional agent-side configuration.

![FIM recent events](../images/21-fim-events-downloads.png)

| Time | Path | Action | Rule | Level |
| :--- | :--- | :--- | :-: | :-: |
| 14:00:06 | `c:\users\zekrima\downloads\wazuh_custom_detection_policies.docx` | added | `554` | 5 |
| 14:00:06 | `c:\users\zekrima\downloads\wazuh_custom_detection_policies.docx` | modified | `550` | 7 |
| 14:00:05 | `c:\users\zekrima\downloads\unconfirmed 3951.crdownload` | modified / deleted | `550` / `553` | 7 |
| 14:00:04 | `c:\users\zekrima\downloads\762a85f7-....tmp` | deleted | `553` | 7 |

This proves two things: **the group policy really reached the agent**, and **real-time FIM works**. Rule `100206` itself did not match, however, because the test file was only 41 KB — well below the 10 MB threshold (`Size: [1-9]\d{7,}`). The status of `100206` is therefore **parent rule proven, rule not yet triggered**, not "FIM is not working".

### 6.4 Suricata Flow → `100207` (Linux Sensor)

From the sensor VM (`suricata`, agent `002`), a 12 MB file transfer via `scp` to the manager (`SIEM-IP:22`) triggered the outbound rule **twice** — the first evidence of a complete network processing path:

```bash
dd if=/dev/urandom of=/tmp/test_12MB.bin bs=1M count=12 status=none
scp /tmp/test_12MB.bin sistema@SIEM-IP:/tmp/uploaded_12MB.bin
```

![Rule 100207 triggered from the sensor](../images/31-rule-100207-outbound-alert.png)

| Time (dashboard) | Rule | Level | Description |
| :--- | :-: | :-: | :--- |
| 15:25:15 | `100207` | 12 | Large Outbound Data Upload (> 10 MB) from `SENSOR-IP` to `SIEM-IP`:22 |
| 15:25:31 | `100207` | 12 | (same) |
| 15:26:56 | `86601` | 3 | Suricata: Alert - SURICATA STREAM excessive retransmissions (built-in) |

`100207` matches on the EVE event's `flow.bytes_toserver` (`86600`), so the Suricata → `eve.json` → agent `002` → manager → ruleset chain is proven end to end for the outbound direction. The inbound direction followed one second later: `100208` was recorded at 15:28:02 for the same session's 12 MB return transfer — just after the first screenshot was taken (15:28:01) — and became visible on re-filtering ([`37`](../images/37-rule-100208-inbound-alert.png); details in [11 §7](11-suricata-linux-sensor.md)).

### 6.5 Linux SSH Logins → `100203` / `100204`

On **16 December 2026 at 09:50–09:51 WIB** (02:50–02:51 UTC) the SSH test was repeated while the manager's `<time>18:00 - 07:59</time>` window was open. From the lab host to the sensor, two failed logins were followed by one successful login — all genuine `sshd`/PAM events from agent `002` (`suricata`), with no rule changes:

| Time (WIB) | Rule | Level | Description |
| :--- | :-: | :-: | :--- |
| 09:50:52 | `100204` | 8 | SOC Alert: Failed Login Attempt Outside Working Hours on suricata |
| 09:50:54 | `100204` | 8 | SOC Alert: Failed Login Attempt Outside Working Hours on suricata |
| 09:51:00 | `100203` | 10 | SOC Alert: Linux SSH Login Outside Working Hours from `REDACTED-IP` on suricata |
| 09:51:16 | `5501`/`5502`/`5402` | 3 | PAM session opened/closed, sudo to ROOT (corroborating auth telemetry) |

![Linux SSH rules 100203 and 100204 triggered](../images/40-rule-100203-100204-ssh-alerts.png)

Both custom rules therefore match real SSH telemetry, and the parent chain `5715` → `100203` / `authentication_failed` → `100204` is proven. Rule `100205` did **not** fire: it correlates at least five `100204` events within 120 seconds, and this test only produced two failed attempts. The source address in the rule description is masked.

### Interpretation

1. **The Sysmon → Wazuh chain is proven end to end.** Rule `92213` (level 15) is part of Wazuh's built-in ruleset and can only trigger if a Sysmon *file creation* event actually reaches the manager. This closes the Phase 1 uncertainty, which rested only on "agent active" evidence.
2. **Seven custom rules triggered without adjustment.** `100201`, `100203`, `100204`, `100207`, `100208`, `100209`, and `100210` matched on real endpoint/sensor telemetry, indicating that the PCRE2 regexes, field names (`win.eventdata.*`, `flow.*`), and chosen `if_sid` values are correct.
3. **Alert levels are proportionate.** Encoded PowerShell and logons outside working hours received levels 12/10 (medium–high), while administrative events such as user creation stayed at levels 5–8.
4. **The time condition works in both directions.** `100201` triggered at 07:15 UTC because it was outside working hours; the same logon during working hours would not generate an alert. Conversely, `100202` stayed silent because the day was Tuesday — evidence that `<weekday>` is actually evaluated, not ignored.
5. **The "custom rules" line is no longer just a configuration claim.** All of the evidence above comes from events generated by the endpoint, not from injection on the server.

---

## 7. Limitations & Technical Notes

| Item | Impact | Action |
| :--- | :--- | :--- |
| The `Security` channel is now collected centrally via `agent.conf` | If the local block is still present, events may be sent twice (`WARNING (1958)`) | Confirm the local block in the endpoint `ossec.conf` is actually removed; verify via `ossec.log` |
| `100202` not yet triggered | `<weekday>weekends</weekday>` gate; test day = Tuesday | Repeat the logon simulation on Saturday/Sunday, or test for 2 minutes with a temporary `<weekday>` and then restore it |
| `100203`/`100204` proven, `100205` not yet triggered | SSH success/failure rules fired on 2026-12-16; `100205` needs ≥ 5 `100204` within 120 s, but only 2 failed attempts were made | Repeat ≥ 5 failed logins within 2 minutes inside the `18:00–07:59` UTC window, filter `rule.id: 100205` |
| EVE forwarding proven in both directions | Rules `100207` & `100208` triggered ✅; single-NIC mirror visibility remains the limit | Prove mirror/span mode if inter-VM coverage is wanted — see [11](11-suricata-linux-sensor.md) |
| FIM active, `100206` not yet triggered | The 10 MB threshold was not exceeded (test file 41 KB) | Repeat `fsutil file createnew` at 12 MB, wait for the `554` event |
| Manager timezone | `<time>` can shift | Align the manager TZ with activity time |
| 10 MB threshold | Can trigger alerts on legitimate downloads (ISOs, installers) | Adjust to 50–100 MB if noise increases |

> Rule `100202` was deliberately not changed just so it could be shown today. Temporarily changing `<weekday>` would produce a screenshot that *looks* correct but does not represent the configuration actually deployed — an honest ⏳ status until the weekend is better.

---

## 8. Lessons Learned

- **Validation ≠ working.** `wazuh-analysisd -t` only proves the XML is valid. A rule is only truly proven once an alert with that ID appears in the dashboard.
- **Field names are a hidden source of failure.** `win.eventdata.*` is only populated if the Windows event channel decoder processes the event; one wrong dot and the rule will never trigger.
- **Test with small-scale attack simulation, not assumptions.** The three PowerShell commands above are enough to separate "rule is wrong" from "telemetry is not arriving".
- **Test from the original source.** A `4624`-based rule cannot be proven with `wazuh-logtest`, which ignores the manager clock, and it is not ethical to trigger it "artificially" by changing the rule on the server. A real interactive logon on the endpoint produces evidence of the same strength without touching production.
- **Correct telemetry can still fail to match.** FIM triggered and the `554` event arrived, but `100206` stayed silent because the size threshold was not exceeded. "No alert" does not automatically mean "rule is broken" — check its parent rule first.
- **Layered detection needs explicit dependencies.** Writing Suricata rules before EVE forwarding was proven is technical debt — recorded, not claimed as complete. That debt is now paid for **both directions** (`100207` + `100208` proven).

---

⬅️ [09 · Evidence Matrix](09-evidence-matrix.md) · ➡️ [11 · Suricata & Linux Sensor](11-suricata-linux-sensor.md) · 🏠 [README](../README.md)
