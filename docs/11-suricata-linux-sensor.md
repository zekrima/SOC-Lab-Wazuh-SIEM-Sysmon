# 11 · Suricata Network Sensor & Linux Agent (Phase 2)

Sensor jaringan Linux (`suricata`, Ubuntu 24.04.5 LTS) menjalankan **Suricata 8.0.8** dengan ruleset Emerging Threats dan **Wazuh Agent 4.14.11** yang terdaftar sebagai agent `002` pada grup `linux-sensor`. Bagian ini membuktikan instalasi dan konfigurasi sensor — **bukan** forwarding `eve.json` ke manager, yang belum terverifikasi dari capture yang tersedia.

> Alamat pada capture disamarkan: `SENSOR-IP` untuk sensor Linux, `AGENT-IP` untuk endpoint Windows, dan alamat link-local `fe80::…` diredaksi karena diturunkan dari MAC adapter virtual.

---

## 1. Ringkasan

| Aspek | Nilai |
| :--- | :--- |
| Hostname / user | `suricata` / `suricata` |
| OS (dashboard) | Ubuntu 24.04.5 LTS |
| Suricata | `8.0.8 RELEASE`, mode `SYSTEM`, engine IDS |
| Ruleset | 69.727 rule termuat pada `suricata-update`; **53.745 enabled** pada berkas tertulis |
| Interface | `ens33` tunggal (+ `lo`) — lihat §3 |
| Wazuh Agent | `4.14.11-1`, agent ID `002`, grup `linux-sensor` |
| Dashboard | `active`, cluster node `node01` |

---

## 2. Ruleset — `suricata-update`

Capture memperlihatkan `suricata-update` memuat file distribusi per protokol (`app-layer-events`, `decoder-events`, `dhcp-events`, `dns-events`, `files`, `http-events`, `tls-events`, dst.), lalu:

```text
Loaded 69727 rules.
Disabled 16 rules.
Enabled 0 rules.
Modified 0 rules.
Dropped 0 rules.
Enabled 136 rules for flowbit dependencies.
Creating directory /var/lib/suricata/rules.
Backing up current rules.
Writing rules to /var/lib/suricata/rules/suricata.rules: total: 69727; enabled: 53745
Writing /var/lib/suricata/rules/classification.config
Testing with suricata -T.
Done.
```

![suricata-update loaded rules](../images/24-suricata-rules-update.png)

Dua angka yang berbeda itu normal dan **tidak boleh dicampur**:

- **69.727** = total rule yang dimuat dari sumber distribusi.
- **53.745** = rule yang benar-benar ditulis enabled ke `/var/lib/suricata/rules/suricata.rules` setelah disable bawaan dan dependensi flowbit.

Perintah instalasi paket (`apt install …`) dan sumber repositori Suricata 8.0.8 tidak terlihat pada capture — bagian ini hanya mendokumentasikan langkah yang benar-benar terbukti.

---

## 3. Interface — `ens33`

```bash
suricata@suricata:~$ ip -br a
lo       UNKNOWN  127.0.0.1/8 ::1/128
ens33    UNKNOWN  SENSOR-IP/24 metric 100 fe80::REDACTED/64
```

Konfigurasi default memakai `eth0`, diganti ke nama interface aktual VM:

```bash
sudo sed -i 's/interface: eth0/interface: ens33/g' /etc/suricata/suricata.yaml
```

![Interface ens33 dan config test](../images/25-suricata-config-test-ens33.png)

> **Keterbatasan penting.** Hanya satu interface non-loopback (`ens33`) yang terlihat — rencana awal dua NIC (management + mirror/span) **tidak terbukti** pada capture ini. Tanpa port mirror/span, Suricata pada satu NIC terutama melihat trafik yang ditujukan ke/dari sensor itu sendiri, bukan trafik antar-VM lain. Ini membatasi nilai deteksinya sampai topologi mirror benar-benar dibuktikan (mis. `tcpdump -i ens33` atau konfigurasi virtual switch span).

---

