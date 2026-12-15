# 08 · Roadmap Phase 2 & 3

Phase 1 selesai: SIEM hidup, firewall aktif, endpoint terpantau. Berikut rencana lanjutan beserta **kriteria selesai** yang dapat diverifikasi — bukan sekadar daftar keinginan.

---

## Phase 2 — Network Visibility & Detection Engineering

### 2.1 Deploy `ubuntu-suricata`

| Langkah | Perintah / Aksi | Kriteria Selesai |
| :--- | :--- | :--- |
| Provision VM | Ubuntu Server LTS, 2 vCPU / 2 GB, 2 NIC (management + mirror) | `ip a` menunjukkan dua interface |
| Instal Suricata | `sudo apt install -y suricata` | `suricata --build-info` OK |
| Update ruleset | `sudo suricata-update` | `emerging.rules` terunduh |
| Konfigurasi interface | `af-packet: interface: <lab-if>` di `/etc/suricata/suricata.yaml` | `suricata -T -c ...` valid |
| Jalankan service | `sudo systemctl enable --now suricata` | `active (running)` |
| Verifikasi EVE | `tail -f /var/log/suricata/eve.json` | Muncul event `flow`/`alert` |

### 2.2 Integrasi ke Wazuh

```xml
<!-- /var/ossec/etc/shared/linux-sensors/agent.conf -->
<agent_config>
  <localfile>
    <log_format>json</log_format>
    <location>/var/log/suricata/eve.json</location>
  </localfile>
</agent_config>
```

Kriteria selesai: alert Suricata muncul di dashboard dengan `decoder.name: json` dan rule ID Suricata.

### 2.3 Custom Detection Rules (`local_rules.xml`)

| Rule | Teknik | Sumber | Kriteria Selesai |
| :--- | :--- | :--- | :--- |
| Encoded PowerShell | T1059.001 | Sysmon ID 1 / PowerShell 4104 | Alert level ≥ 10 saat `-enc` dijalankan |
| System Discovery | T1082 | Sysmon ID 1 (`systeminfo`, `whoami /all`) | Alert muncul dengan MITRE mapping |
| Network Service Discovery | T1046 | Suricata scan rules | Alert berkorelasi dengan source IP yang sama |

Contoh kerangka:

```xml
<group name="windows,sysmon,">
  <rule id="100100" level="12">
    <if_sid>61603</if_sid>
    <field name="win.eventdata.image">powershell.exe</field>
    <field name="win.eventdata.commandLine" type="pcre2">(?i)-enc(odedcommand)?\s</field>
    <description>PowerShell encoded command (T1059.001)</description>
    <mitre>
      <id>T1059.001</id>
    </mitre>
  </rule>
</group>
```

Kriteria selesai: `wazuh-logtest` mengembalikan rule `100100` untuk sampel command line, dan alert muncul di dashboard.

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
| Verifikasi ulang grup agent `windows-endpoints` | Tinggi | Capture masih menunjukkan `default` |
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
