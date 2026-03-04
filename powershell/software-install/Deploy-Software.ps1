<#
.SYNOPSIS
    Deploy software installs across multiple remote Windows hosts.

.DESCRIPTION
    Reads a hosts list from the JSON config, uses PowerShell Remoting
    (Invoke-Command over WinRM) to run Install-Packages.ps1 on each
    remote host, and prints a summary of results.

.PARAMETER ConfigPath
    Path to the JSON config file.
    Default: config/powershell/software-install.json

.EXAMPLE
    .\Deploy-Software.ps1

.EXAMPLE
    .\Deploy-Software.ps1 -ConfigPath "C:\configs\deploy.json"
#>

param(
    [string]$ConfigPath
)

# --- Setup ---
$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RepoRoot = Split-Path -Parent (Split-Path -Parent $ScriptDir)
$InstallerScript = Join-Path $ScriptDir "Install-Packages.ps1"

if (-not $ConfigPath) {
    $ConfigPath = Join-Path $RepoRoot "config\powershell\software-install.json"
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

function Deploy-ToHost {
    param(
        [string]$HostName,
        [pscredential]$Credential,
        [object]$Config
    )

    Write-Log -Level INFO -Message "Deploying to $HostName..."

    $result = [PSCustomObject]@{
        Host   = $HostName
        Status = "UNKNOWN"
        Error  = $null
    }

    try {
        # Test connectivity
        $sessionParams = @{
            ComputerName = $HostName
            ErrorAction  = "Stop"
        }
        if ($Credential) {
            $sessionParams.Credential = $Credential
        }

        $session = New-PSSession @sessionParams

        # Copy installer script to remote host
        $remotePath = "C:\Temp\software-install"
        Invoke-Command -Session $session -ScriptBlock {
            param($path)
            if (-not (Test-Path $path)) {
                New-Item -ItemType Directory -Path $path -Force | Out-Null
            }
        } -ArgumentList $remotePath

        Copy-Item -Path $InstallerScript -Destination "$remotePath\Install-Packages.ps1" -ToSession $session

        # Build a minimal config for remote execution (without hosts/credential)
        $remoteConfig = [PSCustomObject]@{
            packages       = $Config.packages
            packageManager = $Config.packageManager
            logFile        = $Config.logFile
        }
        $remoteConfigJson = $remoteConfig | ConvertTo-Json
        Invoke-Command -Session $session -ScriptBlock {
            param($json, $path)
            $json | Out-File -FilePath "$path\config.json" -Encoding UTF8
        } -ArgumentList $remoteConfigJson, $remotePath

        # Execute installer
        $output = Invoke-Command -Session $session -ScriptBlock {
            param($path)
            & "$path\Install-Packages.ps1" -ConfigPath "$path\config.json"
        } -ArgumentList $remotePath

        # Clean up
        Invoke-Command -Session $session -ScriptBlock {
            param($path)
            Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
        } -ArgumentList $remotePath

        Remove-PSSession $session

        $result.Status = "SUCCESS"
        Write-Log -Level INFO -Message "Deployment to $HostName completed"
    }
    catch {
        $result.Status = "FAILED"
        $result.Error = $_.Exception.Message
        Write-Log -Level ERROR -Message "Deployment to ${HostName} failed: $($_.Exception.Message)"

        if ($session) {
            Remove-PSSession $session -ErrorAction SilentlyContinue
        }
    }

    return $result
}

function Write-Summary {
    param([array]$Results)

    $succeeded = ($Results | Where-Object { $_.Status -eq "SUCCESS" }).Count
    $failed = ($Results | Where-Object { $_.Status -ne "SUCCESS" }).Count

    Write-Host ""
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Fleet Deployment Summary" -ForegroundColor Cyan
    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host ("{0,-20} {1}" -f "HOST", "STATUS")
    Write-Host "  ------------------------------------"

    foreach ($r in $Results) {
        $color = if ($r.Status -eq "SUCCESS") { "Green" } else { "Red" }
        Write-Host ("  {0,-20} " -f $r.Host) -NoNewline
        Write-Host $r.Status -ForegroundColor $color
        if ($r.Error) {
            Write-Host ("  {0,-20} {1}" -f "", $r.Error) -ForegroundColor DarkGray
        }
    }

    Write-Host "=======================================" -ForegroundColor Cyan
    Write-Host "  Total: $($Results.Count) | " -NoNewline
    Write-Host "Succeeded: $succeeded " -ForegroundColor Green -NoNewline
    Write-Host "| " -NoNewline
    Write-Host "Failed: $failed" -ForegroundColor Red
    Write-Host "=======================================" -ForegroundColor Cyan
}

# --- Main ---

Write-Host "=======================================" -ForegroundColor Cyan
Write-Host "  Fleet Software Deployment - PowerShell" -ForegroundColor Cyan
Write-Host "=======================================" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path $ConfigPath)) {
    Write-Log -Level ERROR -Message "Config file not found: $ConfigPath"
    exit 1
}

if (-not (Test-Path $InstallerScript)) {
    Write-Log -Level ERROR -Message "Installer script not found: $InstallerScript"
    exit 1
}

$Config = Get-Content $ConfigPath | ConvertFrom-Json

if (-not $Config.hosts -or $Config.hosts.Count -eq 0) {
    Write-Log -Level WARN -Message "No hosts listed in config. Nothing to deploy."
    exit 0
}

Write-Log -Level INFO -Message "Config: $ConfigPath"
Write-Log -Level INFO -Message "Targets: $($Config.hosts -join ', ')"

# Prompt for credentials if configured
$cred = $null
if ($Config.credential) {
    Write-Log -Level INFO -Message "Credential configured: $($Config.credential)"
    $cred = Get-Credential -UserName $Config.credential -Message "Enter password for remote deployment"
}

foreach ($hostName in $Config.hosts) {
    $result = Deploy-ToHost -HostName $hostName -Credential $cred -Config $Config
    $Results += $result
}

Write-Summary -Results $Results

$failedCount = ($Results | Where-Object { $_.Status -ne "SUCCESS" }).Count
if ($failedCount -gt 0) {
    exit 1
}
