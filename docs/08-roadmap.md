# 08 · Roadmap Phase 2 & 3

Phase 1 selesai: SIEM hidup, firewall aktif, endpoint terpantau. Berikut rencana lanjutan beserta **kriteria selesai** yang dapat diverifikasi — bukan sekadar daftar keinginan.

---

## Phase 2 — Network Visibility & Detection Engineering

### 2.1 Deploy `ubuntu-suricata` — ✅ terpasang & terbukti (outbound)

Detail implementasi: **[11 · Suricata Network Sensor & Linux Agent](11-suricata-linux-sensor.md)**.

| Langkah | Perintah / Aksi | Kriteria Selesai | Status |
| :--- | :--- | :--- | :---: |
| Provision VM | Ubuntu Server, 2 vCPU / 2 GB, 2 NIC (management + mirror) | `ip a` menunjukkan dua interface | ⚠️ 2 CPU terbukti (`suricata -T`); hanya `ens33` (+`lo`) yang terlihat — NIC mirror belum terbukti |
| Instal Suricata | Suricata `8.0.8 RELEASE` | Versi terbukti dari output `suricata -T` | ✅ (perintah instalasi tidak ter-capture) |
| Update ruleset | `sudo suricata-update` | Ruleset tertulis & enabled | ✅ 69.727 termuat, **53.745 enabled** |
| Konfigurasi interface | `interface: ens33` di `/etc/suricata/suricata.yaml` (`sed eth0→ens33`) | `suricata -T -c ...` valid | ✅ config test lolos, 0 rules failed |
| Jalankan service | `sudo systemctl enable --now suricata` | `active (running)` | ✅ `active (running)` sejak 07:37:13 UTC, PID 27865 |
| Verifikasi EVE | `tail -f /var/log/suricata/eve.json` | Muncul event `flow`/`alert` | ✅ Event flow terbukti sampai ke dashboard (`100207` + `86601`); perintah `tail` di luar frame capture |

### 2.2 Integrasi ke Wazuh — ✅ SELESAI (outbound); `100208` pending

Salinan referensi target: [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf) (nama grup aktual: `linux-sensor`, tunggal).

```xml
<!-- /var/ossec/etc/shared/linux-sensor/agent.conf -->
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

Kriteria selesai: alert Suricata muncul di dashboard dengan `decoder.name: json` dan rule ID Suricata. **Terpenuhi untuk outbound**: transfer 12 MB via `scp` memicu `100207` (level 12) dari agent `002` — lihat [11 §7](11-suricata-linux-sensor.md). Sisa: bukti alert inbound `100208` pada transfer balik dengan filter `rule.id: 100208`.

### 2.3 Custom Detection Rules (`local_rules.xml`) — ✅ SELESAI

10 rule (`100201`–`100210`) sudah termuat di manager dan terdokumentasi di **[10 · Custom Detection Rules](10-custom-detection-rules.md)**.

| Rule | Teknik | Sumber | Status |
| :--- | :--- | :--- | :--- |
| `100201` Logon di luar jam kerja | T1078 | Security `60106` | ✅ terbukti menyala (level 10) |
| `100209` Transfer utility CLI | T1105 | Sysmon ID 1 | ✅ terbukti menyala |
| `100210` Encoded PowerShell | T1059.001 | Sysmon ID 1 | ✅ terbukti menyala |
| `100202` Logon akhir pekan | T1078 | Security `60106` | ⏳ gate `<weekday>`, uji pada Sabtu/Minggu |
| `100206` File > 10 MB (FIM) | T1105 | syscheck `554` | ⚠️ parent `554` terbukti, rule belum terpicu |
| `100203` SSH sukses di luar jam kerja | T1078 | sshd `5715` | ⏳ agent Linux `002` ada; login sukses belum diuji picu |
| `100204`/`100205` Gagal login & brute force | T1110/T1110.001 | sshd/PAM `5760`/`5503` | ⏳ parent telemetri terbukti (alert bawaan `5763` level 10); gate `<time>` UTC belum terpenuhi saat uji |
| `100207` Upload outbound > 10 MB | T1048 | Suricata flow `86600` | ✅ terbukti menyala ×2 dari `scp` 12 MB (level 12) |
| `100208` Download inbound > 10 MB | T1105 | Suricata flow `86600` | ⏳ transfer balik dilakukan, alert belum terlihat pada capture |

Sisa pekerjaan detection engineering:

- [x] Channel `Security` kini terpusat di `agent.conf` grup `windows-endpoints` (capture [`33`](../images/33-windows-endpoints-agent-conf.png)); sisa: pastikan blok lokal di endpoint benar-benar terhapus agar tidak ganda
- [ ] Bukti alert `100202` dari logon pada akhir pekan
- [ ] Bukti alert kustom `100204`/`100205` — ulangi login gagal pada pukul 01:00–14:59 WIB (jendela manager UTC); alert bawaan `5763` sudah terbukti
- [ ] Picu `100206` dengan berkas > 10 MB
- [ ] Rule *System Discovery* (T1082) dan *Network Service Discovery* (T1046)
- [ ] Capture bukti alert inbound `100208` (filter `rule.id: 100208` setelah transfer balik > 10 MB) dan periksa arah field `flow.bytes_*`
- [ ] Uji rule SSH Linux (`100203`–`100205`) — agent `002` sudah ada, picu login dari endpoint belum dilakukan
- [ ] `wazuh-logtest` sebagai unit test ruleset sebelum deploy

Implementasi nyata (bukan contoh) ada di [`configs/local_rules.xml`](../configs/local_rules.xml):

```xml
<rule id="100210" level="12">
  <if_sid>61603</if_sid>
  <field name="win.eventdata.image" type="pcre2">(?i)powershell\.exe$</field>
  <field name="win.eventdata.commandLine" type="pcre2">(?i)(-enc|-encodedcommand|-w\s+hidden|-windowstyle\s+hidden)</field>
  <description>SOC Critical: Encoded or Hidden PowerShell Execution on $(win.system.computer)</description>
  <mitre><id>T1059.001</id></mitre>
