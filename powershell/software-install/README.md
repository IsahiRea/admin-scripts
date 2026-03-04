# Software Install — PowerShell

Automated package installation and fleet deployment for Windows systems using winget or Chocolatey.

## Why this exists

Setting up a new Windows workstation takes 30+ minutes of clicking through installer wizards. Deploying software across a fleet of Windows servers multiplies the problem. These scripts automate both scenarios — a single-machine installer that handles package manager detection and idempotency, and a fleet deployer that pushes installs to any number of remote hosts over PowerShell Remoting (WinRM).

## Scripts

| Script | Purpose |
|---|---|
| `Install-Packages.ps1` | Single-machine installer. Reads packages from JSON config, installs via `winget` or `chocolatey`. |
| `Deploy-Software.ps1` | Fleet deployer. Uses `Invoke-Command` (PS Remoting/WinRM) to copy the installer and config to remote hosts, execute the install, and print a per-host summary. |

## Usage

### Install-Packages.ps1

```powershell
# Use default config (config\powershell\software-install.json)
.\powershell\software-install\Install-Packages.ps1

# Use a custom config file
.\powershell\software-install\Install-Packages.ps1 -ConfigPath "C:\configs\packages.json"
```

### Deploy-Software.ps1

```powershell
# Deploy to all hosts in the default config
.\powershell\software-install\Deploy-Software.ps1

# Deploy using a custom config
.\powershell\software-install\Deploy-Software.ps1 -ConfigPath "C:\configs\deploy.json"
```

## Sample output

### Install-Packages.ps1

```
=======================================
  Software Install - PowerShell
=======================================

[2026-03-03 14:30:01] [INFO]  Config: config\powershell\software-install.json
[2026-03-03 14:30:01] [INFO]  Package manager: winget
[2026-03-03 14:30:02] [INFO]  Installing git...
[2026-03-03 14:30:08] [INFO]  git installed successfully
[2026-03-03 14:30:08] [WARN]  vscode is already installed - skipping
[2026-03-03 14:30:08] [INFO]  Installing 7zip...
[2026-03-03 14:30:12] [INFO]  7zip installed successfully
[2026-03-03 14:30:12] [WARN]  notepadplusplus is already installed - skipping
[2026-03-03 14:30:12] [WARN]  firefox is already installed - skipping

=======================================
  Software Install Summary
=======================================
  Total packages:  5
  Installed:       2
  Skipped:         3
  Failed:          0
=======================================
```

### Deploy-Software.ps1

```
=======================================
  Fleet Software Deployment - PowerShell
=======================================

[2026-03-03 14:35:00] [INFO]  Config: config\powershell\software-install.json
[2026-03-03 14:35:00] [INFO]  Targets: SERVER01, SERVER02, SERVER03
[2026-03-03 14:35:01] [INFO]  Credential configured: domain\admin
[2026-03-03 14:35:05] [INFO]  Deploying to SERVER01...
[2026-03-03 14:35:18] [INFO]  Deployment to SERVER01 completed
[2026-03-03 14:35:18] [INFO]  Deploying to SERVER02...
[2026-03-03 14:35:30] [INFO]  Deployment to SERVER02 completed
[2026-03-03 14:35:30] [INFO]  Deploying to SERVER03...
[2026-03-03 14:35:38] [ERROR] Deployment to SERVER03 failed: Connecting to remote server SERVER03 failed

=======================================
  Fleet Deployment Summary
=======================================
  HOST                 STATUS
  ------------------------------------
  SERVER01             SUCCESS
  SERVER02             SUCCESS
  SERVER03             FAILED
                       Connecting to remote server SERVER03 failed
=======================================
  Total: 3 | Succeeded: 2 | Failed: 1
=======================================
```

## Configuration

All settings live in a single JSON file (default: `config\powershell\software-install.json`).

| Field | Type | Used by | Description |
|---|---|---|---|
| `packages` | `string[]` | `Install-Packages.ps1` | List of package names to install (winget IDs or Chocolatey package names). |
| `packageManager` | `string` | `Install-Packages.ps1` | Package manager to use: `"winget"` or `"chocolatey"`. |
| `logFile` | `string` | `Install-Packages.ps1` | Path to a log file. Parent directories are created automatically. Omit to disable file logging. |
| `hosts` | `string[]` | `Deploy-Software.ps1` | Hostnames or IPs of remote Windows machines to deploy to. |
| `credential` | `string` | `Deploy-Software.ps1` | Username for remote authentication (e.g. `"domain\admin"`). When set, prompts for the password at runtime via `Get-Credential`. Omit to use the current user's credentials. |

Example config:

```json
{
  "packages": ["git", "vscode", "7zip", "notepadplusplus", "firefox"],
  "packageManager": "winget",
  "logFile": "C:\\Logs\\software-install.log",
  "hosts": ["SERVER01", "SERVER02"],
  "credential": "domain\\admin"
}
```

## How it works

1. **Package manager detection** — The installer reads `packageManager` from the config and verifies the tool is available on the system. Supported values are `winget` and `chocolatey`; anything else exits with an error.
2. **Idempotency** — Before installing each package, the script checks whether it is already present (`winget list --id` for winget, `choco list --local-only --exact` for Chocolatey). Already-installed packages are skipped, so the script is safe to run repeatedly.
3. **Fleet deployment** — `Deploy-Software.ps1` opens a `PSSession` to each remote host, copies the installer script and a minimal config (packages, packageManager, logFile) to `C:\Temp\software-install`, executes it via `Invoke-Command`, then cleans up the remote files afterward.

## Prerequisites

- PowerShell 5.1+ (Windows) or PowerShell 7+ (cross-platform)
- `winget` (App Installer from the Microsoft Store) or `Chocolatey` installed on target machines
- PS Remoting / WinRM enabled on remote hosts (fleet deployment only): `Enable-PSRemoting -Force`
- Appropriate permissions for package installation (typically requires running as Administrator)

## Error handling

| Scenario | Behavior |
|---|---|
| Missing config file | Exits with an error and prints a hint to copy the example config. |
| Unsupported package manager | Exits with an error listing the valid options (`winget` or `chocolatey`). |
| Package manager not installed | Exits with an error and a link to install the missing tool. |
| Empty package list | Logs a warning and exits cleanly (exit code 0). |
| Package install fails | Logs the failure with the error message, increments the failed counter, and continues with the remaining packages. Exits with code 1 after the summary if any package failed. |
| No hosts in config | Logs a warning and exits cleanly (exit code 0). |
| Unreachable host | Logs the error, marks the host as `FAILED` in the summary with the error message, and continues to the next host. Exits with code 1 if any host failed. |
| Installer script missing | `Deploy-Software.ps1` exits with an error if `Install-Packages.ps1` is not found alongside it. |
| Credential prompt dismissed | PowerShell throws an error which is caught per-host, marking that host as `FAILED`. |
