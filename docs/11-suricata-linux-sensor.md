# 11 · Suricata Network Sensor & Linux Agent (Phase 2)

The Linux network sensor (`suricata`, Ubuntu 24.04.5 LTS) runs **Suricata 8.0.8** with the Emerging Threats ruleset. The same sensor runs **Wazuh Agent 4.14.11**, registered as agent `002` in the `linux-sensor` group. This section proves the sensor installation and configuration, and `eve.json` forwarding to the manager in **both directions** — rules `100207` (outbound) and `100208` (inbound) are both proven to trigger. Suricata still uses a single NIC without a mirror, so that limitation remains recorded as a known gap.

> Addresses in the screenshots are masked: `SENSOR-IP` for the Linux sensor, `AGENT-IP` for the Windows endpoint, and the link-local `fe80::…` address is masked because it is derived from the virtual adapter MAC.

---

## 1. Summary

| Aspect | Value |
| :--- | :--- |
| Hostname / user | `suricata` / `suricata` |
| OS (dashboard) | Ubuntu 24.04.5 LTS |
| Suricata | `8.0.8 RELEASE`, `SYSTEM` mode, IDS engine; `active (running)` since 07:37:13 UTC, PID 27865, ±437 MB |
| Ruleset | 69,727 rules loaded by `suricata-update`; **53,745 enabled** in the written file |
| Interface | Single `ens33` (+ `lo`) — see §3 |
| Wazuh Agent | `4.14.11-1`, agent ID `002`, `linux-sensor` group |
| Dashboard | `active`, cluster node `node01` |
| EVE forwarding | ✅ Proven in both directions — rules `100207` (outbound) & `100208` (inbound) triggered (§7) |

---

## 2. Ruleset — `suricata-update`

The screenshot shows `suricata-update` loading the per-protocol distribution files (`app-layer-events`, `decoder-events`, `dhcp-events`, `dns-events`, `files`, `http-events`, `tls-events`, etc.), then:

```text
Loaded 69727 rules.
Disabled 16 rules.
Enabled 0 rules.
Modified 0 rules.
Dropped 0 rules.
Enabled 136 rules for flowbit dependencies.
Creating directory /var/lib/suricata/rules.
Backing up current rules.
Writing rules to /var/lib/suricata/rules/suricata.rules: total: 69727; enabled: 53745
Writing /var/lib/suricata/rules/classification.config
Testing with suricata -T.
Done.
```

![suricata-update rules loaded](../images/24-suricata-rules-update.png)

The two different numbers are normal and **must not be conflated**:

- **69,727** = total rules loaded from the distribution source.
- **53,745** = rules actually written in an enabled state to `/var/lib/suricata/rules/suricata.rules` after default disables and flowbit dependencies.

The package installation command (`apt install …`) and the Suricata 8.0.8 repository source are not visible in the screenshot — this section documents only the steps that are actually proven.

---

## 3. Interface — `ens33`

```bash
suricata@suricata:~$ ip -br a
lo       UNKNOWN  127.0.0.1/8 ::1/128
ens33    UNKNOWN  SENSOR-IP/24 metric 100 fe80::REDACTED/64
```

The default configuration used `eth0`, which was changed to the VM's actual interface name:

```bash
sudo sed -i 's/interface: eth0/interface: ens33/g' /etc/suricata/suricata.yaml
```

![ens33 interface and configuration test](../images/25-suricata-config-test-ens33.png)

> **Important limitation.** Only one non-loopback interface (`ens33`) is visible — the original two-NIC plan (management and mirror/span) is **not proven** by this screenshot. Without a mirror/span port, Suricata on a single NIC mainly sees traffic addressed to/from the sensor itself, not traffic between other VMs. This limits its detection value until a mirror topology is actually proven (e.g. `tcpdump -i ens33` or a virtual switch span configuration).

---

## 4. Configuration Validation — `suricata -T`

```bash
sudo suricata -T -c /etc/suricata/suricata.yaml -v
```

Key output (15 Dec 2026, 07:32:54 UTC):

| Check | Result |
| :--- | :--- |
| Version & mode | Suricata `8.0.8 RELEASE`, `SYSTEM` mode, `IDS` engine by default |
| CPU | `CPUs/cores online: 2` |
| Outputs | `fast.log`, `eve.json`, `stats.log` initialized |
| Rule files | `1 rule files processed. 53745 rules successfully loaded, 0 rules failed, 0 rules skipped` |
| Signatures | `53750 signatures processed` — 1.320 IP-only, 4.555 packet payload, 47.638 application layer, 111 decoder-event only |
| Conclusion | `Configuration provided was successfully loaded. Exiting.` |

