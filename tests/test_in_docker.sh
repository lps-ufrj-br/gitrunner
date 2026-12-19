#!/usr/bin/env bash
# ==============================================================================
# LPS / UFRJ - test_in_docker.sh
# Automated Validation Runner for GitHub Actions Runner Server on Debian 13 (Trixie)
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
DOCKER_IMAGE="${DOCKER_IMAGE:-debian:trixie-slim}"

C_RESET="\033[0m"
C_BOLD="\033[1m"
C_GREEN="\033[32m"
C_RED="\033[31m"
C_CYAN="\033[36m"

if [ ! -f /.dockerenv ] && [ "${1:-}" != "--inside" ]; then
    TARGET_CMD="${1:-all}"
    shift || true
    echo -e "${C_CYAN}${C_BOLD}🐳 Launching GitHub Runner Debian 13 Test in Docker ($DOCKER_IMAGE)${C_RESET}"
    if [ "$TARGET_CMD" = "shell" ]; then
        exec docker run --rm -it --platform linux/amd64 --privileged \
            -v "$WORK_DIR:/workspace" -w /workspace "$DOCKER_IMAGE" bash
    fi
    exec docker run --rm --platform linux/amd64 --privileged \
        -v "$WORK_DIR:/workspace" -w /workspace "$DOCKER_IMAGE" \
        bash -c "./tests/test_in_docker.sh --inside $TARGET_CMD $*"
fi

[ "${1:-}" = "--inside" ] && shift
STEP="${1:-all}"

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >/dev/null
apt-get install -qq -y sudo iproute2 procps ca-certificates curl make >/dev/null

# Ensure 'cluster' admin/runner user exists inside the test container
if ! id cluster >/dev/null 2>&1; then
    useradd -m -s /bin/bash cluster
fi

TEST_RESULTS=()
FAILED=0

run_step_01() {
    if AUTO_REBOOT=false ./scripts/01_setup_network.sh 146.164.147.44 runner-server; then
        if [ -f /etc/network/interfaces ] && grep -q "146.164.147.44" /etc/network/interfaces && grep -q "146.164.147.2" /etc/resolv.conf && [ -f /etc/sudoers.d/cluster ]; then
            TEST_RESULTS+=("${C_GREEN}[✓] Step 01: Static Network, Hostname, DNS & Sudoers ... PASSED${C_RESET}")
            return 0
        fi
    fi
    TEST_RESULTS+=("${C_RED}[✗] Step 01: Static Network, Hostname, DNS & Sudoers ... FAILED${C_RESET}")
    FAILED=1
    return 1
}

run_step_02() {
    if AUTO_REBOOT=false ./scripts/02_install_base.sh; then
        if grep -q "/mnt/shared/storage03/projects" /etc/fstab && grep -q "/mnt/market_place" /etc/fstab && [ -x /etc/update-motd.d/00-main-message ]; then
            TEST_RESULTS+=("${C_GREEN}[✓] Step 02: Base Packages, Resilient NFS & MOTD ....... PASSED${C_RESET}")
            return 0
        fi
    fi
    TEST_RESULTS+=("${C_RED}[✗] Step 02: Base Packages, Resilient NFS & MOTD ....... FAILED${C_RESET}")
    FAILED=1
    return 1
}

run_step_03() {
    if AUTO_REBOOT=false ./scripts/03_install_docker.sh; then
        if command -v docker >/dev/null 2>&1 && docker compose version >/dev/null 2>&1 && [ -f /etc/docker/daemon.json ] && id -nG cluster | grep -qw docker; then
            TEST_RESULTS+=("${C_GREEN}[✓] Step 03: Docker CE, Buildx, Compose v2 & Daemon .... PASSED${C_RESET}")
            return 0
        fi
    fi
    TEST_RESULTS+=("${C_RED}[✗] Step 03: Docker CE, Buildx, Compose v2 & Daemon .... FAILED${C_RESET}")
    FAILED=1
    return 1
}

run_step_04() {
    if SKIP_DOWNLOAD=true ./scripts/04_install_runner.sh; then
        if [ -d /opt/actions-runner/.cache ]; then
            TEST_RESULTS+=("${C_GREEN}[✓] Step 04: GitHub Actions Runner Runtime Deps ........ PASSED${C_RESET}")
            return 0
        fi
    fi
    TEST_RESULTS+=("${C_RED}[✗] Step 04: GitHub Actions Runner Runtime Deps ........ FAILED${C_RESET}")
    FAILED=1
    return 1
}

run_step_05() {
    if ./scripts/05_setup_tools.sh; then
        if [ -x /usr/local/sbin/runner-ctl ] && [ -f /etc/lps-runner/.env ] && /usr/local/sbin/runner-ctl --help >/dev/null && /usr/local/sbin/runner-ctl list --json >/dev/null; then
            TEST_RESULTS+=("${C_GREEN}[✓] Step 05: runner-ctl CLI & Debian APT Python Deps ... PASSED${C_RESET}")
            return 0
        fi
    fi
    TEST_RESULTS+=("${C_RED}[✗] Step 05: runner-ctl CLI & Debian APT Python Deps ... FAILED${C_RESET}")
    FAILED=1
    return 1
}

case "$STEP" in
    01|network) run_step_01 || true ;;
    02|base) run_step_01 || true; run_step_02 || true ;;
    03|docker) run_step_03 || true ;;
    04|runner) run_step_04 || true ;;
    05|tools) run_step_05 || true ;;
    all)
        run_step_01 || true
        run_step_02 || true
        run_step_03 || true
        run_step_04 || true
        run_step_05 || true
        ;;
    *)
        echo "Unknown step: $STEP (use: 01, 02, 03, 04, 05, all, shell)"
        exit 1
        ;;
esac

echo ""
echo "=============================================================================="
echo "📋 GitHub Runner Server (Debian 13) Test Summary"
echo "=============================================================================="
for line in "${TEST_RESULTS[@]}"; do
    echo -e "  ${line}"
done
echo "=============================================================================="
exit "${FAILED}"
