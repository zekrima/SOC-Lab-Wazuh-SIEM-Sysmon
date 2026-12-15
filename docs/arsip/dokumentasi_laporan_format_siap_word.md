# LAPORAN IMPLEMENTASI PROYEK
## AI-Driven Hybrid SOC Lab: Wazuh SIEM + Sysmon + Suricata + OpenCode AI

* **Disusun oleh:** Zekrima Rizka (`github.com/zekrima`)
* **Tanggal:** 15 Desember 2026
* **Lingkungan Lab:** Wazuh `v4.14.11` | Ubuntu Server 24.04 LTS | Windows 11 + Sysmon64 | Suricata IDS | OpenCode AI CLI

---

### 1. Ringkasan Eksekutif & Arsitektur Sistem

Proyek ini membangun infrastruktur *Security Operations Center (SOC)* skala laboratorium dengan pendekatan hybrid yang menggabungkan visibilitas **Host/Endpoint (Sysmon)** dan **Network Intrusion Detection (Suricata)** ke dalam satu platform **SIEM/XDR terpusat (Wazuh 4.14.11)**. Untuk efisiensi sumber daya komputasi, simulasi serangan berbasis teknik *MITRE ATT&CK* dijalankan oleh **OpenCode AI CLI** dari sistem host menggantikan mesin virtual penyerang konvensional.

#### Spesifikasi Node Jaringan Lab

| Nama Host / Node | Sistem Operasi | Alamat IP / Segmen | Peran & Layanan Utama |
| :--- | :--- | :--- | :--- |
| **endpointserver** | Ubuntu Server 24.04 LTS | `192.168.2.145` | **Central SIEM & XDR:** Wazuh Manager, Indexer, Filebeat, Dashboard (`v4.14.11`), Storage LVM 48 GB |
| **Windows_sysmon** | Windows 11 | `192.168.2.0/24` | **Endpoint Victim:** Wazuh Agent (`v4.14.11`), Sysmon64 (`SwiftOnSecurity`), PowerShell Operational Logs |
| **ubuntu-suricata** | Ubuntu Server LTS | `192.168.2.0/24` | **Network Guard (IDS):** Wazuh Agent (`v4.14.11`), Suricata IDS (`Emerging Threats`), `/var/log/suricata/eve.json` |
| **Host Attacker** | Host OS (CLI) | `192.168.2.0/24` | **Autonomous Red Team:** OpenCode AI CLI untuk orkestrasi skenario serangan terkendali |

---

### 2. Rincian Langkah Pengerjaan & Verifikasi

#### Tahap 1: Instalasi Core Wazuh SIEM Server (`endpointserver`)
1. **Validasi Repositori & Skrip Instalasi:** Mengunduh skrip resmi Wazuh Installation Assistant untuk rilis 4.14 (`https://packages.wazuh.com/4.14/wazuh-install.sh`).
2. **Eksekusi Instalasi All-in-One:** Menjalankan `sudo bash ./wazuh-install.sh -a` untuk memasang dan mengonfigurasi seluruh komponen inti (`wazuh-indexer`, `wazuh-manager`, `filebeat`, dan `wazuh-dashboard`).

> **[TEMPELKAN CAPTURE 1: Terminal proses instalasi Wazuh Server berhasil selesai]**

---

#### Tahap 2: Troubleshooting Kapasitas Disk & Ekspansi Partisi LVM (`24 GB` ke `48 GB`)
1. **Analisis Kegagalan Instalasi Dashboard:** Saat proses pemasangan `wazuh-dashboard_4.14.11-1_amd64.deb`, sistem mengalami kegagalan dengan pesan log `Error writing to file - write (28: No space left on device)`.
2. **Pemeriksaan Struktur Partisi:** Hasil perintah `df -h`, `lsblk`, dan `sudo vgdisplay` menunjukkan virtual disk `sda` memiliki kapasitas fisik **50 GB**, tetapi installer default Ubuntu Server LVM hanya mengalokasikan **24 GB** ke `/dev/ubuntu-vg/ubuntu-lv` dan menyisakan **24 GB** ruang kosong pada Volume Group.
3. **Ekspansi Volume Secara Online:** Memperluas partisi root hingga 100% kapasitas tersedia menggunakan perintah:
   * `sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv`
   * `sudo resize2fs /dev/ubuntu-vg/ubuntu-lv`
4. **Hasil Verifikasi:** Ruang partisi `/` meningkat menjadi **48 GB** (`36 GB` kosong), dan instalasi ulang Wazuh berjalan lancar hingga selesai.

> **[TEMPELKAN CAPTURE 2: Output df -h setelah LVM resize menjadi 48 GB]**

---

