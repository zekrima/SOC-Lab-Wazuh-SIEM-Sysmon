#!/usr/bin/env bash
# ==============================================================================
# 01-hardening-ufw.sh
# Aktifkan UFW dan buka port minimum untuk Wazuh.
#
# Pemakaian:
#   sudo bash 01-hardening-ufw.sh                 # buka ke semua sumber (lab)
#   sudo bash 01-hardening-ufw.sh 192.168.2.0/24  # batasi ke subnet lab (disarankan)
# ==============================================================================
set -euo pipefail

LAB_SUBNET="${1:-}"

log() { printf '\033[1;34m[INFO]\033[0m %s\n' "$*"; }

[[ $EUID -eq 0 ]] || { echo "Jalankan sebagai root." >&2; exit 1; }

log "Mengaktifkan UFW..."
ufw --force default deny incoming
ufw --force default allow outgoing
ufw --force enable

if [[ -n "${LAB_SUBNET}" ]]; then
  log "Membuka port Wazuh khusus subnet ${LAB_SUBNET}..."
  ufw allow 443/tcp
  ufw allow from "${LAB_SUBNET}" to any port 1514 proto tcp
  ufw allow from "${LAB_SUBNET}" to any port 1515 proto tcp
else
  log "Membuka port Wazuh untuk semua sumber (mode lab terbuka)..."
  ufw allow 443/tcp     # Dashboard
  ufw allow 1514/tcp    # Agent -> Manager
  ufw allow 1515/tcp    # Enrollment agent
fi

log "Memuat ulang aturan..."
ufw reload
ufw status numbered

log "Verifikasi service SIEM tetap berjalan:"
systemctl is-active wazuh-indexer wazuh-manager wazuh-dashboard

cat <<'EOF'

Catatan hardening lanjutan:
  - Batasi SSH:  ufw delete allow 22/tcp && ufw allow from <IP_ADMIN> to any port 22 proto tcp
  - Setelah semua agent terdaftar, port 1515 bisa ditutup.
  - Verifikasi: ufw status verbose
EOF
