# Dependencies & Binary Mapping

Rushell targets Arch Linux running Hyprland. Core runtime dependencies are defined in [PKGBUILD](../PKGBUILD) and [packaging/aur/PKGBUILD](../packaging/aur/PKGBUILD).

## Core Runtime Packages (`depends`)

```bash
sudo pacman -S --needed \
    quickshell \
    hyprland \
    python \
    bash \
    pipewire \
    pipewire-pulse \
    wireplumber \
    inotify-tools \
    procps-ng \
    psmisc \
    pciutils \
    curl \
    glib2 \
    ttf-font-nerd
```

> **Package name notes**
> - `quickshell` in `PKGBUILD` can be satisfied by either `quickshell` or AUR `quickshell-git`.
> - `ttf-font-nerd` in `PKGBUILD` is a virtual package provided by Nerd Font packages such as `ttf-nerd-fonts-symbols`.
> - `pipewire` is pulled in transitively by `pipewire-pulse` in `PKGBUILD`, and is listed explicitly above because `PrivacyMonitor.qml` calls `pw-dump` directly.
> - `glib2` provides `gdbus`, used by `LockScreen.qml` to monitor `org.freedesktop.login1` `PrepareForSleep`.

## Optional Packages (`optdepends`)

```bash
# Optional Rushell module packages (from the rushell pacman repository)
sudo pacman -S --needed rushell-files rushell-miner rushell-watcher rushell-tasks

# Optional system utilities and fonts
sudo pacman -S --needed \
    awww \
    gpu-screen-recorder \
    hyprshot \
    wtype \
    networkmanager \
    bluez \
    bluez-utils \
    upower \
    polkit \
    python-requests \
    libnotify \
    xdg-utils \
    noto-fonts \
    noto-fonts-cjk \
    ttf-roboto
```

> **Notes**
> - `awww` may be installed from AUR as `awww-git` depending on repository availability.
> - `wtype` is invoked by [OnScreenKeyboard.qml](../modules/shell/OnScreenKeyboard.qml) for key and emoji input. It is not yet listed in `PKGBUILD`, so install it manually if you use the on-screen keyboard.
> - `bluez-utils`, `noto-fonts-cjk`, and `ttf-roboto` are recommended extras outside `PKGBUILD`'s `optdepends`.

## Binary-to-Package Reference

Every external command invoked by the core shell or its optional modules maps to these packages:

| Command | Package | Used By | Purpose |
| :--- | :--- | :--- | :--- |
| `quickshell` | `quickshell` / `quickshell-git` | [run.sh](../run.sh), [scripts/rushell](../scripts/rushell) | Shell runtime and IPC |
| `hyprctl` | `hyprland` | [OnScreenKeyboard.qml](../modules/shell/OnScreenKeyboard.qml), [screentime_daemon.py](../modules/screentime/screentime_daemon.py) | Active window and client queries |
| `parec` | `pipewire-pulse` | [MediaMonitor.qml](../modules/shell/MediaMonitor.qml) | Default sink monitor capture for the 16-band spectrum analyzer |
| `pactl` | `pipewire-pulse` | [MediaMonitor.qml](../modules/shell/MediaMonitor.qml), [PrivacyMonitor.qml](../modules/shell/PrivacyMonitor.qml), [shell.qml](../shell.qml) | Default sink lookup, active video sink detection, mic source muting |
| `wpctl` | `wireplumber` | [PrivacyMonitor.qml](../modules/shell/PrivacyMonitor.qml), [hypr/hyprland.lua](../hypr/hyprland.lua) | Audio source mute status and volume keys |
| `pw-dump` | `pipewire` | [PrivacyMonitor.qml](../modules/shell/PrivacyMonitor.qml) | PipeWire node inspection for active mic/camera apps |
| `fuser` | `psmisc` | [PrivacyMonitor.qml](../modules/shell/PrivacyMonitor.qml) | Detects PIDs holding `/dev/video*` |
| `lspci` | `pciutils` | [SystemMonitorPanel.qml](../modules/shell/SystemMonitorPanel.qml) | GPU model name detection |
| `pgrep`, `pkill` | `procps-ng` | [shell.qml](../shell.qml) | Screen recording process tracking and stop signal |
| `inotifywait` | `inotify-tools` | [WallpaperPicker.qml](../modules/wallpaper/WallpaperPicker.qml) | Live watching of `~/Pictures/Wallpapers` |
| `curl` | `curl` | [Weather.qml](../modules/Weather.qml) | Weather fetches from `wttr.in` |
| `gdbus` | `glib2` | [LockScreen.qml](../modules/lockscreen/LockScreen.qml) | Auto-lock on `PrepareForSleep(true)` |
| `systemctl` | `systemd` | [PowerDialog.qml](../modules/shell/PowerDialog.qml) | Shutdown, reboot, and suspend actions |
| `pkexec` | `polkit` | [ActionCenter.qml](../modules/notifications/ActionCenter.qml), [PrivacyMonitor.qml](../modules/shell/PrivacyMonitor.qml) | Privilege elevation fallback for fan and camera toggles |
| `awww`, `awww-daemon` | `awww` / `awww-git` | [Wallpaper.qml](../modules/wallpaper/Wallpaper.qml) | Animated wallpaper daemon and transitions |
| `gpu-screen-recorder` | `gpu-screen-recorder` | [shell.qml](../shell.qml) | 60 FPS screen recording from Action Center or keybind |
| `hyprshot` | `hyprshot` | [hypr/rushell.lua](../hypr/rushell.lua) | Frozen-region screenshot capture |
| `wtype` | `wtype` | [OnScreenKeyboard.qml](../modules/shell/OnScreenKeyboard.qml) | Wayland virtual typing for on-screen keyboard and emoji picker |
| `notify-send` | `libnotify` | [google_tasks.py](../modules/tasks/google_tasks.py), [QuickShareService.qml](../modules/quickshare/QuickShareService.qml) | Desktop notifications for reminders and transfers |
| `xdg-open` | `xdg-utils` | [google_tasks.py](../modules/tasks/google_tasks.py) | Opens browser during Google OAuth sign-in |
| `python3` | `python` | [scripts/rushell](../scripts/rushell), [scripts/rushell-supervisor](../scripts/rushell-supervisor), [MediaMonitor.qml](../modules/shell/MediaMonitor.qml) | Supervisor, spectrum DSP, and module daemons |

## Build Dependencies (Optional Submodules)

- **Rushell Files (`modules/files`, `rushell-files`)**: Rust 1.88+ (2024 edition) and a C linker (`cc`/`gcc`/`clang`). See [FILES.md](FILES.md).
- **Arch packaging**: `makepkg` (`pacman` / `base-devel`). See [PACKAGING.md](PACKAGING.md) and [ARCH_REPO.md](ARCH_REPO.md).
