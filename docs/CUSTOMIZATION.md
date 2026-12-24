# Customization, Settings & Architecture

## Themes (`themes/`)

Palette, metric, and typography tokens live in:

- [themes/dark.json](../themes/dark.json) — Material Dark (`#141218` surface, `#211F26` container, `#D0BCFF` primary)
- [themes/light.json](../themes/light.json) — Material Light (`#FEF7FF` surface, `#F3EDF7` container, `#6750A4` primary)

[Theme.qml](../modules/Theme.qml) loads the active JSON file with `FileView { watchChanges: true }`, so saved edits reload live without restarting Rushell. Switch modes at any time with:

```bash
rushell ipc call theme toggle
rushell ipc call theme setMode "dark"   # or "light"
```

Key metrics defined in both theme files:

```json
"metrics": {
  "barHeight": 38,
  "cornerRadius": 12,
  "frameEdgeWidth": 10,
  "frameRadius": 18,
  "padding": 8,
  "spacing": 8
}
```

## Weather Location

[Weather.qml](../modules/Weather.qml) fetches JSON data from `wttr.in` using `curl`.

- Set a city: `rushell ipc call weather setLocation "London"`
- Revert to IP geolocation: `rushell ipc call weather clearLocation`
- Stored at: `~/.cache/rushell/weather_location`

## Settings Window & Component Discovery

Open Settings via `rushell ipc call rushell openSettings` or `/usr/share/applications/rushell-settings.desktop`.

Core pages in [modules/settings/pages/](../modules/settings/pages/):

- `GeneralPage.qml` — General shell preferences (`~/.config/rushell/general/settings.json`)
- `AppearancePage.qml` — Theme mode and visual appearance
- `WallpaperPage.qml` — Wallpaper directory and `awww` transition style
- `ServicesPage.qml` — Status and start/stop/enable controls for `rushell-supervisor` daemons
- `AboutPage.qml` — Version, discovery mode, and loaded optional components

[ComponentRegistry.qml](../modules/ComponentRegistry.qml) scans `/usr/share/rushell/` (packaged) or `modules/` (source checkout) at startup for `manifest.json` descriptors and registers any installed optional component's settings page automatically.

## Optional Modules (Git Submodules)

Defined in [.gitmodules](../.gitmodules):

| Path | Upstream Repo | Arch Package | Manifest ID |
| :--- | :--- | :--- | :--- |
| `modules/files` | `Rushell-files` | `rushell-files` | `files` |
| `modules/quickshare` | `Rushell-quickshare` | `rushell-files` (daemon) | — |
| `modules/screentime` | `Rushell-watcher` | `rushell-watcher` | `watcher` |
| `modules/tasks` | `Rushell-tasks` | `rushell-tasks` | `tasks` |
| `modules/miner` | `Rushell-miner` | `rushell-miner` | `miner` |

## Turbo Mode (HP-WMI Fan Control)

The **Turbo** toggle in [ActionCenter.qml](../modules/notifications/ActionCenter.qml) reads and writes `/sys/devices/platform/hp-wmi/hwmon/hwmon*/pwm1_enable` (`0` = max speed, `2` = auto), falling back from direct write to passwordless `sudo` to `pkexec`.

To allow direct writes without a password prompt on supported HP laptops:

```bash
sudo tee /etc/udev/rules.d/99-hp-wmi.rules << 'EOF'
ACTION=="add|change", SUBSYSTEM=="hwmon", ATTR{name}=="hp-wmi", RUN+="/bin/chmod 0666 /sys/devices/platform/hp-wmi/hwmon/%k/pwm1_enable"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger
```

## User Directories

Created automatically on launch by [scripts/rushell](../scripts/rushell):

- `~/.config/rushell/` — Config (`general/settings.json`, `services.json`, plus per-module subdirectories)
- `~/.local/share/rushell/` — Persistent data (e.g. `screentime.db`)
- `~/.local/state/rushell/` — UI state (e.g. `recent_apps.json`)
- `~/.cache/rushell/` — Weather location cache (`weather_location`)
- `~/Pictures/Wallpapers/` — Source directory watched by `WallpaperPicker.qml`
- `~/Pictures/Screenshots/` — Output directory for `hyprshot`
- `~/Videos/Recordings/` — Output directory for `gpu-screen-recorder`

## Repository Structure

```text
Rushell/
├── shell.qml                   # ShellRoot, IPC handlers, GlobalShortcuts, IdleMonitor
├── run.sh                      # Local source-checkout runner
├── PKGBUILD / rushell.install  # Arch package definition and install hooks
├── hypr/                       # hyprland.lua and rushell.lua templates
├── scripts/                    # rushell, rushell-supervisor, rushell-hypr-setup.sh, rushell-repo.sh, files
├── themes/                     # dark.json, light.json
├── packaging/                  # desktop entries, AUR PKGBUILD, rushell-files PKGBUILD
├── docs/                       # Documentation and assets
└── modules/
    ├── Theme.qml, Weather.qml, ComponentRegistry.qml
    ├── bar/                    # Top bar pills, workspaces, clock, battery, tray
    ├── shell/                  # ShellFrame, panels, launcher, media/privacy monitors, OSK, power dialog
    ├── notifications/          # ActionCenter, NotificationButton, NotificationPopup
    ├── lockscreen/             # LockScreen (PAM + Idle/Sleep lock) and LooiEyes
    ├── wallpaper/              # Wallpaper (awww) and WallpaperPicker (inotifywait)
    ├── settings/               # SettingsWindow and core pages (incl. ServicesPage)
    └── files/, quickshare/, screentime/, tasks/, miner/   # Git submodules
```
