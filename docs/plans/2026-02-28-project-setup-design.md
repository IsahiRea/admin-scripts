# Admin Scripts — Project Setup Design

## Overview

A collection of PowerShell and Bash scripts for common IT administration tasks. Dual-purpose: portfolio piece demonstrating sysadmin automation skills AND practical scripts for real use.

**Target platforms:** Windows (PowerShell) + Linux (Bash)

## Project Structure

```
admin-scripts/
├── bash/
│   ├── user-provisioning/
│   ├── disk-monitoring/
│   ├── log-parsing/
│   ├── software-install/
│   └── health-checks/
├── powershell/
│   ├── user-provisioning/
│   ├── disk-monitoring/
│   ├── log-parsing/
│   ├── software-install/
│   └── health-checks/
├── config/
│   ├── bash/
│   └── powershell/
├── docs/
│   └── plans/
├── .gitignore
├── LICENSE            # MIT
└── README.md
```

**Rationale:** Language-first organization (bash/ and powershell/ at top level) is the most intuitive for both portfolio browsing and real-world use. A hiring manager or sysadmin immediately understands the layout.

## Script Categories

| Category | Purpose |
|----------|---------|
| User Provisioning | Create, modify, disable user accounts |
| Disk Monitoring | Track disk usage, alert on thresholds |
| Log Parsing | Extract and analyze system/application logs |
| Software Install | Automate package/application installation |
| Health Checks | System resource checks, service status, uptime |

Each category folder contains:
- Script file(s)
- A README.md with usage, parameters, and examples

## Configuration

- JSON config files in `config/bash/` and `config/powershell/`
- Sample configs committed with `.example` suffix (e.g., `disk-monitoring.json.example`)
- Actual configs gitignored to prevent leaking real values
- Bash scripts parse JSON with `jq`; PowerShell uses `ConvertFrom-Json`

## README

Root README includes:
- Project title and description
- Table of contents linking to each category
- Quick start (clone + usage)
- Script categories table with links to both Bash and PowerShell versions
- Configuration instructions
- Prerequisites (Bash 4+, PowerShell 5.1+/7+)
- MIT License notice

## .gitignore

Excludes: OS files, editor configs, logs, sensitive configs, temp files.

## License

MIT — permissive, allows anyone to use/modify, just keep the copyright notice.