## 4. Validasi Konfigurasi — `suricata -T`

```bash
sudo suricata -T -c /etc/suricata/suricata.yaml -v
```

Output kunci (15 Des 2026, 07:32:54 UTC):

| Pemeriksaan | Hasil |
| :--- | :--- |
| Versi & mode | Suricata `8.0.8 RELEASE`, `SYSTEM` mode, engine `IDS` by default |
| CPU | `CPUs/cores online: 2` |
| Output | `fast.log`, `eve.json`, `stats.log` initialized |
| Rule file | `1 rule files processed. 53745 rules successfully loaded, 0 rules failed, 0 rules skipped` |
| Signatures | `53750 signatures processed` — 1.320 IP-only, 4.555 packet payload, 47.638 application layer, 111 decoder-event only |
| Kesimpulan | `Configuration provided was successfully loaded. Exiting.` |

Perintah berikutnya pada capture yang sama:

```bash
sudo systemctl enable --now suricata
```

Prompt kembali tanpa error, tetapi **tidak ada capture `systemctl status suricata`**. Status service saat ini karenanya ⚠️ — `enable --now` membuktikan unit diaktifkan dan start diminta, bukan bukti `active (running)` yang berkelanjutan.

![Suricata config test dan enable](../images/25-suricata-config-test-ens33.png)

---

## 5. Wazuh Agent pada Sensor Linux

```bash
Setting up wazuh-agent (4.14.11-1) ...
sudo systemctl daemon-reload
sudo systemctl enable wazuh-agent
sudo systemctl start wazuh-agent
sudo systemctl status wazuh-agent
```

Hasil yang terbukti:

- Unit: `/usr/lib/systemd/system/wazuh-agent.service`, `enabled`
- Status: `active (running) since Tue 2026-12-15 07:43:40 UTC`
- Proses: `wazuh-execd`, `wazuh-agentd`, `wazuh-syscheckd`, `wazuh-logcollector`
- Resource saat capture: 32 tasks, 25.8 MB memory

![Wazuh agent Linux active](../images/26-wazuh-agent-linux-active.png)

Metode instalasi paket agent (repositori/perintah persisnya) tidak terlihat pada capture; yang terbukti adalah paket `4.14.11-1` terpasang dan service aktif.

---

## 6. Registrasi di Dashboard

Dashboard kini menampilkan **2 agent `active`**:

| ID | Nama | IP (disamarkan) | Grup | OS | Versi | Status |
| :-: | :--- | :--- | :--- | :--- | :--- | :--- |
| `001` | `ThinkBook` | `AGENT-IP` | `default`, `windows-endpoints` | Windows 11 Home SL 10.0.26300.10251 | v4.14.11 | active |
| `002` | `suricata` | `SENSOR-IP` | `linux-sensor` | Ubuntu 24.04.5 LTS | v4.14.11 | active |

![Daftar dua agent aktif](../images/27-agents-suricata-active.png)

Dua hal yang ditutup oleh capture ini:

1. **Agent Linux benar-benar terdaftar** sebagai `002` — prasyarat telemetri host Linux (termasuk rule SSH `100203`–`100205`) sekarang ada, meski picuannya belum diuji.
2. **`ThinkBook` kini tercatat juga pada grup `windows-endpoints`** (di samping `default`). Capture dashboard lama hanya menunjukkan `default`; bukti keanggotaan sekarang jauh lebih kuat, walau capture formal `agent_groups -s -i 001` tetap belum ada.

> Nama grup yang dipakai adalah **`linux-sensor`** (tunggal) sesuai dashboard. Dokumen awal merencanakan `linux-sensors` (jamak) — nomenklatur yang benar mengikuti pendaftaran aktual: lihat [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf).

---

## 7. Integrasi `eve.json` ke Wazuh — ⚠️ BELUM TERBUKTI

Capture membuktikan `eve-log output device initialized: eve.json` **pada mode test** (`suricata -T`). Itu bukan bukti forwarding. Tiga lapis bukti yang terpisah dan belum ada:

