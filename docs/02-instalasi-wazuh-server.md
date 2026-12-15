# 02 · Instalasi Wazuh Server (All-in-One)

Target: satu VM Ubuntu Server 24.04 LTS menjadi **Wazuh Manager + Indexer + Filebeat + Dashboard** versi **4.14.11**.

---

## 1. Prasyarat

| Komponen | Minimum | Dipakai di lab |
| :--- | :--- | :--- |
| vCPU | 4 | 4 |
| RAM | 8 GB | 8 GB (`7.8Gi` terbaca) |
| Disk | 50 GB | 50 GB (root LVM 48 GB setelah perbaikan) |
| OS | Ubuntu 22.04/24.04 LTS | Ubuntu Server 24.04 LTS |

> Wazuh Indexer (Java) adalah komponen paling rakus resource. Kurang dari 8 GB RAM akan menyebabkan instalasi gagal atau service sering restart.

---

## 2. Persiapan Sistem

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y curl wget gnupg apt-transport-https lsb-release
```

Verifikasi kapasitas **sebelum** instalasi — langkah ini yang mencegah kegagalan pada [Tahap 3](03-troubleshooting-lvm.md):

```bash
df -h /
lsblk
sudo vgdisplay     # cek "Free PE / Size"
free -h
```

![Pre-check konektivitas dan disk](../images/04-precheck-konektivitas-dan-disk.png)

---

## 3. Unduh Installation Assistant

```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
ls -lh wazuh-install.sh
head -n 3 wazuh-install.sh
```

![Unduh installer](../images/01-install-wazuh-start.png)

**Kesalahan yang pernah terjadi:** menulis `wazuh-installer.sh` (dengan `-er`) → server membalas `HTTP/2 403`. Nama berkas yang benar adalah `wazuh-install.sh`.

---

## 4. Eksekusi Instalasi

```bash
sudo bash ./wazuh-install.sh -a
```

Arti flag `-a` (all-in-one): memasang **indexer, manager, filebeat, dashboard** pada satu host, sekaligus membuat sertifikat dan kredensial internal.

Progres yang normal terlihat:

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

![Progres instalasi indexer & manager](../images/02-install-wazuh-indexer-manager.png)
![Log instalasi berjalan](../images/03-install-wazuh-log-progress.png)

> `INFO: Verbose logging redirected to /var/log/wazuh-install.log` — file ini **baru dibuat setelah** installer melewati tahap awal. Menjalankan `tail` terlalu dini menghasilkan `No such file or directory` (terlihat pada capture pre-check).

---

## 5. Kegagalan yang Terjadi

Pada percobaan pertama, instalasi berhenti di tahap dashboard:

```text
15/12/2026 02:40:41 INFO: Starting Wazuh dashboard installation.
15/12/2026 02:40:41 ERROR: Wazuh dashboard installation failed.
15/12/2026 02:41:47 INFO: --- Removing existing Wazuh installation ---
15/12/2026 02:42:15 INFO: Installation cleaned.
```

![Instalasi gagal karena disk penuh](../images/05-install-gagal-no-space.png)

Akar masalah dan perbaikannya didokumentasikan terpisah: **[03 · Troubleshooting LVM](03-troubleshooting-lvm.md)**.

---

## 6. Instalasi Ulang & Verifikasi

Setelah LVM diperluas:

```bash
sudo apt clean
sudo rm -f ~/wazuh-install-files.tar
sudo bash ./wazuh-install.sh -a
```

![Reinstall setelah cleanup](../images/06-reinstall-setelah-cleanup.png)
![Seluruh service selesai dipasang](../images/07-install-services-selesai.png)

Verifikasi service:

```bash
sudo systemctl status wazuh-indexer wazuh-manager wazuh-dashboard --no-pager
```

| Service | Status | Memori (observasi) |
| :--- | :--- | :--- |
| `wazuh-indexer` | `active (running)` | ±1.4 GB |
| `wazuh-manager` | `active (running)` | ±1.1 GB |
| `wazuh-dashboard` | `active (running)` | ±167 MB |

![Service dashboard started](../images/08-dashboard-service-started.png)
![Service indexer](../images/11-service-wazuh-indexer.png)
![Service manager](../images/12-service-wazuh-manager.png)
![Service dashboard](../images/13-service-wazuh-dashboard.png)

---

## 7. Akses Dashboard

```text
https://192.168.2.145
```

User default: `admin` (password dibuat otomatis oleh installer, tersimpan di `wazuh-install-files.tar` — **wajib dirotasi**, lihat [04 · Hardening UFW](04-hardening-ufw.md)).

![Dashboard overview](../images/14-dashboard-overview.png)
![Navigasi dashboard](../images/15-dashboard-menu.png)

> Browser akan menampilkan peringatan sertifikat karena CA-nya self-signed. Untuk lab, ini diterima; untuk produksi gunakan sertifikat dari CA internal/LetsEncrypt dengan domain valid.

---

## 8. Checklist Pasca-Instalasi

- [x] Tiga service `active (running)`
- [x] Dashboard dapat diakses via HTTPS
- [x] Password `admin` dirotasi
- [x] `wazuh-install-files.tar` dihapus setelah kredensial diamankan
- [x] UFW membuka 443/1514/1515
- [ ] Agent group terverifikasi (lihat [09 · Evidence Matrix](09-evidence-matrix.md))

---

⬅️ [01 · Arsitektur](01-arsitektur-dan-spesifikasi.md) · ➡️ [03 · Troubleshooting LVM](03-troubleshooting-lvm.md)
