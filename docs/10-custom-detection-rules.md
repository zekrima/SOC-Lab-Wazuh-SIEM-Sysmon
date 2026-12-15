# 10 · Custom Detection Rules & Endpoint Policy (Phase 2)

Sepuluh rule deteksi kustom yang dipetakan ke MITRE ATT&CK, ditambah kebijakan endpoint terpusat (Sysmon + PowerShell + FIM real-time). Seluruh rule sudah dikompilasi dan dijalankan oleh `wazuh-analysisd` 4.14.11, dan sebagian sudah terbukti menghasilkan alert nyata.

---

## 1. Ringkasan

| Aspek | Nilai |
| :--- | :--- |
| Jumlah rule | 10 (`100201`–`100210`) |
| Level | 8 – 12 |
| Teknik MITRE | T1078, T1110, T1110.001, T1105, T1048, T1059.001 |
| Sumber telemetri | Windows Security, sshd, FIM/syscheck, Suricata EVE, Sysmon Event ID 1 |
| Lokasi rule | `/var/ossec/etc/rules/local_rules.xml` |
| Kebijakan endpoint | `/var/ossec/etc/shared/windows-endpoints/agent.conf` |
| Berkas di repo | [`configs/local_rules.xml`](../configs/local_rules.xml) · [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf) |

Tema deteksi dipilih berdasarkan **tiga pola exfiltration/initial access** yang realistis di lab kecil:

1. **Aktivitas di luar jam kerja** — login interaktif/RDP/SSH di luar 18:00–07:59 dan pada akhir pekan.
2. **Brute force** — kegagalan login berulang, dikorelasikan dengan jendela waktu.
3. **Pemindahan data besar** — file > 10 MB di endpoint dan flow > 10 MB di jaringan, plus utilitas transfer CLI dan PowerShell ter-encode.

---

## 2. Matriks Rule

| ID | Level | Skenario | Sumber | MITRE | Status uji |
| :--- | :-: | :--- | :--- | :--- | :--- |
| `100201` | 10 | Windows Interactive/RDP login di luar jam kerja | `60106` (Security 4624) | T1078 | ⏳ butuh channel Security |
| `100202` | 10 | Windows Interactive/RDP login akhir pekan | `60106` | T1078 | ⏳ butuh channel Security |
| `100203` | 10 | Linux SSH login sukses di luar jam kerja | `5715` (sshd) | T1078 | ⏳ butuh agent Linux |
| `100204` | 8 | Login gagal tunggal di luar jam kerja | group `authentication_failed` | T1110 | ⏳ belum dipicu |
| `100205` | 12 | Brute force ≥ 5× gagal / 2 menit di luar jam kerja | korelasi `100204` | T1110.001 | ⏳ belum dipicu |
| `100206` | 10 | File baru > 10 MB di endpoint (FIM) | `554` (syscheck) | T1105 | ⏳ belum dipicu |
| `100207` | 12 | Upload outbound > 10 MB | `86600` (Suricata flow) | T1048 | ⏳ butuh Suricata |
| `100208` | 10 | Download inbound > 10 MB | `86600` (Suricata flow) | T1105 | ⏳ butuh Suricata |
| `100209` | 10 | Eksekusi `curl`/`wget`/`certutil`/`bitsadmin` | `61603` (Sysmon ID 1) | T1105 | ✅ **terbukti** |
| `100210` | 12 | PowerShell ter-encode / hidden window | `61603` (Sysmon ID 1) | T1059.001 | ✅ **terbukti** |

