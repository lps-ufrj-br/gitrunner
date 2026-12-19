#!/usr/bin/env bash
# ==============================================================================
# LPS / UFRJ - 00_configure_env.sh
# Interactive Configuration Assistant for GitHub Actions Runner Server (Debian 13)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_FILE="${REPO_DIR}/config.env"
NONINTERACTIVE="${NONINTERACTIVE:-false}"

if [ -f "${CONFIG_FILE}" ]; then
    # shellcheck disable=SC1090
    source "${CONFIG_FILE}"
fi

CUR_HOSTNAME="${NODE_HOSTNAME:-runner-server}"
CUR_IP="${NODE_IP:-146.164.147.44}"
CUR_NETMASK="${NETMASK:-24}"
CUR_GATEWAY="${GATEWAY:-146.164.147.1}"
CUR_DNS_SERVER_IP="${DNS_SERVER_IP:-146.164.147.2}"
CUR_DNS_SERVERS="${DNS_SERVERS:-146.164.147.2 8.8.8.8 1.1.1.1}"
CUR_DOMAIN="${DOMAIN:-lps.ufrj.br}"
CUR_NET_IFACE="${NET_INTERFACE:-}"
CUR_ADMIN="${ADMIN_USER:-cluster}"
CUR_RUNNER_USER="${RUNNER_USER:-cluster}"
CUR_NFS_PROJ_SHARE="${NFS_PROJECTS_SHARE:-10.1.1.204:/shares/projects}"
CUR_NFS_PROJ_MOUNT="${NFS_PROJECTS_MOUNT:-/mnt/shared/storage03/projects}"
CUR_NFS_MKT_SHARE="${NFS_MARKETPLACE_SHARE:-10.1.1.202:/volume1/market_place}"
CUR_NFS_MKT_MOUNT="${NFS_MARKETPLACE_MOUNT:-/mnt/market_place}"
CUR_NFS_OPTS="${NFS_MOUNT_OPTS:-_netdev,nofail,nolock,timeo=14,retrans=2,rsize=32768,wsize=32768,bg,intr,sync}"
CUR_RUNNER_BASE="${RUNNER_BASE_DIR:-/opt/actions-runner}"
CUR_RUNNER_CACHE="${RUNNER_CACHE_DIR:-/opt/actions-runner/.cache}"
CUR_RUNNER_VER="${RUNNER_VERSION:-latest}"
CUR_RUNNER_LABELS="${RUNNER_DEFAULT_LABELS:-self-hosted,linux,x64,lps,cpu}"

echo "=============================================================================="
echo "⚙️  LPS / UFRJ - GitHub Actions Runner Server Interactive Configuration"
echo "=============================================================================="

if [ "${NONINTERACTIVE}" = "true" ]; then
    IN_HOSTNAME="${CUR_HOSTNAME}"
    IN_IP="${CUR_IP}"
    IN_NETMASK="${CUR_NETMASK}"
    IN_GATEWAY="${CUR_GATEWAY}"
    IN_RUNNER_USER="${CUR_RUNNER_USER}"
    IN_NFS_PROJ_SHARE="${CUR_NFS_PROJ_SHARE}"
    IN_NFS_MKT_SHARE="${CUR_NFS_MKT_SHARE}"
    IN_RUNNER_BASE="${CUR_RUNNER_BASE}"
    IN_RUNNER_VER="${CUR_RUNNER_VER}"
    IN_RUNNER_LABELS="${CUR_RUNNER_LABELS}"
else
    echo ""
    echo "🌐 1. Network Identity:"
    read -r -p "   [?] Hostname [${CUR_HOSTNAME}]: " IN_HOSTNAME
    IN_HOSTNAME="${IN_HOSTNAME:-${CUR_HOSTNAME}}"
    read -r -p "   [?] Static IP Address [${CUR_IP}]: " IN_IP
    IN_IP="${IN_IP:-${CUR_IP}}"
    read -r -p "   [?] Netmask CIDR [${CUR_NETMASK}]: " IN_NETMASK
    IN_NETMASK="${IN_NETMASK:-${CUR_NETMASK}}"
    read -r -p "   [?] Default Gateway [${CUR_GATEWAY}]: " IN_GATEWAY
    IN_GATEWAY="${IN_GATEWAY:-${CUR_GATEWAY}}"

    echo ""
    echo "💾 2. Storage (NFS):"
    read -r -p "   [?] NFS Projects Share [${CUR_NFS_PROJ_SHARE}]: " IN_NFS_PROJ_SHARE
    IN_NFS_PROJ_SHARE="${IN_NFS_PROJ_SHARE:-${CUR_NFS_PROJ_SHARE}}"
    read -r -p "   [?] NFS Marketplace Share [${CUR_NFS_MKT_SHARE}]: " IN_NFS_MKT_SHARE
    IN_NFS_MKT_SHARE="${IN_NFS_MKT_SHARE:-${CUR_NFS_MKT_SHARE}}"

    echo ""
    echo "🤖 3. GitHub Actions Runner:"
    read -r -p "   [?] Runner Service User [${CUR_RUNNER_USER}]: " IN_RUNNER_USER
    IN_RUNNER_USER="${IN_RUNNER_USER:-${CUR_RUNNER_USER}}"
    read -r -p "   [?] Runners Base Directory [${CUR_RUNNER_BASE}]: " IN_RUNNER_BASE
    IN_RUNNER_BASE="${IN_RUNNER_BASE:-${CUR_RUNNER_BASE}}"
    read -r -p "   [?] Runner Version ('latest' or e.g. 2.323.0) [${CUR_RUNNER_VER}]: " IN_RUNNER_VER
    IN_RUNNER_VER="${IN_RUNNER_VER:-${CUR_RUNNER_VER}}"
    read -r -p "   [?] Default Runner Labels [${CUR_RUNNER_LABELS}]: " IN_RUNNER_LABELS
    IN_RUNNER_LABELS="${IN_RUNNER_LABELS:-${CUR_RUNNER_LABELS}}"
