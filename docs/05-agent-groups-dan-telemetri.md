# 05 · Centralized Agent Groups & Kebijakan Telemetri

Tujuan: memisahkan kebijakan koleksi log antara **endpoint Windows** dan **sensor Linux**, sehingga konfigurasi tidak perlu disentuh satu per satu di tiap agent.

---

## 1. Konsep

Wazuh mendukung *centralized configuration*: file `agent.conf` di dalam direktori grup akan dikirim ke semua agent yang menjadi anggota grup tersebut. Perubahan di manager langsung berlaku tanpa login ke endpoint.

```text
/var/ossec/etc/shared/
├── default/agent.conf
├── windows-endpoints/agent.conf
└── linux-sensors/agent.conf
```

---

## 2. Membuat Grup

```bash
sudo /var/ossec/bin/agent_groups -a -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -a -g linux-sensors -q
sudo /var/ossec/bin/agent_groups -l
```

Verifikasi direktori terbentuk:

```bash
ls -l /var/ossec/etc/shared/
```

---

## 3. Kebijakan `windows-endpoints`

File: `/var/ossec/etc/shared/windows-endpoints/agent.conf`

```xml
<agent_config>
  <!-- Proses, network connection, file create, registry, driver load -->
  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <!-- Script block logging: mendeteksi encoded/obfuscated PowerShell (T1059.001) -->
  <localfile>
    <location>Microsoft-Windows-PowerShell/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>
</agent_config>
```

Salinan siap pakai: [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf). Versi yang dipakai pada Phase 2 menambahkan blok `syscheck` (FIM real-time) — lihat [10 · Custom Detection Rules](10-custom-detection-rules.md).

Mengapa dua channel ini:

| Channel | Nilai deteksi |
| :--- | :--- |
| Sysmon/Operational | Event ID 1 (process create), 3 (network), 11 (file create), 12/13 (registry), 22 (DNS query) |
| PowerShell/Operational | Event ID 4104 (script block) — kunci untuk mendeteksi payload ter-encode |

---

## 4. Validasi Sintaks

```bash
sudo /var/ossec/bin/verify-agent-conf
```

Keluaran yang diharapkan:

```text
verify-agent-conf: Verifying [etc/shared/default/agent.conf]
verify-agent-conf: Verifying [etc/shared/windows-endpoints/agent.conf]
verify-agent-conf: Verifying [etc/shared/linux-sensors/agent.conf]
verify-agent-conf: OK
```

Jika ada kesalahan XML, tool akan menunjuk file dan barisnya — selalu jalankan sebelum restart manager.

---

## 5. Menerapkan ke Agent

Saat enrollment, tentukan grup:

```powershell
agent-auth.exe -m 192.168.2.145 -A Windows_sysmon -G windows-endpoints
```

Atau pindahkan agent yang sudah terdaftar:

```bash
sudo /var/ossec/bin/agent_groups -a -i 001 -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -s -i 001
```

Setelah perubahan grup, restart agent di sisi Windows agar `agent.conf` baru ditarik:

```powershell
Restart-Service WazuhSvc
```

---

## 6. Status Verifikasi (Penting)

Pada capture Phase 1, agent `001` (`ThinkBook`) masih tercatat pada grup **`default`**:

![Agent aktif, grup default](../images/17-agent-windows-active.png)

Namun pada Phase 2 ada bukti kuat bahwa kebijakan grup **sudah sampai** ke endpoint: FIM real-time pada `C:\Users\*\Downloads` melaporkan event `550`/`553`/`554`, padahal blok `<syscheck>` hanya ada di `windows-endpoints/agent.conf` — bukan di `ossec.conf` lokal agent.

![FIM events pada Downloads](../images/21-fim-events-downloads.png)

Ini menunjukkan agent praktis menerima `agent.conf` grup `windows-endpoints`, tetapi **belum diverifikasi langsung** (dashboard lama masih menampilkan `default`). Verifikasi formal tetap perlu:

```bash
sudo /var/ossec/bin/agent_groups -s -i 001
```

Expected: `windows-endpoints`. Status di [09 · Evidence Matrix](09-evidence-matrix.md) tetap ⚠️ sampai capture perintah ini ada.

> Jangan mengklaim selesai sebelum output perintah di atas benar-benar menunjukkan grup yang dituju. Prinsip ini berlaku untuk seluruh dokumentasi di repo ini — lihat [09 · Evidence Matrix](09-evidence-matrix.md).

**Catatan channel `Security`.** Channel ini diaktifkan **lokal** di `ossec.conf` endpoint (bukan lewat `agent.conf`) agar event `4624` dapat diuji. Konsekuensinya tidak terkelola terpusat dan akan hilang bila agent di-reinstall — lihat [10 · Custom Detection Rules §4.1](10-custom-detection-rules.md#41-override-lokal-channel-security).

---

## 7. Pelajaran

- `agent.conf` **tidak** otomatis berlaku pada agent yang masih di grup `default`.
- `verify-agent-conf` mencegah manager gagal restart karena satu tag XML salah.
- Perubahan grup ≠ perubahan nama agent. Nama (`ThinkBook`) dan grup (`windows-endpoints`) adalah dua atribut berbeda di dashboard.

---

⬅️ [04 · UFW](04-hardening-ufw.md) · ➡️ [06 · Windows & Sysmon](06-windows-sysmon-agent.md)
