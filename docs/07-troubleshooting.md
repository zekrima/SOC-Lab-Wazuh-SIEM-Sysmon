# 07 · Troubleshooting Matrix

A collection of real issues encountered during Phase 1, their root causes, and verified solutions. This section is central to the portfolio's value: it shows how problems are approached when a system fails, not only when it works.

---

## Summary

| # | Symptom | Root Cause | Solution | Status |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `HTTP/2 403` when downloading the installer | Incorrect filename: `wazuh-installer.sh` | Use `wazuh-install.sh` | ✅ |
| 2 | `write (28: No space left on device)` | Default LVM used only 24 GB of 50 GB | `lvextend -l +100%FREE` + `resize2fs` → 48 GB | ✅ |
| 3 | Password rejected by `wazuh-passwords-tool.sh` | Regex validation only accepts `.*+?-` | Replace the `@`/`$` symbols with `.`/`*` | ✅ |
| 4 | `WazuhSvc` fails to run — `(1226) line 0` | `ossec.conf` is empty / has a UTF-16 BOM | Rewrite it with `-Encoding ascii` + `agent-auth -f` | ✅ |
| 5 | `tail: cannot open '/var/log/wazuh-install.log'` | The verbose log is created only after the installer's initial stage | Wait until the installer prints the *detailed logging redirected* message | ℹ️ |
| 6 | Dashboard HTTPS shows "Not secure" | Self-signed certificate | Accepted for the lab; use an internal CA in production | ℹ️ |
| 7 | Agent appears in the `default` group | Group registration had not been applied | `agent_groups -a -i 001 -g windows-endpoints` | ✅ |

---

## Details

### 1 · `HTTP/2 403` when downloading the installer

```bash
curl -I https://packages.wazuh.com/4.14/wazuh-installer.sh
# HTTP/2 403
```

The path does not exist, so the CDN returns 403 (not 404). The official script name is `wazuh-install.sh`:

```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
```

![Connectivity pre-check](../images/04-precheck-konektivitas-dan-disk.png)

**Lesson learned:** a 403 from a public repository often means *the wrong path*, not a permissions problem.

---

### 2 · Disk full during dashboard installation

```text
ERROR: Wazuh dashboard installation failed.
```

The verbose log shows `write (28: No space left on device)`.

```bash
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
```

Root: 24 GB → **48 GB**. Reinstallation succeeded.

![Installation failed due to disk space](../images/05-install-gagal-no-space.png)

Details: [03 · LVM Troubleshooting](03-troubleshooting-lvm.md)

---

### 3 · Password rejected by the rotation tool

```text
ERROR: The password must have a length between 8 and 64 characters and contain at
least one upper and lower case letter, a number and a symbol(.*+?-).
```

The password `Contoh@2026$` was rejected not because it was weak, but because `@` and `$` are outside the symbol set accepted by the script (`.*+?-`). Use symbols from that set.

**Lesson learned:** always read validation messages literally; a tool can be stricter than organizational policy.

---

### 4 · `WazuhSvc` fails to run on Windows

```text
NET HELPMSG 3534
ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)
```

`line 0` indicates that the parser failed on the first byte — a characteristic sign of a **UTF-16 BOM**. Fix:

```powershell
Set-Content -Path 'C:\Program Files (x86)\ossec-agent\ossec.conf' -Value $conf -Encoding ascii
& "C:\Program Files (x86)\ossec-agent\agent-auth.exe" -f -m SIEM-IP -A Windows_sysmon -G windows-endpoints
Start-Service WazuhSvc
```

Full details: [06 · Windows & Sysmon](06-windows-sysmon-agent.md)

---

### 5 · Installer log "not found"

```text
tail: cannot open '/var/log/wazuh-install.log' for reading: No such file or directory
```

This is normal. The installer creates the detailed log file **after** passing the initial checks. Running `tail` too early produces this error — it does not indicate a failure.

---

### 6 · Dashboard certificate warning

The browser displays "Not secure" because the dashboard uses the self-signed certificate created by the installer. This is accepted for the lab; in production, use a certificate from an internal CA or Let's Encrypt with a valid FQDN.

---

### 7 · Agent still in the `default` group

The dashboard shows agent `001` in the `default` group even though the `agent.conf` for `windows-endpoints` has been prepared.

```bash
sudo /var/ossec/bin/agent_groups -a -i 001 -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -s -i 001
```

```powershell
Restart-Service WazuhSvc
```

Status: **resolved** — agent `001` now appears in `default` + `windows-endpoints` in the dashboard ([screenshot `27`](../images/27-agents-suricata-active.png)).

---

## Recurring Patterns

| Pattern | Example in this lab |
| :--- | :--- |
| A high-level error message hides the cause | `dashboard failed` ← actually a full disk |
| An encoding problem appears as a syntax error | `line 0` ← UTF-16 BOM |
| A "permissions" failure is actually a "wrong path" | `403` ← incorrect filename |
| Correct configuration, but not active | `agent.conf` is correct, but the group is still `default` |
| An `active` service ≠ a working processing path | Verification continues until events appear in the dashboard |

---

⬅️ [06 · Windows & Sysmon](06-windows-sysmon-agent.md) · ➡️ [08 · Roadmap](08-roadmap.md)
