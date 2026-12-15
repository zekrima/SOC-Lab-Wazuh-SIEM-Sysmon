# 03 · Troubleshooting: Full Disk & LVM Expansion

The most instructive case study in Phase 1: the SIEM installation failed **not** because of configuration, but because of Ubuntu Server's default storage allocation.

---

## 1. Symptoms

The `wazuh-install.sh -a` installation stopped just before completion:

```text
15/12/2026 02:39:39 INFO: Starting Filebeat installation.
15/12/2026 02:40:41 INFO: --- Wazuh dashboard ----
15/12/2026 02:40:41 INFO: Starting Wazuh dashboard installation.
15/12/2026 02:40:41 ERROR: Wazuh dashboard installation failed.
15/12/2026 02:41:47 INFO: --- Removing existing Wazuh installation ---
```

![Dashboard installation failed](../images/05-install-gagal-no-space.png)

The installer performed an **automatic rollback** — the manager, indexer, and Filebeat components that had already been installed were removed as well. This matters: a failure at the final stage does not mean starting over from scratch is required, but all components are indeed cleaned up.

The actual message was in the detailed log:

```text
Error writing to file - write (28: No space left on device)
```

---

## 2. Diagnosis

```bash
df -h
lsblk
sudo vgdisplay
```

Findings:

| Observation | Value |
| :--- | :--- |
| Virtual disk `sda` | **50 GB** |
| Root logical volume `ubuntu--vg-ubuntu--lv` | **24 GB** |
| Free PE / Size in the Volume Group | **±24 GB unused** |
| Root usage at failure | ~100% |

**Root cause:** The Ubuntu Server installer (subiquity), with the default LVM layout, allocates only part of the disk to the root LV and leaves the rest as free extents. An all-in-one Wazuh deployment needs ±20–25 GB for packages and indexes alone, so 24 GB is not enough.

---

## 3. Fix (Live, Without Reboot)

```bash
# 1. Perluas logical volume memakai seluruh free extent
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv

# 2. Perluas filesystem agar mengikuti ukuran LV
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv

# 3. Verifikasi
df -h /
```

Result: root became **48 GB** with **±36 GB** available.

> `lvextend` is safe to run while the system is running. `resize2fs` for ext4 supports *online resize* (the filesystem can stay mounted while it is enlarged). No live USB or rescue mode is needed.

---

## 4. Reinstallation

```bash
sudo apt clean
sudo rm -f ~/wazuh-install-files.tar
sudo bash ./wazuh-install.sh -a
```

![Reinstall after cleanup](../images/06-reinstall-setelah-cleanup.png)
![Installation complete](../images/07-install-services-selesai.png)

---

## 5. Final Verification

```bash
df -h /
sudo systemctl is-active wazuh-indexer wazuh-manager wazuh-dashboard
free -h
```

All services returned `active`, and the installation ended with:

```text
INFO: Wazuh dashboard installation finished.
INFO: wazuh-dashboard service started.
INFO: The filebeat.yml file has been updated to use the Filebeat Keystore username and password.
```

---

## 6. Prevention

During Ubuntu Server installation, select **"Use an entire disk"** *without* LVM, or if using LVM:

1. After installation completes and before installing heavy applications, run `lvextend -l +100%FREE` + `resize2fs`.
2. Reserve at least 20 GB for the all-in-one Wazuh stack.
3. In production, move `/var/lib/wazuh-indexer` to its own volume so index growth does not fill root.

---

## 7. Lessons Learned

- Read the **detailed log**, not just the installer's stdout — the `dashboard failed` message does not show the actual cause.
- An installer failure that rolls back removes all components; do not assume only one package failed.
- Running `df -h` before installation is a mandatory habit, not an optional one.

---

⬅️ [02 · Wazuh Installation](02-instalasi-wazuh-server.md) · ➡️ [04 · UFW Hardening](04-hardening-ufw.md)
