<div align="center">

<h1>Rushell</h1>

<p>A modular Wayland desktop shell built with Quickshell for Hyprland.</p>

<p>
  <img src="https://img.shields.io/badge/Platform-Arch%20Linux-D0BCFF?style=for-the-badge&labelColor=211F26" alt="Platform: Arch Linux" />
  <img src="https://img.shields.io/badge/Compositor-Hyprland-D0BCFF?style=for-the-badge&labelColor=211F26" alt="Compositor: Hyprland" />
  <img src="https://img.shields.io/badge/Runtime-Quickshell-D0BCFF?style=for-the-badge&labelColor=211F26" alt="Runtime: Quickshell" />
  <img src="https://img.shields.io/badge/Version-0.1.0-D0BCFF?style=for-the-badge&labelColor=211F26" alt="Version: 0.1.0" />
</p>

<p>
  <a href="#features">Features</a> ·
  <a href="#quick-start">Quick Start</a> ·
  <a href="#gallery">Gallery</a> ·
  <a href="#keybindings">Keybindings</a> ·
  <a href="#documentation">Docs</a> ·
  <a href="#acknowledgments-and-license">License</a>
</p>

<img src="docs/assets/hero-desktop.jpg" alt="Rushell desktop overview showing the rounded hollow screen-edge frame, top bar pills, and bottom audio pulse bar" width="100%" />

</div>

---

## Features

- **Screen-edge frame and ambient cues** — Wraps your display in a thin rounded frame with pointer pass-through so clicks reach your windows unobstructed. Edge glow reacts to charging, low battery (below 20%), sustained CPU/RAM/thermal load, and special workspaces.
- **Unified top bar and Action Center** — Combines power menu, paginated workspaces, clock, screen-recording indicator, camera/mic pocket, Screen Time total, battery, system tray, and notifications. Slide out the right edge for notification history plus Turbo, DND, Focus, Record, Quick Share, and Keep Awake toggles.
- **Translucent glass launcher and keyboard** — Search and launch applications with fuzzy matching, recent-app sorting, and grid or list views, paired with an on-screen keyboard and emoji picker (`wtype`).
- **Live privacy and media controls** — Shows which apps are accessing your camera (`/dev/video*`) or microphone (PipeWire) in a top-center notch, and reveals an MPRIS media controller with a 16-band audio spectrum visualizer from the bottom edge.
- **System monitor, connectivity, and wallpapers** — Tracks CPU/RAM/GPU usage, thermals, and network throughput; manages Wi-Fi and Bluetooth (with auto-resume on connect); and browses wallpapers with live folder watching and `awww` transitions.
- **Lock screen, theming, and optional modules** — PAM session lock with idle and sleep auto-lock, animated eyes, and media controls; live-reloaded Material 3 dark/light JSON themes; and pluggable modules for Screen Time, Google Tasks, file management (Maia), Quick Share, and solo mining.

---

## Quick Start

### Arch Linux (pacman repository)

