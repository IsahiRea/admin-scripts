#!/usr/bin/env bash
#
# fleet-health-check.sh — Run health checks across multiple remote Linux hosts
#
# Reads a hosts list from the JSON config, copies health-check.sh and the
# config to each host via scp, executes remotely via ssh, and prints a
# consolidated summary of results.
#
# Usage:
#   bash fleet-health-check.sh [config-file]
#
# Arguments:
#   config-file  Path to JSON config (default: config/bash/health-checks.json)
#
# Examples:
#   bash bash/health-checks/fleet-health-check.sh
#   bash bash/health-checks/fleet-health-check.sh /etc/fleet-health.json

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
DEFAULT_CONFIG="$REPO_ROOT/config/bash/health-checks.json"
CONFIG_FILE="${1:-$DEFAULT_CONFIG}"
HEALTH_SCRIPT="$SCRIPT_DIR/health-check.sh"
REMOTE_DIR="/tmp/health-check"

TOTAL_HOSTS=0
HEALTHY=0
DEGRADED=0
UNHEALTHY=0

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

    if [[ ! -f "$HEALTH_SCRIPT" ]]; then
        log ERROR "Health check script not found: $HEALTH_SCRIPT"
        exit 1
    fi

    if ! command -v ssh &>/dev/null || ! command -v scp &>/dev/null; then
        log ERROR "ssh and scp are required for fleet health checks."
        exit 1
    fi
}

check_host() {
    local host="$1"
    local ssh_user="$2"
    local ssh_key="$3"

    local ssh_opts="-o StrictHostKeyChecking=no -o ConnectTimeout=10"
    if [[ -n "$ssh_key" ]]; then
        ssh_opts="$ssh_opts -i $ssh_key"
    fi

    log INFO "Checking $host..."

    # Test connectivity and create remote directory
    if ! ssh $ssh_opts "${ssh_user}@${host}" "mkdir -p $REMOTE_DIR" 2>/dev/null; then
        log ERROR "Cannot connect to $host"
        HOST_RESULTS[$host]="UNREACHABLE"
        ((UNHEALTHY++))
        return 1
    fi

    # Copy health check script and config
    if ! scp $ssh_opts "$HEALTH_SCRIPT" "$CONFIG_FILE" "${ssh_user}@${host}:${REMOTE_DIR}/" 2>/dev/null; then
        log ERROR "Failed to copy files to $host"
        HOST_RESULTS[$host]="COPY FAILED"
        ((UNHEALTHY++))
        return 1
    fi

    # Execute health check
    local config_basename
    config_basename="$(basename "$CONFIG_FILE")"
    local exit_code=0
    local output
    output="$(ssh $ssh_opts "${ssh_user}@${host}" \
        "bash ${REMOTE_DIR}/health-check.sh ${REMOTE_DIR}/${config_basename}" 2>&1)" || exit_code=$?

    echo "$output" | grep -E '\[(INFO|WARN|ERROR)\]' | while IFS= read -r line; do
        echo -e "  ${CYAN}[$host]${NC} $line"
    done

    if [[ $exit_code -eq 0 ]]; then
        if echo "$output" | grep -q '\[WARN\]'; then
            HOST_RESULTS[$host]="DEGRADED"
            ((DEGRADED++))
        else
            HOST_RESULTS[$host]="HEALTHY"
            ((HEALTHY++))
        fi
    else
        HOST_RESULTS[$host]="UNHEALTHY"
        ((UNHEALTHY++))
    fi

    # Clean up remote files
    ssh $ssh_opts "${ssh_user}@${host}" "rm -rf $REMOTE_DIR" 2>/dev/null || true
}

print_summary() {
    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Fleet Health Check Summary${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    printf "  %-20s %s\n" "HOST" "STATUS"
    echo -e "  ────────────────────────────────────"
    for host in "${!HOST_RESULTS[@]}"; do
        local status="${HOST_RESULTS[$host]}"
        local color="$GREEN"
        case "$status" in
            DEGRADED)    color="$YELLOW" ;;
            UNHEALTHY|UNREACHABLE|"COPY FAILED") color="$RED" ;;
        esac
        printf "  %-20s ${color}%s${NC}\n" "$host" "$status"
    done
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "  Total: $TOTAL_HOSTS | ${GREEN}Healthy: $HEALTHY${NC} | ${YELLOW}Degraded: $DEGRADED${NC} | ${RED}Unhealthy: $UNHEALTHY${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
}

# --- Main ---

main() {
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Fleet Health Check — Bash${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo ""

    preflight_checks

    local ssh_user ssh_key
    ssh_user="$(jq -r '.ssh_user // "root"' "$CONFIG_FILE")"
    ssh_key="$(jq -r '.ssh_key // empty' "$CONFIG_FILE")"

    local hosts
    hosts="$(jq -r '.hosts[]? // empty' "$CONFIG_FILE")"

    if [[ -z "$hosts" ]]; then
        log WARN "No hosts listed in config. Nothing to check."
        exit 0
    fi

    while IFS= read -r host; do
        ((TOTAL_HOSTS++))
        check_host "$host" "$ssh_user" "$ssh_key"
        echo ""
    done <<< "$hosts"

    print_summary

    if [[ $UNHEALTHY -gt 0 ]]; then
        exit 1
    fi
}

main "$@"
