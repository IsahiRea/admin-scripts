<#
.SYNOPSIS
    Automated package installer using winget or chocolatey.

.DESCRIPTION
    Reads a list of packages from a JSON config file and installs them
    using the configured package manager (winget or chocolatey). Checks
    for already-installed packages, logs results with timestamps.

.PARAMETER ConfigPath
    Path to the JSON config file.
    Default: config/powershell/software-install.json

.EXAMPLE
    .\Install-Packages.ps1

.EXAMPLE
    .\Install-Packages.ps1 -ConfigPath "C:\configs\packages.json"
#>

param(
    [string]$ConfigPath
)

# --- Setup ---
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent (Split-Path -Parent $ScriptDir)

if (-not $ConfigPath) {
    $ConfigPath = Join-Path $RepoRoot "config\powershell\software-install.json"
}

$Installed = 0
$Skipped = 0
$Failed = 0

# --- Functions ---

function Write-Log {
    param(
        [ValidateSet("INFO", "WARN", "ERROR")]
        [string]$Level,
        [string]$Message
    )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $color = switch ($Level) {
        "INFO"  { "Green" }
        "WARN"  { "Yellow" }
        "ERROR" { "Red" }
    }
    Write-Host "[$timestamp] " -ForegroundColor Cyan -NoNewline
    Write-Host "[$Level] " -ForegroundColor $color -NoNewline
    Write-Host $Message

    if ($script:LogFile) {
        "[$timestamp] [$Level] $Message" | Out-File -Append -FilePath $script:LogFile
    }
}

function Test-Prerequisites {
    if (-not (Test-Path $ConfigPath)) {
        Write-Log -Level ERROR -Message "Config file not found: $ConfigPath"
        Write-Log -Level ERROR -Message "Copy the example: Copy-Item config\powershell\software-install.json.example config\powershell\software-install.json"
        exit 1
    }

    $mgr = $script:Config.packageManager
    switch ($mgr) {
        "winget" {
            if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
                Write-Log -Level ERROR -Message "winget is not available. Install App Installer from the Microsoft Store."
                exit 1
            }
        }
        "chocolatey" {
            if (-not (Get-Command choco -ErrorAction SilentlyContinue)) {
                Write-Log -Level ERROR -Message "Chocolatey is not installed. See https://chocolatey.org/install"
                exit 1
            }
        }
        default {
            Write-Log -Level ERROR -Message "Unsupported package manager: $mgr. Use 'winget' or 'chocolatey'."
            exit 1
        }
    }

    Write-Log -Level INFO -Message "Package manager: $mgr"
}

function Test-PackageInstalled {
    param([string]$Package)

    switch ($script:Config.packageManager) {
        "winget" {
            $result = winget list --id $Package 2>$null
            return ($LASTEXITCODE -eq 0 -and $result -match $Package)
        }
        "chocolatey" {
            $result = choco list --local-only --exact $Package 2>$null
            return ($result -match $Package)
        }
    }
    return $false
}

function Install-SinglePackage {
    param([string]$Package)

    if (Test-PackageInstalled -Package $Package) {
        Write-Log -Level WARN -Message "$Package is already installed - skipping"
        $script:Skipped++
        return
    }

    Write-Log -Level INFO -Message "Installing $Package..."

    try {
        switch ($script:Config.packageManager) {
            "winget" {
                $output = winget install --id $Package --accept-package-agreements --accept-source-agreements --silent 2>&1
                if ($LASTEXITCODE -ne 0) { throw "winget exit code: $LASTEXITCODE" }
            }
            "chocolatey" {
                $output = choco install $Package -y --no-progress 2>&1
                if ($LASTEXITCODE -ne 0) { throw "choco exit code: $LASTEXITCODE" }
            }
        }
        Write-Log -Level INFO -Message "$Package installed successfully"
        $script:Installed++
    }
    catch {
        Write-Log -Level ERROR -Message "Failed to install ${Package}: $_"
        $script:Failed++
    }
}

function Write-Summary {
    $total = $script:Installed + $script:Skipped + $script:Failed
    Write-Host ""
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Software Install Summary" -ForegroundColor Cyan
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Total packages:  $total"
    Write-Host "  Installed:       $($script:Installed)" -ForegroundColor Green
    Write-Host "  Skipped:         $($script:Skipped)" -ForegroundColor Yellow
    Write-Host "  Failed:          $($script:Failed)" -ForegroundColor Red
    Write-Host "=======================================" -ForegroundColor Cyan
}

# --- Main ---

Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "  Software Install - PowerShell" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host ""

$Config = Get-Content $ConfigPath | ConvertFrom-Json
$LogFile = $Config.logFile

if ($LogFile) {
    $logDir = Split-Path -Parent $LogFile
    if ($logDir -and -not (Test-Path $logDir)) {
        New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    }
    Write-Log -Level INFO -Message "Logging to $LogFile"
}

Write-Log -Level INFO -Message "Config: $ConfigPath"

Test-Prerequisites

if (-not $Config.packages -or $Config.packages.Count -eq 0) {
    Write-Log -Level WARN -Message "No packages listed in config"
    exit 0
}

foreach ($package in $Config.packages) {
    Install-SinglePackage -Package $package
}

Write-Summary

if ($Failed -gt 0) {
    exit 1
}
