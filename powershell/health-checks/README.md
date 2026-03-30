# Health Checks — PowerShell

System health monitoring for Windows machines — CPU, memory, disk, services, and uptime with configurable warning thresholds.

## Why this exists

Monitoring server health is one of the most routine sysadmin tasks, yet it's easy to miss a full disk or a crashed service until a user reports a problem. These scripts automate the checks — a single-machine monitor that flags anything over threshold, and a fleet checker that runs the same checks across every host via PowerShell Remoting (WinRM) and gives you a consolidated view.

## Scripts

| Script | Purpose |
|---|---|
| `Health-Check.ps1` | Single-machine health check. Reads thresholds from JSON config, checks CPU, memory, disk usage, service status, and uptime. Reports HEALTHY / DEGRADED / UNHEALTHY. |
| `Fleet-Health-Check.ps1` | Fleet health checker. Uses `Invoke-Command` (PS Remoting/WinRM) to copy the health check script and config to remote hosts, execute the checks, and print a per-host summary. |

## Usage

### Health-Check.ps1

```powershell
# Use default config (config\powershell\health-checks.json)
.\powershell\health-checks\Health-Check.ps1

# Use a custom config file
.\powershell\health-checks\Health-Check.ps1 -ConfigPath "C:\configs\health.json"
```

### Fleet-Health-Check.ps1

```powershell
# Check all hosts in the default config
.\powershell\health-checks\Fleet-Health-Check.ps1

# Check using a custom config
.\powershell\health-checks\Fleet-Health-Check.ps1 -ConfigPath "C:\configs\fleet-health.json"
```

## Sample output

### Health-Check.ps1

```
=======================================
  Health Check - PowerShell
=======================================

[2026-03-29 10:15:01] [INFO]  Config: config\powershell\health-checks.json
[2026-03-29 10:15:01] [INFO]  Host: WEB-01

[2026-03-29 10:15:01] [INFO]  --- CPU ---
[2026-03-29 10:15:01] [INFO]  CPU usage: 18% (threshold: 80%)

[2026-03-29 10:15:01] [INFO]  --- Memory ---
[2026-03-29 10:15:01] [WARN]  Memory usage: 88% (14131MB / 16060MB) (threshold: 85%)

[2026-03-29 10:15:01] [INFO]  --- Disk ---
[2026-03-29 10:15:01] [INFO]  Disk usage on C: 52% (124.8GB / 239.5GB) (threshold: 90%)
[2026-03-29 10:15:01] [INFO]  Disk usage on D: 31% (62.0GB / 200.0GB) (threshold: 90%)

[2026-03-29 10:15:01] [INFO]  --- Services ---
[2026-03-29 10:15:01] [INFO]  Service Spooler: running
[2026-03-29 10:15:01] [INFO]  Service W32Time: running
[2026-03-29 10:15:01] [ERROR] Service WinRM: Stopped

[2026-03-29 10:15:01] [INFO]  --- Uptime ---
[2026-03-29 10:15:01] [INFO]  Uptime: 12d 5h 32m | Last boot: 2026-03-17 04:43:29

=======================================
  Health Check Summary
=======================================
  Host:            WEB-01
  Status:          UNHEALTHY
  Checks run:      7
  Warnings:        1
  Errors:          1
=======================================
```

### Fleet-Health-Check.ps1

```
=======================================
  Fleet Health Check - PowerShell
=======================================

[2026-03-29 10:20:00] [INFO]  Config: config\powershell\health-checks.json
[2026-03-29 10:20:00] [INFO]  Targets: WEB-01, WEB-02, DB-01
[2026-03-29 10:20:01] [INFO]  Credential configured: DOMAIN\admin
[2026-03-29 10:20:05] [INFO]  Checking WEB-01...
[2026-03-29 10:20:12] [INFO]  Check on WEB-01 completed: HEALTHY
[2026-03-29 10:20:12] [INFO]  Checking WEB-02...
[2026-03-29 10:20:20] [INFO]  Check on WEB-02 completed: DEGRADED
[2026-03-29 10:20:20] [INFO]  Checking DB-01...
[2026-03-29 10:20:28] [ERROR] Check on DB-01 failed: Connecting to remote server DB-01 failed

=======================================
  Fleet Health Check Summary
=======================================
  HOST                 STATUS
  ------------------------------------
  WEB-01               HEALTHY
  WEB-02               DEGRADED
  DB-01                UNREACHABLE
                       Connecting to remote server DB-01 failed
=======================================
  Total: 3 | Healthy: 1 | Degraded: 1 | Unhealthy: 1
=======================================
```

