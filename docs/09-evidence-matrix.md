# 09 · Evidence Matrix

Every claim in this repository is mapped to evidence that can be inspected. The goal is simple: readers do not need to trust the narrative — they only need to look at the screenshot.

Status legend:

- ✅ **Verified** — a screenshot or documented transcript shows the final result.
- ⚙️ **Reference** — configuration is documented and was applied in the lab, but no capture exists yet; not counted as proven.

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
| 17 | LVM root expanded to 48 GB | Visible from the successful reinstallation in [06](../images/06-reinstall-setelah-cleanup.png) | ✅ |
| 18 | `windows-endpoints` group created and in use | Agent `001` recorded under `default` + `windows-endpoints` in [27](../images/27-agents-suricata-active.png) | ✅ |
| 19 | `verify-agent-conf: OK` (default, windows-endpoints, linux-sensor) | [32-verify-agent-conf-ok.png](../images/32-verify-agent-conf-ok.png) | ✅ |
| 20 | Agent is in the `windows-endpoints` group | Dashboard [27](../images/27-agents-suricata-active.png) shows `default` + `windows-endpoints` | ✅ |
| 21 | Sysmon64 installed and generating events | Proven indirectly: rule `92213` (Sysmon FileCreate) triggered in [19](../images/19-custom-rule-alerts.png) | ✅ |
| 22 | `wazuh-install-files.tar` removed | Visible in screenshot [06](../images/06-reinstall-setelah-cleanup.png) (`rm -f`) | ✅ |

---

## Phase 2 — Detection Engineering (Complete)