</rule>
```

### 2.4 Dashboard & Reporting

- [ ] Custom dashboard: top rules, agent health, MITRE heatmap
- [ ] Scheduled report harian (PDF) via Wazuh reporting
- [ ] Alerting ke email/Slack untuk level ≥ 12

---

## Phase 3 — Purple Team Automation

### 3.1 Autonomous Attack Simulation

Mengganti VM Kali Linux dengan **OpenCode AI CLI** di host:

| Aspek | Rencana |
| :--- | :--- |
| Playbook | Recon → Discovery → Execution → Persistence (terkendali) |
| Target | `Windows_sysmon` (endpoint) dan `ubuntu-suricata` (jaringan) |
| Guardrail | Seluruh eksekusi hanya ke IP lab; tidak ada akses internet keluar |
| Output | Log eksekusi + timestamp untuk korelasi dengan alert Wazuh |

Kriteria selesai: satu skenario menghasilkan alert di **dua** sumber (Sysmon + Suricata) dengan timestamp berdekatan, terbukti di dashboard.

### 3.2 Detection Coverage Matrix

- [ ] Petakan teknik MITRE yang disimulasikan → rule yang menyala
- [ ] Hitung *coverage percentage* per tactic
- [ ] Dokumentasikan gap (teknik tanpa rule)

### 3.3 Active Response

- [ ] Isolasi endpoint via `firewall-drop` saat rule level tinggi
- [ ] Verifikasi bahwa isolasi tidak memutus jalur management

---

## Backlog Teknis (Phase 1 Debt)

| Item | Prioritas | Catatan |
| :--- | :--- | :--- |
| Verifikasi ulang grup agent `windows-endpoints` | Sedang | Dashboard kini sudah menunjukkan `windows-endpoints` + `linux-sensor`; capture formal `agent_groups -s/-l` belum ada |
| Capture `agent_groups -l` dan `verify-agent-conf` | Tinggi | Melengkapi bukti Tahap 4 |
| Capture `df -h` sebelum & sesudah LVM | Sedang | Bukti kuantitatif resize |
| Batasi rule UFW ke subnet lab | Sedang | Saat ini `ALLOW IN Anywhere` |
| Sertifikat dashboard dari CA internal | Rendah | Menghilangkan peringatan browser |
| Backup konfigurasi manager (`/var/ossec/etc`) | Sedang | Belum ada strategi backup |

---

## Definisi "Selesai" untuk Proyek Ini

Proyek dianggap tuntas ketika:

1. Tiga lapisan (endpoint, network, SIEM) saling terhubung dan terverifikasi lewat event nyata.
2. Setiap klaim di README punya bukti capture atau output terminal.
3. Minimal satu skenario serangan end-to-end terdokumentasi lengkap: eksekusi → alert → analisis → respons.

---

⬅️ [07 · Troubleshooting](07-troubleshooting.md) · ➡️ [09 · Evidence Matrix](09-evidence-matrix.md)
