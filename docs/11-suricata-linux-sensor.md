# 11 · Suricata Network Sensor & Linux Agent (Phase 2)

Sensor jaringan Linux (`suricata`, Ubuntu 24.04.5 LTS) menjalankan **Suricata 8.0.8** dengan ruleset Emerging Threats dan **Wazuh Agent 4.14.11** yang terdaftar sebagai agent `002` pada grup `linux-sensor`. Bagian ini membuktikan instalasi, konfigurasi, dan — untuk arah outbound — forwarding `eve.json` ke manager hingga rule `100207` menyala. Arah inbound (`100208`) belum terbukti dan dicatat terpisah.

> Alamat pada capture disamarkan: `SENSOR-IP` untuk sensor Linux, `AGENT-IP` untuk endpoint Windows, dan alamat link-local `fe80::…` diredaksi karena diturunkan dari MAC adapter virtual.

---

## 1. Ringkasan

| Aspek | Nilai |
| :--- | :--- |
| Hostname / user | `suricata` / `suricata` |
| OS (dashboard) | Ubuntu 24.04.5 LTS |
| Suricata | `8.0.8 RELEASE`, mode `SYSTEM`, engine IDS; `active (running)` sejak 07:37:13 UTC, PID 27865, ±437 MB |
| Ruleset | 69.727 rule termuat pada `suricata-update`; **53.745 enabled** pada berkas tertulis |
| Interface | `ens33` tunggal (+ `lo`) — lihat §3 |
| Wazuh Agent | `4.14.11-1`, agent ID `002`, grup `linux-sensor` |
| Dashboard | `active`, cluster node `node01` |
| Forwarding EVE | ✅ Terbukti outbound — rule `100207` menyala (level 12); `100208` inbound belum terlihat (§7) |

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

Prompt kembali tanpa error, dan statusnya kemudian terkonfirmasi pada §4.1.

![Suricata config test dan enable](../images/25-suricata-config-test-ens33.png)

### 4.1 Status Service — `active (running)`

```bash
sudo systemctl status suricata
```

Capture menunjukkan: `Loaded: …/suricata.service; enabled`, **`Active: active (running) since Tue 2026-12-15 07:37:13 UTC`**, Main PID `27865 (Suricata-Main)`, 8 tasks, Memory 437.4M (peak 437.8M), CPU 1m14.281s, menjalankan `/usr/bin/suricata --af-packet -c /etc/suricata/suricata.yaml --pidfile /run/suricata.pid --user suricata --group suricata`. Log systemd mengonfirmasi `Engine started` (threads W: 2, FM: 1, FR: 1).

![Service Suricata active](../images/28-suricata-service-active.png)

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

## 7. Integrasi `eve.json` ke Wazuh — ✅ TERBUKTI (outbound)

Tiga lapis bukti yang sebelumnya terpisah kini terpenuhi untuk arah **outbound**:

| Lapis | Bukti | Status |
| :--- | :--- | :--- |
| 1. `eve.json` terisi event | Baris `stats` dari `eve.json` terlihat pada capture; konfigurasi `alert`/`flow` terverifikasi via `grep` pada `suricata.yaml` | ✅ (perintah `tail` di luar frame capture) |
| 2. Agent mengoleksi `eve.json` | Alert Suricata dari agent `002` sampai ke dashboard (lapis 3); berkas bersama `linux-sensor/agent.conf` ada dan valid di manager (`verify-agent-conf: OK`, capture [`32`](../images/32-verify-agent-conf-ok.png)) dengan isi eve.json + `auth.log` per dokumentasi Part 2 | ✅ |
| 3. Manager mem-match event | Rule kustom `100207` (level 12) menyala 2× dan rule bawaan Suricata `86601` menyala dari agent `suricata` | ✅ |

Verifikasi konfigurasi output dan kesehatan kedua service:

```bash
sudo grep -A 15 "types:" /etc/suricata/suricata.yaml | grep -E "alert|flow"
sudo systemctl is-active suricata wazuh-agent   # active / active
```

![Konfigurasi eve alert/flow dan is-active](../images/29-suricata-eve-config-active.png)

### 7.1 Simulasi transfer 12 MB → rule `100207`

