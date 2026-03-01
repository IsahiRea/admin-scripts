# Admin Scripts Project Setup — Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Scaffold the admin-scripts repository with directory structure, README, config examples, .gitignore, and LICENSE so it's ready for script development.

**Architecture:** Language-first directory layout with bash/ and powershell/ at top level, each containing five task category folders. Config files use JSON with .example suffix for samples. All setup happens on a feature branch per CLAUDE.md rules.

**Tech Stack:** Git, Bash, PowerShell, JSON (config format)

---

### Task 1: Create Feature Branch

**Step 1: Create and switch to setup branch**

Run: `git checkout -b setup/project-scaffolding`
Expected: Switched to a new branch 'setup/project-scaffolding'

---

### Task 2: Create Directory Structure

**Files:**
- Create: `bash/user-provisioning/.gitkeep`
- Create: `bash/disk-monitoring/.gitkeep`
- Create: `bash/log-parsing/.gitkeep`
- Create: `bash/software-install/.gitkeep`
- Create: `bash/health-checks/.gitkeep`
- Create: `powershell/user-provisioning/.gitkeep`
- Create: `powershell/disk-monitoring/.gitkeep`
- Create: `powershell/log-parsing/.gitkeep`
- Create: `powershell/software-install/.gitkeep`
- Create: `powershell/health-checks/.gitkeep`
- Create: `config/bash/.gitkeep`
- Create: `config/powershell/.gitkeep`

**Step 1: Create all directories with .gitkeep files**

```bash
categories=("user-provisioning" "disk-monitoring" "log-parsing" "software-install" "health-checks")

for cat in "${categories[@]}"; do
  mkdir -p "bash/$cat" "powershell/$cat"
  touch "bash/$cat/.gitkeep" "powershell/$cat/.gitkeep"
done

mkdir -p config/bash config/powershell
touch config/bash/.gitkeep config/powershell/.gitkeep
```

**Step 2: Verify structure**

Run: `find . -name .gitkeep | sort`
Expected: 12 .gitkeep files across bash/, powershell/, and config/ directories

**Step 3: Commit**

```bash
git add bash/ powershell/ config/
git commit -m "chore: scaffold directory structure for bash, powershell, and config"
```

---

### Task 3: Create .gitignore

**Files:**
- Create: `.gitignore`

**Step 1: Write .gitignore**

```gitignore
# OS files
.DS_Store
Thumbs.db
Desktop.ini

# Editor/IDE
.vscode/
.idea/
*.swp
*.swo
*~

# Logs
*.log

# Sensitive config (actual configs, not .example files)
config/bash/*.json
config/powershell/*.json
!config/**/*.json.example

# Temporary files
*.tmp
*.bak
```

**Step 2: Commit**

```bash
git add .gitignore
git commit -m "chore: add .gitignore for OS, editor, logs, and sensitive configs"
```

---

### Task 4: Create LICENSE

**Files:**
- Create: `LICENSE`

**Step 1: Write MIT License**

Use the current year (2026) and the user's GitHub username (IsahiRea) for the copyright line.

```
MIT License

Copyright (c) 2026 IsahiRea

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

**Step 2: Commit**

```bash
git add LICENSE
git commit -m "chore: add MIT license"
```

---

### Task 5: Create Config Examples

**Files:**
- Create: `config/bash/disk-monitoring.json.example`
- Create: `config/bash/health-checks.json.example`
- Create: `config/bash/log-parsing.json.example`
- Create: `config/bash/software-install.json.example`
- Create: `config/bash/user-provisioning.json.example`
- Create: `config/powershell/disk-monitoring.json.example`
- Create: `config/powershell/health-checks.json.example`
- Create: `config/powershell/log-parsing.json.example`
- Create: `config/powershell/software-install.json.example`
- Create: `config/powershell/user-provisioning.json.example`

**Step 1: Create Bash config examples**

`config/bash/disk-monitoring.json.example`:
```json
{
  "warning_threshold_percent": 80,
  "critical_threshold_percent": 90,
  "monitored_paths": ["/", "/home", "/var"],
  "log_file": "/var/log/disk-monitor.log"
}
```

`config/bash/health-checks.json.example`:
```json
{
  "services": ["sshd", "nginx", "docker"],
  "cpu_warning_percent": 80,
  "memory_warning_percent": 85,
  "log_file": "/var/log/health-check.log"
}
```

`config/bash/log-parsing.json.example`:
```json
{
  "log_paths": ["/var/log/syslog", "/var/log/auth.log"],
  "patterns": ["error", "failed", "denied"],
  "output_format": "summary",
  "output_file": "/tmp/log-report.txt"
}
```

`config/bash/software-install.json.example`:
```json
{
  "packages": ["curl", "git", "htop", "vim", "tmux"],
  "update_first": true,
  "log_file": "/var/log/software-install.log"
}
```

`config/bash/user-provisioning.json.example`:
```json
{
  "default_shell": "/bin/bash",
  "default_groups": ["users", "sudo"],
  "home_base": "/home",
  "create_home": true,
  "password_expiry_days": 90
}
```

**Step 2: Create PowerShell config examples**

`config/powershell/disk-monitoring.json.example`:
```json
{
  "warningThresholdPercent": 80,
  "criticalThresholdPercent": 90,
  "monitoredDrives": ["C:", "D:"],
  "logFile": "C:\\Logs\\disk-monitor.log"
}
```

`config/powershell/health-checks.json.example`:
```json
{
  "services": ["Spooler", "W32Time", "WinRM"],
  "cpuWarningPercent": 80,
  "memoryWarningPercent": 85,
  "logFile": "C:\\Logs\\health-check.log"
}
```

`config/powershell/log-parsing.json.example`:
```json
{
  "logNames": ["Application", "System", "Security"],
  "eventLevels": ["Error", "Warning"],
  "hoursBack": 24,
  "outputFile": "C:\\Logs\\log-report.txt"
}
```

`config/powershell/software-install.json.example`:
```json
{
  "packages": ["git", "vscode", "7zip", "notepadplusplus", "firefox"],
  "packageManager": "winget",
  "logFile": "C:\\Logs\\software-install.log"
}
```

`config/powershell/user-provisioning.json.example`:
```json
{
  "defaultOU": "OU=Users,DC=example,DC=com",
  "defaultGroups": ["Domain Users", "VPN Users"],
  "passwordLength": 16,
  "requirePasswordChange": true,
  "emailDomain": "example.com"
}
```

**Step 3: Commit**

```bash
git add config/
git commit -m "chore: add example config files for all script categories"
```

---

### Task 6: Create Category README Files

**Files:**
- Create: `bash/user-provisioning/README.md`
- Create: `bash/disk-monitoring/README.md`
- Create: `bash/log-parsing/README.md`
- Create: `bash/software-install/README.md`
- Create: `bash/health-checks/README.md`
- Create: `powershell/user-provisioning/README.md`
- Create: `powershell/disk-monitoring/README.md`
- Create: `powershell/log-parsing/README.md`
- Create: `powershell/software-install/README.md`
- Create: `powershell/health-checks/README.md`

**Step 1: Create Bash category READMEs**

Each README follows this template:

```markdown
# [Category Name] — Bash

