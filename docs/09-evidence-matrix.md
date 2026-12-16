# 09 · Evidence Matrix

Every claim in this repository is mapped to evidence that can be inspected. The goal is simple: readers do not need to trust the narrative — they only need to look at the screenshot.

Status legend:

- ✅ **Verified** — a screenshot shows the final result.
- ⚠️ **Partial** — the configuration was created, but the final evidence is not yet available or does not yet match.
- ⏳ **Not yet proven** — planned or implemented, but the final evidence is not yet available.

---

## Phase 1

| # | Claim | Evidence | Status |
| :-: | :--- | :--- | :---: |
| 1 | Wazuh 4.14 installer downloaded and run | [01-install-wazuh-start.png](../images/01-install-wazuh-start.png) | ✅ |
| 2 | Indexer and manager installed | [02-install-wazuh-indexer-manager.png](../images/02-install-wazuh-indexer-manager.png) | ✅ |
| 3 | Installation progress recorded in the detailed log | [03-install-wazuh-log-progress.png](../images/03-install-wazuh-log-progress.png) | ✅ |
| 4 | Connectivity and capacity pre-check (RAM 7.8Gi) | [04-precheck-konektivitas-dan-disk.png](../images/04-precheck-konektivitas-dan-disk.png) | ✅ |
| 5 | Installation failed because the disk was full | [05-install-gagal-no-space.png](../images/05-install-gagal-no-space.png) | ✅ |
| 6 | Reinstallation after cleanup | [06-reinstall-setelah-cleanup.png](../images/06-reinstall-setelah-cleanup.png) | ✅ |
| 7 | All components installed | [07-install-services-selesai.png](../images/07-install-services-selesai.png) | ✅ |
| 8 | Dashboard service running | [08-dashboard-service-started.png](../images/08-dashboard-service-started.png) | ✅ |
| 9 | UFW enabled and 3 ports opened | [09-ufw-rules-applied.png](../images/09-ufw-rules-applied.png) | ✅ |
| 10 | Numbered UFW rules (5 rules, IPv4+IPv6) | [10-ufw-status-numbered.png](../images/10-ufw-status-numbered.png) | ✅ |
| 11 | `wazuh-indexer` active | [11-service-wazuh-indexer.png](../images/11-service-wazuh-indexer.png) | ✅ |
| 12 | `wazuh-manager` active | [12-service-wazuh-manager.png](../images/12-service-wazuh-manager.png) | ✅ |
| 13 | `wazuh-dashboard` active | [13-service-wazuh-dashboard.png](../images/13-service-wazuh-dashboard.png) | ✅ |
| 14 | Dashboard accessible and displaying alerts | [14-dashboard-overview.png](../images/14-dashboard-overview.png) | ✅ |
| 15 | Dashboard navigation (agents, MITRE, etc.) | [15-dashboard-menu.png](../images/15-dashboard-menu.png) | ✅ |
| 16 | Windows 11 endpoint registered and active | [17-agent-windows-active.png](../images/17-agent-windows-active.png) | ✅ |
| 17 | LVM root expanded to 48 GB | *no `df -h` screenshot* — visible only from the successful installation | ⚠️ |
| 18 | `windows-endpoints` group created and in use | Agent `001` recorded under `default` + `windows-endpoints` in [27](../images/27-agents-suricata-active.png) | ✅ |
| 19 | `verify-agent-conf: OK` (default, windows-endpoints, linux-sensor) | [32-verify-agent-conf-ok.png](../images/32-verify-agent-conf-ok.png) | ✅ |
| 20 | Agent is in the `windows-endpoints` group | Dashboard [27](../images/27-agents-suricata-active.png) shows `default` + `windows-endpoints`; a formal `agent_groups -l` screenshot is not yet proven | ✅ |
| 21 | Sysmon64 installed and generating events | Proven indirectly: rule `92213` (Sysmon FileCreate) triggered in [19](../images/19-custom-rule-alerts.png) | ✅ |
| 22 | Admin password rotated | The original screenshot contained a plaintext password, so it was **removed** from the repo; the evidence was replaced with a text transcript in [04](04-hardening-ufw.md) | ⚠️ |
| 23 | `wazuh-install-files.tar` removed | Visible in screenshot [06](../images/06-reinstall-setelah-cleanup.png) (`rm -f`) | ✅ |