> "Terbukti" berarti alert benar-benar muncul di dashboard dengan rule ID tersebut — lihat [§6](#6-hasil-verifikasi).

---

## 3. Desain Rule

### 3.1 PCRE2, bukan regex bawaan

Seluruh field yang memakai regex diberi `type="pcre2"`:

```xml
<field name="win.eventdata.commandLine" type="pcre2">(?i)(-enc|-encodedcommand|-w\s+hidden|-windowstyle\s+hidden)</field>
```

Alasannya: engine `wazuh-analysisd` mengompilasi ulang ruleset saat start. Regex POSIX (default) tidak mendukung *lookaround*, `\s`, dan flag inline `(?i)` seperti PCRE. Tanpa `type="pcre2"`, rule bisa lolos `verify-agent-conf` tetapi tidak pernah match.

### 3.2 Korelasi, bukan sekadar pencocokan tunggal

Rule `100205` tidak mencari pola di log, melainkan **menghitung kemunculan rule lain**:

```xml
<rule id="100205" level="12" frequency="5" timeframe="120">
  <if_matched_sid>100204</if_matched_sid>
</rule>
```

Ini memisahkan *signal* (satu login gagal, level 8) dari *incident* (brute force, level 12) — pola yang sama dipakai ruleset bawaan Wazuh, sehingga alert tidak membanjiri analis.

### 3.3 Konteks waktu sebagai penguat sinyal

`<time>18:00 - 07:59</time>` dan `<weekday>weekends</weekday>` menaikkan level alert hanya pada jam/waktu yang mencurigakan. Login yang sama pada jam kerja tidak menghasilkan alert.

> **Catatan penting:** `<time>` dievaluasi memakai zona waktu **manager**, bukan endpoint. Jika manager berjalan di UTC sementara aktivitas lab di WIB (UTC+7), jendela 18:00–07:59 bergeser 7 jam. Verifikasi dengan `timedatectl` sebelum mengandalkan rule berbasis waktu.

---

## 4. Kebijakan Endpoint Terpusat

`/var/ossec/etc/shared/windows-endpoints/agent.conf`:

```xml
<agent_config>
  <localfile>
    <location>Microsoft-Windows-Sysmon/Operational</location>
    <log_format>eventchannel</log_format>
  </localfile>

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

FIM `realtime="yes"` pada `Downloads` dan `Public` dipilih karena kedua direktori itu jalur paling umum untuk *dropper* dan unduhan pengguna. `check_all="yes"` diperlukan agar atribut ukuran ikut dilaporkan — rule `100206` mencocokkan string `Size: <angka>` dari event syscheck.

---

## 5. Prosedur Penerapan

```bash
# 1. Backup konfigurasi lama
sudo cp /var/ossec/etc/rules/local_rules.xml /var/ossec/etc/rules/local_rules.xml.bak
sudo cp /var/ossec/etc/shared/windows-endpoints/agent.conf \
        /var/ossec/etc/shared/windows-endpoints/agent.conf.bak

# 2. Pastikan kepemilikan file
sudo chown wazuh:wazuh /var/ossec/etc/rules/local_rules.xml \
                        /var/ossec/etc/shared/windows-endpoints/agent.conf

# 3. Validasi sintaks ruleset dan shared config
sudo /var/ossec/bin/wazuh-analysisd -t
sudo /var/ossec/bin/verify-agent-conf

# 4. Muat ulang manager
sudo systemctl restart wazuh-manager
sudo systemctl status wazuh-manager --no-pager
```

Urutan ini penting: `wazuh-analysisd -t` mengompilasi seluruh ruleset **sebelum** service di-restart. Jika satu tag salah, validasi gagal dan manager tetap berjalan dengan ruleset lama — bukan mati total.

---

## 6. Simulasi & Hasil Verifikasi

Pengujian dilakukan dari endpoint Windows 11 (`ThinkBook`) memakai tiga teknik terkendali:

```powershell
# 1. File 12 MB di folder Downloads -> target rule 100206
fsutil file createnew "$env:USERPROFILE\Downloads\confidential_export_12MB.zip" 12582912

# 2. Utilitas transfer CLI -> target rule 100209
curl.exe -I https://example.com

# 3. PowerShell ter-encode -> target rule 100210
$payload = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("Write-Output 'SOC-Lab-Validation-Test'"))
powershell.exe -EncodedCommand $payload
```

### Evidence

**Daftar rule yang termuat di manager** — 10 rule dengan grup `local,soc_lab,custom_rules`, semuanya bertanda MITRE:

![Daftar custom rules](../images/18-custom-rules-list.png)

**Alert nyata di dashboard** — 8 event, termasuk dua rule kustom dan satu rule bawaan level 15:

![Alert custom rules](../images/19-custom-rule-alerts.png)

| Waktu | Rule | Level | Deskripsi | Sumber |
| :--- | :-: | :-: | :--- | :--- |
| 13:39:09 | `92213` | 15 | Executable file dropped in folder commonly used by malware | Sysmon FileCreate |
| 13:39:09 | `100210` | 12 | SOC Critical: Encoded or Hidden PowerShell Execution | Sysmon ID 1 |
| 13:38:56 | `100209` | 10 | SOC Alert: File Transfer Utility Executed (`curl.exe`) | Sysmon ID 1 |
| 13:38:05 | `503` | 3 | Wazuh agent started | — |

**Threat Hunting per agent** — filter `agent.id: 001`:

![Threat hunting agent](../images/20-threat-hunting-agent.png)

### Interpretasi

1. **Rantai Sysmon → Wazuh terbukti end-to-end.** Rule `92213` (level 15) adalah ruleset bawaan Wazuh yang hanya bisa menyala jika event Sysmon *file create* benar-benar sampai ke manager. Ini menutup keraguan pada Phase 1 yang hanya berbekal bukti "agent active".
2. **Dua rule kustom menyala tanpa penyesuaian.** `100209` dan `100210` match pada percobaan pertama, menandakan regex PCRE2 dan nama field (`win.eventdata.*`) sudah benar.
3. **Level alert proporsional.** PowerShell ter-encode mendapat level 12 (critical), utilitas CLI level 10 — sesuai desain.

---

## 7. Keterbatasan & Catatan Teknis

| Hal | Dampak | Tindakan |
| :--- | :--- | :--- |
| Channel `Security` belum dikoleksi `agent.conf` | Rule `100201`/`100202` tidak akan pernah match | Aktifkan `<localfile>Security</localfile>` di `agent.conf` |
| Agent Linux belum ada | Rule `100203`–`100205` dorman | Menunggu Phase 2 (`ubuntu-suricata`) |
| Suricata belum terpasang | Rule `100207`/`100208` belum teruji | Menunggu integrasi EVE JSON |
| FIM > 10 MB belum dipicu | `100206` belum terbukti | Ulangi simulasi `fsutil` lalu tunggu siklus scan |
| Zona waktu manager | `<time>` bisa bergeser | Samakan TZ manager dengan waktu aktivitas |
| Threshold 10 MB | Bisa memicu alert pada unduhan sah (ISO, installer) | Sesuaikan ke 50–100 MB bila noise meningkat |

> Rule `100201`/`100202` sengaja dipertahankan meski belum aktif: begitu channel `Security` diaktifkan, keduanya langsung berfungsi tanpa perubahan.

---

## 8. Pelajaran

- **Validasi ≠ berfungsi.** `wazuh-analysisd -t` hanya membuktikan XML valid. Rule baru benar-benar terbukti setelah ada alert dengan ID tersebut di dashboard.
- **Field name adalah sumber kegagalan tersembunyi.** `win.eventdata.*` hanya terisi jika decoder Windows eventchannel memproses event; salah satu titik salah dan rule diam selamanya.
- **Uji dengan serangan mini, bukan asumsi.** Tiga perintah PowerShell di atas cukup untuk memisahkan "rule salah" dari "telemetri tidak sampai".
- **Deteksi berlapis butuh dependensi yang eksplisit.** Menulis rule Suricata sebelum Suricata terpasang adalah utang teknis — dicatat, bukan diklaim selesai.

---

⬅️ [09 · Evidence Matrix](09-evidence-matrix.md) · 🏠 [README](../README.md)
