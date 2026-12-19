#!/usr/bin/env bash
# ==============================================================================
# LPS / UFRJ - 04_install_runner.sh
# Debian 13 (Trixie) - GitHub Actions Runner Runtime Deps & Release Cache
# Prepares /opt/actions-runner so `runner-ctl add` can spin up multiple runners.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(dirname "$SCRIPT_DIR")"

if [ -f "${REPO_DIR}/config.env" ]; then
    # shellcheck disable=SC1091
    source "${REPO_DIR}/config.env"
fi

RUNNER_USER="${RUNNER_USER:-cluster}"
RUNNER_BASE_DIR="${RUNNER_BASE_DIR:-/opt/actions-runner}"
RUNNER_CACHE_DIR="${RUNNER_CACHE_DIR:-${RUNNER_BASE_DIR}/.cache}"
RUNNER_VERSION="${RUNNER_VERSION:-latest}"
SKIP_DOWNLOAD="${SKIP_DOWNLOAD:-false}"

echo "=============================================================================="
echo "🤖 [Step 4/5] Installing GitHub Actions Runner Dependencies (Debian 13)"
echo "   Base Dir : ${RUNNER_BASE_DIR}"
echo "   User     : ${RUNNER_USER}"
echo "   Version  : ${RUNNER_VERSION}"
echo "=============================================================================="

if [ "$(id -u)" -ne 0 ]; then
    echo "❌ Error: This script must be run as root (or via sudo)." >&2
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# 1. Install .NET / GitHub Actions Runner runtime libraries compatible with Debian 13 (Trixie)
apt-get update -y
apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    tar \
    jq \
    git \
    libicu-dev \
    libkrb5-3 \
    zlib1g \
    libssl3t64 || \
apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    tar \
    jq \
    git \
    libicu-dev \
    libkrb5-3 \
    zlib1g \
    libssl3

# 2. Ensure base & cache directories exist with clean ownership
mkdir -p "${RUNNER_BASE_DIR}" "${RUNNER_CACHE_DIR}"
if id "${RUNNER_USER}" >/dev/null 2>&1; then
    chown -R "${RUNNER_USER}:${RUNNER_USER}" "${RUNNER_BASE_DIR}"
fi

# 3. Detect runner architecture
ARCH_RAW="$(dpkg --print-architecture 2>/dev/null || uname -m)"
case "${ARCH_RAW}" in
    amd64|x86_64) RUNNER_ARCH="x64" ;;
    arm64|aarch64) RUNNER_ARCH="arm64" ;;
    *)
        echo "❌ Unsupported architecture: ${ARCH_RAW}" >&2
        exit 1
        ;;
esac

# 4. Resolve version and cache official tarball (idempotent)
if [ "${SKIP_DOWNLOAD}" = "true" ]; then
    echo "⏭️  SKIP_DOWNLOAD=true — skipping GitHub Actions runner tarball download."
    exit 0
fi

RESOLVED_VERSION="${RUNNER_VERSION}"
if [ "${RESOLVED_VERSION}" = "latest" ]; then
    echo "🔎 Querying latest actions/runner release from GitHub API..."
    RESOLVED_VERSION="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -r '.tag_name' | sed 's/^v//')"
    if [ -z "${RESOLVED_VERSION}" ] || [ "${RESOLVED_VERSION}" = "null" ]; then
        echo "❌ Failed to resolve latest GitHub Actions runner version. Pin RUNNER_VERSION in config.env and retry." >&2
        exit 1
    fi
fi

TARBALL="actions-runner-linux-${RUNNER_ARCH}-${RESOLVED_VERSION}.tar.gz"
TARBALL_PATH="${RUNNER_CACHE_DIR}/${TARBALL}"
DOWNLOAD_URL="https://github.com/actions/runner/releases/download/v${RESOLVED_VERSION}/${TARBALL}"

if [ -f "${TARBALL_PATH}" ]; then
    echo "✅ Cached runner archive already exists: ${TARBALL_PATH}"
else
    echo "⬇️  Downloading GitHub Actions Runner v${RESOLVED_VERSION} (${RUNNER_ARCH})..."
    curl -fsSL "${DOWNLOAD_URL}" -o "${TARBALL_PATH}.tmp"
    mv "${TARBALL_PATH}.tmp" "${TARBALL_PATH}"
    echo "✅ Downloaded to ${TARBALL_PATH}"
fi

echo "${RESOLVED_VERSION}" > "${RUNNER_CACHE_DIR}/latest-version.txt"
if id "${RUNNER_USER}" >/dev/null 2>&1; then
    chown -R "${RUNNER_USER}:${RUNNER_USER}" "${RUNNER_CACHE_DIR}"
fi

echo "✅ GitHub Actions Runner v${RESOLVED_VERSION} runtime & archive ready!"
echo "   Register a runner anytime with: sudo runner-ctl add <name> --url <repo_or_org> --token <token>"