Pengujian dilakukan dari sensor Linux sendiri dengan dua arah transfer terkendali (12 MB via `scp` ke port 22 manager — persis pola yang dideteksi rule `100207`):

```bash
# percobaan awal: curl ke port 8888 gagal (tidak ada server) -> 0 byte, tidak memicu
dd if=/dev/urandom of=/tmp/test_12MB.bin bs=1M count=12 status=none
ls -lh /tmp/test_12MB.bin        # 12M
scp /tmp/test_12MB.bin sistema@SIEM-IP:/tmp/uploaded_12MB.bin      # upload  100% 12MB 1.1MB/s
scp sistema@SIEM-IP:/tmp/uploaded_12MB.bin /tmp/downloaded_12MB.bin # download 100% 12MB 2.4MB/s
```

![Uji transfer 12MB via scp](../images/30-suricata-scp-12mb-transfer-test.png)

Hasil di dashboard (agent `suricata`, waktu tampil dashboard):

| Waktu | Rule | Level | Deskripsi |
| :--- | :-: | :-: | :--- |
| 15:26:56 | `86601` | 3 | Suricata: Alert - SURICATA STREAM excessive retransmissions |
| 15:25:31 | `100207` | 12 | SOC Critical: Large Outbound Data Upload (> 10 MB) Detected from `SENSOR-IP` to `SIEM-IP`:22 |
| 15:25:15 | `100207` | 12 | SOC Critical: Large Outbound Data Upload (> 10 MB) Detected from `SENSOR-IP` to `SIEM-IP`:22 |
| 15:23:23 | `5501`/`5502`/`5402` | 3 | PAM session opened/closed, sudo to ROOT (telemetri auth Linux) |

![Rule 100207 menyala](../images/31-rule-100207-outbound-alert.png)

Dua hal yang ditunjukkan capture ini:

1. **Pipeline EVE utuh end-to-end untuk outbound.** `100207` hanya bisa match pada field `flow.bytes_toserver` dari event EVE yang didecode manager — jadi rantai Suricata → `eve.json` → Wazuh Agent `002` → Manager → ruleset terbukti berjalan, bukan sekadar terkonfigurasi. Rule bawaan `86601` (keluarga decoder Suricata) ikut menyala sebagai penguat.
2. **Telemetri auth Linux juga sampai.** Alert PAM (`5501`/`5502`) dan sudo (`5402`) dari agent yang sama membuktikan koleksi log autentikasi host Linux bekerja — prasyarat lebih dekat untuk rule SSH `100203`–`100205`, meski picu SSH-nya sendiri belum dilakukan.

Konfigurasi koleksi yang dibutuhkan (salinan repo: [`configs/linux-sensor-agent.conf`](../configs/linux-sensor-agent.conf)):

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

> ⚠️ **Yang belum terbukti: `100208` (inbound).** Transfer balik 12 MB juga dilakukan pada simulasi yang sama, tetapi alert `100208` **tidak terlihat** pada capture dashboard (9 baris teratas). Bisa jadi berada di bawah lipatan hasil, terbawa flush flow berikutnya, atau arah `bytes_toclient` dari sudut pandang sensor tidak terpenuhi seperti asumsi rule. Karena itu `100208` tetap ⏳ sampai capture dengan filter `rule.id: 100208` ada — outbound terbukti tidak otomatis berarti inbound terbukti.

IP dan fingerprint kunci host SSH pada capture transfer disamarkan (`SIEM-IP`, `FP-REDACTED`).

### 7.2 Uji brute-force SSH → alert bawaan `5763`/`5551`

Dilakukan 8 attempt login SSH dengan password **salah yang disengaja** dari host lab ke sensor (`SENSOR-IP:22`) dalam ±50 detik (16:00 WIB). Seluruh attempt ditolak (`Access denied`) — tujuan uji ini membangkitkan telemetri kegagalan login, bukan menebak kredensial asli.

Hasil di dashboard (agent `suricata`, 325 hits pada rentang capture):

