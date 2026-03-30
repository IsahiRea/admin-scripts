# Health Checks — Bash

System health monitoring for Linux servers — CPU, memory, disk, services, and uptime with configurable warning thresholds.

## Why this exists

Monitoring server health is one of the most routine sysadmin tasks, yet it's easy to miss a full disk or a crashed service until a user reports a problem. These scripts automate the checks — a single-machine monitor that flags anything over threshold, and a fleet checker that runs the same checks across every host via SSH and gives you a consolidated view.

## Scripts

| Script | Purpose |
|---|---|
| `health-check.sh` | Single-machine health check. Reads thresholds from JSON config, checks CPU, memory, disk usage, service status, and uptime. Reports HEALTHY / DEGRADED / UNHEALTHY. |
| `fleet-health-check.sh` | Fleet health checker. Copies the health check script and config to remote hosts via `scp`, executes via `ssh`, prints a per-host summary. |

## Usage

### health-check.sh

```bash
# Use default config (config/bash/health-checks.json)
bash bash/health-checks/health-check.sh

# Use a custom config file
bash bash/health-checks/health-check.sh /etc/health-config.json
```

### fleet-health-check.sh

```bash
# Check all hosts in the default config
bash bash/health-checks/fleet-health-check.sh

# Check using a custom config
bash bash/health-checks/fleet-health-check.sh /etc/fleet-health.json
```

## Sample output

### health-check.sh

```
═══════════════════════════════════════
  Health Check — Bash
═══════════════════════════════════════

[2026-03-29 10:15:01] [INFO]  Config: config/bash/health-checks.json
[2026-03-29 10:15:01] [INFO]  Host: web-01

[2026-03-29 10:15:01] [INFO]  --- CPU ---
[2026-03-29 10:15:02] [INFO]  CPU usage: 23% (threshold: 80%)

[2026-03-29 10:15:02] [INFO]  --- Memory ---
[2026-03-29 10:15:02] [WARN]  Memory usage: 87% (6892MB / 7928MB) (threshold: 85%)

[2026-03-29 10:15:02] [INFO]  --- Disk ---
[2026-03-29 10:15:02] [INFO]  Disk usage on /: 45% (threshold: 90%)
[2026-03-29 10:15:02] [WARN]  Disk usage on /var/log: 92% (threshold: 90%)

[2026-03-29 10:15:02] [INFO]  --- Services ---
[2026-03-29 10:15:02] [INFO]  Service sshd: running
[2026-03-29 10:15:02] [INFO]  Service nginx: running
[2026-03-29 10:15:02] [ERROR] Service docker: not running

[2026-03-29 10:15:02] [INFO]  --- Uptime ---
[2026-03-29 10:15:02] [INFO]  Uptime: 42d 7h 15m | Load average: 0.45 0.38 0.31

═══════════════════════════════════════
  Health Check Summary
═══════════════════════════════════════
  Host:            web-01
  Status:          UNHEALTHY
  Checks run:      8
  Warnings:        2
  Errors:          1
═══════════════════════════════════════
```

### fleet-health-check.sh

```
═══════════════════════════════════════
  Fleet Health Check — Bash
═══════════════════════════════════════

[2026-03-29 10:20:00] [INFO]  Checking web-01...
[2026-03-29 10:20:08] [INFO]  Checking web-02...
[2026-03-29 10:20:16] [INFO]  Checking db-01...
[2026-03-29 10:20:24] [ERROR] Cannot connect to db-01

═══════════════════════════════════════
  Fleet Health Check Summary
═══════════════════════════════════════
  HOST                 STATUS
  ────────────────────────────────────
  web-01               HEALTHY
  web-02               DEGRADED
  db-01                UNREACHABLE
═══════════════════════════════════════
  Total: 3 | Healthy: 1 | Degraded: 1 | Unhealthy: 1
═══════════════════════════════════════
```

## Configuration

All settings live in a single JSON file (default: `config/bash/health-checks.json`).

| Field | Type | Used by | Description |
|---|---|---|---|
| `services` | `string[]` | `health-check.sh` | Systemd service names to check. |
| `cpu_warning_percent` | `number` | `health-check.sh` | CPU usage threshold. Defaults to `80`. |
| `memory_warning_percent` | `number` | `health-check.sh` | Memory usage threshold. Defaults to `85`. |
| `disk_warning_percent` | `number` | `health-check.sh` | Disk usage threshold (per mount). Defaults to `90`. |
| `log_file` | `string` | `health-check.sh` | Path to a log file. Parent directories are created automatically. Omit to disable file logging. |
| `hosts` | `string[]` | `fleet-health-check.sh` | Hostnames or IPs of remote machines. |
| `ssh_user` | `string` | `fleet-health-check.sh` | SSH username for remote connections. Defaults to `root`. |
| `ssh_key` | `string` | `fleet-health-check.sh` | Path to SSH private key. Omit to use the default SSH key. |

Example config:

```json
{
  "services": ["sshd", "nginx", "docker"],
  "cpu_warning_percent": 80,
  "memory_warning_percent": 85,
  "disk_warning_percent": 90,
  "log_file": "/var/log/health-check.log",
  "hosts": ["web-01", "web-02", "db-01"],
  "ssh_user": "admin",
  "ssh_key": "~/.ssh/id_rsa"
}
```

## How it works

1. **Threshold-based alerting** — Each resource check compares the current value against the configured warning threshold. Values at or above the threshold are flagged as warnings.
2. **Three-level status** — The summary reports HEALTHY (no warnings or errors), DEGRADED (warnings but no errors), or UNHEALTHY (at least one error such as a stopped service).
3. **CPU sampling** — CPU usage is measured by reading `/proc/stat` twice with a 1-second interval, calculating the delta to avoid misleading instantaneous spikes.
4. **Disk check** — Every mounted real filesystem is checked (tmpfs, devtmpfs, squashfs are excluded). Each mount point is compared independently against the disk threshold.
5. **Fleet deployment** — `fleet-health-check.sh` copies the health check script and config to each remote host via `scp` (into `/tmp/health-check`), executes it over `ssh`, parses the output to determine the host's status, then cleans up the remote files.

## Prerequisites

- Bash 4+ (associative arrays are used in the fleet script)
- `jq` for JSON config parsing
- `systemctl` (systemd) for service checks
- `ssh` and `scp` (fleet checks only)

## Error handling

| Scenario | Behavior |
|---|---|
| Missing config file | Exits with an error and prints a hint to copy the example config. |
| Invalid JSON | Exits with an error identifying the config file. |
| `jq` not installed | Exits with an error before any work begins. |
| Service not running | Logs an error, increments the error counter. The overall status becomes UNHEALTHY. |
| Metric over threshold | Logs a warning. The overall status becomes DEGRADED (unless errors are also present). |
| No services in config | Skips service checks without error. |
| Unreachable host | Logs the error, marks the host as `UNREACHABLE`, and continues to the next host. Exits with code 1 if any host is unreachable. |
| `scp` copy fails | Marks the host as `COPY FAILED` and moves on. |
| Health check script missing | `fleet-health-check.sh` exits with an error if `health-check.sh` is not found alongside it. |
