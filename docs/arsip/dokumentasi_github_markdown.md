# 🛡️ AI-Driven Hybrid SOC Lab: Wazuh SIEM + Sysmon + Suricata + OpenCode AI

Dokumentasi lengkap pembangunan *Home Lab Security Operations Center (SOC)* berbasis arsitektur hybrid yang menggabungkan pemantauan **Endpoint (Host-based)** dan **Network IDS**, serta menggunakan **OpenCode AI CLI** sebagai *Autonomous Red Team / Attack Simulator* untuk menghemat sumber daya komputasi dibandingkan penggunaan VM Kali Linux tradisional.

---

## 🏗️ Arsitektur & Topologi Lab

```text
+-------------------------------------------------------------------+
|                   ATTACKER LAYER (Host / CLI)                     |
|                        OpenCode AI Agent                          |
|     (Automated MITRE ATT&CK Reconnaissance & Execution Playbooks)   |
+---------------------------------+---------------------------------+
                                  |
                 Attack Traffic   |   Simulated Payloads
          +-----------------------+-----------------------+
          v                                               v
+-------------------------+                     +-------------------------+
|   NETWORK GUARD NODE    |                     |   ENDPOINT VICTIM NODE  |
|   ubuntu-suricata       |                     |   Windows_sysmon        |
|   Ubuntu Server +       |                     |   Windows 11 +          |
|   Suricata IDS + Agent  |                     |   Sysmon + Agent        |
+------------+------------+                     +------------+------------+
             |                                               |
             | EVE JSON Logs (Port 1514/TCP)                 | EventChannel (Port 1514/TCP)
             +-----------------------+-----------------------+
                                     v
                   +-----------------------------------+
                   |     CENTRAL SIEM & XDR MANAGER    |
                   |     endpointserver (Wazuh 4.14.11)|
                   |  Manager + Indexer + Dashboard    |
                   |  Active Response & Custom Rules   |
                   +-----------------------------------+
```

### Spesifikasi Komponen & Peran Node

| Hostname / Node | Sistem Operasi | Peran di Lab | Stack & Konfigurasi Utama |
| :--- | :--- | :--- | :--- |
| **`endpointserver`** (`192.168.2.145`) | Ubuntu Server 24.04 LTS | **Central SIEM & XDR** | Wazuh All-in-One `v4.14.11` (Manager, Indexer, Filebeat, Dashboard), LVM 48 GB, UFW Hardened |
| **`Windows_sysmon`** | Windows 11 | **Endpoint Victim** | Wazuh Agent `v4.14.11`, Sysmon64 (`SwiftOnSecurity` config), PowerShell Operational Logs |
| **`ubuntu-suricata`** | Ubuntu Server LTS | **Network Guard (IDS)** | Wazuh Agent `v4.14.11`, Suricata IDS (`Emerging Threats`), `/var/log/suricata/eve.json` |
| **Host CLI** | Host OS | **Autonomous Red Team** | **OpenCode CLI** untuk simulasi serangan terarah berbasis MITRE ATT&CK |

---

## 📋 Log Langkah Pengerjaan & Implementasi

### Langkah 1: Persiapan & Instalasi Core Wazuh Server (`endpointserver`)
1. **Verifikasi Konektivitas & Koreksi Skrip Installer:**
   * Melakukan pengujian koneksi TLS/HTTPS ke `packages.wazuh.com` dan memperbaiki nama berkas skrip instalasi resmi (`wazuh-install.sh` pada rilis `4.14` setelah sebelumnya terjadi `HTTP/2 403` akibat penulisan `wazuh-installer.sh`).
2. **Eksekusi Wazuh Installation Assistant (`v4.14.11`):**
   * Menjalankan instalasi All-in-One (`sudo bash ./wazuh-install.sh -a`) untuk memasang `wazuh-indexer`, `wazuh-manager`, `filebeat`, dan `wazuh-dashboard`.

📸 **Capture Proses Instalasi Wazuh Server:**
![Instalasi Wazuh Server](images/01-wazuh-server-install.png)

---

### Langkah 2: Troubleshooting Kapasitas Penyimpanan & Ekspansi LVM (`24 GB` ➔ `48 GB`)
1. **Identifikasi Akar Masalah:**
   * Proses instalasi sempat terhenti pada tahap akhir (`ERROR: Wazuh dashboard installation failed`) dengan pesan pada `/var/log/wazuh-install.log`: `Error writing to file - write (28: No space left on device)`.
   * Pemeriksaan partisi (`df -h`, `lsblk`, `sudo vgdisplay`) menunjukkan disk virtual `sda` berkapasitas **50 GB**, namun partisi root LVM bawaan Ubuntu Server (`ubuntu--vg-ubuntu--lv`) hanya mengalokasikan **24 GB** dan menyisakan **24 GB** (`Free PE / Size`) yang belum terpakai.
2. **Ekspansi Volume Secara Live & Instalasi Ulang:**
   * Memperluas volume logis root ke seluruh ruang kosong tanpa *reboot*:
     ```bash
     sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
     sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
     ```
   * Kapasitas partisi `/` bertambah menjadi **48 GB** (`36 GB` tersedia), kemudian instalasi ulang `sudo bash ./wazuh-install.sh -a` berjalan tuntas hingga seluruh layanan aktif.

📸 **Capture Ekspansi LVM & Instalasi Berhasil:**
![LVM Resize dan Instalasi Sukses](images/02-lvm-resize-success.png)

---

### Langkah 3: Konfigurasi Firewall UFW & Hardening Akses Dashboard
1. **Pembukaan Port SIEM pada UFW:**
   * Mengizinkan lalu lintas masuk pada port esensial Wazuh dan memuat ulang UFW:
     * `443/tcp` — Akses Web Wazuh Dashboard
     * `1514/tcp` — Komunikasi dan pengiriman log dari Wazuh Agent
     * `1515/tcp` — Pendaftaran (*enrollment*) agent baru