fi

cat <<EOF > "${CONFIG_FILE}"
# ==============================================================================
# LPS / UFRJ - Environment Configuration for GitHub Actions Runner Server
# Target OS: Debian GNU/Linux 13 (Trixie) — CPU / Docker
# ==============================================================================

# Server Identity & Network
NODE_HOSTNAME="\${NODE_HOSTNAME:-${IN_HOSTNAME}}"
NODE_IP="\${NODE_IP:-${IN_IP}}"
NETMASK="\${NETMASK:-${IN_NETMASK}}"
GATEWAY="\${GATEWAY:-${IN_GATEWAY}}"
DNS_SERVER_IP="\${DNS_SERVER_IP:-${CUR_DNS_SERVER_IP}}"
DNS_SERVERS="\${DNS_SERVERS:-${CUR_DNS_SERVERS}}"
DOMAIN="\${DOMAIN:-${CUR_DOMAIN}}"

# Network Interface (leave empty to auto-detect primary physical interface)
NET_INTERFACE="\${NET_INTERFACE:-${CUR_NET_IFACE}}"

# Local Admin & Runner Service User
ADMIN_USER="\${ADMIN_USER:-${CUR_ADMIN}}"
RUNNER_USER="\${RUNNER_USER:-${IN_RUNNER_USER}}"

# Network Storage (NFS)
NFS_PROJECTS_SHARE="\${NFS_PROJECTS_SHARE:-${IN_NFS_PROJ_SHARE}}"
NFS_PROJECTS_MOUNT="\${NFS_PROJECTS_MOUNT:-${CUR_NFS_PROJ_MOUNT}}"
NFS_MARKETPLACE_SHARE="\${NFS_MARKETPLACE_SHARE:-${IN_NFS_MKT_SHARE}}"
NFS_MARKETPLACE_MOUNT="\${NFS_MARKETPLACE_MOUNT:-${CUR_NFS_MKT_MOUNT}}"
NFS_MOUNT_OPTS="\${NFS_MOUNT_OPTS:-${CUR_NFS_OPTS}}"

# GitHub Actions Self-Hosted Runner Settings
RUNNER_BASE_DIR="\${RUNNER_BASE_DIR:-${IN_RUNNER_BASE}}"
RUNNER_CACHE_DIR="\${RUNNER_CACHE_DIR:-${IN_RUNNER_BASE}/.cache}"
RUNNER_VERSION="\${RUNNER_VERSION:-${IN_RUNNER_VER}}"
RUNNER_DEFAULT_LABELS="\${RUNNER_DEFAULT_LABELS:-${IN_RUNNER_LABELS}}"

# Automatic reboot at the end of scripts (set to "false" during chained installs)
AUTO_REBOOT="\${AUTO_REBOOT:-false}"
EOF

echo ""
echo "------------------------------------------------------------------------------"
echo "📋 Configuration Summary (saved to ${CONFIG_FILE}):"
echo "   Hostname / IP  : ${IN_HOSTNAME}.${CUR_DOMAIN} (${IN_IP}/${IN_NETMASK}, GW ${IN_GATEWAY})"
echo "   NFS Projects   : ${IN_NFS_PROJ_SHARE} -> ${CUR_NFS_PROJ_MOUNT}"
echo "   NFS MarketPlace: ${IN_NFS_MKT_SHARE} -> ${CUR_NFS_MKT_MOUNT}"
echo "   Runner User    : ${IN_RUNNER_USER}"
echo "   Runner Base Dir: ${IN_RUNNER_BASE} (version: ${IN_RUNNER_VER})"
echo "   Default Labels : ${IN_RUNNER_LABELS}"
echo "------------------------------------------------------------------------------"
