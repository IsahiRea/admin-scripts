<#
.SYNOPSIS
    System health monitor for Windows machines.

.DESCRIPTION
    Checks CPU usage, memory usage, disk usage, service status, and uptime.
    Reads warning thresholds and service lists from a JSON config file.
    Flags any metric that exceeds its threshold as a warning.

.PARAMETER ConfigPath
    Path to the JSON config file.
    Default: config/powershell/health-checks.json

.EXAMPLE
    .\Health-Check.ps1

.EXAMPLE
    .\Health-Check.ps1 -ConfigPath "C:\configs\health.json"
#>

param(
    [string]$ConfigPath
)

# --- Setup ---
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent (Split-Path -Parent $ScriptDir)

if (-not $ConfigPath) {
    $ConfigPath = Join-Path $RepoRoot "config\powershell\health-checks.json"
}

$Warnings = 0
$Errors = 0
$Checks = 0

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
        Write-Log -Level ERROR -Message "Copy the example: Copy-Item config\powershell\health-checks.json.example config\powershell\health-checks.json"
        exit 1
    }
}

function Test-CpuUsage {
    param([int]$Threshold)
    $script:Checks++

    $usage = [math]::Round((Get-CimInstance Win32_Processor | Measure-Object -Property LoadPercentage -Average).Average)

    if ($usage -ge $Threshold) {
        Write-Log -Level WARN -Message "CPU usage: ${usage}% (threshold: ${Threshold}%)"
        $script:Warnings++
    } else {
        Write-Log -Level INFO -Message "CPU usage: ${usage}% (threshold: ${Threshold}%)"
    }
}

function Test-MemoryUsage {
    param([int]$Threshold)
    $script:Checks++

    $os = Get-CimInstance Win32_OperatingSystem
    $totalMB = [math]::Round($os.TotalVisibleMemorySize / 1024)
    $freeMB = [math]::Round($os.FreePhysicalMemory / 1024)
    $usedMB = $totalMB - $freeMB
    $percent = [math]::Round(($usedMB / $totalMB) * 100)

    if ($percent -ge $Threshold) {
        Write-Log -Level WARN -Message "Memory usage: ${percent}% (${usedMB}MB / ${totalMB}MB) (threshold: ${Threshold}%)"
        $script:Warnings++
    } else {
        Write-Log -Level INFO -Message "Memory usage: ${percent}% (${usedMB}MB / ${totalMB}MB) (threshold: ${Threshold}%)"
    }
}

function Test-DiskUsage {
    param([int]$Threshold)

    $drives = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3"
    foreach ($drive in $drives) {
        $script:Checks++
        $totalGB = [math]::Round($drive.Size / 1GB, 1)
        $freeGB = [math]::Round($drive.FreeSpace / 1GB, 1)
        $usedGB = $totalGB - $freeGB
        $percent = if ($totalGB -gt 0) { [math]::Round(($usedGB / $totalGB) * 100) } else { 0 }

        if ($percent -ge $Threshold) {
            Write-Log -Level WARN -Message "Disk usage on $($drive.DeviceID) ${percent}% (${usedGB}GB / ${totalGB}GB) (threshold: ${Threshold}%)"
            $script:Warnings++
        } else {
            Write-Log -Level INFO -Message "Disk usage on $($drive.DeviceID) ${percent}% (${usedGB}GB / ${totalGB}GB) (threshold: ${Threshold}%)"
        }
    }
}

function Test-ServiceStatus {
    param([array]$Services)

    if (-not $Services -or $Services.Count -eq 0) {
        Write-Log -Level INFO -Message "No services configured for monitoring"
        return
    }

    foreach ($serviceName in $Services) {
        $script:Checks++
        try {
            $svc = Get-Service -Name $serviceName -ErrorAction Stop
            if ($svc.Status -eq "Running") {
                Write-Log -Level INFO -Message "Service ${serviceName}: running"
            } else {
                Write-Log -Level ERROR -Message "Service ${serviceName}: $($svc.Status)"
                $script:Errors++
            }
        }
        catch {
            Write-Log -Level ERROR -Message "Service ${serviceName}: not found"
            $script:Errors++
        }
    }
}

function Get-SystemUptime {
    $script:Checks++

    $os = Get-CimInstance Win32_OperatingSystem
    $uptime = (Get-Date) - $os.LastBootUpTime
    $days = [math]::Floor($uptime.TotalDays)
    $hours = $uptime.Hours
    $mins = $uptime.Minutes

    Write-Log -Level INFO -Message "Uptime: ${days}d ${hours}h ${mins}m | Last boot: $($os.LastBootUpTime.ToString('yyyy-MM-dd HH:mm:ss'))"
}

function Write-Summary {
    $statusColor = "Green"
    $statusText = "HEALTHY"
    if ($script:Errors -gt 0) {
        $statusColor = "Red"
        $statusText = "UNHEALTHY"
    } elseif ($script:Warnings -gt 0) {
        $statusColor = "Yellow"
        $statusText = "DEGRADED"
    }

    Write-Host ""
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Health Check Summary" -ForegroundColor Cyan
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Host:            $env:COMPUTERNAME"
    Write-Host "  Status:          " -NoNewline
    Write-Host $statusText -ForegroundColor $statusColor
    Write-Host "  Checks run:      $($script:Checks)"
    Write-Host "  Warnings:        $($script:Warnings)" -ForegroundColor Yellow
    Write-Host "  Errors:          $($script:Errors)" -ForegroundColor Red
    Write-Host "=======================================" -ForegroundColor Cyan
}

# --- Main ---

Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "  Health Check - PowerShell" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host ""

Test-Prerequisites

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
Write-Log -Level INFO -Message "Host: $env:COMPUTERNAME"
Write-Host ""

$cpuThreshold = if ($Config.cpuWarningPercent) { $Config.cpuWarningPercent } else { 80 }
$memThreshold = if ($Config.memoryWarningPercent) { $Config.memoryWarningPercent } else { 85 }
$diskThreshold = if ($Config.diskWarningPercent) { $Config.diskWarningPercent } else { 90 }

Write-Log -Level INFO -Message "--- CPU ---"
Test-CpuUsage -Threshold $cpuThreshold
Write-Host ""

Write-Log -Level INFO -Message "--- Memory ---"
Test-MemoryUsage -Threshold $memThreshold
Write-Host ""

Write-Log -Level INFO -Message "--- Disk ---"
Test-DiskUsage -Threshold $diskThreshold
Write-Host ""

Write-Log -Level INFO -Message "--- Services ---"
Test-ServiceStatus -Services $Config.services
Write-Host ""

Write-Log -Level INFO -Message "--- Uptime ---"
Get-SystemUptime

Write-Summary

if ($Errors -gt 0) {
    exit 1
}