2. **Penggantian Password Default & Pembersihan Kredensial:**
   * Mengubah password bawaan user `admin` menggunakan `wazuh-passwords-tool.sh` sesuai validasi karakter simbol yang didukung skrip (`.*+?-`).
   * Memverifikasi akses login ke `https://192.168.2.145` dan menghapus berkas arsip password polos `wazuh-install-files.tar`.

📸 **Capture Akses Wazuh Dashboard:**
![Wazuh Dashboard Login](images/03-wazuh-dashboard.png)

---

### Langkah 4: Konfigurasi Centralized Agent Groups (`windows-endpoints` & `linux-sensors`)
1. **Pembuatan Group Agent:**
   * Membuat dua grup terpisah pada Wazuh Manager (`/var/ossec/bin/agent_groups`) agar kebijakan deteksi host Windows dan sensor jaringan Linux terisolasi rapi: `windows-endpoints` dan `linux-sensors`.
2. **Kebijakan Pengumpulan Log Sysmon & PowerShell:**
   * Menambahkan konfigurasi terpusat pada `/var/ossec/etc/shared/windows-endpoints/agent.conf` untuk membaca channel `Microsoft-Windows-Sysmon/Operational` dan `Microsoft-Windows-PowerShell/Operational`, lalu memvalidasinya menggunakan `verify-agent-conf`.

📸 **Capture Konfigurasi Agent Groups:**
![Wazuh Agent Groups](images/04-wazuh-agent-groups.png)

---

### Langkah 5: Instrumentasi Endpoint Victim — Windows 11 + Sysmon (`Windows_sysmon`)
1. **Instalasi Sysmon64:**
   * Mengunduh Sysmon dan profil deteksi komunitas **SwiftOnSecurity** (`sysmonconfig-export.xml`) ke `C:\Sysmon`, lalu memasangnya via `Sysmon64.exe -accepteula -i sysmonconfig.xml`.
2. **Instalasi & Troubleshooting Wazuh Agent Windows 11:**
   * Memasang `wazuh-agent-4.14.11-1.msi` menuju Manager `192.168.2.145` dengan nama agent `Windows_sysmon` dan grup `windows-endpoints`.
   * Mengatasi kendala layanan `WazuhSvc` yang gagal berjalan (`NET HELPMSG 3534` & `ERROR: (1226): Error reading XML file 'ossec.conf': (line 0)`) dengan menulis ulang `ossec.conf` berformat ASCII bersih tanpa karakter BOM melalui PowerShell Administrator.
   * Melakukan pendaftaran kunci autentikasi secara eksplisit menggunakan `agent-auth.exe -f -m 192.168.2.145 -A Windows_sysmon -G windows-endpoints` dan menyalakan `WazuhSvc` hingga berstatus **Running** serta tampil **Active** di Wazuh Dashboard.

📸 **Capture Sysmon & Agent `Windows_sysmon` Active:**
![Windows 11 Sysmon & Wazuh Agent Active](images/05-windows-sysmon-active.png)

---

## ⏳ Tahapan Selanjutnya (In Progress & Next Steps)

- [ ] **Provisioning VM Network Guard (`ubuntu-suricata`):** Menyelesaikan pengunduhan ISO dan instalasi OS Ubuntu Server pada VM kedua.
- [ ] **Instalasi Suricata IDS & Wazuh Agent:** Memasang Suricata (`suricata-update`), mengonfigurasi pemantauan interface jaringan lab, memasang `wazuh-agent` (`ubuntu-suricata` ke grup `linux-sensors`), dan meneruskan log `/var/log/suricata/eve.json` ke Wazuh Manager.
- [ ] **Penerapan Custom Detection Rules (`local_rules.xml`):** Menambahkan aturan deteksi khusus untuk memetakan teknik MITRE ATT&CK (`T1059.001` *Encoded PowerShell*, `T1082` *System Discovery*, `T1046` *Network Service Discovery*).
- [ ] **Simulasi Serangan Berbasis OpenCode AI CLI:** Menjalankan skenario *Purple Team* terkendali dari host CLI menggunakan OpenCode untuk memvalidasi korelasi alert antara Suricata (jaringan) dan Sysmon (endpoint) di Wazuh Dashboard.

---

## 🛠️ Ringkasan Pembelajaran & Troubleshooting

| Kendala yang Ditemui | Penyebab | Solusi yang Diterapkan |
| :--- | :--- | :--- |
| `HTTP/2 403` saat mengunduh installer Wazuh | Kesalahan nama file pada URL (`wazuh-installer.sh`) | Menggunakan nama berkas resmi `https://packages.wazuh.com/4.14/wazuh-install.sh` |
| `No space left on device` saat instalasi Dashboard | Default LVM Ubuntu Server hanya mengalokasikan 24 GB dari 50 GB disk | Ekspansi LVM secara live menggunakan `lvextend -l +100%FREE` dan `resize2fs` menjadi 48 GB |
| Password baru ditolak `wazuh-passwords-tool.sh` | Validasi regex skrip hanya menerima simbol `.*+?-` (menolak `@` dan `$`) | Menggunakan kombinasi simbol yang diizinkan (`.` dan `*`) |
| `ERROR: (1226) Error reading XML file 'ossec.conf': (line 0)` | File `ossec.conf` di Windows kosong / korup encoding UTF-16 BOM | Menulis ulang `ossec.conf` bersih dengan `-Encoding ascii` dan mendaftarkan ulang via `agent-auth.exe` |