Verify the published key fingerprint on the [repository index](https://rudraksha007.github.io/Rushell/), add the key and repository, then install:

```bash
curl -fsSL https://rudraksha007.github.io/Rushell/repo/rushell.gpg | sudo pacman-key --add -
# Compare the fingerprint with https://rudraksha007.github.io/Rushell/ before confirming
sudo pacman-key --lsign-key "$(curl -fsSL https://rudraksha007.github.io/Rushell/repo/rushell.gpg | gpg --show-keys --with-colons | awk -F: '/^fpr:/ {print $10; exit}')"

sudo tee -a /etc/pacman.conf <<'EOF'

[rushell]
SigLevel = Required DatabaseOptional
Server = https://rudraksha007.github.io/Rushell/repo/$arch
EOF

sudo pacman -Syu rushell
sudo pacman -S rushell-files rushell-miner rushell-watcher rushell-tasks  # optional modules
rushell setup-hypr
```

### Run from source (with submodules)

```bash
git clone --recurse-submodules https://github.com/rudraksha007/Rushell.git
cd Rushell
./run.sh
```

See [docs/DEPENDENCIES.md](docs/DEPENDENCIES.md) for required and optional packages before launching from source.

---

## Gallery

> *Gallery visuals are clean mockups generated from the shell's theme and captures to avoid exposing personal data, except the System Monitor capture.*

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/assets/gallery-launcher.jpg" alt="Rushell translucent glass app launcher in grid mode showing a search bar and 4x3 application grid" width="100%" /><br /><b>App Launcher</b></td>
    <td align="center" width="50%"><img src="docs/assets/gallery-action-center.jpg" alt="Rushell Action Center slide-out drawer showing notifications and six quick action toggles" width="100%" /><br /><b>Action Center</b></td>
  </tr>
  <tr>
    <td align="center" width="50%"><img src="docs/assets/gallery-screentime.jpg" alt="Rushell Screen Time dashboard showing a monthly calendar, range buttons, stacked bar, and expandable app tree" width="100%" /><br /><b>Screen Time Dashboard</b></td>
    <td align="center" width="50%"><img src="docs/assets/gallery-lockscreen.jpg" alt="Rushell Wayland lock screen with glowing robot eyes, clock, weather pill, password field, and media controls" width="100%" /><br /><b>Session Lock Screen</b></td>
  </tr>
</table>

<details>
<summary>More views</summary>

<table>
  <tr>
    <td align="center" width="50%"><img src="docs/assets/detail-media-privacy.jpg" alt="Rushell top privacy notch showing active microphone usage and bottom expanded media controller with 16-band spectrum" width="100%" /><br /><b>Privacy Notch and Media Controller</b></td>
    <td align="center" width="50%"><img src="docs/assets/detail-connectivity.jpg" alt="Rushell Wi-Fi and Bluetooth dropdown panels displayed side by side" width="100%" /><br /><b>Wi-Fi and Bluetooth Panels</b></td>
  </tr>
  <tr>
    <td align="center" width="50%"><img src="docs/assets/detail-wallpaper-picker.jpg" alt="Rushell floating wallpaper picker showing a 3x3 grid of desktop wallpaper thumbnails" width="100%" /><br /><b>Wallpaper Picker</b></td>
    <td align="center" width="50%"><img src="docs/screenshots/system-monitor.png" alt="Rushell System Monitor HUD showing CPU and GPU temperatures, network speeds, and vertical usage meters" width="100%" /><br /><b>System Monitor HUD</b></td>
  </tr>
</table>

</details>

---

## Keybindings

Default bindings defined in [hypr/rushell.lua](hypr/rushell.lua):

| Shortcut | Trigger | Action |
| :--- | :--- | :--- |
| `SUPER + SUPER_L` / `SUPER + Space` | Release / Press | Toggle app launcher |
| `SUPER + Escape` | Press | Toggle power options dialog |
| `SUPER + L` | Press | Lock session |
| `SUPER + ALT + S` | Press | Toggle Screen Time dashboard |
| `SUPER + ALT + W` / `XF86Launch2` | Press | Toggle wallpaper picker |
| `SUPER + ALT + T` | Press | Toggle dark / light theme |
| `SUPER + ALT + G` | Press | Toggle Google Tasks overlay |
| `SUPER + ALT + K` / `XF86Calculator` | Press | Toggle on-screen keyboard |
| `SUPER + ALT + R` / `SUPER + Print` | Press | Toggle screen recording |
| `Print` | Press | Region screenshot to `~/Pictures/Screenshots` (`hyprshot`) |

Starter window, workspace, and media bindings are in [hypr/hyprland.lua](hypr/hyprland.lua).

---

## Documentation

- [Dependencies & Binary Mapping](docs/DEPENDENCIES.md) — Core/optional packages and command-to-package lookup
- [Hyprland Setup](docs/HYPRLAND.md) — Lua integration, override order, compositor/layer rules, and starter binds
- [CLI, IPC & Shortcuts](docs/IPC.md) — `rushell` CLI, all IPC targets, `GlobalShortcut` names, and supervisor control
- [Customization & Architecture](docs/CUSTOMIZATION.md) — Themes, weather, Settings pages, submodules, and HP-WMI fan rule
- [Troubleshooting](docs/TROUBLESHOOTING.md) — PAM, audio spectrum, recording, wallpapers, `wtype`, and camera toggle
- [Arch Packaging](docs/PACKAGING.md) · [Pacman Repository](docs/ARCH_REPO.md) · [Files (Maia) Integration](docs/FILES.md)

---

## Acknowledgments and License

Built with [Quickshell](https://outfoxxed.me/quickshell/), [Hyprland](https://hyprland.org/), [Nerd Fonts](https://www.nerdfonts.com/), [wttr.in](https://github.com/chubin/wttr.in), and [gpu-screen-recorder](https://git.dec05eba.com/gpu-screen-recorder/about/).

**License:** No root `LICENSE` file is included in this repository yet (`PKGBUILD` declares `LicenseRef-custom`). Submodule `modules/files` (Maia fork) is licensed separately under `GPL-3.0-or-later`.
