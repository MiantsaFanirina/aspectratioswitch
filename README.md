# Cemu Auto Aspect Ratio Watcher

Lightweight background watcher for Windows. It detects the primary display's physical resolution and updates Cemu's Breath of the Wild Graphics pack automatically.

## Files
- `AutoAspectWatcher.ps1` - watcher script.
- `Install.ps1` - one-click installer (Task Scheduler).
- `Uninstall.ps1` - removes the scheduled task.

## Install
1. Run `Install.ps1` as Administrator.
2. The task `CemuAutoAspectWatcher` starts at logon and runs hidden.

## Configure CemuDataPath
Edit the top of `AutoAspectWatcher.ps1`:
```powershell
$CemuDataPath = "%appdata%\Cemu"
```
Change if your Cemu data folder is elsewhere. Default matches `%appdata%\Cemu`.

## Optional logging
Set:
```powershell
$EnableLogging = $true
```
Log file: `%appdata%\Cemu\auto_aspect.log` (rolling, max ~1 MB).

## How it works
- DPI awareness is set to Per-Monitor V2 before any display query.
- Physical resolution is read via `EnumDisplaySettings` (not DPI-virtualized `Screen` bounds).
- Aspect ratio is computed as `Round(width / height, 4)`; reduced integer ratio for the preset.
- `rules.txt` is rebuilt from `rules_backup.txt` each update; an `Auto-Detected Display` preset is inserted/updated.
- `$showUltrawideOptions:int` is always set to `1`.
- `$ultrawideHUDMode:int` is `1` only when the display is wider than 16:9; otherwise `0`.
- `settings.xml` is updated with an XML parser: Aspect Ratio preset becomes `Auto-Detected Display`, Resolution preset becomes the matching `WxH` preset when one exists, and `FullscreenScaling` becomes `0`.
- If `Cemu.exe` is running, updates are queued and applied after Cemu closes.
- One-time backups: `rules.txt.bak`, `settings.xml.bak`.

## Verify DPI awareness
With logging enabled, check `auto_aspect.log`. The detected resolution should match the monitor's physical resolution (e.g. 2560x1600 on a 150%-scaled display), not the virtualized value.

## Verify active preset
In Cemu, open the Breath of the Wild Graphics pack. The Aspect Ratio preset should show `Auto-Detected Display`, with width/height matching the display.

## Troubleshooting
- Access denied on install: run `Install.ps1` as Administrator.
- `rules_backup.txt not found`: ensure the Graphics pack is installed at the configured path.
- No updates while Cemu is open: expected; updates apply after Cemu closes.
- Watcher not running: check Task Scheduler for `CemuAutoAspectWatcher`.