Next command in the same screenshot:

```bash
sudo systemctl enable --now suricata
```

The prompt returned without error, and the status was then confirmed in §4.1.

![Suricata configuration test and enable](../images/25-suricata-config-test-ens33.png)

### 4.1 Service Status — `active (running)`

```bash
sudo systemctl status suricata
```

The screenshot shows: `Loaded: …/suricata.service; enabled`, **`Active: active (running) since Tue 2026-12-15 07:37:13 UTC`**, Main PID `27865 (Suricata-Main)`, 8 tasks, Memory 437.4M (peak 437.8M), CPU 1m14.281s, running `/usr/bin/suricata --af-packet -c /etc/suricata/suricata.yaml --pidfile /run/suricata.pid --user suricata --group suricata`. The systemd log confirms `Engine started` (threads W: 2, FM: 1, FR: 1).

![Suricata service active](../images/28-suricata-service-active.png)

---

## 5. Wazuh Agent on the Linux Sensor

```bash
Setting up wazuh-agent (4.14.11-1) ...
sudo systemctl daemon-reload
sudo systemctl enable wazuh-agent
sudo systemctl start wazuh-agent
sudo systemctl status wazuh-agent
```

Proven results:

- Unit: `/usr/lib/systemd/system/wazuh-agent.service`, `enabled`
- Status: `active (running) since Tue 2026-12-15 07:43:40 UTC`
- Processes: `wazuh-execd`, `wazuh-agentd`, `wazuh-syscheckd`, `wazuh-logcollector`
- Resources at the time of the screenshot: 32 tasks, 25.8 MB memory

![Linux Wazuh agent active](../images/26-wazuh-agent-linux-active.png)

The agent package installation method (repository/exact command) is not visible in the screenshot; what is proven is that package `4.14.11-1` is installed and the service is active.

---

## 6. Dashboard Registration

The dashboard now shows **2 `active` agents**:

| ID | Name | IP (masked) | Group | OS | Version | Status |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- |
| `001` | `ThinkBook` | `AGENT-IP` | `default`, `windows-endpoints` | Windows 11 Home SL 10.0.26300.10251 | v4.14.11 | active |
| `002` | `suricata` | `SENSOR-IP` | `linux-sensor` | Ubuntu 24.04.5 LTS | v4.14.11 | active |

![List of two active agents](../images/27-agents-suricata-active.png)

Two points are closed by this screenshot:

