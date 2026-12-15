# 05 · Centralized Agent Groups & Kebijakan Telemetri

Tujuan: memisahkan kebijakan koleksi log antara **endpoint Windows** dan **sensor Linux**, sehingga konfigurasi tidak perlu disentuh satu per satu di tiap agent.

---

## 1. Konsep

Wazuh mendukung *centralized configuration*: file `agent.conf` di dalam direktori grup akan dikirim ke semua agent yang menjadi anggota grup tersebut. Perubahan di manager langsung berlaku tanpa login ke endpoint.

```text
/var/ossec/etc/shared/
├── default/agent.conf
├── windows-endpoints/agent.conf
└── linux-sensor/agent.conf   # nama aktual di dashboard: tunggal, bukan linux-sensors
```

---

## 2. Membuat Grup

```bash
sudo /var/ossec/bin/agent_groups -a -g windows-endpoints -q
sudo /var/ossec/bin/agent_groups -a -g linux-sensor -q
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
  <!-- Windows Security Event Log (Logon/Logoff 4624, Failed Logon 4625) -->
  <localfile>
    <location>Security</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <!-- Sysmon Operational Telemetry (SwiftOnSecurity Config):
       Event ID 1, 3, 11, 12/13, 22 -->
  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <!-- PowerShell Operational Logging: script block 4104 (T1059.001) -->
  <localfile>
    <location>Microsoft-Windows-PowerShell/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

  <syscheck>
    <disabled>no</disabled>
    <directories check_all="yes" realtime="yes">C:\Users\*\Downloads</directories>
    <directories check_all="yes" realtime="yes">C:\Users\Public</directories>
  </syscheck>
</agent_config>
```

Salinan siap pakai (sesuai isi aktual di manager, capture [`33`](../images/33-windows-endpoints-agent-conf.png)): [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf). Riwayat channel `Security` — dari override lokal menjadi terpusat — didokumentasikan di [10 §4.1](10-custom-detection-rules.md).

Mengapa channel-channel ini:

| Channel | Nilai deteksi |
| :--- | :--- |
| Security | Event 4624 (logon) / 4625 (gagal logon) — sumber rule `100201`/`100202` |
| Sysmon/Operational | Event ID 1 (process create), 3 (network), 11 (file create), 12/13 (registry), 22 (DNS query) |
| PowerShell/Operational | Event ID 4104 (script block) — kunci untuk mendeteksi payload ter-encode |

### 3.1 Kebijakan `linux-sensor`

File: `/var/ossec/etc/shared/linux-sensor/agent.conf` — salinan referensi: [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf).

```xml
<agent_config>
  <localfile>
    <log_format>json</log_format>
    <location>/var/log/suricata/eve.json</location>
  </localfile>
  <localfile>
    <log_format>syslog</log_format>
    <location>/var/log/auth.log</location>
  </localfile>
</agent_config>
```

> Nama grup aktual adalah **`linux-sensor`** (tunggal) sesuai dashboard — dokumen awal menulis `linux-sensors`. Forwarding `eve.json` **terbukti terjadi** (rule `100207` menyala dari agent `002`), dan berkas bersama ini terbukti ada & valid di manager (`verify-agent-conf: OK` untuk ketiga grup, capture [`32`](../images/32-verify-agent-conf-ok.png)). Blok `auth.log` adalah sumber telemetri PAM/sshd yang terbukti pada uji brute-force — lihat [11 §7](11-suricata-linux-sensor.md).

---

## 4. Validasi Sintaks

```bash
sudo /var/ossec/bin/verify-agent-conf
```

Keluaran yang diharapkan:

```text
verify-agent-conf: Verifying [etc/shared/default/agent.conf]
verify-agent-conf: Verifying [etc/shared/windows-endpoints/agent.conf]
verify-agent-conf: Verifying [etc/shared/linux-sensor/agent.conf]
verify-agent-conf: OK
```

Jika ada kesalahan XML, tool akan menunjuk file dan barisnya — selalu jalankan sebelum restart manager. Keluaran di atas kini **terbukti nyata** (capture [`32`](../images/32-verify-agent-conf-ok.png)), termasuk validasi grup `linux-sensor`.

---

## 5. Menerapkan ke Agent

Saat enrollment, tentukan grup:

```powershell
agent-auth.exe -m SIEM-IP -A Windows_sysmon -G windows-endpoints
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

**Pembaruan berikutnya:** daftar agent di dashboard kini menunjukkan `ThinkBook` (ID `001`) pada grup `default` **dan** `windows-endpoints`, serta sensor `suricata` (ID `002`) pada grup `linux-sensor` — keduanya `active`:

![Dua agent aktif dengan grup](../images/27-agents-suricata-active.png)

Ini menutup substansi gap keanggotaan: grup yang dituju benar-benar dipakai. Yang masih kurang hanya bukti formal dari CLI di manager:

```bash
sudo /var/ossec/bin/agent_groups -s -i 001
sudo /var/ossec/bin/agent_groups -s -i 002
```

Expected: `001` → `windows-endpoints`, `002` → `linux-sensor`. Status formal tetap ⚠️ sampai capture perintah ini ada — lihat [09 · Evidence Matrix](09-evidence-matrix.md).

> Jangan mengklaim selesai sebelum output perintah di atas benar-benar menunjukkan grup yang dituju. Prinsip ini berlaku untuk seluruh dokumentasi di repo ini — lihat [09 · Evidence Matrix](09-evidence-matrix.md).

**Catatan channel `Security`.** Channel ini diaktifkan **lokal** di `ossec.conf` endpoint (bukan lewat `agent.conf`) agar event `4624` dapat diuji. Konsekuensinya tidak terkelola terpusat dan akan hilang bila agent di-reinstall — lihat [10 · Custom Detection Rules §4.1](10-custom-detection-rules.md#41-override-lokal-channel-security).

---

## 7. Pelajaran

- `agent.conf` **tidak** otomatis berlaku pada agent yang masih di grup `default` saja.
- `verify-agent-conf` mencegah manager gagal restart karena satu tag XML salah.
- Perubahan grup ≠ perubahan nama agent. Nama (`ThinkBook`, `suricata`) dan grup (`windows-endpoints`, `linux-sensor`) adalah dua atribut berbeda di dashboard. Satu agent juga bisa berada di lebih dari satu grup sekaligus (`001` kini pada `default` + `windows-endpoints`).
- Ejaan nama grup harus persis sama dengan pendaftaran: dokumen awal menulis `linux-sensors`, pendaftaran aktual memakai `linux-sensor`.

---

⬅️ [04 · UFW](04-hardening-ufw.md) · ➡️ [06 · Windows & Sysmon](06-windows-sysmon-agent.md)
