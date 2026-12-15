# 07 · Matriks Troubleshooting

Kumpulan kendala nyata selama Phase 1, akar penyebab, dan solusi yang diverifikasi. Bagian ini adalah inti nilai portofolio: menunjukkan cara berpikir saat sistem gagal, bukan hanya saat berhasil.

---

## Ringkasan

| # | Gejala | Akar Penyebab | Solusi | Status |
| :-: | :--- | :--- | :--- | :--- |
| 1 | `HTTP/2 403` saat mengunduh installer | Nama berkas salah: `wazuh-installer.sh` | Gunakan `wazuh-install.sh` | ✅ |
| 2 | `write (28: No space left on device)` | LVM default hanya 24 GB dari 50 GB | `lvextend -l +100%FREE` + `resize2fs` → 48 GB | ✅ |
| 3 | Password ditolak `wazuh-passwords-tool.sh` | Validasi regex hanya menerima `.*+?-` | Ganti simbol `@`/`$` dengan `.`/`*` | ✅ |
| 4 | `WazuhSvc` gagal start — `(1226) line 0` | `ossec.conf` kosong / UTF-16 BOM | Tulis ulang `-Encoding ascii` + `agent-auth -f` | ✅ |
| 5 | `tail: cannot open '/var/log/wazuh-install.log'` | Log verbose baru dibuat setelah tahap awal installer | Tunggu hingga installer mencetak pesan *verbose logging redirected* | ℹ️ |
| 6 | Dashboard HTTPS "Not secure" | Sertifikat self-signed | Diterima untuk lab; produksi pakai CA internal | ℹ️ |
| 7 | Agent tampil di grup `default` | Registrasi grup belum diterapkan ulang | `agent_groups -a -i 001 -g windows-endpoints` | ⚠️ |

---

## Detail

### 1 · `HTTP/2 403` saat unduh installer

```bash
curl -I https://packages.wazuh.com/4.14/wazuh-installer.sh
# HTTP/2 403
```

Path tidak ada → CDN membalas 403 (bukan 404). Nama resmi skrip adalah `wazuh-install.sh`:

```bash
curl -sO https://packages.wazuh.com/4.14/wazuh-install.sh
```

![Pre-check konektivitas](../images/04-precheck-konektivitas-dan-disk.png)

**Pelajaran:** 403 pada repositori publik sering berarti *salah path*, bukan masalah izin.

---

### 2 · Disk penuh saat instalasi dashboard

```text
ERROR: Wazuh dashboard installation failed.
```

Log verbose menunjukkan `write (28: No space left on device)`.

```bash
sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
```

Root: 24 GB → **48 GB**. Instalasi ulang berhasil.

![Instalasi gagal karena disk](../images/05-install-gagal-no-space.png)

Detail: [03 · Troubleshooting LVM](03-troubleshooting-lvm.md)

---

### 3 · Password ditolak oleh tool rotasi

```text
ERROR: The password must have a length between 8 and 64 characters and contain at
least one upper and lower case letter, a number and a symbol(.*+?-).
```

Password `Contoh@2026$` ditolak bukan karena lemah, tetapi karena `@` dan `$` di luar himpunan simbol yang diterima skrip (`.*+?-`). Gunakan simbol dari himpunan tersebut.

**Pelajaran:** selalu baca pesan validasi secara literal; tool bisa lebih ketat dari kebijakan organisasi.

---

### 4 · `WazuhSvc` gagal berjalan di Windows

```text
NET HELPMSG 3534
ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)
```

`line 0` menandakan parser gagal pada byte pertama — ciri khas **BOM UTF-16**. Perbaikan:

```powershell
Set-Content -Path 'C:\Program Files (x86)\ossec-agent\ossec.conf' -Value $conf -Encoding ascii
& "C:\Program Files (x86)\ossec-agent\agent-auth.exe" -f -m 192.168.2.145 -A Windows_sysmon -G windows-endpoints
Start-Service WazuhSvc
```

Detail lengkap: [06 · Windows & Sysmon](06-windows-sysmon-agent.md)

---

### 5 · Log installer "tidak ditemukan"

```text
tail: cannot open '/var/log/wazuh-install.log' for reading: No such file or directory
```

Normal. Installer membuat file log verbose **setelah** melewati pemeriksaan awal. Menjalankan `tail` terlalu cepat menghasilkan error ini — bukan indikasi kegagalan.

---

### 6 · Peringatan sertifikat dashboard

Browser menampilkan "Not secure" karena dashboard memakai sertifikat self-signed yang dibuat installer. Untuk lab ini diterima; untuk produksi gunakan sertifikat dari CA internal atau Let's Encrypt dengan FQDN valid.

---

### 7 · Agent masih di grup `default`

Dashboard menunjukkan agent `001` pada grup `default` meski `agent.conf` untuk `windows-endpoints` sudah disiapkan.

```bash
sudo /var/ossec/bin/agent_groups -a -i 001 -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -s -i 001
```

```powershell
Restart-Service WazuhSvc
```

Status: **belum terverifikasi ulang** — dicatat sebagai known gap.

---

## Pola yang Berulang

| Pola | Contoh di lab ini |
| :--- | :--- |
| Pesan error tingkat tinggi menyembunyikan penyebab | `dashboard failed` ← sebenarnya disk penuh |
| Masalah encoding tampil sebagai error sintaks | `line 0` ← BOM UTF-16 |
| Kegagalan "izin" sebenarnya "path salah" | `403` ← nama file keliru |
| Konfigurasi benar tapi tidak aktif | `agent.conf` benar, grup masih `default` |
| Service `active` ≠ pipeline bekerja | verifikasi dilakukan sampai event muncul di dashboard |

---

⬅️ [06 · Windows & Sysmon](06-windows-sysmon-agent.md) · ➡️ [08 · Roadmap](08-roadmap.md)