1. **The Linux agent is genuinely registered** as `002` — the prerequisite for Linux host telemetry (including SSH rules `100203`–`100205`) now exists. Rules `100203`/`100204` were later proven to trigger; `100205` still awaits a ≥ 5-failure burst (see [§7.3](#73-linux-ssh-login-test--100203--100204)).
2. **`ThinkBook` is now also recorded in the `windows-endpoints` group** (in addition to `default`). The older dashboard screenshot only showed `default`; the membership evidence is now much stronger, although a formal `agent_groups -s -i 001` screenshot is still not available.

> The group name in use is **`linux-sensor`** (singular), as shown in the dashboard. Early documents planned `linux-sensors` (plural) — the correct nomenclature follows the actual registration: see [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf).

---

## 7. `eve.json` Integration with Wazuh — ✅ PROVEN (both directions)

The three previously separate layers of evidence are now satisfied for **both** directions:

| Layer | Evidence | Status |
| :--- | :--- | :--- |
| 1. `eve.json` populated with events | `stats` lines from `eve.json` are visible in the screenshot; the `alert`/`flow` configuration was verified via `grep` on `suricata.yaml` | ✅ (the `tail` command is outside the screenshot frame) |
| 2. Agent collects `eve.json` | Suricata alerts from agent `002` reached the dashboard (layer 3); the shared `linux-sensor/agent.conf` file exists and is valid on the manager (`verify-agent-conf: OK`, screenshot [`32`](../images/32-verify-agent-conf-ok.png)), containing eve.json + `auth.log` per the Part 2 documentation | ✅ |
| 3. Manager matches the event | Custom rules `100207` (outbound, level 12) and `100208` (inbound, level 10) triggered, plus built-in Suricata rule `86601`, from the `suricata` agent | ✅ |

Output configuration verification and the health of both services:

```bash
sudo grep -A 15 "types:" /etc/suricata/suricata.yaml | grep -E "alert|flow"
sudo systemctl is-active suricata wazuh-agent   # active / active
```

![eve alert/flow configuration and is-active](../images/29-suricata-eve-config-active.png)

### 7.1 12 MB Transfer Simulation → Rule `100207`

Testing was performed from the Linux sensor itself, with controlled transfers in both directions (12 MB via `scp` to manager port 22 — exactly the pattern rule `100207` detects):

```bash
# initial attempt: curl to port 8888 failed (no server) -> 0 bytes, no trigger
dd if=/dev/urandom of=/tmp/test_12MB.bin bs=1M count=12 status=none
ls -lh /tmp/test_12MB.bin        # 12M
scp /tmp/test_12MB.bin sistema@SIEM-IP:/tmp/uploaded_12MB.bin      # upload  100% 12MB 1.1MB/s
scp sistema@SIEM-IP:/tmp/uploaded_12MB.bin /tmp/downloaded_12MB.bin # download 100% 12MB 2.4MB/s
```

![12MB transfer test via scp](../images/30-suricata-scp-12mb-transfer-test.png)

Dashboard results (`suricata` agent, dashboard display time):

| Time | Rule | Level | Description |
| :--- | :-: | :-: | :--- |
| 15:26:56 | `86601` | 3 | Suricata: Alert - SURICATA STREAM excessive retransmissions |
| 15:25:31 | `100207` | 12 | SOC Critical: Large Outbound Data Upload (> 10 MB) Detected from `SENSOR-IP` to `SIEM-IP`:22 |
| 15:25:15 | `100207` | 12 | SOC Critical: Large Outbound Data Upload (> 10 MB) Detected from `SENSOR-IP` to `SIEM-IP`:22 |
| 15:23:23 | `5501`/`5502`/`5402` | 3 | PAM session opened/closed, sudo to ROOT (Linux auth telemetry) |

![Rule 100207 triggered](../images/31-rule-100207-outbound-alert.png)

Two points are shown by this screenshot:

1. **The EVE processing path is complete end to end for the outbound direction.** `100207` can only match on the `flow.bytes_toserver` field of an EVE event decoded by the manager — so the Suricata → `eve.json` → Wazuh Agent `002` → Manager → ruleset chain is proven to run, not merely configured. The built-in rule `86601` (Suricata decoder family) also triggered as corroboration.
2. **Linux auth telemetry also arrives.** PAM (`5501`/`5502`) and sudo (`5402`) alerts from the same agent prove that Linux host authentication log collection works — the prerequisite for SSH rules `100203`–`100205`, which were later proven for `100203`/`100204` in [§7.3](#73-linux-ssh-login-test--100203--100204).

Required collection configuration (repo copy: [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf)):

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

> ✅ **Inbound is proven too (`100208`).** In the first screenshot (§7.1, taken at 15:28:01) the inbound alert was not yet visible — the event was in fact recorded at **15:28:02**, one second after the screenshot was taken (flow flushing is not instantaneous). A later screenshot shows `100208` (level 10) for the same session's 12 MB return transfer, alongside `100207` (15:27:44) in the same view. Lesson: do not declare a rule dead from a single screenshot — wait, then re-filter.

![Rule 100208 triggered](../images/37-rule-100208-inbound-alert.png)

The IP address and SSH host key fingerprint in the transfer screenshot are masked (`SIEM-IP`, `FP-REDACTED`).

### 7.2 SSH Brute-Force Test → Built-in Alerts `5763`/`5551`

Eight SSH login attempts with a **deliberately wrong** password were made from a lab host to the sensor (`SENSOR-IP:22`) within ±50 seconds (16:00 WIB). All attempts were rejected (`Access denied`) — the purpose of this test was to generate failed-login telemetry, not to guess real credentials.

Dashboard results (`suricata` agent, 325 hits in the screenshot range):

| Time | Rule | Level | Description |
| :--- | :-: | :-: | :--- |
| 16:01:16 | `5762` | 4 | sshd: connection reset |
| 16:01:02 | `5763` | 10 | sshd: brute force trying to get access to the system. Authentication failed. |
| 16:01:00 | `5551` | 10 | PAM: Multiple failed logins in a small period of time. |
| 16:00:20–16:00:54 | `5760`/`5503` | 5 | sshd: authentication failed. / PAM: User login failed. (repeated per attempt) |

![sshd brute-force alerts](../images/34-brute-force-sshd-alerts.png)

**Honest interpretation.** This proves that Linux failed-login telemetry reaches the manager and that the built-in ruleset **recognizes the brute-force pattern** (`5763` + `5551`, both level 10). The **custom** rules `100204`/`100205`, however, did **not** trigger in this test: the test was performed at 09:00 UTC, outside the manager's (UTC) `<time>18:00 - 07:59</time>` window. Repeating the same 5–8 attempts at 01:00–14:59 WIB would test that custom time condition legitimately — without changing any rule. A scheduled repeat is available in [`scripts/04-ssh-failed-login-test.ps1`](../scripts/04-ssh-failed-login-test.ps1) (guarded by a UTC window gate inside the script; registered to run at 01:05 WIB).

### 7.3 Linux SSH Login Test → `100203` / `100204`

That repeat was executed on **16 December 2026 at 09:50–09:51 WIB** and did produce custom alerts: `100204` fired twice (level 8) and `100203` once (level 10) from agent `002`, while `100205` stayed silent because only two failed attempts were made — below its 5-in-120-seconds correlation threshold.

![Linux SSH rules 100203 and 100204 triggered](../images/40-rule-100203-100204-ssh-alerts.png)

Dashboard results (agent `002` `suricata`, dashboard display time):

| Time (WIB) | Rule | Level | Description |
| :--- | :-: | :-: | :--- |
| 09:50:52 | `100204` | 8 | SOC Alert: Failed Login Attempt Outside Working Hours on suricata |
| 09:50:54 | `100204` | 8 | SOC Alert: Failed Login Attempt Outside Working Hours on suricata |
| 09:51:00 | `100203` | 10 | SOC Alert: Linux SSH Login Outside Working Hours from `REDACTED-IP` on suricata |
| 09:51:16 | `5501`/`5502`/`5402` | 3 | PAM session opened/closed, sudo to ROOT |

This proves both custom SSH rules against real `auth.log` telemetry and confirms that the `5715` → `100203` and `authentication_failed` → `100204` parent chains are correct. It does **not** prove `100205`: that rule counts at least five `100204` events in 120 seconds, and this test only generated two failures. The source address in the rule description is masked.

---

## 8. Limitations

| Item | Impact | Action |
| :--- | :--- | :--- |
| Single NIC (`ens33`) visible | Inter-node traffic may not be visible to the sensor | Prove the network mode; add a mirror/span NIC if needed |
| Flow alerts flush late | `100208` was recorded at 15:28:02 — one second after the previous screenshot | Do not declare a rule dead from a single screenshot; wait, then re-filter |
| `eve.json` configuration mechanism | The shared file is proven to exist and be valid (`verify-agent-conf: OK`); its actual contents per the Part 2 documentation (eve.json + auth.log) have not been `cat`-ed directly on the manager | Screenshot of `cat …/linux-sensor/agent.conf` on the manager if content evidence is wanted |
| Custom rule `100205` not yet triggered | `100204` is now proven ×2 (2026-12-16), but `100205` needs ≥ 5 `100204` within 120 s; the test made only 2 failed attempts | Repeat ≥ 5 failed logins within 2 minutes inside the `18:00–07:59` UTC window, filter `rule.id: 100205` |
| No screenshot of the package installation | Exact reproduction of the Suricata 8.0.8 repository is not documented | Document the apt command/package source if the repo is restructured |

---

## 9. Lessons Learned

- **Loaded ≠ enabled.** 69,727 rules were loaded from the distribution; 53,745 are enabled. Reporting the wrong number is a wrong claim.
- **`suricata -T` valid ≠ service running.** Test mode loads the configuration and then exits. Evidence that the service is running is `systemctl status` — in this lab, `active (running)` since 07:37:13 UTC on PID 27865.
- **The interface name is an environment detail.** `eth0` → `ens33` via `sed` works on this VM, but it is fragile — always verify with `ip -br a` on the target machine.
- **Agent active ≠ logs collected — and flush timing matters.** Agent `002` being active proves the `1514/tcp` path. The outbound flow matched `100207` immediately, while the inbound `100208` was only recorded one second after the first screenshot was taken: brief absence is not evidence of absence.
- **One sensor, many claims that must be kept separate.** Installation ✅, ruleset ✅, configuration test ✅, service ✅, forwarding in both directions ✅. Merging them into one large ✅ is how lab documentation loses credibility.

---

⬅️ [10 · Custom Detection Rules](10-custom-detection-rules.md) · 🏠 [README](../README.md)
