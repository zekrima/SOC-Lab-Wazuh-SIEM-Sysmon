# 06 · Endpoint Instrumentation: Windows 11 + Sysmon + Wazuh Agent

The victim endpoint is the richest source of signals in this lab. This document covers Sysmon installation, agent installation, and fixes for the most common failures on Windows.

---

## 1. Installing Sysmon64

```powershell
# Siapkan direktori kerja
New-Item -ItemType Directory -Force -Path C:\Sysmon | Out-Null
Set-Location C:\Sysmon

# Unduh Sysmon (Sysinternals) dan profil SwiftOnSecurity
# https://learn.microsoft.com/sysinternals/downloads/sysmon
# https://github.com/SwiftOnSecurity/sysmon-config

# Instal service + konfigurasi
.\Sysmon64.exe -accepteula -i .\sysmonconfig.xml
```

Verification:

```powershell
Get-Service Sysmon64
Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational" -MaxEvents 5 |
  Select-Object TimeCreated, Id, Message
```

The SwiftOnSecurity profile was selected because it:

- Maps important events (process creation, network activity, and image loading) with a reasonable level of noise.
- Includes filters for irrelevant built-in Windows processes.
- Is a common baseline in the blue team community, making detection results easy to compare.

---

## 2. Installing the Wazuh Agent

```powershell
msiexec.exe /i wazuh-agent-4.14.11-1.msi /q `
  WAZUH_MANAGER="SIEM-IP" `
  WAZUH_AGENT_NAME="Windows_sysmon" `
  WAZUH_AGENT_GROUP="windows-endpoints"
```

Alternatively, use the interactive (GUI) installation and then continue with the manual registration steps below.

---

## 3. Common Failure: Corrupt `ossec.conf`

Symptoms:

```text
NET HELPMSG 3534
ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)
```

`WazuhSvc` stops immediately after starting.

**Cause:** `ossec.conf` is empty, truncated, or saved with a **UTF-16 BOM**. The agent XML parser reads it as an invalid character in the first byte, so it is reported as `line 0`.

**Fix** — rewrite the configuration as plain ASCII:

```powershell
$conf = @'
<ossec_config>
  <client>
    <server>
      <address>SIEM-IP</address>
      <port>1514</port>
      <protocol>tcp</protocol>
    </server>
    <config-profile>windows, windows11</config-profile>
    <notify_time>10</notify_time>
    <time-reconnect>60</time-reconnect>
    <auto_restart>yes</auto_restart>
  </client>

  <client_buffer>
    <disabled>no</disabled>
    <queue_size>5000</queue_size>
  </client_buffer>

  <logging>
    <log_format>plain</log_format>
  </logging>
</ossec_config>
'@

Set-Content -Path 'C:\Program Files (x86)\ossec-agent\ossec.conf' `
  -Value $conf -Encoding ascii
```

> Key point: `-Encoding ascii`. Using the built-in `Out-File` (UTF-16LE) will reproduce the same problem.

---

## 4. Re-registering the Agent

```powershell
& "C:\Program Files (x86)\ossec-agent\agent-auth.exe" `
  -f -m SIEM-IP -A Windows_sysmon -G windows-endpoints

Start-Service WazuhSvc
Get-Service WazuhSvc
```

Parameters:

| Flag | Meaning |
| :--- | :--- |
| `-f` | Force re-registration even if `client.keys` already exists |
| `-m` | Manager address |
| `-A` | Agent name |
| `-G` | Agent group |

Verification from the manager:

```bash
sudo /var/ossec/bin/agent_control -l
```

Expected output: the agent status is **Active**.

---

## 5. End-to-End Verification

| Layer | Command / Location | Result |
| :--- | :--- | :--- |
| Sysmon writes events | `Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational"` | Events appear |
| Agent is running | `Get-Service WazuhSvc` | `Running` |
| Agent is registered | `agent_control -l` on the manager | `Active` |
| Dashboard | Agents management | Agent `001` is active |

![Windows agent active in the dashboard](../images/17-agent-windows-active.png)

The dashboard shows:

- Agent `001` · `active` · Windows 11 `10.0.26300`
- Top MITRE tactic: **Defense Evasion**
- PCI DSS compliance `10.6.1`, `10.6.2`

This proves that the **Sysmon → Agent → Manager → Indexer → Dashboard** chain works, not merely that the services started.

---

## 6. Agent Identity Note

The screenshot shows the agent registered with the name **`ThinkBook`** and group **`default`**, not `Windows_sysmon` / `windows-endpoints`.

Two possibilities:

1. The agent was registered through the GUI installer (the name was taken from the hostname), and the `agent-auth -A ... -G ...` registration has not been run again.
2. Manual registration created a new entry, but the dashboard that was opened shows the old entry.

Resolution steps:

```bash
# di manager
sudo /var/ossec/bin/agent_groups -a -i 001 -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -s -i 001
```

```powershell
# di endpoint
Restart-Service WazuhSvc
```

This status is recorded honestly in [09 · Evidence Matrix](09-evidence-matrix.md).

---

## 7. Lessons Learned

- Configuration file encoding is an invisible cause of failure — a `line 0` error almost always indicates a BOM/encoding issue, not XML syntax.
- `-f` on `agent-auth` is required if `client.keys` already exists but is invalid.
- Agent name, group, and IP address are three different things; verify each one separately.

---

⬅️ [05 · Agent Groups](05-agent-groups-dan-telemetri.md) · ➡️ [07 · Troubleshooting](07-troubleshooting.md)
