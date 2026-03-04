#!/usr/bin/env bash
#
# deploy-software.sh — Deploy package installs across multiple remote hosts
#
# Reads a hosts list from the JSON config, copies the install-packages.sh
# script and config to each host via scp, executes remotely via ssh,
# and prints a summary of results.
#
# Usage:
#   bash deploy-software.sh [config-file]
#
# Arguments:
#   config-file  Path to JSON config (default: config/bash/software-install.json)
#
# Examples:
#   bash bash/software-install/deploy-software.sh
#   bash bash/software-install/deploy-software.sh /etc/deploy-config.json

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
INSTALLER="$SCRIPT_DIR/install-packages.sh"
REMOTE_DIR="/tmp/software-install"

TOTAL_HOSTS=0
SUCCEEDED=0
FAILED_HOSTS=0

declare -A HOST_RESULTS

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
    esac
}

preflight_checks() {
    if ! command -v jq &>/dev/null; then
        log ERROR "jq is required but not installed."
        exit 1
    fi

    if [[ ! -f "$CONFIG_FILE" || ! -r "$CONFIG_FILE" ]]; then
        log ERROR "Config file not found or not readable: $CONFIG_FILE"
        exit 1
    fi

    if ! jq empty "$CONFIG_FILE" 2>/dev/null; then
        log ERROR "Invalid JSON in config file: $CONFIG_FILE"
        exit 1
    fi

    if [[ ! -f "$INSTALLER" ]]; then
        log ERROR "Installer script not found: $INSTALLER"
        exit 1
    fi

    if ! command -v ssh &>/dev/null || ! command -v scp &>/dev/null; then
        log ERROR "ssh and scp are required for fleet deployment."
        exit 1
    fi
}

deploy_to_host() {
    local host="$1"
    local ssh_user="$2"
    local ssh_key="$3"

    local ssh_opts="-o StrictHostKeyChecking=no -o ConnectTimeout=10"
    if [[ -n "$ssh_key" ]]; then
        ssh_opts="$ssh_opts -i $ssh_key"
    fi

    log INFO "Deploying to $host..."

    # Create remote directory
    if ! ssh $ssh_opts "${ssh_user}@${host}" "mkdir -p $REMOTE_DIR" 2>/dev/null; then
        log ERROR "Cannot connect to $host"
        HOST_RESULTS[$host]="UNREACHABLE"
        ((FAILED_HOSTS++))
        return 1
    fi

    # Copy files
    if ! scp $ssh_opts "$INSTALLER" "$CONFIG_FILE" "${ssh_user}@${host}:${REMOTE_DIR}/" 2>/dev/null; then
        log ERROR "Failed to copy files to $host"
        HOST_RESULTS[$host]="COPY FAILED"
        ((FAILED_HOSTS++))
        return 1
    fi

    # Execute installer
    local config_basename
    config_basename="$(basename "$CONFIG_FILE")"
    if ssh $ssh_opts "${ssh_user}@${host}" "bash ${REMOTE_DIR}/install-packages.sh ${REMOTE_DIR}/${config_basename}" 2>/dev/null; then
        log INFO "Deployment to $host completed successfully"
        HOST_RESULTS[$host]="SUCCESS"
        ((SUCCEEDED++))
    else
        log ERROR "Deployment to $host failed"
        HOST_RESULTS[$host]="INSTALL FAILED"
        ((FAILED_HOSTS++))
    fi

    # Clean up remote files
    ssh $ssh_opts "${ssh_user}@${host}" "rm -rf $REMOTE_DIR" 2>/dev/null || true
}

print_summary() {
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Fleet Deployment Summary${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    printf "  %-20s %s\n" "HOST" "STATUS"
    echo -e "  ────────────────────────────────────"
    for host in "${!HOST_RESULTS[@]}"; do
        local status="${HOST_RESULTS[$host]}"
        local color="$GREEN"
        if [[ "$status" != "SUCCESS" ]]; then
            color="$RED"
        fi
        printf "  %-20s ${color}%s${NC}\n" "$host" "$status"
    done
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "  Total: $TOTAL_HOSTS | ${GREEN}Succeeded: $SUCCEEDED${NC} | ${RED}Failed: $FAILED_HOSTS${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
}

# --- Main ---

main() {
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Fleet Software Deployment — Bash${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo ""

    preflight_checks

    local ssh_user ssh_key
    ssh_user="$(jq -r '.ssh_user // "root"' "$CONFIG_FILE")"
    ssh_key="$(jq -r '.ssh_key // empty' "$CONFIG_FILE")"

    local hosts
    hosts="$(jq -r '.hosts[]? // empty' "$CONFIG_FILE")"

    if [[ -z "$hosts" ]]; then
        log WARN "No hosts listed in config. Nothing to deploy."
        exit 0
    fi

    while IFS= read -r host; do
        ((TOTAL_HOSTS++))
        deploy_to_host "$host" "$ssh_user" "$ssh_key"
    done <<< "$hosts"

    print_summary

    if [[ $FAILED_HOSTS -gt 0 ]]; then
        exit 1
    fi
}

main "$@"
