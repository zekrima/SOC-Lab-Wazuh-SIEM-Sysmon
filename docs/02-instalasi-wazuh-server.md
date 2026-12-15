# 02 · Wazuh Server Installation (All-in-One)

Target: a single Ubuntu Server 24.04 LTS VM running **Wazuh Manager + Indexer + Filebeat + Dashboard** version **4.14.11**.

---

## 1. Prerequisites

| Component | Minimum | Used in the lab |
| :--- | :--- | :--- |
| vCPU | 4 | 4 |
| RAM | 8 GB | 8 GB (`7.8Gi` detected) |
| Disk | 50 GB | 50 GB (root LVM 48 GB after remediation) |
| OS | Ubuntu 22.04/24.04 LTS | Ubuntu Server 24.04 LTS |

> Wazuh Indexer (Java) is the most resource-hungry component. Less than 8 GB of RAM will cause the installation to fail or the services to restart frequently.

---

## 2. System Preparation

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget gnupg apt-transport-https lsb-release
```

Verify capacity **before** installation — this is the step that prevents the failure in [Stage 3](03-troubleshooting-lvm.md):

```bash
df -h /
lsblk
sudo vgdisplay     # cek "Free PE / Size"
free -h
```

![Connectivity and disk pre-check](../images/04-precheck-konektivitas-dan-disk.png)

---

## 3. Download the Installation Assistant

```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
ls -lh wazuh-install.sh
head -n 3 wazuh-install.sh
```

![Download the installer](../images/01-install-wazuh-start.png)

**Mistake made earlier:** typing `wazuh-installer.sh` (with `-er`) → the server responded with `HTTP/2 403`. The correct filename is `wazuh-install.sh`.

---

## 4. Run the Installation

```bash
sudo bash ./wazuh-install.sh -a
```

Meaning of the `-a` flag (all-in-one): installs the **indexer, manager, filebeat, and dashboard** on a single host, and also creates the internal certificates and credentials.

Normal progress looks like this:

```text
INFO: Starting Wazuh installation assistant. Wazuh version: 4.14.11
INFO: Wazuh web interface port will be 443.
INFO: --- Dependencies ----
WARNING: The system has UFW enabled. Please ensure that traffic is allowed on these ports: 1515, 1514, 443.
INFO: --- Configuration files ---
INFO: Generating the root certificate.
...
INFO: --- Wazuh indexer ---
INFO: Wazuh indexer installation finished.
INFO: Wazuh indexer service started.
INFO: --- Wazuh server ---
INFO: Starting the Wazuh manager installation.
```

![Indexer & manager installation progress](../images/02-install-wazuh-indexer-manager.png)
![Installation log in progress](../images/03-install-wazuh-log-progress.png)

> `INFO: Verbose logging redirected to /var/log/wazuh-install.log` — this file is **only created after** the installer passes its initial stage. Running `tail` too early produces `No such file or directory` (visible in the initial check screenshot).

---

## 5. The Failure That Occurred

On the first attempt, installation stopped at the dashboard stage:

```text
15/12/2026 02:40:41 INFO: Starting Wazuh dashboard installation.
15/12/2026 02:40:41 ERROR: Wazuh dashboard installation failed.
15/12/2026 02:41:47 INFO: --- Removing existing Wazuh installation ---
15/12/2026 02:42:15 INFO: Installation cleaned.
```

![Installation failed due to a full disk](../images/05-install-gagal-no-space.png)

The root cause and its remediation are documented separately: **[03 · LVM Troubleshooting](03-troubleshooting-lvm.md)**.

---

## 6. Reinstallation & Verification

After expanding the LVM:

```bash
sudo apt clean
sudo rm -f ~/wazuh-install-files.tar
sudo bash ./wazuh-install.sh -a
```

![Reinstall after cleanup](../images/06-reinstall-setelah-cleanup.png)
![All services installed](../images/07-install-services-selesai.png)

Verify the services:

```bash
sudo systemctl status wazuh-indexer wazuh-manager wazuh-dashboard --no-pager
```

| Service | Status | Memory (observed) |
| :--- | :--- | :--- |
| `wazuh-indexer` | `active (running)` | ±1.4 GB |
| `wazuh-manager` | `active (running)` | ±1.1 GB |
| `wazuh-dashboard` | `active (running)` | ±167 MB |

![Dashboard service started](../images/08-dashboard-service-started.png)
![Indexer service](../images/11-service-wazuh-indexer.png)
![Manager service](../images/12-service-wazuh-manager.png)
![Dashboard service](../images/13-service-wazuh-dashboard.png)

---

## 7. Dashboard Access

```text
https://SIEM-IP
```

Default user: `admin` (password generated automatically by the installer and stored in `wazuh-install-files.tar` — **must be rotated**, see [04 · UFW Hardening](04-hardening-ufw.md)).

![Dashboard overview](../images/14-dashboard-overview.png)
![Dashboard navigation](../images/15-dashboard-menu.png)

> The browser will show a certificate warning because the CA is self-signed. For a lab this is acceptable; for production, use a certificate from an internal CA/LetsEncrypt with a valid domain.

---

## 8. Post-Installation Checklist

- [x] Three services `active (running)`
- [x] Dashboard accessible via HTTPS
- [x] `admin` password rotated
- [x] `wazuh-install-files.tar` deleted after the credentials were secured
- [x] UFW opens 443/1514/1515
- [ ] Agent groups verified (see [09 · Evidence Matrix](09-evidence-matrix.md))

---

⬅️ [01 · Architecture](01-arsitektur-dan-spesifikasi.md) · ➡️ [03 · LVM Troubleshooting](03-troubleshooting-lvm.md)