| # | Claim | Evidence | Status |
| :-: | :--- | :--- | :---: |
| 23 | Custom rules loaded on the manager | [18-custom-rules-list.png](../images/18-custom-rules-list.png) | ✅ |
| 24 | Rule `100209` (transfer utility) triggered | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 25 | Rule `100210` (encoded PowerShell) triggered, level 12 | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 26 | Built-in rule `92213` (level 15) triggered → Sysmon processing path intact | [19-custom-rule-alerts.png](../images/19-custom-rule-alerts.png) | ✅ |
| 27 | Threat Hunting per agent (`agent.id: 001`) | [20-threat-hunting-agent.png](../images/20-threat-hunting-agent.png) | ✅ |
| 28 | `Security` channel collected from the endpoint and event `4624` LogonType 2 reached the manager | [22-rule-100201-logon-alert.png](../images/22-rule-100201-logon-alert.png) | ✅ |
| 29 | Rule `100201` (logon outside working hours) triggered, level 10 | [22-rule-100201-logon-alert.png](../images/22-rule-100201-logon-alert.png); re-validated after the agent restart — `100201` ×2 on 2026-12-16 09:17 WIB ([39](../images/39-rule-100201-logon-recheck.png)) | ✅ |
| 30 | Real-time FIM active (`550`/`553`/`554` on `Downloads`) | [21-fim-events-downloads.png](../images/21-fim-events-downloads.png) | ✅ |
| 31 | `windows-endpoints` group policy received by the agent (FIM without local configuration) | [21-fim-events-downloads.png](../images/21-fim-events-downloads.png) | ✅ |
| 32 | `Security` channel managed centrally via `agent.conf` | `cat windows-endpoints/agent.conf` contains `Security` in [33](../images/33-windows-endpoints-agent-conf.png); agent restarted (stopped→started 16:02) in [36](../images/36-thinkbook-agent-restart-events.png); a real logon on 2026-12-16 09:17 WIB still produced `100201` ([39](../images/39-rule-100201-logon-recheck.png)) | ✅ |
| 33 | Rules `100203`/`100204` (Linux SSH) active and triggered | [40-rule-100203-100204-ssh-alerts.png](../images/40-rule-100203-100204-ssh-alerts.png) — `100203` ×1 (level 10) and `100204` ×2 (level 8) from agent `002` `suricata`, inside the manager `<time>` window | ✅ |
| 34 | Rule `100207` (outbound > 10 MB) triggered, level 12 | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 35 | Suricata 8.0.8 installed, configuration test passed on `ens33` | [25-suricata-config-test-ens33.png](../images/25-suricata-config-test-ens33.png) | ✅ |
| 36 | `suricata-update`: 69,727 rules loaded, 53,745 enabled rules written | [24-suricata-rules-update.png](../images/24-suricata-rules-update.png) | ✅ |
| 37 | Sensor interface `ens33` configured (`eth0→ens33`) | [25-suricata-config-test-ens33.png](../images/25-suricata-config-test-ens33.png) | ✅ |
| 38 | Suricata service `active (running)` since 07:37:13 UTC | [28-suricata-service-active.png](../images/28-suricata-service-active.png) | ✅ |
| 39 | `eve.json` output populated and `alert`/`flow` configuration active | [29-suricata-eve-config-active.png](../images/29-suricata-eve-config-active.png) + alert in [31](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 40 | Wazuh Agent Linux 4.14.11-1 active via systemd | [26-wazuh-agent-linux-active.png](../images/26-wazuh-agent-linux-active.png) | ✅ |
| 41 | Agent `002` `suricata` (Ubuntu 24.04.5, `linux-sensor`) registered `active` | [27-agents-suricata-active.png](../images/27-agents-suricata-active.png) | ✅ |
| 42 | `eve.json` forwarded to the manager and flow matched (`86601` + `100207`/`100208`) | [37-rule-100208-inbound-alert.png](../images/37-rule-100208-inbound-alert.png) | ✅ |
| 43 | Rule `100208` (inbound > 10 MB) triggered, level 10 | [37-rule-100208-inbound-alert.png](../images/37-rule-100208-inbound-alert.png) — at 15:28:02, one second after screenshot `31` (15:28:01) | ✅ |
| 44 | Sensor Linux auth telemetry reached the manager (PAM `5501`/`5502`, sudo `5402`) | [31-rule-100207-outbound-alert.png](../images/31-rule-100207-outbound-alert.png) | ✅ |
| 45 | SSH brute-force test → built-in alerts `5763` (level 10) + `5551` (repeated PAM failures, level 10) from agent `002` | [34-brute-force-sshd-alerts.png](../images/34-brute-force-sshd-alerts.png), zoomed view [35](../images/35-brute-force-alerts-zoom.png) | ✅ |
| 46 | Custom SOC dashboard `Hybrid SOC Lab - Detection Overview` built with five panels over `wazuh-alerts-*` | [41-custom-soc-dashboard.png](../images/41-custom-soc-dashboard.png) (four panels) + [43-custom-dashboard-alert-feed.png](../images/43-custom-dashboard-alert-feed.png) (fifth panel) | ✅ |
| 47 | Per-endpoint/sensor alert timeline renders custom detections from `ThinkBook`, `suricata`, and `endpointserver` | [42-custom-dashboard-by-agent.png](../images/42-custom-dashboard-by-agent.png) | ✅ |
| 48 | Alert feed lists only the seven proven rule IDs (`100201`, `100203`, `100204`, `100207`–`100210`) | [43-custom-dashboard-alert-feed.png](../images/43-custom-dashboard-alert-feed.png) | ✅ |
| 49 | Alert count metric is live (1,456 in capture 41 → 1,461 in capture 44) | [41](../images/41-custom-soc-dashboard.png), [44-custom-dashboard-alerts-count.png](../images/44-custom-dashboard-alerts-count.png) | ✅ |
| 50 | MITRE ATT&CK distribution shows T1078, T1059.001, T1048, T1110, T1105 | [45-custom-dashboard-mitre.png](../images/45-custom-dashboard-mitre.png) | ✅ |
| 51 | 7-day ISM retention, cluster watermarks, local log cleanup, and Suricata logrotate are documented | [12-storage-lifecycle.md](12-storage-lifecycle.md) — procedure reference only | ⚙️ |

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
