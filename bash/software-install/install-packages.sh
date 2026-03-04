#!/usr/bin/env bash
#
# install-packages.sh — Automated package installer for Debian/Ubuntu and RHEL/CentOS
#
# Reads a list of packages from a JSON config file and installs them using
# the appropriate package manager (apt or yum/dnf). Detects the distro
# automatically, checks for already-installed packages, and logs results.
#
# Usage:
#   bash install-packages.sh [config-file]
#
# Arguments:
#   config-file  Path to JSON config (default: config/bash/software-install.json)
#
# Examples:
#   bash bash/software-install/install-packages.sh
#   bash bash/software-install/install-packages.sh /etc/my-packages.json

set -euo pipefail

# --- Colors ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

# --- Globals ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
DEFAULT_CONFIG="$REPO_ROOT/config/bash/software-install.json"
CONFIG_FILE="${1:-$DEFAULT_CONFIG}"

INSTALLED=0
SKIPPED=0
FAILED=0

# --- Functions ---

log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp
    timestamp="$(date '+%Y-%m-%d %H:%M:%S')"

    case "$level" in
        INFO)    echo -e "${CYAN}[$timestamp]${NC} ${GREEN}[INFO]${NC}  $message" ;;
        WARN)    echo -e "${CYAN}[$timestamp]${NC} ${YELLOW}[WARN]${NC}  $message" ;;
        ERROR)   echo -e "${CYAN}[$timestamp]${NC} ${RED}[ERROR]${NC} $message" ;;
        *)       echo -e "${CYAN}[$timestamp]${NC} $message" ;;
    esac

    if [[ -n "${LOG_FILE:-}" ]]; then
        echo "[$timestamp] [$level] $message" >> "$LOG_FILE"
    fi
}

preflight_checks() {
    if ! command -v jq &>/dev/null; then
        log ERROR "jq is required but not installed. Install it with your package manager."
        exit 1
    fi

    if [[ ! -f "$CONFIG_FILE" || ! -r "$CONFIG_FILE" ]]; then
        log ERROR "Config file not found or not readable: $CONFIG_FILE"
        log ERROR "Copy the example: cp config/bash/software-install.json.example config/bash/software-install.json"
        exit 1
    fi

    if ! jq empty "$CONFIG_FILE" 2>/dev/null; then
        log ERROR "Invalid JSON in config file: $CONFIG_FILE"
        exit 1
    fi
}

detect_distro() {
    if [[ ! -f /etc/os-release ]]; then
        log ERROR "Cannot detect distro: /etc/os-release not found."
        exit 1
    fi

    source /etc/os-release

    case "$ID" in
        ubuntu|debian|linuxmint|pop)
            PKG_MANAGER="apt"
            ;;
        rhel|centos|fedora|rocky|alma)
            if command -v dnf &>/dev/null; then
                PKG_MANAGER="dnf"
            else
                PKG_MANAGER="yum"
            fi
            ;;
        *)
            log ERROR "Unsupported distro: $ID. Supported: Debian/Ubuntu, RHEL/CentOS/Fedora."
            exit 1
            ;;
    esac

    log INFO "Detected distro: $PRETTY_NAME (using $PKG_MANAGER)"
}

is_installed() {
    local package="$1"
    case "$PKG_MANAGER" in
        apt)
            dpkg -s "$package" &>/dev/null && return 0 || return 1
            ;;
        yum|dnf)
            rpm -q "$package" &>/dev/null && return 0 || return 1
            ;;
    esac
    return 1
}

install_package() {
    local package="$1"

    if is_installed "$package"; then
        log WARN "$package is already installed — skipping"
        ((SKIPPED++))
        return 0
    fi

    log INFO "Installing $package..."
    case "$PKG_MANAGER" in
        apt)
            if sudo apt-get install -y "$package" &>/dev/null; then
                log INFO "$package installed successfully"
                ((INSTALLED++))
            else
                log ERROR "Failed to install $package"
                ((FAILED++))
            fi
            ;;
        yum|dnf)
            if sudo "$PKG_MANAGER" install -y "$package" &>/dev/null; then
                log INFO "$package installed successfully"
                ((INSTALLED++))
            else
                log ERROR "Failed to install $package"
                ((FAILED++))
            fi
            ;;
    esac
}

update_repos() {
    log INFO "Updating package repositories..."
    case "$PKG_MANAGER" in
        apt)
            sudo apt-get update -y &>/dev/null
            ;;
        yum|dnf)
            sudo "$PKG_MANAGER" makecache -y &>/dev/null
            ;;
    esac
    log INFO "Repositories updated"
}

print_summary() {
    local total=$((INSTALLED + SKIPPED + FAILED))
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Software Install Summary${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "  Total packages:  $total"
    echo -e "  ${GREEN}Installed:${NC}         $INSTALLED"
    echo -e "  ${YELLOW}Skipped:${NC}           $SKIPPED"
    echo -e "  ${RED}Failed:${NC}            $FAILED"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
}

# --- Main ---

main() {
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Software Install — Bash${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo ""

    preflight_checks

    LOG_FILE="$(jq -r '.log_file // empty' "$CONFIG_FILE")"
    local update_first
    update_first="$(jq -r '.update_first // false' "$CONFIG_FILE")"

    if [[ -n "$LOG_FILE" ]]; then
        mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
        log INFO "Logging to $LOG_FILE"
    fi

    log INFO "Config: $CONFIG_FILE"

    detect_distro

    if [[ "$update_first" == "true" ]]; then
        update_repos
    fi

    local packages
    packages="$(jq -r '.packages[]' "$CONFIG_FILE")"

    if [[ -z "$packages" ]]; then
        log WARN "No packages listed in config"
        exit 0
    fi

    while IFS= read -r package; do
        install_package "$package"
    done <<< "$packages"

    print_summary

    if [[ $FAILED -gt 0 ]]; then
        exit 1
    fi
}

main "$@"
