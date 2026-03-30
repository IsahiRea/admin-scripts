#!/usr/bin/env bash
#
# health-check.sh — System health monitor for Linux servers
#
# Checks CPU usage, memory usage, disk usage, service status, and uptime.
# Reads warning thresholds and service lists from a JSON config file.
# Flags any metric that exceeds its threshold as a warning.
#
# Usage:
#   bash health-check.sh [config-file]
#
# Arguments:
#   config-file  Path to JSON config (default: config/bash/health-checks.json)
#
# Examples:
#   bash bash/health-checks/health-check.sh
#   bash bash/health-checks/health-check.sh /etc/health-config.json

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

WARNINGS=0
ERRORS=0
CHECKS=0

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
        log ERROR "Copy the example: cp config/bash/health-checks.json.example config/bash/health-checks.json"
        exit 1
    fi

    if ! jq empty "$CONFIG_FILE" 2>/dev/null; then
        log ERROR "Invalid JSON in config file: $CONFIG_FILE"
        exit 1
    fi
}

check_cpu() {
    local threshold="$1"
    ((CHECKS++))

    # Average CPU usage over 1 second (avoids instantaneous spikes)
    local usage
    usage="$(awk '{u=$2+$4; t=$2+$4+$5; if (NR==1){u1=u; t1=t} else {printf "%.0f", (u-u1)*100/(t-t1)}}' \
        <(grep '^cpu ' /proc/stat) <(sleep 1 && grep '^cpu ' /proc/stat))"

    if [[ "$usage" -ge "$threshold" ]]; then
        log WARN "CPU usage: ${usage}% (threshold: ${threshold}%)"
        ((WARNINGS++))
    else
        log INFO "CPU usage: ${usage}% (threshold: ${threshold}%)"
    fi
}

check_memory() {
    local threshold="$1"
    ((CHECKS++))

    local total used percent
    total="$(awk '/MemTotal/ {print $2}' /proc/meminfo)"
    available="$(awk '/MemAvailable/ {print $2}' /proc/meminfo)"
    used=$((total - available))
    percent=$((used * 100 / total))

    local total_mb=$((total / 1024))
    local used_mb=$((used / 1024))

    if [[ "$percent" -ge "$threshold" ]]; then
        log WARN "Memory usage: ${percent}% (${used_mb}MB / ${total_mb}MB) (threshold: ${threshold}%)"
        ((WARNINGS++))
    else
        log INFO "Memory usage: ${percent}% (${used_mb}MB / ${total_mb}MB) (threshold: ${threshold}%)"
    fi
}

check_disk() {
    local threshold="$1"

    # Check each mounted filesystem (exclude tmpfs, devtmpfs, etc.)
    while IFS= read -r line; do
        ((CHECKS++))
        local mount percent_str
        mount="$(echo "$line" | awk '{print $6}')"
        percent_str="$(echo "$line" | awk '{print $5}')"
        local percent="${percent_str%\%}"

        if [[ "$percent" -ge "$threshold" ]]; then
            log WARN "Disk usage on $mount: ${percent}% (threshold: ${threshold}%)"
            ((WARNINGS++))
        else
            log INFO "Disk usage on $mount: ${percent}% (threshold: ${threshold}%)"
        fi
    done < <(df -h --output=source,fstype,size,used,pcent,target -x tmpfs -x devtmpfs -x squashfs 2>/dev/null | tail -n +2)
}

check_services() {
    local services_json="$1"

    local services
    services="$(echo "$services_json" | jq -r '.[]')"

    if [[ -z "$services" ]]; then
        log INFO "No services configured for monitoring"
        return
    fi

    while IFS= read -r service; do
        ((CHECKS++))
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            log INFO "Service $service: running"
        else
            log ERROR "Service $service: not running"
            ((ERRORS++))
        fi
    done <<< "$services"
}

check_uptime() {
    ((CHECKS++))
    local uptime_seconds
    uptime_seconds="$(awk '{print int($1)}' /proc/uptime)"

    local days=$((uptime_seconds / 86400))
    local hours=$(( (uptime_seconds % 86400) / 3600 ))
    local mins=$(( (uptime_seconds % 3600) / 60 ))

    local load
    load="$(awk '{print $1, $2, $3}' /proc/loadavg)"

    log INFO "Uptime: ${days}d ${hours}h ${mins}m | Load average: $load"
}

print_summary() {
    local status_color="$GREEN"
    local status_text="HEALTHY"
    if [[ $ERRORS -gt 0 ]]; then
        status_color="$RED"
        status_text="UNHEALTHY"
    elif [[ $WARNINGS -gt 0 ]]; then
        status_color="$YELLOW"
        status_text="DEGRADED"
    fi

    echo ""
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Health Check Summary${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "  Host:            $(hostname)"
    echo -e "  Status:          ${status_color}${status_text}${NC}"
    echo -e "  Checks run:      $CHECKS"
    echo -e "  ${YELLOW}Warnings:${NC}        $WARNINGS"
    echo -e "  ${RED}Errors:${NC}          $ERRORS"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
}

# --- Main ---

main() {
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo -e "${CYAN}  Health Check — Bash${NC}"
    echo -e "${CYAN}═══════════════════════════════════════${NC}"
    echo ""

    preflight_checks

    LOG_FILE="$(jq -r '.log_file // empty' "$CONFIG_FILE")"
    local cpu_threshold memory_threshold disk_threshold services_json

    cpu_threshold="$(jq -r '.cpu_warning_percent // 80' "$CONFIG_FILE")"
    memory_threshold="$(jq -r '.memory_warning_percent // 85' "$CONFIG_FILE")"
    disk_threshold="$(jq -r '.disk_warning_percent // 90' "$CONFIG_FILE")"
    services_json="$(jq -c '.services // []' "$CONFIG_FILE")"

    if [[ -n "$LOG_FILE" ]]; then
        mkdir -p "$(dirname "$LOG_FILE")" 2>/dev/null || true
        log INFO "Logging to $LOG_FILE"
    fi

    log INFO "Config: $CONFIG_FILE"
    log INFO "Host: $(hostname)"
    echo ""

    log INFO "--- CPU ---"
    check_cpu "$cpu_threshold"
    echo ""

    log INFO "--- Memory ---"
    check_memory "$memory_threshold"
    echo ""

    log INFO "--- Disk ---"
    check_disk "$disk_threshold"
    echo ""

    log INFO "--- Services ---"
    check_services "$services_json"
    echo ""

    log INFO "--- Uptime ---"
    check_uptime

    print_summary

    if [[ $ERRORS -gt 0 ]]; then
        exit 1
    fi
}

main "$@"
