#!/usr/bin/env bash
# ==============================================================================
# 00-install-wazuh-server.sh
# Deploy Wazuh 4.14 All-in-One pada Ubuntu Server 22.04/24.04 LTS.
#
# PERINGATAN: hanya untuk lab terisolasi. Jalankan di VM yang boleh di-rebuild.
# Baca seluruh skrip sebelum mengeksekusi.
# ==============================================================================
set -euo pipefail

WAZUH_VERSION="4.14"
INSTALLER="wazuh-install.sh"
MIN_DISK_GB=50
MIN_RAM_GB=8

log()  { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[FAIL]\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -eq 0 ]] || die "Jalankan sebagai root: sudo bash $0"

# ------------------------------------------------------------------------------
# 1. Pre-flight check — mencegah kegagalan "No space left on device"
# ------------------------------------------------------------------------------
log "Memeriksa resource sistem..."
RAM_GB=$(( $(awk '/MemTotal/ {print $2}' /proc/meminfo) / 1024 / 1024 ))
ROOT_AVAIL_GB=$(df -BG --output=avail / | tail -1 | tr -dc '0-9')

log "RAM: ${RAM_GB} GB | Disk tersedia di /: ${ROOT_AVAIL_GB} GB"

(( RAM_GB >= MIN_RAM_GB )) || warn "RAM < ${MIN_RAM_GB} GB — Wazuh Indexer bisa gagal/OOM."
(( ROOT_AVAIL_GB >= 25 )) || die "Ruang / < 25 GB. Perluas LVM dulu (lihat docs/03-troubleshooting-lvm.md)."

if command -v vgdisplay >/dev/null 2>&1; then
  FREE_PE=$(vgdisplay 2>/dev/null | awk -F: '/Free  PE/ {gsub(/ /,"",$2); print $2}')
  [[ -n "${FREE_PE:-}" && "$FREE_PE" != "0" ]] && \
    warn "Masih ada ${FREE_PE} free extent pada VG. Pertimbangkan: lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv && resize2fs /dev/ubuntu-vg/ubuntu-lv"
fi

# ------------------------------------------------------------------------------
# 2. Update sistem
# ------------------------------------------------------------------------------
log "Update & upgrade paket..."
apt-get update -y
DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
apt-get install -y curl wget gnupg apt-transport-https lsb-release

# ------------------------------------------------------------------------------
# 3. Unduh installer resmi
# ------------------------------------------------------------------------------
log "Mengunduh Wazuh installer ${WAZUH_VERSION}..."
cd /root
curl -sO "https://packages.wazuh.com/${WAZUH_VERSION}/${INSTALLER}"
[[ -s "${INSTALLER}" ]] || die "Installer gagal diunduh. Cek URL/nama file (harus wazuh-install.sh)."

# ------------------------------------------------------------------------------
# 4. Instalasi All-in-One
# ------------------------------------------------------------------------------
log "Menjalankan instalasi all-in-one (indexer + manager + filebeat + dashboard)..."
bash "./${INSTALLER}" -a

# ------------------------------------------------------------------------------
# 5. Verifikasi
# ------------------------------------------------------------------------------
log "Status service:"
systemctl is-active wazuh-indexer wazuh-manager wazuh-dashboard

cat <<'EOF'

Selesai. Langkah berikutnya:
  1. Buka https://<IP-SERVER> dan login sebagai admin.
  2. Rotasi password default:
       sudo /usr/share/wazuh-indexer/plugins/opensearch-security/tools/wazuh-passwords-tool.sh -u admin -p '<PASSWORD_BARU>'
     (simbol yang diterima tool: . * + ? -)
  3. Amankan lalu hapus arsip kredensial:
       sudo mv wazuh-install-files.tar /root/ && sudo chmod 600 /root/wazuh-install-files.tar
  4. Buka port firewall: sudo bash 01-hardening-ufw.sh
EOF
