# 12 · Storage Lifecycle & Log Rotation (Phase 2)

The SIEM node has a 48 GB root partition ([03](03-troubleshooting-lvm.md)). To keep it from filling up again, four retention layers are configured: **Index State Management (ISM)** on the Wazuh Indexer, **cluster disk watermarks**, a **daily cleanup** for compressed local alert/archive logs, and **logrotate** for Suricata's `eve.json` on the sensor.

> **Evidence note.** This section is a *configuration reference*: the commands below were applied in the lab, but no dedicated terminal capture was taken. It is therefore **not** counted as a screenshot-verified claim in the [evidence matrix](09-evidence-matrix.md). Everything else in Phase 2 is backed by captures.

---

## 1. Summary

| Layer | Target | Policy | Where |
| :--- | :--- | :--- | :--- |
| ISM | `wazuh-alerts-4.x-*`, `wazuh-archives-4.x-*` | Delete indices older than **7 days** | Wazuh Indexer (`endpointserver`) |
| Disk watermarks | Cluster allocation | low `88%` · high `92%` · flood stage `95%` | Wazuh Indexer (`endpointserver`) |
| Local logs | `/var/ossec/logs/alerts`, `/var/ossec/logs/archives` | Delete `*.gz`/`*.sum` older than **7 days**, prune empty dirs | `cron.daily` (`endpointserver`) |
| Suricata logs | `/var/log/suricata/*.log`, `*.json` | Daily or at **100 MB**, keep 2 rotations, compress | `logrotate` (`ubuntu-suricata`) |

The 10 MB detection threshold and the 7-day retention together define the lab's storage envelope: enough history to investigate, bounded enough to run on a single 50 GB disk.

---

## 2. ISM 7-Day Retention

```bash
curl -k -u admin:<PASSWORD_ADMIN_INDEXER> -X PUT \
  "https://127.0.0.1:9200/_plugins/_ism/policies/wazuh-7d-retention" \
  -H "Content-Type: application/json" -d '{
  "policy": {
    "description": "Hapus otomatis index alert Wazuh > 7 hari",
    "default_state": "hot",
    "states": [
      {
        "name": "hot",
        "actions": [],
        "transitions": [{ "state_name": "delete", "conditions": { "min_index_age": "7d" } }]
      },
      {
        "name": "delete",
        "actions": [{ "delete": {} }],
        "transitions": []
      }
    ],
    "ism_template": [
      {
        "index_patterns": ["wazuh-alerts-4.x-*", "wazuh-archives-4.x-*"],
        "priority": 100
      }
    ]
  }
}'
```

The `ism_template` block is what makes the policy sustainable: new daily indices inherit it automatically, so no manual step is needed after the first day.

Existing indices are attached explicitly:

```bash
curl -k -u admin:<PASSWORD_ADMIN_INDEXER> -X POST \
  "https://127.0.0.1:9200/_plugins/_ism/add/wazuh-alerts-4.x-*" \
  -H "Content-Type: application/json" \
  -d '{ "policy_id": "wazuh-7d-retention" }'
```

`<PASSWORD_ADMIN_INDEXER>` is a placeholder — the real credential is never committed.

---

## 3. Cluster Disk Watermarks

```bash
curl -k -u admin:<PASSWORD_ADMIN_INDEXER> -X PUT \
  "https://127.0.0.1:9200/_cluster/settings" \
  -H "Content-Type: application/json" -d '{
  "persistent": {
    "cluster.routing.allocation.disk.watermark.low": "88%",
    "cluster.routing.allocation.disk.watermark.high": "92%",
    "cluster.routing.allocation.disk.watermark.flood_stage": "95%"
  }
}'
```

Raising the low/high watermarks above the OpenSearch defaults (85%/90%) avoids rebalancing noise in a **single-node** cluster, where shard movement has nowhere to go. The flood stage stays at 95% so indexing still blocks before the disk is completely full.

---

## 4. Local Alert & Archive Cleanup

Wazuh rotates its own alert/archive logs, but compressed files accumulate indefinitely. A daily cron job prunes anything older than 7 days:

```bash
sudo tee /etc/cron.daily/wazuh-log-cleanup > /dev/null << 'EOF'
#!/bin/bash
find /var/ossec/logs/alerts/   -type f \( -name "*.gz" -o -name "*.sum" \) -mtime +7 -delete
find /var/ossec/logs/archives/ -type f \( -name "*.gz" -o -name "*.sum" \) -mtime +7 -delete
find /var/ossec/logs/alerts/ /var/ossec/logs/archives/ -mindepth 1 -type d -empty -delete
EOF

sudo chmod +x /etc/cron.daily/wazuh-log-cleanup
```

Empty month/year directories left behind after deletion are removed by the third `find`, so the tree does not grow into a maze of empty folders.

---

## 5. Suricata Log Rotation (`ubuntu-suricata`)

The sensor writes `eve.json` continuously. Without rotation, the file becomes the largest artifact on the VM.

```bash
# Ensure the Wazuh repository key/entry is current, then install logrotate
curl -s https://packages.wazuh.com/key/GPG-KEY-WAZUH | \
  sudo gpg --dearmor --yes -o /usr/share/keyrings/wazuh.gpg
sudo chmod 644 /usr/share/keyrings/wazuh.gpg
echo "deb [signed-by=/usr/share/keyrings/wazuh.gpg] https://packages.wazuh.com/4.x/apt/ stable main" | \
  sudo tee /etc/apt/sources.list.d/wazuh.list
sudo apt update && sudo apt install -y logrotate

sudo tee /etc/logrotate.d/suricata > /dev/null << 'EOF'
/var/log/suricata/*.log /var/log/suricata/*.json {
    daily
    size 100M
    rotate 2
    missingok
    notifempty
    compress
    delaycompress
    sharedscripts
    postrotate
        /bin/kill -HUP $(cat /var/run/suricata.pid 2>/dev/null) 2>/dev/null || true
    endscript
}
EOF
```

Dry-run the rule before trusting it:

```bash
sudo logrotate -d /etc/logrotate.d/suricata
```

`delaycompress` keeps the most recent rotation readable, and `HUP` makes Suricata reopen its output files instead of continuing to write to the renamed inode.

---

## 6. Verification

```bash
# Index disk usage and shard health
curl -k -u admin:<PASSWORD_ADMIN_INDEXER> "https://127.0.0.1:9200/_cat/indices?v&h=index,store.size,docs.count"

# Confirm the policy exists and is attached
curl -k -u admin:<PASSWORD_ADMIN_INDEXER> "https://127.0.0.1:9200/_plugins/_ism/explain/wazuh-alerts-4.x-*?pretty"

# Root filesystem headroom
df -h /

# Cron job content
sudo cat /etc/cron.daily/wazuh-log-cleanup
```

A healthy state is: alert indices no older than 7 days, root usage well below the 88% low watermark, and no `eve.json` larger than ~100 MB.

---

## 7. Notes & Limitations

- **Single-node cluster** — watermarks only delay the problem; they cannot rebalance shards to another node.
- **ISM deletes whole indices**, not individual documents. A day with an incident is gone after 7 days unless exported first.
- **No screenshot evidence** — this page is a procedure reference. If the policy is later captured (`_ism/explain` + `df -h`), add it to the evidence matrix.
- The Suricata VM is disposable: log rotation protects the sensor, but `eve.json` history is still best shipped to the manager for long-term retention.

---

⬅️ [11 · Suricata & Linux Sensor](11-suricata-linux-sensor.md) · ➡️ [13 · Custom SOC Dashboard](13-custom-dashboard.md)
