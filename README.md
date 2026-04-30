# Smart Tab Switcher v3.0

A PowerShell script that automatically switches between open windows on your Windows PC — keeping your screen active and simulating activity to prevent idle/sleep mode.

---

## Features

| Feature | Description |
|---|---|
| 🔄 Auto Tab Switching | Switches between open windows every 30 seconds using `Alt+ESC` |
| 🖱 Idle Detection | Only switches if you haven't used your mouse/keyboard for 10+ seconds |
| 🔋 Battery Saver | Automatically pauses when battery drops below 20% |
| ⏸ Fullscreen Detection | Skips switching when a fullscreen app is active (e.g. videos, games) |
| ⏰ Schedule | Only runs between 8AM – 10PM by default |
| 📋 Activity Log | Saves all activity to `tab_switcher_log.txt` |
| 🔔 Toast Notifications | Windows popups when started, stopped, paused, or every 5 switches |
| 🖥 Live Dashboard | Refreshes every 5 seconds showing switches, uptime, battery, and status |

---

## Requirements

- Windows 10 or 11
- PowerShell 5.1 or later (pre-installed on Windows)
- No additional installs needed

---

## How to Run

1. Save the script as `tab_switcher.ps1`
2. Open PowerShell in the same folder
3. Run:

```powershell
powershell -ExecutionPolicy Bypass -File tab_switcher.ps1
```

Or right-click the file → **Run with PowerShell**

---

## Controls

| Key | Action |
|---|---|
| `P` | Pause / Resume switching |
| `Q` | Quit the script |

> Note: Key presses are checked after each sleep cycle, so it may take up to 30 seconds to respond.

---

## Configuration

Edit these variables at the top of the script to customize behavior:

```powershell
$intervalSeconds    = 30   # How often to switch windows (in seconds)
$idleThreshold      = 10   # Seconds of inactivity before switching
$batteryThreshold   = 20   # Pause when battery is below this percentage
$activeHoursStart   = 8    # Start hour (8 = 8:00 AM)
$activeHoursEnd     = 22   # End hour (22 = 10:00 PM)
```

---

## Dashboard

The live dashboard refreshes every 5 seconds and displays:

```
========================================
      Smart Tab Switcher  v3.0
========================================
 Status    : Running
 Switches  : 12
 Skipped   : 3
 Uptime    : 0h 6m 10s
 Battery   : [Charging] 91%
 Schedule  : 8AM - 10PM
 Interval  : Every 30 seconds
========================================
  Q = Quit  |  P = Pause/Resume
========================================
```

---

## Log File

All activity is saved to `tab_switcher_log.txt` in the same folder as the script.

Example log entries:
```
[2025-04-30 08:00:01 AM] === Tab Switcher v3.0 Started ===
[2025-04-30 08:00:31 AM] Switched tab #1 (idle: 25.3s | battery: 91%)
[2025-04-30 08:01:01 AM] Fullscreen detected, skipping switch
[2025-04-30 08:05:00 AM] Low battery (19%), skipping switch
[2025-04-30 08:10:00 AM] === Stopped | Switches: 12 | Skipped: 3 ===
```

To view the log anytime:
```powershell
cat tab_switcher_log.txt
```

---

## How It Works

1. Script starts and shows the live dashboard
2. Every second it checks for key presses (`P` or `Q`)
3. Every 30 seconds it runs through these checks **in order**:
   - Are we within the scheduled hours?
   - Is the battery above the threshold?
   - Is a fullscreen app active?
   - Has the user been idle long enough?
4. If all checks pass → it sends `Alt+ESC` to switch to the next window
5. Dashboard refreshes, log is updated, and the cycle repeats

---

## Version History

| Version | Changes |
|---|---|
| v1.0 | Basic `Alt+Tab` every 60 seconds |
| v2.0 | Added idle detection, schedule, pause/resume, colored output, log file, toast notifications |
| v3.0 | Added live dashboard, fullscreen detection, battery saver, skip counter, uptime tracker |

---

## Author

Built by Japhet — Personal Projects / Idle