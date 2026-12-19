# LPS / UFRJ — GitHub Actions Runner Server

Self-hosted **GitHub Actions Runner** infrastructure (CPU + Docker CE / Buildx / Compose v2) and multi-runner management CLI (`runner-ctl`), targeting **Debian GNU/Linux 13 (Trixie)**.

## Server Overview

| Component | Details |
| :--- | :--- |
| **Target OS** | Debian GNU/Linux 13 (Trixie) |
| **Hostname & IP** | `runner-server.lps.ufrj.br` (`146.164.147.44/24`, GW `146.164.147.1`) |
| **Internal DNS** | `146.164.147.2` (`lps.ufrj.br`, persistent `/etc/resolv.conf` with `chattr +i`) |
| **Compute Profile** | CPU-only + Docker CE, Buildx & Docker Compose v2 (with `daemon.json` log rotation) |
| **Shared Storage (NFS)** | `/mnt/shared/storage03/projects`, `/mnt/market_place` (resilient `_netdev,nofail`) |
| **Runners Base Dir** | `/opt/actions-runner/<instance_name>` (supports multiple concurrent runners) |
| **Management CLI** | `/usr/local/sbin/runner-ctl` (Typer + Rich + Python stdlib `dataclasses`/`typing`) |

---

## Repository Structure

```text
gitrunner/
├── config.env                  # Centralized network, NFS, Docker & runner defaults
├── Makefile                    # Essential targets: install, config, tools, status, test
├── files/
│   ├── 00-main-message         # MOTD login banner
│   └── tools/
│       └── runner-ctl          # Multi-runner CLI deployed to /usr/local/sbin/runner-ctl
├── scripts/
│   ├── 00_configure_env.sh     # Interactive config.env assistant
│   ├── 01_setup_network.sh     # Static IP (iproute2), hostname, NOPASSWD sudo & persistent DNS
│   ├── 02_install_base.sh      # UTF-8 locales, SSH AcceptEnv fix, NTP, resilient NFS, UFW & MOTD
│   ├── 03_install_docker.sh    # Docker CE (Debian GPG), Buildx, Compose v2 & log rotation
│   ├── 04_install_runner.sh    # Debian 13 .NET/ICU deps + auto-fetch latest GitHub Actions runner archive
│   └── 05_setup_tools.sh       # Installs Debian APT python3-{typer,rich} + deploys runner-ctl & .env
└── tests/
    └── test_in_docker.sh       # Automated validation in debian:trixie-slim Docker container
```

---

## Installation (Debian 13 Trixie)

Run the interactive end-to-end installer as root:

```bash
sudo make install
```

Or run individual maintenance targets later:

```bash
make config          # Update config.env interactively
sudo make tools      # Redeploy /usr/local/sbin/runner-ctl & /etc/lps-runner/.env
make status          # Show Docker version and installed runners
```

---

## Managing Runners (`runner-ctl`)

Each runner instance lives in `/opt/actions-runner/<name>/` with its own `systemd` service running as `RUNNER_USER` (`cluster`, member of the `docker` group).

### 1. Register & Start a New Runner
Obtain a registration token from your repository or organization (**Settings → Actions → Runners → New self-hosted runner**):

```bash
sudo runner-ctl add lorenzetti \
  --url https://github.com/lorenzetti-hep/lorenzetti \
  --token "$GH_RUNNER_TOKEN" \
  --labels self-hosted,linux,x64,lps,cpu
```

### 2. Inspect, Control & Monitor Runners
```bash
# List all installed runners (Rich table, JSON, or CSV)
runner-ctl list
runner-ctl list --json
runner-ctl list --csv -o runners.csv

# Service lifecycle
runner-ctl status lorenzetti
sudo runner-ctl restart lorenzetti
sudo runner-ctl stop --all
sudo runner-ctl start --all

# Follow systemd journal logs
sudo runner-ctl logs lorenzetti -n 100 -f
```

### 3. Remove a Runner
```bash
sudo runner-ctl remove lorenzetti --token "$GH_REMOVE_TOKEN"
```

### 4. Reclaim CI Docker Disk Space
```bash
# Preview usage and commands
runner-ctl prune-docker --hours 168 --dry-run

# Clean unused containers, images & buildx cache older than 7 days
sudo runner-ctl prune-docker --hours 168
```

### 5. Use in GitHub Actions Workflows
```yaml
jobs:
  build:
    runs-on: [self-hosted, linux, x64, lps, cpu]
    steps:
      - uses: actions/checkout@v4
```

---

## Install GitHub Runner (By Hand)

If you prefer registering a single runner manually instead of using `runner-ctl`:

```bash
mkdir actions-runner && cd actions-runner
```

Download the runner from GitHub (replace `RUNNER_VERSION` with the version shown on the GitHub *New self-hosted runner* page, or query the latest release):

```bash
RUNNER_VERSION=$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -r '.tag_name' | sed 's/^v//')
curl -o "actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz" -L \
  "https://github.com/actions/runner/releases/download/v${RUNNER_VERSION}/actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz"
```

Extract the installer:

```bash
tar xzf "./actions-runner-linux-x64-${RUNNER_VERSION}.tar.gz"
```

Configure the runner and start it interactively (use the exact `--url` shown on GitHub — repository URL or organization URL):

```bash
./config.sh --url https://github.com/lorenzetti-hep/lorenzetti --token "$TOKEN_FROM_GITHUB_ACTION_PAGE"
./run.sh
```

### Setup as a service

Stop the self-hosted runner application (`Ctrl+C`) if it is currently running interactively, then install and start the `systemd` service:

```bash
sudo ./svc.sh install
sudo ./svc.sh start
sudo ./svc.sh status
```

### Using your self-hosted runner

Use this YAML in your workflow file for each job:

```yaml
runs-on: self-hosted
```

---

## Validation & Testing

```bash
# Validate steps 01-05 and runner-ctl inside a fresh debian:trixie-slim container
make test
```
