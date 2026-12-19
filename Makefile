# ==============================================================================
# LPS / UFRJ - Makefile for GitHub Actions Runner Server (Debian 13 Trixie)
# ==============================================================================
.DEFAULT_GOAL := help

SHELL := /bin/bash
CONFIG_ENV := config.env
SCRIPTS_DIR := scripts
TESTS_DIR := tests

# ANSI Color Codes
C_RESET  := \033[0m
C_RED    := \033[31m
C_BLUE   := \033[34m
C_PURPLE := \033[35m
C_CYAN   := \033[36m

.PHONY: help check-root install config tools status test

help: ## Display this help menu
	@echo "=============================================================================="
	@echo "🤖 LPS GitHub Actions Runner Server (Debian 13 Trixie — CPU / Docker)"
	@echo "=============================================================================="
	@echo "🚀 Setup:"
	@printf "  $(C_CYAN)%-12s$(C_RESET) %s\n" "install" "Full interactive setup (config + steps 01-05)"
	@printf "  $(C_CYAN)%-12s$(C_RESET) %s\n" "config" "Interactively edit/save $(CONFIG_ENV)"
	@printf "  $(C_CYAN)%-12s$(C_RESET) %s\n" "tools" "Install/update /usr/local/sbin/runner-ctl & /etc/lps-runner/.env"
	@echo ""
	@echo "⚙️  Operations:"
	@printf "  $(C_BLUE)%-12s$(C_RESET) %s\n" "status" "Show Docker status and installed GitHub Actions runners"
	@echo ""
	@echo "🧪 Validation:"
	@printf "  $(C_PURPLE)%-12s$(C_RESET) %s\n" "test" "Validate Debian 13 install scripts & runner-ctl in Docker"
	@echo "=============================================================================="

check-root:
	@if [ "$$(id -u)" -ne 0 ]; then \
		echo -e "$(C_RED)❌ Error: This target must be executed as root (or via sudo).$(C_RESET)"; \
		exit 1; \
	fi

config: ## Interactively configure config.env
	@bash $(SCRIPTS_DIR)/00_configure_env.sh

install: check-root ## Full interactive installation (config + steps 01-05)
	@echo "🚀 Starting End-to-End GitHub Actions Runner Server Setup (Debian 13 Trixie)..."
	@bash $(SCRIPTS_DIR)/00_configure_env.sh
	@echo ""
	@read -r -p "[?] Proceed with full installation (steps 01-05)? [Y/n]: " go; \
	if [[ "$${go:-Y}" =~ ^[nN]([oO])?$$ ]]; then \
		echo "Aborted by user. Your configuration remains saved in $(CONFIG_ENV)."; \
		exit 0; \
	fi
	@AUTO_REBOOT=false bash $(SCRIPTS_DIR)/01_setup_network.sh
	@AUTO_REBOOT=false bash $(SCRIPTS_DIR)/02_install_base.sh
	@AUTO_REBOOT=false bash $(SCRIPTS_DIR)/03_install_docker.sh
	@AUTO_REBOOT=false bash $(SCRIPTS_DIR)/04_install_runner.sh
	@bash $(SCRIPTS_DIR)/05_setup_tools.sh
	@echo "=============================================================================="
	@echo "🎉 GitHub Actions Runner Server Installation Complete!"
	@echo "   • Register a runner : sudo runner-ctl add <name> --url <repo_or_org> --token <token>"
	@echo "   • List runners      : runner-ctl list"
	@echo "   • Check logs        : sudo runner-ctl logs <name> -f"
	@echo "=============================================================================="

tools: check-root ## Deploy/update /usr/local/sbin/runner-ctl & /etc/lps-runner/.env
	@bash $(SCRIPTS_DIR)/05_setup_tools.sh

status: ## Show Docker and GitHub Actions runner status
	@if command -v docker >/dev/null 2>&1; then \
		echo "🐳 Docker: $$(docker --version)"; \
	else \
		echo "🐳 Docker: not installed"; \
	fi
	@if [ -x /usr/local/sbin/runner-ctl ]; then \
		/usr/local/sbin/runner-ctl list; \
	else \
		python3 files/tools/runner-ctl list; \
	fi

test: ## Validate Debian 13 installation scripts and CLI in Docker
	@bash $(TESTS_DIR)/test_in_docker.sh all
