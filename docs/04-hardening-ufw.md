# 04 · Hardening Firewall (UFW) & Rotasi Kredensial

Dua hal yang membedakan lab "jalan" dengan lab "layak portofolio": **permukaan serangan yang dibatasi** dan **kredensial default yang sudah diganti**.

---

## 1. Kondisi Awal

```bash
systemctl status ufw
# Active: inactive (dead)
```

UFW terpasang tetapi tidak aktif. Selama instalasi, installer Wazuh sendiri memberi peringatan:

```text
WARNING: The system has UFW enabled. Please ensure that traffic is allowed on these ports: 1515, 1514, 443.
```

---

## 2. Rule yang Dibutuhkan

| Port | Protokol | Fungsi | Sumber |
| :--- | :--- | :--- | :--- |
| `443/tcp` | HTTPS | Wazuh Dashboard | Admin |
| `1514/tcp` | TCP | Agent → Manager (event & keep-alive) | Agent |
| `1515/tcp` | TCP | Enrollment agent baru | Agent |
| `22/tcp` | SSH | Administrasi | Sudah ada |
| `123/udp` | NTP | Sinkronisasi waktu (penting untuk korelasi log) | Sudah ada |

---

## 3. Penerapan

```bash
sudo ufw allow 443/tcp     # Dashboard
sudo ufw allow 1514/tcp    # Komunikasi agent
sudo ufw allow 1515/tcp    # Enrollment agent
sudo ufw reload
sudo ufw status numbered
```

![Rule UFW diterapkan](../images/09-ufw-rules-applied.png)
![Status UFW numbered](../images/10-ufw-status-numbered.png)

Hasil:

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

> Catatan: `ufw allow` otomatis membuat rule IPv4 **dan** IPv6. `ufw reload` diperlukan agar perubahan langsung berlaku tanpa memutus sesi.

---

## 4. Rotasi Password Admin

Installer menyimpan seluruh kredensial di `wazuh-install-files.tar`. Password default **wajib** diganti, dan arsip tersebut harus dihapus setelah kredensial diamankan.

```bash
sudo /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh \
  -u admin -p '<password-baru>'
```

**Kendala:** skrip menolak password yang mengandung `@` atau `$` dengan pesan:

```text
ERROR: The password must have a length between 8 and 64 characters and contain at
least one upper and lower case letter, a number and a symbol(.*+?-).
```

Validasi regex skrip hanya menerima himpunan simbol `.*+?-`. Password dengan `@`/`$` ditolak meski secara umum kuat. Solusi: gunakan kombinasi yang lolos validasi, misalnya pola `Contoh.Lab2026*` (ilustrasi pola, bukan kredensial yang dipakai).

Setelah berhasil:

```text
INFO: Updating the internal users.
INFO: A backup of the internal users has been saved in the /etc/wazuh-indexer/internalusers-backup folder.
INFO: The filebeat.yml file has been updated to use the Filebeat Keystore username and password.
WARNING: Password changed. Remember to update the password in the Wazuh dashboard,
Wazuh server, and Filebeat nodes if necessary, and restart the services.
```

Kemudian:

```bash
rm -f ~/wazuh-install-files.tar
```

> Jika password juga dipakai oleh Filebeat/API, jalankan mode `-a` pada tool tersebut agar seluruh komponen internal ikut diperbarui, lalu restart service terkait.

---

## 5. Verifikasi

```bash
sudo ufw status verbose
curl -k -I https://192.168.2.145
sudo systemctl is-active wazuh-indexer wazuh-manager wazuh-dashboard
```

- Dashboard merespons `HTTP/1.1 200 OK` (dengan `-k` karena self-signed).
- Login berhasil dengan password baru.
- Tidak ada service yang gagal setelah rotasi.

---

## 6. Hardening Lanjutan (Rekomendasi)

Rule di atas masih `ALLOW IN Anywhere`. Untuk lab yang lebih ketat:

```bash
# Batasi port agent hanya ke subnet lab
sudo ufw delete allow 1514/tcp
sudo ufw allow from 192.168.2.0/24 to any port 1514 proto tcp
sudo ufw allow from 192.168.2.0/24 to any port 1515 proto tcp

# Batasi SSH ke host admin saja
sudo ufw delete allow 22/tcp
sudo ufw allow from 192.168.2.10 to any port 22 proto tcp
```

Tambahan yang belum diterapkan pada Phase 1:

- [ ] `PermitRootLogin no` dan autentikasi key-only pada SSH
- [ ] Fail2ban untuk SSH & dashboard
- [ ] Sertifikat dashboard dari CA internal (bukan self-signed)
- [ ] `ufw default deny incoming` eksplisit + audit rule berkala

---

## 7. Pelajaran

- Urutan aman: **aktifkan firewall → buka port → verifikasi agent masih connect**. Membalik urutan membuat agent "hilang" tanpa error yang jelas.
- Port `1514` adalah jalur data; `1515` hanya dipakai saat enrollment. Menutup `1515` setelah semua agent terdaftar adalah hardening yang wajar.
- Validasi password pada tool resmi bisa lebih ketat daripada kebijakan umum — baca pesan error, jangan menebak.

---

⬅️ [03 · LVM](03-troubleshooting-lvm.md) · ➡️ [05 · Agent Groups](05-agent-groups-dan-telemetri.md)
