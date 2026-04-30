Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Idle Detector only
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class IdleDetector {
    [DllImport("user32.dll")]
    static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);
    [StructLayout(LayoutKind.Sequential)]
    struct LASTINPUTINFO {
        public uint cbSize;
        public uint dwTime;
    }
    public static double GetIdleSeconds() {
        LASTINPUTINFO info = new LASTINPUTINFO();
        info.cbSize = (uint)Marshal.SizeOf(info);
        GetLastInputInfo(ref info);
        return (Environment.TickCount - info.dwTime) / 1000.0;
    }
}
"@ -Language CSharp

# -- Settings --
$wsh                = New-Object -ComObject WScript.Shell
$intervalSeconds    = 5
$idleThreshold      = 10
$activeHoursStart   = 8
$activeHoursEnd     = 22
$batteryThreshold   = 20
$switchCount        = 0
$skippedCount       = 0
$startTime          = Get-Date
$logFile            = "$PSScriptRoot\tab_switcher_log.txt"
$paused             = $false
$status             = "Running"

# -- Fullscreen check (No C# needed) --
function Is-Fullscreen {
    $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
    Add-Type -MemberDefinition '
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
        public struct RECT { public int Left, Top, Right, Bottom; }
    ' -Name "WinAPI" -Namespace "Native" -ErrorAction SilentlyContinue

    $hwnd = [Native.WinAPI]::GetForegroundWindow()
    $rect = New-Object Native.WinAPI+RECT
    [Native.WinAPI]::GetWindowRect($hwnd, [ref]$rect) | Out-Null
    $w = $rect.Right - $rect.Left
    $h = $rect.Bottom - $rect.Top
    return ($w -ge $screen.Width -and $h -ge $screen.Height)
}

# -- Notification --
function Show-Notification($title, $message) {
    $notify                 = New-Object System.Windows.Forms.NotifyIcon
    $notify.Icon            = [System.Drawing.SystemIcons]::Information
    $notify.BalloonTipIcon  = "Info"
    $notify.BalloonTipTitle = $title
    $notify.BalloonTipText  = $message
    $notify.Visible         = $true
    $notify.ShowBalloonTip(3000)
    Start-Sleep -Milliseconds 500
    $notify.Dispose()
}

# -- Log --
function Write-Log($message) {
    $timestamp = Get-Date -Format "yyyy-MM-dd hh:mm:ss tt"
    Add-Content -Path $logFile -Value "[$timestamp] $message"
}

# -- Battery --
function Get-BatteryPercent {
    $battery = Get-WmiObject -Class Win32_Battery -ErrorAction SilentlyContinue
    if ($battery) { return $battery.EstimatedChargeRemaining }
    return 100
}

function Get-BatteryStatus {
    $battery = Get-WmiObject -Class Win32_Battery -ErrorAction SilentlyContinue
    if ($battery) {
        if ($battery.BatteryStatus -eq 2) { return "[Charging] $($battery.EstimatedChargeRemaining)%" }
        return "[Battery] $($battery.EstimatedChargeRemaining)%"
    }
    return "[Plugged In]"
}

# -- Dashboard --
function Show-Dashboard {
    $uptime  = (Get-Date) - $startTime
    $battery = Get-BatteryStatus
    Clear-Host
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "      Smart Tab Switcher  v3.0          " -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host " Status    : $status" -ForegroundColor $(if ($status -eq "Running") {"Green"} elseif ($status -eq "Paused") {"Yellow"} else {"Red"})
    Write-Host " Switches  : $switchCount"                -ForegroundColor White
    Write-Host " Skipped   : $skippedCount"               -ForegroundColor White
    Write-Host " Uptime    : $($uptime.Hours)h $($uptime.Minutes)m $($uptime.Seconds)s" -ForegroundColor White
    Write-Host " Battery   : $battery"                    -ForegroundColor White
    Write-Host " Schedule  : $($activeHoursStart)AM - $($activeHoursEnd % 12)PM" -ForegroundColor White
    Write-Host " Interval  : Every $intervalSeconds seconds" -ForegroundColor White
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  Q = Quit  |  P = Pause/Resume         " -ForegroundColor Yellow
    Write-Host "========================================" -ForegroundColor Cyan
}

# -- Startup --
Show-Dashboard
Write-Log "=== Tab Switcher v3.0 Started ==="
Show-Notification "Tab Switcher v3.0" "Smart Tab Switcher is now running!"

$dashboardTimer = 0

# -- Main loop --
while ($true) {
    Start-Sleep -Seconds 1
    $dashboardTimer++

    if ($dashboardTimer -ge 5) {
        Show-Dashboard
        $dashboardTimer = 0
    }

    # Key press
    if ([Console]::KeyAvailable) {
        $key = [Console]::ReadKey($true)

        if ($key.Key -eq 'Q') {
            $status = "Stopped"
            Show-Dashboard
            Write-Log "=== Stopped | Switches: $switchCount | Skipped: $skippedCount ==="
            Show-Notification "Tab Switcher Stopped" "Total switches: $switchCount"
            break
        }

        if ($key.Key -eq 'P') {
            $paused = !$paused
            $status = if ($paused) { "Paused" } else { "Running" }
            Write-Log "$(if ($paused) {'Paused'} else {'Resumed'}) by user"
            Show-Notification "Tab Switcher" "$(if ($paused) {'Paused - Press P to resume'} else {'Resumed!'})"
            Show-Dashboard
        }
    }

    if ($paused) { continue }

    # Schedule check
    $currentHour = (Get-Date).Hour
    if ($currentHour -lt $activeHoursStart -or $currentHour -ge $activeHoursEnd) {
        $status = "Outside Schedule"
        Write-Log "Outside schedule, skipping"
        continue
    } else {
        $status = "Running"
    }

    # Battery check
    $batteryLevel = Get-BatteryPercent
    if ($batteryLevel -lt $batteryThreshold) {
        $status = "Low Battery ($batteryLevel%)"
        Write-Log "Low battery ($batteryLevel%), skipping switch"
        Show-Notification "Tab Switcher - Low Battery" "Paused! Battery at $batteryLevel%. Please plug in."
        Start-Sleep -Seconds 60
        continue
    }

    # Fullscreen check
    if (Is-Fullscreen) {
        $status = "Fullscreen Detected"
        $skippedCount++
        Write-Log "Fullscreen detected, skipping switch"
        Start-Sleep -Seconds $intervalSeconds
        continue
    }

    # Idle check
    $idleSeconds = [IdleDetector]::GetIdleSeconds()
    if ($idleSeconds -lt $idleThreshold) {
        $skippedCount++
        Start-Sleep -Seconds $intervalSeconds
        continue
    }

    # Switch tab
    $wsh.SendKeys('%{ESC}')
    $switchCount++
    $status = "Running"
    Write-Log "Switched tab #$switchCount (idle: $([math]::Round($idleSeconds,1))s | battery: $batteryLevel%)"

    if ($switchCount % 5 -eq 0) {
        Show-Notification "Tab Switcher" "Switched $switchCount tabs so far!"
    }

    Start-Sleep -Seconds $intervalSeconds
}