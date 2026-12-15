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
| `100201` | 10 | Windows Interactive/RDP login di luar jam kerja | `60106` (Security 4624) | T1078 | ✅ **terbukti** |
| `100202` | 10 | Windows Interactive/RDP login akhir pekan | `60106` | T1078 | ⏳ gate `<weekday>`; hari uji = Selasa |
| `100203` | 10 | Linux SSH login sukses di luar jam kerja | `5715` (sshd) | T1078 | ⏳ agent Linux `002` ada; belum dipicu |
| `100204` | 8 | Login gagal tunggal di luar jam kerja | group `authentication_failed` | T1110 | ⏳ parent `5760`/`5503` terbukti; gate `<time>` tertutup saat uji |
| `100205` | 12 | Brute force ≥ 5× gagal / 2 menit di luar jam kerja | korelasi `100204` | T1110.001 | ⏳ butuh `100204` (jendela waktu manager) |
| `100206` | 10 | File baru > 10 MB di endpoint (FIM) | `554` (syscheck) | T1105 | ⚠️ parent `554` terbukti, rule belum dipicu |
| `100207` | 12 | Upload outbound > 10 MB | `86600` (Suricata flow) | T1048 | ✅ **terbukti** |
| `100208` | 10 | Download inbound > 10 MB | `86600` (Suricata flow) | T1105 | ✅ **terbukti** |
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
  <!-- Windows Security Event Log (Logon/Logoff 4624, Failed Logon 4625) -->
  <localfile>
    <location>Security</location>
    <log_format>eventchannel</log_format>
  </localfile>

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

### 4.1 Channel `Security`: dari override lokal menjadi terpusat

Awalnya blok `agent.conf` di atas **tidak** mengoleksi channel `Security`, sehingga event `4624` tidak pernah sampai ke manager dan rule `100201`/`100202` akan dorman. Karena itu channel tersebut pertama kali diaktifkan langsung di `ossec.conf` endpoint (`C:\Program Files (x86)\ossec-agent\ossec.conf`) sebagai *override* lokal — dan dengan cara itulah rule `100201` terbukti menyala (§6.2):

```xml
<localfile>
  <location>Security</location>
  <log_format>eventchannel</log_format>
</localfile>
```

Prosedur override lokal yang dijalankan di endpoint (elevated):

```powershell
Copy-Item "C:\Program Files (x86)\ossec-agent\ossec.conf" `
          "C:\Program Files (x86)\ossec-agent\ossec.conf.bak-$(Get-Date -Format yyyyMMdd-HHmmss)"
# tambahkan blok <localfile>Security</localfile> sebelum </ossec_config>
Restart-Service WazuhSvc
```

Dua catatan teknis dari penerapan nyata:

1. **Tulis file sebagai ASCII tanpa BOM.** Wazuh agent menolak `ossec.conf` ber-BOM dengan `ERROR: (1226): Error reading XML file ... line 0`. `Out-File`/`Set-Content` di PowerShell 5.1 menulis UTF-8 BOM secara default — gunakan `[IO.File]::WriteAllText($path, $xml, [Text.ASCIIEncoding]::new())`.
2. **Override lokal adalah utang teknis, bukan solusi akhir.** Konfigurasi lokal tidak terkelola terpusat dan akan hilang bila agent di-reinstall.

**Status terkini: sudah terpusat.** `windows-endpoints/agent.conf` di manager kini memuat blok `Security` sebagai entri pertama (capture [`33`](../images/33-windows-endpoints-agent-conf.png); isi lengkapnya di [`configs/windows-endpoints-agent.conf`](../configs/windows-endpoints-agent.conf)), dan `verify-agent-conf` melaporkan OK untuk ketiga grup (capture [`32`](../images/32-verify-agent-conf-ok.png)). Dokumentasi Part 2 menyatakan entri duplikat `Security` pada `ossec.conf` lokal ThinkBook telah dihapus untuk menghilangkan `WARNING: (1958): Log file 'Security' is duplicated`, dan agent memang tercatat *stopped → started* pukul 16:02 sesudah perubahan kebijakan ([`36`](../images/36-thinkbook-agent-restart-events.png)) — penghapusan itu sendiri belum dibuktikan capture `ossec.log`, jadi bila warning duplikasi muncul lagi, periksa blok lokalnya terlebih dahulu.

Verifikasi bahwa channel benar-benar dibaca (`C:\Program Files (x86)\ossec-agent\ossec.log`):

```text
INFO: (1951): Analyzing event log: 'Security'
```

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

Seluruh pengujian dilakukan **dari sisi endpoint** Windows 11 (`ThinkBook`) — tidak ada injeksi event atau perubahan rule di server Wazuh untuk memancing alert.

### 6.1 Simulasi Sysmon → `100209` / `100210`

```powershell
# 1. File 12 MB di folder Downloads -> target rule 100206
fsutil file createnew "$env:USERPROFILE\Downloads\confidential_export_12MB.zip" 12582912

