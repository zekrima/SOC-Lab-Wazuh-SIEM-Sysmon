# 13 · Custom SOC Dashboard (Phase 2)

A dedicated dashboard named **`Hybrid SOC Lab - Detection Overview`** consolidates the custom detections into a single operational view. It is built in **Wazuh Dashboard** (OpenSearch Dashboards) against the `wazuh-alerts-*` index pattern, in **dark mode**, and is used as the daily triage surface for the lab.

Everything on this page is backed by captures **41–45**, taken on 16 December 2026 at 13:38–13:41 WIB.

---

## 1. Summary

| Aspect | Value |
| :--- | :--- |
| Dashboard name | `Hybrid SOC Lab - Detection Overview` |
| Index pattern | `wazuh-alerts-*` |
| Theme | Dark mode |
| Time range | Last 24 hours |
| Panels | 5 — count metric, alerts per agent, top detections, MITRE distribution, alert feed |
| Rule scope | Custom rules `100201`–`100210` + built-in Suricata `86601` |
| Alert volume in view | 1,456 → 1,461 within the capture window (live counter) |

---

## 2. Filter

The panels share a DQL filter over the full custom rule range plus the built-in Suricata alert rule:

```text
rule.id: (100201–100210 OR 86601)
```

Two things are worth stating clearly:

- The filter spans the **configured** rule range `100201`–`100210` so the dashboard does not need editing when rules are added. The filter text in the captures lists each ID individually; three IDs in that range were configured but **never validated** in this lab, so they produced no alerts and are excluded from every claim in this repository.
- Only the **seven proven rules** actually appear in the feed: `100201`, `100203`, `100204`, and `100207`–`100210`. `86601` is a built-in Suricata signature included because it fires alongside `100207` during the 12 MB transfer test.

---

## 3. Panel Layout

| Row | Panel | Type | Buckets / fields |
| :-: | :--- | :--- | :--- |
| 1 (left) | `SOC - Custom Alerts Count` | Metric | Count (label `Total Custom Alerts`) |
| 1 (right) | `SOC - Alerts by Endpoint & Sensor` | Vertical bar, stacked | X: date histogram (`timestamp`) · split series: terms (`agent.name`) |
| 2 (left) | `SOC - Top Custom Detections` | Horizontal bar | Y: count · X: terms (`rule.description`) |
| 2 (right) | `SOC - MITRE ATT&CK Techniques` | Pie / donut | Split slices: terms (`rule.mitre.id`), terms (`rule.mitre.technique`) |
| 3 (full) | `SOC - Custom Alert Feed` | Data table | Split rows: `agent.name`, `rule.id`, `rule.level`, `rule.description`, `rule.mitre.id` |

Design intent: row 1 answers *"how much, and from where?"*, row 2 answers *"what technique, and which scenario dominates?"*, and row 3 is the drill-down an analyst actually works from.

---

## 4. Evidence

### 4.1 Full dashboard

![Custom SOC dashboard](../images/41-custom-soc-dashboard.png)

*Capture 41 — `Hybrid SOC Lab - Detection Overview`: count, per-agent timeline, top detections, and MITRE distribution in one view.*

### 4.2 Alerts by endpoint & sensor

![Alerts by endpoint and sensor](../images/42-custom-dashboard-by-agent.png)

*Capture 42 — stacked timeline split by `agent.name`. `suricata` dominates the 09:00–11:00 WIB window (the EVE transfer tests), with `ThinkBook` and `endpointserver` contributing the remaining custom alerts.*

### 4.3 Alert feed

![Custom alert feed](../images/43-custom-dashboard-alert-feed.png)

*Capture 43 — feed of custom detections. Every visible `rule.id` is one of the seven proven rules: `100207`, `100204`, `100203`, `100208` from `suricata`; `100201`, `100210` from `ThinkBook`; `100203`/`100204` from `endpointserver`.*

### 4.4 Alert count metric

![Custom alerts count](../images/44-custom-dashboard-alerts-count.png)

*Capture 44 — the metric panel reads **1,461**, a few minutes after capture 41 (1,456). The counter is live, so the number moves as events arrive.*

### 4.5 MITRE ATT&CK distribution

![MITRE techniques](../images/45-custom-dashboard-mitre.png)

*Capture 45 — donut split by `rule.mitre.id`: `T1078` (logon abuse), `T1059.001` (encoded PowerShell), `T1048` (exfiltration over the network), `T1110` (failed logins), and `T1105` (tool/data transfer).*

---

## 5. Notes & Limitations

- **Counts include built-in alerts.** `86601` is inside the filter, so the metric is "alerts matching the custom-rule scope", not "only custom rules".
- **The feed is capped by the time range** (last 24 hours in these captures). For incident review, widen the range before drawing conclusions.
- **Dashboard state is not versioned in this repo.** The panel definitions are documented here; the saved objects live in the dashboard's internal index. Export them (Saved Objects → Export) before rebuilding the lab.
- **No alert was fabricated for the dashboard.** Every row in the feed corresponds to a rule that was previously proven in [10](10-custom-detection-rules.md) or [11](11-suricata-linux-sensor.md).

---

⬅️ [12 · Storage Lifecycle](12-storage-lifecycle.md) · 🏠 [README](../README.md)