## Configuration

All settings live in a single JSON file (default: `config\powershell\health-checks.json`).

| Field | Type | Used by | Description |
|---|---|---|---|
| `services` | `string[]` | `Health-Check.ps1` | Windows service names to check. |
| `cpuWarningPercent` | `number` | `Health-Check.ps1` | CPU usage threshold. Defaults to `80`. |
| `memoryWarningPercent` | `number` | `Health-Check.ps1` | Memory usage threshold. Defaults to `85`. |
| `diskWarningPercent` | `number` | `Health-Check.ps1` | Disk usage threshold (per drive). Defaults to `90`. |
| `logFile` | `string` | `Health-Check.ps1` | Path to a log file. Parent directories are created automatically. Omit to disable file logging. |
| `hosts` | `string[]` | `Fleet-Health-Check.ps1` | Hostnames or IPs of remote Windows machines. |
| `credential` | `string` | `Fleet-Health-Check.ps1` | Username for remote authentication (e.g. `"DOMAIN\admin"`). When set, prompts for the password at runtime via `Get-Credential`. Omit to use the current user's credentials. |

Example config:

```json
{
  "services": ["Spooler", "W32Time", "WinRM"],
  "cpuWarningPercent": 80,
  "memoryWarningPercent": 85,
  "diskWarningPercent": 90,
  "logFile": "C:\\Logs\\health-check.log",
  "hosts": ["WEB-01", "WEB-02", "DB-01"],
  "credential": "DOMAIN\\admin"
}
```

## How it works

1. **Threshold-based alerting** — Each resource check compares the current value against the configured warning threshold. Values at or above the threshold are flagged as warnings.
2. **Three-level status** — The summary reports HEALTHY (no warnings or errors), DEGRADED (warnings but no errors), or UNHEALTHY (at least one error such as a stopped service or missing service).
3. **WMI/CIM queries** — CPU, memory, and disk data come from `Win32_Processor`, `Win32_OperatingSystem`, and `Win32_LogicalDisk` CIM classes respectively. Only fixed drives (DriveType=3) are checked.
4. **Service checks** — Uses `Get-Service` to verify each configured service is running. Services that don't exist on the system are flagged as errors.
5. **Fleet deployment** — `Fleet-Health-Check.ps1` opens a `PSSession` to each remote host, copies the health check script and a minimal config to `C:\Temp\health-check`, executes it via `Invoke-Command`, determines the host's status from the output, then cleans up the remote files.

## Prerequisites

- PowerShell 5.1+ (Windows) or PowerShell 7+ (cross-platform)
- PS Remoting / WinRM enabled on remote hosts (fleet checks only): `Enable-PSRemoting -Force`
- Appropriate permissions to query CIM/WMI and service status

## Error handling

| Scenario | Behavior |
|---|---|
| Missing config file | Exits with an error and prints a hint to copy the example config. |
| Service not running | Logs an error with the service's actual status. The overall status becomes UNHEALTHY. |
| Service not found | Logs an error. The overall status becomes UNHEALTHY. |
| Metric over threshold | Logs a warning. The overall status becomes DEGRADED (unless errors are also present). |
| No services in config | Skips service checks without error. |
| No hosts in config | Logs a warning and exits cleanly (exit code 0). |
| Unreachable host | Logs the error with the exception message, marks the host as `UNREACHABLE`, and continues to the next host. Exits with code 1 if any host is unreachable. |
| Health check script missing | `Fleet-Health-Check.ps1` exits with an error if `Health-Check.ps1` is not found alongside it. |
| Credential prompt dismissed | PowerShell throws an error which is caught per-host, marking that host as `UNREACHABLE`. |
