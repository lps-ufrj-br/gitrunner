#!/usr/bin/env bash
# ==============================================================================
# LPS / UFRJ - 02_install_base.sh
# Debian 13 (Trixie) - Base Utilities, Locales, NTP, Resilient NFS, UFW & MOTD
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

if [ -f "${REPO_DIR}/config.env" ]; then
    # shellcheck disable=SC1091
    source "${REPO_DIR}/config.env"
fi

NFS_PROJECTS_SHARE="${NFS_PROJECTS_SHARE:-10.1.1.204:/shares/projects}"
NFS_PROJECTS_MOUNT="${NFS_PROJECTS_MOUNT:-/mnt/shared/storage03/projects}"
NFS_MARKETPLACE_SHARE="${NFS_MARKETPLACE_SHARE:-10.1.1.202:/volume1/market_place}"
NFS_MARKETPLACE_MOUNT="${NFS_MARKETPLACE_MOUNT:-/mnt/market_place}"
NFS_MOUNT_OPTS="${NFS_MOUNT_OPTS:-_netdev,nofail,nolock,timeo=14,retrans=2,rsize=32768,wsize=32768,bg,intr,sync}"
AUTO_REBOOT="${AUTO_REBOOT:-false}"

echo "=============================================================================="
echo "📦 [Step 2/5] Installing Base Packages, Locales, NTP, NFS & UFW (Debian 13)"
echo "=============================================================================="

if [ "$(id -u)" -ne 0 ]; then
    echo "❌ Error: This script must be run as root (or via sudo)." >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# 1. Base system packages (modern Debian 13 equivalents of legacy runner-server deps)
apt-get update -y
apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    wget \
    git \
    vim \
    htop \
    jq \
    rsync \
    screen \
    fpart \
    sshpass \
    gnupg \
    locales \
    systemd-timesyncd \
    nfs-common \
    iproute2 \
    dnsutils \
    ufw \
    sudo \
    make

# 2. UTF-8 locales & macOS SSH setlocale fix
echo "🌐 Configuring UTF-8 locales and SSH AcceptEnv..."
sed -i 's/^# *\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen 2>/dev/null || true
sed -i 's/^# *\(pt_BR.UTF-8 UTF-8\)/\1/' /etc/locale.gen 2>/dev/null || true
locale-gen 2>/dev/null || true
update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 2>/dev/null || true

if [ -f /etc/ssh/sshd_config ]; then
    sed -i 's/^[[:space:]]*AcceptEnv/#AcceptEnv/' /etc/ssh/sshd_config
    if [ ! -f /.dockerenv ]; then
        systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || true
    fi
fi

# 3. Resilient & idempotent NFS mounts
add_nfs_mount() {
    local share="$1"
    local target="$2"
    mkdir -p "${target}"
    if ! grep -qs "[[:space:]]${target}[[:space:]]" /etc/fstab; then
        echo "${share} ${target} nfs ${NFS_MOUNT_OPTS} 0 0" >> /etc/fstab
        echo "   + Added ${target} (${share}) to /etc/fstab"
    else
        echo "   = Already present in /etc/fstab: ${target}"
    fi
}

echo "💾 Configuring resilient NFS mounts..."
add_nfs_mount "${NFS_PROJECTS_SHARE}" "${NFS_PROJECTS_MOUNT}"
add_nfs_mount "${NFS_MARKETPLACE_SHARE}" "${NFS_MARKETPLACE_MOUNT}"

mkdir -p /etc/systemd/system.conf.d
cat << 'EOF' > /etc/systemd/system.conf.d/50-nfs-shutdown.conf
[Manager]
DefaultTimeoutStopSec=10s
EOF

if [ ! -f /.dockerenv ]; then
    systemctl daemon-reload 2>/dev/null || true
    mount -a 2>/dev/null || true
    systemctl enable systemd-timesyncd 2>/dev/null || true
    systemctl restart systemd-timesyncd 2>/dev/null || true
    timedatectl set-ntp true 2>/dev/null || true
fi

# 4. Firewall rules (UFW) — GitHub Actions runners use outbound HTTPS polling only (no inbound ports needed beyond SSH)
if command -v ufw >/dev/null 2>&1 && [ ! -f /.dockerenv ]; then
    echo "🔥 Configuring UFW firewall rules (SSH inbound only, outbound allowed)..."
    ufw default deny incoming || true
    ufw default allow outgoing || true
    ufw allow 22/tcp comment 'SSH' || true
    ufw --force enable || true
fi

# 5. Deploy MOTD welcome banner
if [ -f "${REPO_DIR}/files/00-main-message" ]; then
    mkdir -p /etc/update-motd.d
    cp "${REPO_DIR}/files/00-main-message" /etc/update-motd.d/00-main-message
    chmod 0755 /etc/update-motd.d/00-main-message
    echo "📣 Installed MOTD banner (/etc/update-motd.d/00-main-message)."
fi

echo "✅ Base system, locales, NTP, NFS, UFW, and MOTD configured successfully!"

if [ "${AUTO_REBOOT}" = "true" ] && [ ! -f /.dockerenv ]; then
    echo "🔄 Rebooting server..."
    reboot now
fi