| Waktu | Rule | Level | Deskripsi |
| :--- | :-: | :-: | :--- |
| 16:01:16 | `5762` | 4 | sshd: connection reset |
| 16:01:02 | `5763` | 10 | sshd: brute force trying to get access to the system. Authentication failed. |
| 16:01:00 | `5551` | 10 | PAM: Multiple failed logins in a small period of time. |
| 16:00:20–16:00:54 | `5760`/`5503` | 5 | sshd: authentication failed. / PAM: User login failed. (berulang per attempt) |

![Alert brute force sshd](../images/34-brute-force-sshd-alerts.png)

**Interpretasi jujur.** Ini membuktikan telemetri kegagalan login Linux sampai ke manager dan ruleset bawaan **mengenali pola brute force** (`5763` + `5551`, keduanya level 10). Namun rule **kustom** `100204`/`100205` **tidak** menyala pada uji ini: tes dilakukan pukul 09:00 UTC, di luar jendela `<time>18:00 - 07:59</time>` versi manager (UTC). Mengulang 5–8 attempt yang sama pada pukul 01:00–14:59 WIB akan menguji gate kustom tersebut secara sah — tanpa mengubah rule apa pun. Pengulangan terjadwalnya tersedia di [`scripts/04-ssh-failed-login-test.ps1`](../scripts/04-ssh-failed-login-test.ps1) (dijaga gerbang jendela UTC di dalam script; terdaftar berjalan pukul 01:05 WIB).

---

## 8. Keterbatasan

| Hal | Dampak | Tindakan |
| :--- | :--- | :--- |
| Satu NIC (`ens33`) terlihat | Trafik antar-node mungkin tidak terlihat sensor | Buktikan mode jaringan; tambah NIC mirror/span bila perlu |
| Rule `100208` (inbound) belum terlihat | Transfer balik 12 MB tidak menghasilkan alert yang ter-capture | Capture dengan filter `rule.id: 100208`; periksa arah field `flow.bytes_*` dari sudut pandang sensor |
| Mekanisme config `eve.json` | Berkas bersama terbukti ada & valid (`verify-agent-conf: OK`); isi aktual per dokumentasi Part 2 (eve.json + auth.log) belum di-cat langsung di manager | Capture `cat …/linux-sensor/agent.conf` di manager bila ingin bukti isi |
| Rule kustom `100204`/`100205` belum teruji | Uji brute dilakukan di luar jendela `<time>` manager (09:00 UTC); baru rule bawaan `5763`/`5551` yang terbukti | Ulangi attempt gagal pada 01:00–14:59 WIB, filter `rule.id: 100204` |
| Rule SSH Linux belum diuji | `100203`–`100205` masih dorman meski agent `002` dan telemetri PAM/sudo terbukti | Uji login SSH sukses/gagal dari endpoint, verifikasi parent `5715` |
| Instalasi paket tidak ter-capture | Reproduksi persis repo Suricata 8.0.8 tidak terdokumentasi | Dokumentasikan perintah apt/sumber paket bila repo dirombak |

---

## 9. Pelajaran

- **Loaded ≠ enabled.** 69.727 rule termuat dari distribusi; 53.745 yang enabled. Melaporkan angka yang salah adalah klaim yang salah.
- **`suricata -T` valid ≠ service berjalan.** Test mode memuat konfigurasi lalu keluar. Bukti running adalah `systemctl status` — di lab ini `active (running)` sejak 07:37:13 UTC pada PID 27865.
- **Nama interface adalah detail lingkungan.** `eth0` → `ens33` lewat `sed` bekerja di VM ini, tetapi rapuh — verifikasi selalu dengan `ip -br a` di mesin target.
- **Agent active ≠ log terkoleksi — dan koleksi ≠ match per arah.** Agent `002` aktif membuktikan jalur `1514/tcp`. Flow outbound terbukti match `100207`, tetapi flow inbound pada sesi yang sama tidak terlihat sebagai `100208`: setiap arah rule menuntut buktinya sendiri.
- **Satu sensor, banyak klaim yang harus dipisah.** Instalasi ✅, ruleset ✅, config test ✅, service ✅, forwarding outbound ✅, inbound ⏳. Mencampurnya menjadi satu ✅ besar adalah cara dokumentasi lab kehilangan kredibilitas.

---

⬅️ [10 · Custom Detection Rules](10-custom-detection-rules.md) · 🏠 [README](../README.md)
