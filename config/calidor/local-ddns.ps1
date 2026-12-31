# fully AI-generated, carefully reviewed
<#
.SYNOPSIS
    Publishes this machine's LAN IP address as local.calidor.andrecadete.com.

.DESCRIPTION
    Detects the IPv4 address of the active physical network adapter and sends it to sylva over the Nebula VPN.
    Sylva then updates the following Cloudflare DNS records:

        local.calidor.andrecadete.com
        *.local.calidor.andrecadete.com

    This script contains no credentials.
    Sylva identifies this machine by its Nebula IP address, so it can only update its own records.

.PARAMETER Install
    Copies the script to Program Files and registers a scheduled task that runs it every 5 minutes.
    Requires an elevated PowerShell session.
    Run it again to update an existing installation.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\local-ddns.ps1 -Install

    Installs or updates the scheduled task.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\local-ddns.ps1

    Sends the current LAN IP address once, without installing anything.

.NOTES
    To uninstall, run the following from an elevated PowerShell session:

        Unregister-ScheduledTask -TaskName local-ddns
        Remove-Item -Recurse "$env:ProgramFiles\local-ddns"
#>
param([switch]$Install)

# Treat every error as fatal so that a failed run is reported by Task Scheduler.
$ErrorActionPreference = 'Stop'
# Nebula address of sylva and the port of its local-ddns server (localDdns in lib/ports.nix).
$server = 'http://192.168.100.1:18090/'

# --- Installation ---

if ($Install) {
    # Program Files is writable only by administrators, which prevents other users from altering the script the task runs.
    $dir = Join-Path $env:ProgramFiles 'local-ddns'
    $target = Join-Path $dir 'local-ddns.ps1'
    New-Item -ItemType Directory -Force $dir | Out-Null
    if ($PSCommandPath -ne $target) { Copy-Item -Force $PSCommandPath $target }

    # Run the installed copy every 5 minutes, starting immediately.
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$target`""
    $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)
    # LOCAL SERVICE is a low-privilege account, which is sufficient because the script only needs network access.
    $principal = New-ScheduledTaskPrincipal -UserId 'NT AUTHORITY\LOCAL SERVICE' -LogonType ServiceAccount
    $settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 2)

    # -Force replaces any existing task, so the installer can be run repeatedly.
    Register-ScheduledTask -Force -TaskName 'local-ddns' -Action $action -Trigger $trigger `
        -Principal $principal -Settings $settings | Out-Null
    Start-ScheduledTask -TaskName 'local-ddns'
    Write-Host 'installed, it runs every 5 minutes'
    exit 0
}

# --- LAN address detection ---

# Consider only physical adapters, so that a VPN's default route is never selected.
$cards = @(Get-NetAdapter -Physical | Where-Object Status -eq 'Up' | ForEach-Object ifIndex)

# Select the default route with the lowest effective metric, which is the one Windows prefers.
$route = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' |
    Where-Object { $cards -contains $_.ifIndex } |
    Sort-Object { $_.RouteMetric + $_.InterfaceMetric } |
    Select-Object -First 1
if (-not $route) { throw 'no default route on a physical network card' }

# Use the adapter's preferred address, skipping any that are tentative or deprecated.
$ip = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $route.ifIndex |
    Where-Object AddressState -eq 'Preferred' |
    Select-Object -First 1 -ExpandProperty IPAddress
if (-not $ip) { throw 'no ipv4 address on the lan card' }

# --- Update ---

# Send only the IP address, as sylva determines the hostname from the sender's Nebula address.
Invoke-RestMethod -Method Put -Uri $server -Body $ip -ContentType 'text/plain' -TimeoutSec 60