| Lapis | Bukti yang dibutuhkan | Status |
| :--- | :--- | :--- |
| 1. `eve.json` terisi event nyata | `tail -f /var/log/suricata/eve.json` menunjukkan `flow`/`alert` | ⏳ belum di-capture |
| 2. Agent mengoleksi `eve.json` | `linux-sensor/agent.conf` terpasang di manager + `verify-agent-conf` OK | ⚠️ berkas referensi ada di repo, penerapan belum terbukti |
| 3. Manager mem-match event | Alert agent `002` di dashboard, idealnya rule flow `86600` → `100207`/`100208` | ⏳ belum diuji |

Konfigurasi target (sudah disiapkan sebagai referensi, **bukan** klaim sudah diterapkan):

```xml
<!-- /var/ossec/etc/shared/linux-sensor/agent.conf -->
<agent_config>
  <localfile>
    <log_format>json</log_format>
    <location>/var/log/suricata/eve.json</location>
  </localfile>
</agent_config>
```

```bash
# di manager
sudo /var/ossec/bin/verify-agent-conf
sudo systemctl restart wazuh-manager
# di sensor: restart agent, lalu verifikasi end-to-end
sudo systemctl restart wazuh-agent
sudo tail -f /var/log/suricata/eve.json
```

Kriteria selesai yang sebenarnya: alert Suricata dari agent `002` muncul di Wazuh Dashboard dengan `decoder.name: json` dan rule ID Suricata. Sampai itu ada, klaim `100207`/`100208` tetap **adaptor siap, pipeline belum terbukti**.

---

## 8. Keterbatasan

| Hal | Dampak | Tindakan |
| :--- | :--- | :--- |
| Satu NIC (`ens33`) terlihat | Trafik antar-node mungkin tidak terlihat sensor | Buktikan mode jaringan; tambah NIC mirror/span bila perlu |
| Status service Suricata belum di-capture | `enable --now` ≠ bukti `active (running)` berkelanjutan | `systemctl status suricata` + capture |
| `eve.json` → Wazuh belum terbukti | Rule `100207`/`100208` belum bisa menyala | Terapkan `linux-sensor/agent.conf`, uji `tail` + dashboard |
| Pemicu flow belum diuji | Ambang `bytes_toserver`/`bytes_toclient` > 10 MB belum terlewati | Transfer > 10 MB terkendali dari/ke sensor, amati `86600` |
| Rule SSH Linux belum diuji | `100203`–`100205` masih dorman meski agent `002` ada | Uji login SSH sukses/gagal dari endpoint, verifikasi parent `5715` |
| Instalasi paket tidak ter-capture | Reproduksi persis repo Suricata 8.0.8 tidak terdokumentasi | Dokumentasikan perintah apt/sumber paket bila repo dirombak |

---

## 9. Pelajaran

- **Loaded ≠ enabled.** 69.727 rule termuat dari distribusi; 53.745 yang enabled. Melaporkan angka yang salah adalah klaim yang salah.
- **`suricata -T` valid ≠ service berjalan.** Test mode memuat konfigurasi lalu keluar. Bukti running adalah `systemctl status`, bukan output test.
- **Nama interface adalah detail lingkungan.** `eth0` → `ens33` lewat `sed` bekerja di VM ini, tetapi rapuh — verifikasi selalu dengan `ip -br a` di mesin target.
- **Agent active ≠ log terkoleksi.** Agent `002` aktif dan terdaftar membuktikan jalur `1514/tcp` hidup. Membuktikan isi `eve.json` sampai dan di-match manager adalah tiga langkah terpisah setelahnya.
- **Satu sensor, banyak klaim yang harus dipisah.** Instalasi ✅, ruleset ✅, config test ✅, service ⚠️, forwarding ⏳. Mencampurnya menjadi satu ✅ besar adalah cara dokumentasi lab kehilangan kredibilitas.

---

⬅️ [10 · Custom Detection Rules](10-custom-detection-rules.md) · 🏠 [README](../README.md)
