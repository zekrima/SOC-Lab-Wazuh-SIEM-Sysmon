# 03 · Troubleshooting: Disk Penuh & Ekspansi LVM

Studi kasus paling instruktif pada Phase 1: instalasi SIEM gagal **bukan** karena konfigurasi, tetapi karena alokasi storage default Ubuntu Server.

---

## 1. Gejala

Instalasi `wazuh-install.sh -a` berhenti tepat sebelum selesai:

```text
15/12/2026 02:39:39 INFO: Starting Filebeat installation.
15/12/2026 02:40:41 INFO: --- Wazuh dashboard ----
15/12/2026 02:40:41 INFO: Starting Wazuh dashboard installation.
15/12/2026 02:40:41 ERROR: Wazuh dashboard installation failed.
15/12/2026 02:41:47 INFO: --- Removing existing Wazuh installation ---
```

![Dashboard gagal dipasang](../images/05-install-gagal-no-space.png)

Installer melakukan **rollback otomatis** — manager, indexer, dan filebeat yang sudah terpasang ikut dihapus. Ini penting: kegagalan di tahap akhir bukan berarti harus mengulang dari nol, tetapi seluruh komponen memang dibersihkan.

Pesan sebenarnya ada di log verbose:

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

Temuan:

| Observasi | Nilai |
| :--- | :--- |
| Virtual disk `sda` | **50 GB** |
| Logical volume root `ubuntu--vg-ubuntu--lv` | **24 GB** |
| Free PE / Size pada Volume Group | **±24 GB tidak terpakai** |
| Pemakaian root saat gagal | ~100% |

**Akar masalah:** Ubuntu Server installer (subiquity) dengan skema LVM default hanya mengalokasikan sebagian disk ke root LV dan menyisakan sisanya sebagai free extent. Wazuh All-in-One butuh ±20–25 GB hanya untuk paket + index, sehingga 24 GB tidak cukup.

---

## 3. Perbaikan (Live, Tanpa Reboot)

```bash
# 1. Perluas logical volume memakai seluruh free extent
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv

# 2. Perluas filesystem agar mengikuti ukuran LV
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv

# 3. Verifikasi
df -h /
```

Hasil: root menjadi **48 GB** dengan **±36 GB** tersedia.

> `lvextend` aman dilakukan saat sistem berjalan. `resize2fs` untuk ext4 mendukung *online resize* (fs dapat di-*mount* saat diperbesar). Tidak perlu live USB atau rescue mode.

---

## 4. Instalasi Ulang

```bash
sudo apt clean
sudo rm -f ~/wazuh-install-files.tar
sudo bash ./wazuh-install.sh -a
```

![Reinstall setelah cleanup](../images/06-reinstall-setelah-cleanup.png)
![Instalasi selesai](../images/07-install-services-selesai.png)

---

## 5. Verifikasi Akhir

```bash
df -h /
sudo systemctl is-active wazuh-indexer wazuh-manager wazuh-dashboard
free -h
```

Semua service mengembalikan `active`, dan instalasi berakhir dengan:

```text
INFO: Wazuh dashboard installation finished.
INFO: wazuh-dashboard service started.
INFO: The filebeat.yml file has been updated to use the Filebeat Keystore username and password.
```

---

## 6. Pencegahan

Saat instalasi Ubuntu Server, pilih **"Use an entire disk"** *tanpa* LVM, atau jika memakai LVM:

1. Setelah instalasi selesai dan sebelum memasang aplikasi berat, jalankan `lvextend -l +100%FREE` + `resize2fs`.
2. Sisakan minimal 20 GB untuk stack Wazuh all-in-one.
3. Untuk produksi, pisahkan `/var/lib/wazuh-indexer` ke volume sendiri agar pertumbuhan index tidak memenuhi root.

---

## 7. Pelajaran

- Baca **log verbose**, bukan hanya output stdout installer — pesan `dashboard failed` tidak menunjukkan penyebab sebenarnya.
- Kegagalan installer yang melakukan rollback menghapus semua komponen; jangan menduga hanya satu paket yang gagal.
- `df -h` sebelum instalasi adalah kebiasaan wajib, bukan opsional.

---

⬅️ [02 · Instalasi Wazuh](02-instalasi-wazuh-server.md) · ➡️ [04 · Hardening UFW](04-hardening-ufw.md)
