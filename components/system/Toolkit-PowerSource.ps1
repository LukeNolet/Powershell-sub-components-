# ============================================================================
# Component : Toolkit-PowerSource
# Version   : 1.0.0
# Requires  : Windows PowerShell 5.1 or PowerShell 7.x, Set-StrictMode 2.0 safe
# Depends on: nothing (read-only CIM)
# Purpose   : Is the PC on mains power? Long servicing (DISM, feature updates,
#             firmware or Secure Boot changes) must not run on battery.
#               Get-ToolkitPowerSource
#             State: OnAc | OnBattery | NoBattery | Unknown
#             Sources, first that answers wins:
#               1. root\wmi BatteryStatus.PowerOnline (what the battery driver
#                  reports; true when on AC)
#               2. Win32_Battery.BatteryStatus. Per the Win32_Battery
#                  documentation: 1 = discharging ("Other"), 2 = on AC
#                  ("Unknown" in the enum, documented as "the system has access
#                  to AC"), 3 = fully charged, 4 = low, 5 = critical,
#                  6-9 = charging, 10 = undefined, 11 = partially charged.
# Fix       : The earlier Secure Boot copy did not count 3 (fully charged) or
#             11 as AC, so a laptop on AC with a full battery was "Unknown".
# Source    : Get-PowerSourceStatus (Secure Boot 2023 Audit & Enroll) and
#             Test-PowerAndDisk (System Repair Toolkit).
# ============================================================================
Set-StrictMode -Version 2.0

function Get-ToolkitPowerSource {
    [CmdletBinding()]
    param()
    $charge = -1
    $batteries = @()
    try {
        $batteries = @(Get-CimInstance -ClassName Win32_Battery -OperationTimeoutSec 20 -ErrorAction Stop)
    } catch {
        return [PSCustomObject]@{ State = 'Unknown'; ChargePercent = -1; Detail = 'Win32_Battery could not be read: ' + $_.Exception.Message; Source = 'Win32_Battery' }
    }
    if ($batteries.Count -eq 0) {
        return [PSCustomObject]@{ State = 'NoBattery'; ChargePercent = -1; Detail = 'No battery found (desktop or virtual machine, on mains power).'; Source = 'Win32_Battery' }
    }
    foreach ($b in $batteries) {
        $p = $b.PSObject.Properties['EstimatedChargeRemaining']
        if ($null -ne $p -and $null -ne $p.Value) { $charge = [int]$p.Value; break }
    }

    try {
        $ws = @(Get-CimInstance -Namespace 'root\wmi' -ClassName BatteryStatus -OperationTimeoutSec 20 -ErrorAction Stop)
        $online = @($ws | ForEach-Object { $_.PSObject.Properties['PowerOnline'] } | Where-Object { $null -ne $_ -and $null -ne $_.Value } | ForEach-Object { [bool]$_.Value })
        if ($online.Count -gt 0) {
            if ($online -contains $true) {
                return [PSCustomObject]@{ State = 'OnAc'; ChargePercent = $charge; Detail = 'On AC power.'; Source = 'root\wmi BatteryStatus' }
            }
            return [PSCustomObject]@{ State = 'OnBattery'; ChargePercent = $charge; Detail = 'Running on battery.'; Source = 'root\wmi BatteryStatus' }
        }
    } catch {}

    $codes = @($batteries | ForEach-Object { $_.PSObject.Properties['BatteryStatus'] } | Where-Object { $null -ne $_ -and $null -ne $_.Value } | ForEach-Object { [int]$_.Value })
    $onAc = @($codes | Where-Object { $_ -in @(2, 3, 6, 7, 8, 9, 11) }).Count -gt 0
    $onBattery = @($codes | Where-Object { $_ -in @(1, 4, 5) }).Count -gt 0
    if ($onAc) {
        return [PSCustomObject]@{ State = 'OnAc'; ChargePercent = $charge; Detail = 'On AC power.'; Source = 'Win32_Battery' }
    }
    if ($onBattery) {
        return [PSCustomObject]@{ State = 'OnBattery'; ChargePercent = $charge; Detail = 'Running on battery.'; Source = 'Win32_Battery' }
    }
    return [PSCustomObject]@{ State = 'Unknown'; ChargePercent = $charge; Detail = 'Battery present but the power source could not be determined.'; Source = 'Win32_Battery' }
}
