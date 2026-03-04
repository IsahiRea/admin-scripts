# Software Install — Bash

Automated package installation and fleet deployment for Debian/Ubuntu and RHEL/CentOS systems.

## Why this exists

Setting up a new developer workstation takes 30+ minutes of manual package installs. Deploying packages across a fleet multiplies the problem. These scripts automate both scenarios — a single-machine installer that handles distro detection and idempotency, and a fleet deployer that pushes installs to any number of remote hosts over SSH.

## Scripts

| Script | Purpose |
|---|---|
| `install-packages.sh` | Single-machine installer. Detects distro (Debian/Ubuntu vs RHEL/CentOS), reads packages from JSON config, installs via `apt` or `yum`/`dnf`. |
| `deploy-software.sh` | Fleet deployer. Copies the installer and config to remote hosts via `scp`, executes via `ssh`, prints a per-host summary. |

## Usage

### install-packages.sh

```bash
# Use default config (config/bash/software-install.json)
bash bash/software-install/install-packages.sh

# Use a custom config file
bash bash/software-install/install-packages.sh /etc/my-packages.json
```

### deploy-software.sh

```bash
# Deploy to all hosts in the default config
bash bash/software-install/deploy-software.sh

# Deploy using a custom config
bash bash/software-install/deploy-software.sh /etc/deploy-config.json
```

## Sample output

### install-packages.sh

```
═══════════════════════════════════════
  Software Install — Bash
═══════════════════════════════════════

[2026-03-03 14:30:01] [INFO]  Config: config/bash/software-install.json
[2026-03-03 14:30:01] [INFO]  Detected distro: Ubuntu 22.04 LTS (using apt)
[2026-03-03 14:30:01] [INFO]  Updating package repositories...
[2026-03-03 14:30:05] [INFO]  Repositories updated
[2026-03-03 14:30:05] [INFO]  Installing curl...
[2026-03-03 14:30:05] [WARN]  curl is already installed — skipping
[2026-03-03 14:30:05] [INFO]  Installing git...
[2026-03-03 14:30:05] [WARN]  git is already installed — skipping
[2026-03-03 14:30:05] [INFO]  Installing htop...
[2026-03-03 14:30:08] [INFO]  htop installed successfully
[2026-03-03 14:30:08] [INFO]  Installing vim...
[2026-03-03 14:30:11] [INFO]  vim installed successfully
[2026-03-03 14:30:11] [INFO]  Installing tmux...
[2026-03-03 14:30:11] [WARN]  tmux is already installed — skipping

═══════════════════════════════════════
  Software Install Summary
═══════════════════════════════════════
  Total packages:  5
  Installed:       2
  Skipped:         3
  Failed:          0
═══════════════════════════════════════
```

### deploy-software.sh

```
═══════════════════════════════════════
  Fleet Software Deployment — Bash
═══════════════════════════════════════

[2026-03-03 14:35:00] [INFO]  Deploying to 192.168.1.10...
[2026-03-03 14:35:12] [INFO]  Deployment to 192.168.1.10 completed successfully
[2026-03-03 14:35:12] [INFO]  Deploying to 192.168.1.11...
[2026-03-03 14:35:24] [INFO]  Deployment to 192.168.1.11 completed successfully
[2026-03-03 14:35:24] [INFO]  Deploying to 192.168.1.12...
[2026-03-03 14:35:34] [ERROR] Cannot connect to 192.168.1.12

═══════════════════════════════════════
  Fleet Deployment Summary
═══════════════════════════════════════
  HOST                 STATUS
  ────────────────────────────────────
  192.168.1.10         SUCCESS
  192.168.1.11         SUCCESS
  192.168.1.12         UNREACHABLE
═══════════════════════════════════════
  Total: 3 | Succeeded: 2 | Failed: 1
═══════════════════════════════════════
```

## Configuration

All settings live in a single JSON file (default: `config/bash/software-install.json`).

| Field | Type | Used by | Description |
|---|---|---|---|
| `packages` | `string[]` | `install-packages.sh` | List of package names to install. |
| `update_first` | `boolean` | `install-packages.sh` | Run `apt-get update` or `yum makecache` before installing. Defaults to `false`. |
| `log_file` | `string` | `install-packages.sh` | Path to a log file. Parent directories are created automatically. Omit to disable file logging. |
| `hosts` | `string[]` | `deploy-software.sh` | IP addresses or hostnames of remote machines. |
| `ssh_user` | `string` | `deploy-software.sh` | SSH username for remote connections. Defaults to `root`. |
| `ssh_key` | `string` | `deploy-software.sh` | Path to SSH private key. Omit to use the default SSH key. |

Example config:

```json
{
  "packages": ["curl", "git", "htop", "vim", "tmux"],
  "update_first": true,
  "log_file": "/var/log/software-install.log",
  "hosts": ["192.168.1.10", "192.168.1.11"],
  "ssh_user": "admin",
  "ssh_key": "~/.ssh/id_rsa"
}
```

## How it works

1. **Distro detection** — Both scripts source `/etc/os-release` to identify the OS. Debian-family distros use `apt`, RHEL-family distros use `dnf` (with `yum` fallback).
2. **Idempotency** — Before installing each package, the script checks whether it is already present (`dpkg -s` on Debian, `rpm -q` on RHEL). Already-installed packages are skipped, so the script is safe to run repeatedly.
3. **Fleet deployment** — `deploy-software.sh` copies the installer script and config to each remote host via `scp` (into `/tmp/software-install`), executes it over `ssh`, then cleans up the remote files afterward.

## Prerequisites

- Bash 4+ (associative arrays are used in the deploy script)
- `jq` for JSON config parsing
- `sudo` access on the target machine (package installs require root)
- `ssh` and `scp` (fleet deployment only)

## Error handling

| Scenario | Behavior |
|---|---|
| Missing config file | Exits with an error and prints a hint to copy the example config. |
| Invalid JSON | Exits with an error identifying the config file. |
| Unsupported distro | Exits with an error listing supported distro families. |
| `jq` not installed | Exits with an error before any work begins. |
| Package install fails | Logs the failure, increments the failed counter, and continues with the remaining packages. Exits with code 1 after the summary if any package failed. |
| Unreachable host | Logs the error, marks the host as `UNREACHABLE` in the summary, and continues to the next host. Exits with code 1 if any host failed. |
| `scp` copy fails | Marks the host as `COPY FAILED` and moves on. |
| Remote install fails | Marks the host as `INSTALL FAILED` and moves on. |
