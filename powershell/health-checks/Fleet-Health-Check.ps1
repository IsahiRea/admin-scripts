<#
.SYNOPSIS
    Run health checks across multiple remote Windows hosts.

.DESCRIPTION
    Reads a hosts list from the JSON config, uses PowerShell Remoting
    (Invoke-Command over WinRM) to run Health-Check.ps1 on each remote
    host, and prints a consolidated summary of results.

.PARAMETER ConfigPath
    Path to the JSON config file.
    Default: config/powershell/health-checks.json

.EXAMPLE
    .\Fleet-Health-Check.ps1

.EXAMPLE
    .\Fleet-Health-Check.ps1 -ConfigPath "C:\configs\fleet-health.json"
#>

param(
    [string]$ConfigPath
)

# --- Setup ---
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent (Split-Path -Parent $ScriptDir)
$HealthScript = Join-Path $ScriptDir "Health-Check.ps1"

if (-not $ConfigPath) {
    $ConfigPath = Join-Path $RepoRoot "config\powershell\health-checks.json"
}

$Results = @()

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
}

function Test-HostHealth {
    param(
        [string]$HostName,
        [pscredential]$Credential,
        [object]$Config
    )

    Write-Log -Level INFO -Message "Checking $HostName..."

    $result = [PSCustomObject]@{
        Host   = $HostName
        Status = "UNKNOWN"
        Error  = $null
    }

    try {
        $sessionParams = @{
            ComputerName = $HostName
            ErrorAction  = "Stop"
        }
        if ($Credential) {
            $sessionParams.Credential = $Credential
        }

        $session = New-PSSession @sessionParams

        # Create remote working directory
        $remotePath = "C:\Temp\health-check"
        Invoke-Command -Session $session -ScriptBlock {
            param($path)
            if (-not (Test-Path $path)) {
                New-Item -ItemType Directory -Path $path -Force | Out-Null
            }
        } -ArgumentList $remotePath

        # Copy health check script
        Copy-Item -Path $HealthScript -Destination "$remotePath\Health-Check.ps1" -ToSession $session

        # Build a minimal config for remote execution (without hosts/credential)
        $remoteConfig = [PSCustomObject]@{
            services             = $Config.services
            cpuWarningPercent    = $Config.cpuWarningPercent
            memoryWarningPercent = $Config.memoryWarningPercent
            diskWarningPercent   = $Config.diskWarningPercent
            logFile              = $Config.logFile
        }
        $remoteConfigJson = $remoteConfig | ConvertTo-Json
        Invoke-Command -Session $session -ScriptBlock {
            param($json, $path)
            $json | Out-File -FilePath "$path\config.json" -Encoding UTF8
        } -ArgumentList $remoteConfigJson, $remotePath

        # Execute health check
        $output = Invoke-Command -Session $session -ScriptBlock {
            param($path)
            & "$path\Health-Check.ps1" -ConfigPath "$path\config.json"
        } -ArgumentList $remotePath

        # Determine status from output
        $outputText = $output | Out-String
        if ($outputText -match "UNHEALTHY") {
            $result.Status = "UNHEALTHY"
        } elseif ($outputText -match "DEGRADED") {
            $result.Status = "DEGRADED"
        } else {
            $result.Status = "HEALTHY"
        }

        Write-Log -Level INFO -Message "Check on $HostName completed: $($result.Status)"

        # Clean up
        Invoke-Command -Session $session -ScriptBlock {
            param($path)
            Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
        } -ArgumentList $remotePath

        Remove-PSSession $session
    }
    catch {
        $result.Status = "UNREACHABLE"
        $result.Error = $_.Exception.Message
        Write-Log -Level ERROR -Message "Check on ${HostName} failed: $($_.Exception.Message)"

        if ($session) {
            Remove-PSSession $session -ErrorAction SilentlyContinue
        }
    }

    return $result
}

function Write-Summary {
    param([array]$Results)

    $healthy = ($Results | Where-Object { $_.Status -eq "HEALTHY" }).Count
    $degraded = ($Results | Where-Object { $_.Status -eq "DEGRADED" }).Count
    $unhealthy = ($Results | Where-Object { $_.Status -notin @("HEALTHY", "DEGRADED") }).Count

    Write-Host ""
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Fleet Health Check Summary" -ForegroundColor Cyan
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host ("{0,-20} {1}" -f "HOST", "STATUS")
    Write-Host "  ------------------------------------"

    foreach ($r in $Results) {
        $color = switch ($r.Status) {
            "HEALTHY"  { "Green" }
            "DEGRADED" { "Yellow" }
            default    { "Red" }
        }
        Write-Host ("  {0,-20} " -f $r.Host) -NoNewline
        Write-Host $r.Status -ForegroundColor $color
        if ($r.Error) {
            Write-Host ("  {0,-20} {1}" -f "", $r.Error) -ForegroundColor DarkGray
        }
    }

    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Total: $($Results.Count) | " -NoNewline
    Write-Host "Healthy: $healthy " -ForegroundColor Green -NoNewline
    Write-Host "| " -NoNewline
    Write-Host "Degraded: $degraded " -ForegroundColor Yellow -NoNewline
    Write-Host "| " -NoNewline
    Write-Host "Unhealthy: $unhealthy" -ForegroundColor Red
    Write-Host "=======================================" -ForegroundColor Cyan
}

# --- Main ---

Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "  Fleet Health Check - PowerShell" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $ConfigPath)) {
    Write-Log -Level ERROR -Message "Config file not found: $ConfigPath"
    exit 1
}

if (-not (Test-Path $HealthScript)) {
    Write-Log -Level ERROR -Message "Health check script not found: $HealthScript"
    exit 1
}

$Config = Get-Content $ConfigPath | ConvertFrom-Json

if (-not $Config.hosts -or $Config.hosts.Count -eq 0) {
    Write-Log -Level WARN -Message "No hosts listed in config. Nothing to check."
    exit 0
}

Write-Log -Level INFO -Message "Config: $ConfigPath"
Write-Log -Level INFO -Message "Targets: $($Config.hosts -join ', ')"

# Prompt for credentials if configured
$cred = $null
if ($Config.credential) {
    Write-Log -Level INFO -Message "Credential configured: $($Config.credential)"
    $cred = Get-Credential -UserName $Config.credential -Message "Enter password for remote health checks"
}

foreach ($hostName in $Config.hosts) {
    $result = Test-HostHealth -HostName $hostName -Credential $cred -Config $Config
    $Results += $result
}

Write-Summary -Results $Results

$failedCount = ($Results | Where-Object { $_.Status -notin @("HEALTHY", "DEGRADED") }).Count
if ($failedCount -gt 0) {
    exit 1
}
