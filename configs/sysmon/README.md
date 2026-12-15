# Sysmon Configuration — Catatan

Repositori ini **tidak** menyertakan salinan `sysmonconfig.xml`. Profil yang dipakai adalah milik komunitas dan mengikuti lisensinya masing-masing.

---

## Profil yang Digunakan

| Item | Nilai |
| :--- | :--- |
| Tool | Sysmon64 (Sysinternals / Microsoft) |
| Profil | **SwiftOnSecurity/sysmon-config** (`sysmonconfig-export.xml`) |
| Sumber | https://github.com/SwiftOnSecurity/sysmon-config |
| Lisensi profil | CC BY 4.0 (lihat repo sumber) |

Alasan pemilihan:

1. Cakupan seimbang — mencatat process create, network connection, file create, registry, dan image load tanpa membanjiri index.
2. Ada filter bawaan untuk noise proses Windows.
3. Menjadi baseline umum di komunitas blue team, sehingga rule Wazuh yang ditulis untuk profil ini mudah diverifikasi.

---

## Instalasi

```powershell
# Manual
.\Sysmon64.exe -accepteula -i .\sysmonconfig.xml

# Atau gunakan skrip repo
powershell -ExecutionPolicy Bypass -File ..\..\scripts\03-install-sysmon.ps1
```

Perbarui konfigurasi tanpa melepas service:

```powershell
.\Sysmon64.exe -c .\sysmonconfig.xml
```

---

## Event ID yang Relevan untuk Deteksi

| Event ID | Arti | Relevansi MITRE |
| :---: | :--- | :--- |
| 1 | Process Create (command line penuh) | T1059, T1082, T1105 |
| 3 | Network Connection | T1046, T1071 |
| 7 | Image Loaded | T1055 (injeksi) |
| 8 | CreateRemoteThread | T1055 |
| 11 | File Create | T1105, T1547 |
| 12/13/14 | Registry create/set/rename | T1547.001 (persistence) |
| 22 | DNS Query | T1071.004 |

---

## Integrasi dengan Wazuh

Channel `Microsoft-Windows-Sysmon/Operational` dibaca oleh agent melalui konfigurasi terpusat:

```xml
<localfile>
  <location>Microsoft-Windows-Sysmon/Operational</location>
  <log_format>eventchannel</log_format>
</localfile>
```

Lihat [`../windows-endpoints-agent.conf`](../windows-endpoints-agent.conf).

---

## Catatan

- Profil default SwiftOnSecurity cukup verbose. Untuk produksi, pertimbangkan turunan yang lebih selektif atau profil *Olaf Hartong*.
- Jika index tumbuh terlalu cepat, periksa event ID 1 dan 3 terlebih dahulu.
- Selalu uji perubahan config dengan `-c` sebelum mengganti profil secara permanen.