#### Tahap 3: Konfigurasi Firewall (UFW) & Hardening Keamanan
1. **Pembukaan Port Komunikasi SIEM:** Mengizinkan akses port esensial pada UFW (`sudo ufw allow 443/tcp`, `1514/tcp`, `1515/tcp`) dan memuat ulang kebijakan firewall (`sudo ufw reload`).
2. **Pengubahan Kredensial Admin:** Mengganti password default user `admin` menggunakan `wazuh-passwords-tool.sh` dengan kombinasi huruf besar, huruf kecil, angka, dan simbol yang diizinkan oleh validasi skrip (`.*+?-`).
3. **Pembersihan File Sensitif:** Memverifikasi keberhasilan login ke `https://192.168.2.145` dan menghapus berkas arsip kredensial mentah `wazuh-install-files.tar`.

> **[TEMPELKAN CAPTURE 3: Halaman utama Wazuh Dashboard setelah berhasil login]**

---

#### Tahap 4: Konfigurasi Centralized Agent Groups
1. **Segmentasi Grup Agent:** Membuat dua grup agent terpisah di Wazuh Manager (`windows-endpoints` dan `linux-sensors`) menggunakan `/var/ossec/bin/agent_groups`.
2. **Kebijakan Telemetri Terpusat:** Menyusun berkas `/var/ossec/etc/shared/windows-endpoints/agent.conf` untuk menarik log dari channel `Microsoft-Windows-Sysmon/Operational` dan `Microsoft-Windows-PowerShell/Operational`, lalu memvalidasi sintaks XML dengan `verify-agent-conf`.

> **[TEMPELKAN CAPTURE 4: Output konfigurasi agent_groups dan verify-agent-conf: OK]**

---

#### Tahap 5: Instrumentasi Endpoint Victim — Windows 11 & Sysmon (`Windows_sysmon`)
1. **Pemasangan Sysmon64:** Mengunduh Sysmon dan profil deteksi **SwiftOnSecurity** (`sysmonconfig-export.xml`), kemudian memasang layanan Sysmon (`Sysmon64.exe -accepteula -i sysmonconfig.xml`).
2. **Pemasangan & Perbaikan Wazuh Agent:**
   * Memasang `wazuh-agent-4.14.11-1.msi` yang diarahkan ke `192.168.2.145` dalam grup `windows-endpoints`.
   * Memperbaiki error pembacaan konfigurasi XML (`ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)`) dengan menulis ulang `ossec.conf` menggunakan encoding ASCII bersih tanpa karakter BOM.
   * Mendaftarkan kunci enkripsi secara eksplisit via `agent-auth.exe -f -m 192.168.2.145 -A Windows_sysmon -G windows-endpoints` dan menjalankan layanan `WazuhSvc`.
3. **Hasil Verifikasi:** Layanan `WazuhSvc` berjalan stabil (`Running`) dan agent `Windows_sysmon` terbaca berstatus **Active** di Wazuh Dashboard.

> **[TEMPELKAN CAPTURE 5: Status agent Windows_sysmon Active di Wazuh Dashboard]**

---

### 3. Matriks Kendala & Solusi (Troubleshooting Log)

| No | Permasalahan | Akar Penyebab | Tindakan Penyelesaian |
| :---: | :--- | :--- | :--- |
| 1 | `HTTP/2 403` saat mengunduh installer Wazuh | Penulisan nama berkas skrip yang keliru (`wazuh-installer.sh`) | Menggunakan URL resmi `https://packages.wazuh.com/4.14/wazuh-install.sh` |
| 2 | `No space left on device` saat instalasi Dashboard | Alokasi LVM default Ubuntu Server hanya 24 GB dari 50 GB disk | Melakukan ekspansi LVM live (`lvextend` + `resize2fs`) menjadi 48 GB |
| 3 | Password admin baru ditolak skrip Wazuh | Validasi regex skrip hanya mendukung simbol `.*+?-` | Mengganti simbol `@` dan `$` dengan `.` dan `*` pada password baru |
| 4 | Layanan `WazuhSvc` berhenti otomatis (`line 0 error`) | Berkas `ossec.conf` kosong atau terpengaruh UTF-16 BOM | Menulis ulang `ossec.conf` berformat ASCII dan mendaftarkan ulang kunci via `agent-auth.exe` |

---

### 4. Rencana Tahap Berikutnya
1. **Deployment Sensor Jaringan (`ubuntu-suricata`):** Menyelesaikan instalasi OS Ubuntu Server pada VM kedua, memasang Suricata IDS (`Emerging Threats`), dan menghubungkan log `/var/log/suricata/eve.json` ke grup `linux-sensors`.
2. **Pengembangan Custom Rules (`local_rules.xml`):** Menambahkan deteksi khusus untuk teknik *Encoded PowerShell* (`T1059.001`) dan *Discovery Commands* (`T1082`).
3. **Pengujian Serangan OpenCode AI CLI:** Menjalankan skenario simulasi serangan terkendali dan memverifikasi korelasi peringatan keamanan di Wazuh Dashboard.