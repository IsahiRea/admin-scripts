# Admin Scripts

A collection of PowerShell and Bash scripts for common IT administration tasks. Automate user provisioning, disk monitoring, log parsing, software installation, and system health checks.

## Script Categories

| Category | Description | Bash | PowerShell |
|----------|-------------|------|------------|
| User Provisioning | Create, modify, and deactivate user accounts | [bash/user-provisioning](bash/user-provisioning) | [powershell/user-provisioning](powershell/user-provisioning) |
| Disk Monitoring | Monitor disk usage and alert on thresholds | [bash/disk-monitoring](bash/disk-monitoring) | [powershell/disk-monitoring](powershell/disk-monitoring) |
| Log Parsing | Parse and analyze system/application logs | [bash/log-parsing](bash/log-parsing) | [powershell/log-parsing](powershell/log-parsing) |
| Software Install | Automate package and application installation | [bash/software-install](bash/software-install) | [powershell/software-install](powershell/software-install) |
| Health Checks | System resource and service health monitoring | [bash/health-checks](bash/health-checks) | [powershell/health-checks](powershell/health-checks) |

## Quick Start

1. Clone the repository:
   ```bash
   git clone https://github.com/IsahiRea/admin-scripts.git
   cd admin-scripts
   ```

2. Copy and customize config files:
   ```bash
   # For Bash scripts
   cp config/bash/health-checks.json.example config/bash/health-checks.json

   # For PowerShell scripts
   Copy-Item config/powershell/health-checks.json.example config/powershell/health-checks.json
   ```

3. Run a script:
   ```bash
   # Bash
   bash bash/health-checks/health-check.sh

   # PowerShell
   .\powershell\health-checks\Health-Check.ps1
   ```

## Configuration

Each script category has an example config file in `config/bash/` or `config/powershell/`. Copy the `.json.example` file, remove the `.example` suffix, and edit with your environment's values.

Actual config files are gitignored to prevent committing sensitive data.

## Prerequisites

**Bash scripts:**
- Bash 4+
- jq (JSON parsing)

**PowerShell scripts:**
- PowerShell 5.1+ (Windows) or PowerShell 7+ (cross-platform)

## License

This project is licensed under the [MIT License](LICENSE).
