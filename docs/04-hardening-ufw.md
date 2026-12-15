# 04 · Firewall Hardening (UFW) & Credential Rotation

Two things separate a lab that merely "runs" from one that is portfolio-ready: a **restricted attack surface** and **default credentials that have been changed**.

---

## 1. Initial State

```bash
systemctl status ufw
# Active: inactive (dead)
```

UFW was installed but not active. During installation, the Wazuh installer itself issued a warning:

```text
WARNING: The system has UFW enabled. Please ensure that traffic is allowed on these ports: 1515, 1514, 443.
```

---

## 2. Required Rules

| Port | Protocol | Function | Source |
| :--- | :--- | :--- | :--- |
| `443/tcp` | HTTPS | Wazuh Dashboard | Admin |
| `1514/tcp` | TCP | Agent → Manager (events & keep-alive) | Agent |
| `1515/tcp` | TCP | New agent enrollment | Agent |
| `22/tcp` | SSH | Administration | Already present |
| `123/udp` | NTP | Time synchronization (important for log correlation) | Already present |

---

## 3. Implementation

```bash
sudo ufw allow 443/tcp     # Dashboard
sudo ufw allow 1514/tcp    # Komunikasi agent
sudo ufw allow 1515/tcp    # Enrollment agent
sudo ufw reload
sudo ufw status numbered
```

![UFW rules applied](../images/09-ufw-rules-applied.png)
![UFW status numbered](../images/10-ufw-status-numbered.png)

Result:

```text
Status: active

     To                         Action      From
     --                         ------      ----
[ 1] 22/tcp                     ALLOW IN    Anywhere
[ 2] 123/udp                    ALLOW IN    Anywhere
[ 3] 443/tcp                    ALLOW IN    Anywhere
[ 4] 1514/tcp                   ALLOW IN    Anywhere
[ 5] 1515/tcp                   ALLOW IN    Anywhere
[ 6] 22/tcp (v6)                ALLOW IN    Anywhere (v6)
[ 7] 123/udp (v6)               ALLOW IN    Anywhere (v6)
[ 8] 443/tcp (v6)               ALLOW IN    Anywhere (v6)
[ 9] 1514/tcp (v6)              ALLOW IN    Anywhere (v6)
[10] 1515/tcp (v6)              ALLOW IN    Anywhere (v6)
```

> Note: `ufw allow` automatically creates both IPv4 **and** IPv6 rules. `ufw reload` is required for changes to take effect immediately without dropping the session.

---

## 4. Admin Password Rotation

The installer stores all credentials in `wazuh-install-files.tar`. The default password **must** be changed, and the archive must be deleted once the credentials are secured.

```bash
sudo /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh \
  -u admin -p '<password-baru>'
```

**Issue:** the script rejects passwords containing `@` or `$` with this message:

```text
ERROR: The password must have a length between 8 and 64 characters and contain at
least one upper and lower case letter, a number and a symbol(.*+?-).
```

The script's regex validation only accepts the symbol set `.*+?-`. Passwords with `@`/`$` are rejected even though they are generally strong. Solution: use a combination that passes validation, for example the pattern `Contoh.Lab2026*` (an illustrative pattern, not a credential in use).

After success:

```text
INFO: Updating the internal users.
INFO: A backup of the internal users has been saved in the /etc/wazuh-indexer/internalusers-backup folder.
INFO: The filebeat.yml file has been updated to use the Filebeat Keystore username and password.
WARNING: Password changed. Remember to update the password in the Wazuh dashboard,
Wazuh server, and Filebeat nodes if necessary, and restart the services.
```

Then:

```bash
rm -f ~/wazuh-install-files.tar
```

> If the password is also used by Filebeat/API, run the tool in `-a` mode so all internal components are updated, then restart the related services.

---

## 5. Verification

```bash
sudo ufw status verbose
curl -k -I https://SIEM-IP
sudo systemctl is-active wazuh-indexer wazuh-manager wazuh-dashboard
```

- The dashboard responded with `HTTP/1.1 200 OK` (with `-k` because the certificate is self-signed).
- Login succeeded with the new password.
- No services failed after the rotation.

---

## 6. Further Hardening (Recommendations)

The rules above are still `ALLOW IN Anywhere`. For a stricter lab:

```bash
# Batasi port agent hanya ke subnet lab
sudo ufw delete allow 1514/tcp
sudo ufw allow from SUBNET-MANAGER to any port 1514 proto tcp
sudo ufw allow from SUBNET-MANAGER to any port 1515 proto tcp

# Batasi SSH ke host admin saja
sudo ufw delete allow 22/tcp
sudo ufw allow from ADMIN-HOST-IP to any port 22 proto tcp
```

Additional items not yet implemented in Phase 1:

- [ ] `PermitRootLogin no` and key-only authentication on SSH
- [ ] Fail2ban for SSH & dashboard
- [ ] Dashboard certificate from an internal CA (not self-signed)
- [ ] Explicit `ufw default deny incoming` + periodic rule audits

---

## 7. Lessons Learned

- Safe order: **enable the firewall → open the ports → verify the agent still connects**. Reversing the order makes the agent "disappear" without a clear error.
- Port `1514` is the data path; `1515` is only used during enrollment. Closing `1515` after all agents are registered is reasonable hardening.
- Password validation in the official tool can be stricter than general policy — read the error message, do not guess.

---

⬅️ [03 · LVM](03-troubleshooting-lvm.md) · ➡️ [05 · Agent Groups](05-agent-groups-dan-telemetri.md)