## Overview
[1-2 sentence description of what scripts in this category do]

## Scripts
*Scripts will be added as they are developed.*

## Configuration
Copy the example config and customize:
```bash
cp config/bash/[category].json.example config/bash/[category].json
```

## Prerequisites
- Bash 4+
- jq (for JSON config parsing)
```

Specific descriptions per category:

- **user-provisioning:** "Automate Linux user account creation, modification, and deactivation. Handles home directories, group assignments, and password policies."
- **disk-monitoring:** "Monitor disk usage across specified mount points and alert when thresholds are exceeded. Suitable for cron scheduling."
- **log-parsing:** "Parse and analyze system and application logs to extract errors, warnings, and patterns. Generate summary reports."
- **software-install:** "Automate package installation and system updates on Debian/Ubuntu and RHEL/CentOS systems."
- **health-checks:** "Check system health including CPU, memory, disk, service status, and uptime. Generate reports or trigger alerts."

**Step 2: Create PowerShell category READMEs**

Same template adapted for PowerShell:

```markdown
# [Category Name] — PowerShell

## Overview
[1-2 sentence description]

## Scripts
*Scripts will be added as they are developed.*

## Configuration
Copy the example config and customize:
```powershell
Copy-Item config/powershell/[category].json.example config/powershell/[category].json
```

## Prerequisites
- PowerShell 5.1+ (Windows) or PowerShell 7+ (cross-platform)
```

Specific descriptions per category:

- **user-provisioning:** "Automate Active Directory user account creation, modification, and deactivation. Handles OU placement, group memberships, and mailbox provisioning."
- **disk-monitoring:** "Monitor drive space on Windows systems and alert when thresholds are exceeded. Supports remote server monitoring via WinRM."
- **log-parsing:** "Parse Windows Event Logs to extract errors, warnings, and security events. Generate summary reports."
- **software-install:** "Automate software installation using winget, chocolatey, or MSI/EXE installers."
- **health-checks:** "Check Windows system health including CPU, memory, disk, service status, and uptime. Supports remote checks."

**Step 3: Commit**

```bash
git add bash/ powershell/
git commit -m "docs: add README files for all script categories"
```

---

### Task 7: Create Root README

**Files:**
- Create: `README.md`

**Step 1: Write README.md**

```markdown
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
```

**Step 2: Commit**

```bash
git add README.md
git commit -m "docs: add root README with project overview and quick start"
```

---

### Task 8: Clean Up and Final Commit

**Step 1: Remove .gitkeep files from directories that now have content**

Any directory that received a README.md or config file no longer needs its .gitkeep. Remove .gitkeep from directories that have other files.

```bash
# Remove .gitkeep from directories that now have README files
find bash/ powershell/ -name .gitkeep -exec rm {} +
```

Config directories still need .gitkeep since .json files are gitignored and only .example files exist (which are tracked).

Actually, config dirs have .json.example files now, so remove those .gitkeep too:

```bash
rm config/bash/.gitkeep config/powershell/.gitkeep
```

**Step 2: Verify the repo looks clean**

Run: `git status`
Expected: Only the .gitkeep deletions showing as changes

**Step 3: Commit cleanup**

```bash
git add -A
git commit -m "chore: remove .gitkeep files from populated directories"
```

**Step 4: Verify final structure**

Run: `find . -not -path './.git/*' -not -path './.git' | sort`
Expected: Full project structure with all files in place

---

### Task 9: Push Feature Branch

**Step 1: Push to remote**

```bash
git push -u origin setup/project-scaffolding
```

Expected: Branch pushed to GitHub

---
