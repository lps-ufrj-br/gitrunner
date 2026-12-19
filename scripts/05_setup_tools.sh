#!/usr/bin/env bash
# ==============================================================================
# LPS / UFRJ - 05_setup_tools.sh
# Debian 13 (Trixie) - Deploy / Update GitHub Runner CLI Tools to /usr/local/sbin
# Installs Debian APT python3-typer / python3-rich (no pip3 needed) & writes /etc/lps-runner/.env
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"
TOOLS_SRC_DIR="${REPO_DIR}/files/tools"
TOOLS_DST_DIR="/usr/local/sbin"
ENV_DST_DIR="/etc/lps-runner"

if [ -f "${REPO_DIR}/config.env" ]; then
    # shellcheck disable=SC1091
    source "${REPO_DIR}/config.env"
fi

echo "=============================================================================="
echo "🛠️  [Step 5/5] Installing / Updating Runner CLI Tools (Debian 13)"
echo "   Source : ${TOOLS_SRC_DIR}"
echo "   Target : ${TOOLS_DST_DIR}"
echo "=============================================================================="

if [ "$(id -u)" -ne 0 ]; then
    echo "❌ Error: This script must be run as root (or via sudo)." >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# 1. Install Debian 13 APT Python packages for CLI tools (typer, rich — zero pip3 needed)
if ! python3 -c "import typer, rich" >/dev/null 2>&1; then
    echo "🐍 Installing Debian Python packages (python3-typer, python3-rich)..."
    apt-get update -y
    apt-get install -y --no-install-recommends python3-typer python3-rich
fi

# 2. Persist runtime defaults in /etc/lps-runner/.env
mkdir -p "${TOOLS_DST_DIR}" "${ENV_DST_DIR}"
cat <<EOF > "${ENV_DST_DIR}/.env"
NODE_HOSTNAME=${NODE_HOSTNAME:-runner-server}
NODE_IP=${NODE_IP:-146.164.147.44}
ADMIN_USER=${ADMIN_USER:-cluster}
RUNNER_USER=${RUNNER_USER:-cluster}
RUNNER_BASE_DIR=${RUNNER_BASE_DIR:-/opt/actions-runner}
RUNNER_CACHE_DIR=${RUNNER_CACHE_DIR:-/opt/actions-runner/.cache}
RUNNER_VERSION=${RUNNER_VERSION:-latest}
RUNNER_DEFAULT_LABELS=${RUNNER_DEFAULT_LABELS:-self-hosted,linux,x64,lps,cpu}
EOF
chmod 0644 "${ENV_DST_DIR}/.env"

# 3. Deploy executable CLI tools
INSTALLED_COUNT=0
for tool in "${TOOLS_SRC_DIR}"/*; do
    [ -f "${tool}" ] || continue
    name="$(basename "${tool}")"
    case "${name}" in
        .*|README*|*.md|*.sh) continue ;;
    esac
    install -o root -g root -m 0755 "${tool}" "${TOOLS_DST_DIR}/${name}"
    echo "   + Installed: ${TOOLS_DST_DIR}/${name} (root:root 0755)"
    INSTALLED_COUNT=$((INSTALLED_COUNT + 1))
done

echo "✅ Deployed ${INSTALLED_COUNT} tool(s) to ${TOOLS_DST_DIR} (defaults saved to ${ENV_DST_DIR}/.env)."