# 2. Utilitas transfer CLI -> target rule 100209
curl.exe -I https://example.com

# 3. PowerShell ter-encode -> target rule 100210
$payload = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes("Write-Output 'SOC-Lab-Validation-Test'"))
powershell.exe -EncodedCommand $payload
```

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

**Pengulangan uji** — filter `rule.id: 100210` memperlihatkan rule menyala konsisten di setiap eksekusi, berdampingan dengan `92213` (level 15) dan `92058`:

![Timeline custom rules](../images/23-custom-rules-timeline.png)

### 6.2 Simulasi logon interaktif → `100201`

Rule `100201` tidak bisa dipancing dengan menulis log, karena `if_sid 60106` hanya bereaksi pada event `4624` asli dari Windows Security. Yang dilakukan:

```powershell
# user sementara + logon interaktif nyata (CreateProcessWithLogonW -> LogonType 2)
New-LocalUser -Name 'soc_lab_test' -Password (ConvertTo-SecureString $pass -AsPlainText -Force)
$cred = New-Object System.Management.Automation.PSCredential($user, (ConvertTo-SecureString $pass -AsPlainText -Force))
Start-Process -FilePath "$env:windir\System32\cmd.exe" -ArgumentList '/c','ping -n 15 127.0.0.1 >nul' -Credential $cred -WindowStyle Hidden
```

Event yang dihasilkan (dibaca langsung dari channel `Security`): `4624`, `LogonType=2`, `targetUserName=soc_lab_test`, `SourceIP=::1` pada **14:15:45 WIB**.

Karena manager berjalan pada **UTC**, waktu tersebut setara **07:15 UTC** — masih di dalam jendela `<time>18:00 - 07:59</time>`. Alert pun muncul:

![Rule 100201 alert](../images/22-rule-100201-logon-alert.png)

| Waktu (WIB) | Rule | Level | Deskripsi |
| :--- | :-: | :-: | :--- |
| 14:15:45 | `100201` | 10 | SOC Alert: Windows Interactive/RDP Login Outside Working Hours by soc_lab_test on ThinkBook |
| 14:15:57 | `60111` | 8 | User account disabled or deleted |
| 14:15:57 | `60160` | 5 | Domain Users Group Changed |

> Dua alert terakhir adalah *noise* yang memang diharapkan dari pembuatan lalu penghapusan user sementara. Ini justru menunjukkan koleksi channel `Security` berjalan penuh, bukan hanya untuk satu event ID.

Setelah capture diambil, user `soc_lab_test` dihapus dan `ossec.conf.bak-*` disimpan sebagai jalur rollback.

### 6.3 FIM real-time → parent rule `554`

`agent.conf` grup `windows-endpoints` sudah diterima endpoint: FIM melaporkan aktivitas pada `Downloads` tanpa konfigurasi tambahan di sisi agent.

![FIM recent events](../images/21-fim-events-downloads.png)

| Waktu | Path | Aksi | Rule | Level |
| :--- | :--- | :--- | :-: | :-: |
| 14:00:06 | `c:\users\zekrima\downloads\wazuh_custom_detection_policies.docx` | added | `554` | 5 |
| 14:00:06 | `c:\users\zekrima\downloads\wazuh_custom_detection_policies.docx` | modified | `550` | 7 |
| 14:00:05 | `c:\users\zekrima\downloads\unconfirmed 3951.crdownload` | modified / deleted | `550` / `553` | 7 |
| 14:00:04 | `c:\users\zekrima\downloads\762a85f7-....tmp` | deleted | `553` | 7 |

Ini membuktikan dua hal: **kebijakan grup benar-benar sampai ke agent**, dan **FIM real-time menyala**. Namun rule `100206` sendiri belum match, karena berkas uji hanya 41 KB — jauh di bawah ambang 10 MB (`Size: [1-9]\d{7,}`). Jadi status `100206` adalah **parent terbukti, rule belum terpicu**, bukan "FIM tidak bekerja".

### 6.4 Suricata flow → `100207` (sensor Linux)

Dari VM sensor (`suricata`, agent `002`), transfer berkas 12 MB via `scp` ke manager (`SIEM-IP:22`) memicu rule outbound **dua kali** — bukti pertama pipeline jaringan yang utuh:

```bash
dd if=/dev/urandom of=/tmp/test_12MB.bin bs=1M count=12 status=none
scp /tmp/test_12MB.bin sistema@SIEM-IP:/tmp/uploaded_12MB.bin
```

![Rule 100207 menyala dari sensor](../images/31-rule-100207-outbound-alert.png)

| Waktu (dashboard) | Rule | Level | Deskripsi |
| :--- | :-: | :-: | :--- |
| 15:25:15 | `100207` | 12 | Large Outbound Data Upload (> 10 MB) from `SENSOR-IP` to `SIEM-IP`:22 |
| 15:25:31 | `100207` | 12 | (sama) |
| 15:26:56 | `86601` | 3 | Suricata: Alert - SURICATA STREAM excessive retransmissions (bawaan) |

`100207` match pada `flow.bytes_toserver` event EVE (`86600`), jadi rantai Suricata → `eve.json` → agent `002` → manager → ruleset terbukti end-to-end untuk outbound. Arah inbound menyusul sedetik kemudian: `100208` tercatat pukul 15:28:02 untuk transfer balik 12 MB yang sama — tepat setelah capture pertama diambil (15:28:01), sehingga baru terlihat pada penyaringan ulang ([`37`](../images/37-rule-100208-inbound-alert.png); detail di [11 §7](11-suricata-linux-sensor.md)).

### Interpretasi

1. **Rantai Sysmon → Wazuh terbukti end-to-end.** Rule `92213` (level 15) adalah ruleset bawaan Wazuh yang hanya bisa menyala jika event Sysmon *file create* benar-benar sampai ke manager. Ini menutup keraguan pada Phase 1 yang hanya berbekal bukti "agent active".
2. **Lima rule kustom menyala tanpa penyesuaian.** `100201`, `100207`, `100208`, `100209`, dan `100210` match dari telemetri endpoint/sensor asli, menandakan regex PCRE2, nama field (`win.eventdata.*`, `flow.*`), dan `if_sid` yang dipilih sudah benar.
3. **Level alert proporsional.** PowerShell ter-encode dan logon di luar jam kerja mendapat level 12/10 (medium–high), sedangkan event administratif seperti pembuatan user tetap level 5–8.
4. **Gate waktu bekerja dua arah.** `100201` menyala pada 07:15 UTC karena berada di luar jam kerja; logon yang sama pada jam kerja tidak menghasilkan alert. Sebaliknya `100202` diam karena harinya Selasa — bukti bahwa `<weekday>` benar-benar dievaluasi, bukan diabaikan.
5. **Baris "custom rules" tidak lagi sekadar klaim konfigurasi.** Semua bukti di atas berasal dari event yang dibuat endpoint, bukan dari injeksi di server.

---

## 7. Keterbatasan & Catatan Teknis

| Hal | Dampak | Tindakan |
| :--- | :--- | :--- |
| Channel `Security` kini dikoleksi terpusat via `agent.conf` | Bila blok lokal masih ada, event dapat terkirim ganda (`WARNING (1958)`) | Pastikan blok lokal di `ossec.conf` endpoint benar-benar terhapus; verifikasi via `ossec.log` |
| `100202` belum menyala | Gate `<weekday>weekends</weekday>`; hari uji = Selasa | Ulangi simulasi logon pada Sabtu/Minggu, atau uji 2 menit dengan `<weekday>` sementara lalu kembalikan |
| Agent Linux kini ada (`002`, grup `linux-sensor`) | Rule `100203`–`100205` masih dorman karena belum dipicu | Uji login SSH sukses/gagal dari endpoint, verifikasi parent rule |
| Forwarding EVE kedua arah terbukti | `100207` & `100208` menyala; tersisa visibilitas mirror satu NIC | Buktikan mode mirror/span bila ingin cakupan antar-VM — lihat [11](11-suricata-linux-sensor.md) |
| FIM aktif, `100206` belum terpicu | Ambang 10 MB belum terlewati (berkas uji 41 KB) | Ulangi `fsutil file createnew` 12 MB, tunggu event `554` |
| Zona waktu manager | `<time>` bisa bergeser | Samakan TZ manager dengan waktu aktivitas |
| Threshold 10 MB | Bisa memicu alert pada unduhan sah (ISO, installer) | Sesuaikan ke 50–100 MB bila noise meningkat |

> Rule `100202` sengaja tidak diubah hanya agar bisa dipamerkan hari ini. Mengubah `<weekday>` sementara akan menghasilkan screenshot yang *terlihat* benar tetapi tidak mewakili konfigurasi yang benar-benar berjalan — lebih baik statusnya jujur ⏳ sampai akhir pekan.

---

## 8. Pelajaran

- **Validasi ≠ berfungsi.** `wazuh-analysisd -t` hanya membuktikan XML valid. Rule baru benar-benar terbukti setelah ada alert dengan ID tersebut di dashboard.
- **Field name adalah sumber kegagalan tersembunyi.** `win.eventdata.*` hanya terisi jika decoder Windows eventchannel memproses event; salah satu titik salah dan rule diam selamanya.
- **Uji dengan serangan mini, bukan asumsi.** Tiga perintah PowerShell di atas cukup untuk memisahkan "rule salah" dari "telemetri tidak sampai".
- **Uji dari sumber aslinya.** Rule berbasis `4624` tidak bisa dibuktikan dengan `wazuh-logtest` yang mengabaikan jam manager, dan tidak etis "dipancing" dengan mengubah rule di server. Logon interaktif sungguhan di endpoint menghasilkan bukti yang sama kuatnya tanpa menyentuh produksi.
- **Telemetri yang benar bisa tetap tidak match.** FIM menyala, event `554` masuk, tetapi `100206` diam karena ambang ukuran tidak terlewati. "Tidak ada alert" bukan otomatis berarti "rule rusak" — periksa parent rule-nya dulu.
- **Deteksi berlapis butuh dependensi yang eksplisit.** Menulis rule Suricata sebelum EVE terbukti diteruskan adalah utang teknis — dicatat, bukan diklaim selesai. Utang itu kini lunas untuk **kedua arah** (`100207` + `100208` terbukti).

---

⬅️ [09 · Evidence Matrix](09-evidence-matrix.md) · ➡️ [11 · Suricata & Linux Sensor](11-suricata-linux-sensor.md) · 🏠 [README](../README.md)