---

## Phase 2 — Detection Engineering (Complete, with Known Gaps)

| # | Claim | Evidence | Status |
| :-: | :--- | :--- | :---: |
| 24 | 10 custom rules (`100201`–`100210`) loaded on the manager | [18-custom-rules-list.png](../images/18-custom-rules-list.png) | ✅ |
| 25 | Rule `100209` (transfer utility) triggered | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 26 | Rule `100210` (encoded PowerShell) triggered, level 12 | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 27 | Built-in rule `92213` (level 15) triggered → Sysmon processing path intact | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 28 | Threat Hunting per agent (`agent.id: 001`) | [20-threat-hunting-agent.png](../images/20-threat-hunting-agent.png) | ✅ |
| 29 | `wazuh-analysisd -t` and `verify-agent-conf` OK | `verify-agent-conf` ✅ in [32](../images/32-verify-agent-conf-ok.png); no `wazuh-analysisd -t` screenshot yet | ⚠️ |
| 30 | `Security` channel collected from the endpoint and event `4624` LogonType 2 reached the manager | [22-rule-100201-logon-alert.png](../images/22-rule-100201-logon-alert.png) | ✅ |
| 31 | Rule `100201` (logon outside working hours) triggered, level 10 | [22-rule-100201-logon-alert.png](../images/22-rule-100201-logon-alert.png); re-validated after the agent restart — `100201` ×2 on 2026-12-16 09:17 WIB ([39](../images/39-rule-100201-logon-recheck.png)) | ✅ |
| 32 | Rule `100202` (weekend logon) triggered | `<weekday>` gate; test day = Tuesday | ⏳ |
| 33 | Real-time FIM active (`550`/`553`/`554` on `Downloads`) | [21-fim-events-downloads.png](../images/21-fim-events-downloads.png) | ✅ |
| 34 | `windows-endpoints` group policy received by the agent (FIM without local configuration) | [21-fim-events-downloads.png](../images/21-fim-events-downloads.png) | ✅ |
| 35 | Rule `100206` (file > 10 MB) triggered | Parent `554` proven; the 10 MB threshold was not exceeded | ⚠️ |
| 36 | `Security` channel managed centrally via `agent.conf` | `cat windows-endpoints/agent.conf` contains `Security` in [33](../images/33-windows-endpoints-agent-conf.png); agent restarted (stopped→started 16:02) in [36](../images/36-thinkbook-agent-restart-events.png); a real logon on 2026-12-16 09:17 WIB still produced `100201` ([39](../images/39-rule-100201-logon-recheck.png)); local-block removal stated in the Part 2 documentation (no `ossec.log` screenshot yet) | ✅ |
| 37 | Rules `100203`/`100204` (Linux SSH) active and triggered | [40-rule-100203-100204-ssh-alerts.png](../images/40-rule-100203-100204-ssh-alerts.png) — `100203` ×1 (level 10) and `100204` ×2 (level 8) from agent `002` `suricata`, inside the manager `<time>` window | ✅ |
| 38 | Rule `100207` (outbound > 10 MB) triggered, level 12 | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 39 | Suricata 8.0.8 installed, configuration test passed on `ens33` | [25-suricata-config-test-ens33.png](../images/25-suricata-config-test-ens33.png) | ✅ |
| 40 | `suricata-update`: 69,727 rules loaded, 53,745 enabled rules written | [24-suricata-rules-update.png](../images/24-suricata-rules-update.png) | ✅ |
| 41 | Sensor interface `ens33` configured (`eth0→ens33`) | [25-suricata-config-test-ens33.png](../images/25-suricata-config-test-ens33.png) | ✅ |
| 42 | Suricata service `active (running)` since 07:37:13 UTC | [28-suricata-service-active.png](../images/28-suricata-service-active.png) | ✅ |
| 43 | `eve.json` output populated and `alert`/`flow` configuration active | [29-suricata-eve-config-active.png](../images/29-suricata-eve-config-active.png) + alert in [31](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 44 | Wazuh Agent Linux 4.14.11-1 active via systemd | [26-wazuh-agent-linux-active.png](../images/26-wazuh-agent-linux-active.png) | ✅ |
| 45 | Agent `002` `suricata` (Ubuntu 24.04.5, `linux-sensor`) registered `active` | [27-agents-suricata-active.png](../images/27-agents-suricata-active.png) | ✅ |
| 46 | `eve.json` forwarded to the manager and flow matched (`86601` + `100207`/`100208`) | [37-rule-100208-inbound-alert.png](../images/37-rule-100208-inbound-alert.png) | ✅ |
| 47 | Rule `100208` (inbound > 10 MB) triggered, level 10 | [37-rule-100208-inbound-alert.png](../images/37-rule-100208-inbound-alert.png) — at 15:28:02, one second after screenshot `31` (15:28:01) | ✅ |
| 48 | Sensor Linux auth telemetry reached the manager (PAM `5501`/`5502`, sudo `5402`) | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 49 | SSH brute-force test → built-in alerts `5763` (level 10) + `5551` (repeated PAM failures, level 10) from agent `002` | [34-brute-force-sshd-alerts.png](../images/34-brute-force-sshd-alerts.png), zoomed view [35](../images/35-brute-force-alerts-zoom.png) | ✅ |
| 50 | Custom rules `100204` (single failed login) / `100205` (brute force ≥ 5/120 s) triggered | `100204` ✅ ×2 (level 8) from agent `002` in [40](../images/40-rule-100203-100204-ssh-alerts.png); `100205` not yet triggered — only two failed attempts were made, below the 5/120 s correlation threshold | ⚠️ |

---

## Phase 3 (not yet started)

| # | Claim | Status |
| :-: | :--- | :---: |
| 51 | Attack simulation via the OpenCode AI CLI | ⏳ |
| 52 | Cross-layer alert correlation (endpoint + network) | ⏳ |

---

## Screenshots Still to Add

To close the gaps above, add the following screenshots (no need to repeat the installation):

| Requirement | Command |
| :--- | :--- |
| Disk capacity after the resize | `df -h / && sudo vgdisplay` |
| Agent group list | `sudo /var/ossec/bin/agent_groups -l` |
| Ruleset and `agent.conf` validation | `sudo /var/ossec/bin/wazuh-analysisd -t && sudo /var/ossec/bin/verify-agent-conf` |
| Agent membership | `sudo /var/ossec/bin/agent_control -l` |
| Sysmon status | `Get-Service Sysmon64` + `Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational" -MaxEvents 3` |
| Password rotation (safe) | Re-run with the password masked, or use a text transcript |
| FIM trigger > 10 MB | `fsutil file createnew "$env:USERPROFILE\Downloads\test_12MB.zip" 12582912`, then wait for the `100206` alert |
| Rule `100202` on a weekend | Re-run the temporary logon script on Saturday/Sunday, then screenshot the `100202` alert |
| Sysmon events reaching Wazuh | Dashboard → Threat Hunting → filter `rule.groups: sysmon` |
| Rule `100205` (brute force ≥ 5/120 s) | Repeat ≥ 5 failed logins within 2 minutes at 01:00–14:59 WIB (the manager's 18:00–07:59 UTC window), filter `rule.id: 100205` |
| Sensor topology (mirror NIC) | `ip -br a` + evidence of mirrored traffic (`tcpdump -i ens33`) |

Once the screenshots are added, change the ⚠️ status to ✅ in this table and in the README.

---

## Repository Security Notes

- No passwords, private keys, or `client.keys` are included.
- IP addresses in the documents are replaced with placeholders (`SIEM-IP`, `AGENT-IP`, `SENSOR-IP`, `SUBNET-*`); screenshots that show them have been masked (including the link-local `fe80::…` address in the sensor screenshot).
- Wazuh certificates and credentials are **not** committed. Use placeholders if sharing configuration.
- Before pushing, run this check:

```bash
git grep -nEi 'password|secret|token|BEGIN (RSA|OPENSSH) PRIVATE KEY'
```

---

⬅️ [08 · Roadmap](08-roadmap.md) · 🏠 [README](../README.md)
