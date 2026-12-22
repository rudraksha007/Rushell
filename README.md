# Rushell (Rushell Desktop Shell)

<div align="center">

![Wayland](https://img.shields.io/badge/Wayland-Hyprland-blue?style=for-the-badge&logo=wayland&logoColor=white)
![Engine](https://img.shields.io/badge/Built%20With-Quickshell-ff69b4?style=for-the-badge&logo=qt&logoColor=white)
![Design](https://img.shields.io/badge/Design-Material%203%20%2B%20Liquid%20Glass-purple?style=for-the-badge)
![Status](https://img.shields.io/badge/Status-Active%20Development-success?style=for-the-badge)
![Arch Linux](https://img.shields.io/badge/Platform-Arch%20Linux-1793d1?style=for-the-badge&logo=archlinux&logoColor=white)

<br/>

**A fast, fluid, and modular next-generation desktop shell for Wayland / Hyprland.**  
_Crafted with [Quickshell](https://outfoxxed.me/quickshell/), featuring a screen-edge hollow frame, liquid glass aesthetic, real-time hardware telemetry HUD, hardware notch privacy monitoring, real-time 16-band audio spectrum analyzer, PAM session lock screen, and deep IPC controls._

<br/>

<!-- SCREENSHOT: Main Desktop Overview (Hollow Screen Frame, Top Bar, Desktop Clock, Dynamic Ambient Glow) -->
<!-- PLACEHOLDER: Add your desktop screenshot below showing the complete desktop shell with the top bar, wallpaper, and desktop clock -->
<!-- Recommended view: Empty desktop with wallpaper, showing the top bar, bottom desktop clock widget, and subtle outer frame -->

![Rushell Desktop Overview](docs/screenshots/desktop-overview.png)
_Figure 1: Desktop Overview featuring the hollow screen-edge frame, floating top bar pills, and bottom desktop clock widget._

</div>

---

## Table of Contents

- [Overview](#overview)
- [Visual Showcase & Screenshots](#visual-showcase--screenshots)
- [Key Features](#key-features)
  - [Screen-Edge Hollow Frame (`ShellFrame`)](#1-screen-edge-hollow-frame-shellframe)
  - [Floating Top Bar Panel (`BarContent`)](#2-floating-top-bar-panel-barcontent)
  - [Liquid Glass App Launcher (`AppLauncher`)](#3-liquid-glass-app-launcher-applauncher)
  - [Screen Time Tracker & Analytics Dashboard (`ScreenTime`)](#4-screen-time-tracker--analytics-dashboard-screentime)
  - [Glassmorphic Power Options Dialog (`PowerDialog`)](#5-glassmorphic-power-options-dialog-powerdialog)
  - [Desktop Clock & Weather Engine (`Clock` & `Weather`)](#6-desktop-clock--weather-engine-clock--weather)
  - [Slide-Out Action Center (`ActionCenter`)](#7-slide-out-action-center-actioncenter)
  - [Hardware Telemetry & System Monitor HUD (`SystemMonitorPanel`)](#8-hardware-telemetry--system-monitor-hud-systemmonitorpanel)
  - [Dynamic Privacy Notch & Sensor Monitor (`PrivacyMonitor`)](#9-dynamic-privacy-notch--sensor-monitor-privacymonitor)
  - [Audio Spectrum Pulse & Media Controller (`MediaMonitor`)](#10-audio-spectrum-pulse--media-controller-mediamonitor)
  - [Wayland Session Lock Screen (`LockScreen`)](#11-wayland-session-lock-screen-lockscreen)
  - [Floating Wallpaper Picker (`WallpaperPicker`)](#12-floating-wallpaper-picker-wallpaperpicker)
  - [Wi-Fi & Bluetooth Panels (`WifiPanel` & `BluetoothPanel`)](#13-wi-fi--bluetooth-panels-wifipanel--bluetoothpanel)
  - [Material Design 3 Theming Engine (`Theme`)](#14-material-design-3-theming-engine-theme)
- [Architecture & Project Structure](#architecture--project-structure)
- [Dependencies & Prerequisites](#dependencies--prerequisites)
- [Installation & Setup](#installation--setup)
- [Hyprland Integration](#hyprland-integration)
- [Inter-Process Communication (IPC) Reference](#inter-process-communication-ipc-reference)
- [Customization & Configuration](#customization--configuration)
  - [Color Palette & Tokens](#color-palette--tokens)
  - [Weather Location Configuration](#weather-location-configuration)
  - [Turbo Mode (HP-WMI Fan Boost) Permissions](#turbo-mode-hp-wmi-fan-boost-permissions)
  - [User Avatar Customization](#user-avatar-customization)
- [Troubleshooting & FAQ](#troubleshooting--faq)
- [License & Acknowledgments](#license--acknowledgments)

---

## Overview

**Rushell** is not just another status bar—it is a complete, reactive Wayland desktop environment shell designed specifically for modern Hyprland workflows.

Traditional Linux panels run as separate disconnected bars or widgets. Rushell reimagines the desktop as a unified, continuous canvas:

- **Hollow Frame Geometry**: Rather than occluding windows with a rigid top panel, Rushell wraps the screen in a smooth outer-square, inner-rounded hollow frame rendered via hardware-accelerated QtQuick Shape paths. Input is strictly masked so pointer clicks seamlessly pass through to your tiled Hyprland windows and wallpaper.
- **Dynamic Geometric Protrusions**: Sub-modules—such as the top-middle Privacy Notch, top-right dropdowns, bottom-middle media player, bottom-right alerts, and right-edge Action Center—physically morph and animate directly out of the frame’s geometry.
- **Ambient Peripheral Feedback**: The frame itself functions as an ambient notification display. It glows or pulses softly to communicate battery states (charging pulse, low battery red glow), scratchpad / special workspace presence (warm golden tint), or critical hardware thresholds.
- **Zero-Bloat Performance**: Built on Quickshell's lightweight native C++ / QML engine with asynchronous IPC processes, direct Linux sysfs reads, PipeWire native hooks, and hardware-accelerated rendering.

---

## Visual Showcase & Screenshots

> **Note for Contributors / Customizers:** Place your screenshots in `docs/screenshots/` matching the filenames below.

<table align="center">
  <tr>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Liquid Glass App Launcher (Grid View) -->
      <!-- PLACEHOLDER: Open the app launcher (Win + Space or quickshell ipc call launcher toggle) in Grid Mode -->
      <img src="docs/screenshots/launcher-grid.png" alt="App Launcher (Grid Mode)" width="100%"/>
      <br/>
      <b>Liquid Glass App Launcher (Grid Mode)</b>
      <br/>
      <i>macOS Launchpad-style application grid with live fuzzy search.</i>
    </td>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Liquid Glass App Launcher (List View) -->
      <!-- PLACEHOLDER: Open the app launcher and toggle the top-right view button to List Mode -->
      <img src="docs/screenshots/launcher-list.png" alt="App Launcher (List Mode)" width="100%"/>
      <br/>
      <b>Liquid Glass App Launcher (List Mode)</b>
      <br/>
      <i>Spotlight / Raycast-style list with generic category descriptions.</i>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Action Center & Quick Settings Drawer -->
      <!-- PLACEHOLDER: Click the notification bell on the top bar or trigger the Action Center -->
      <img src="docs/screenshots/action-center.png" alt="Action Center Drawer" width="100%"/>
      <br/>
      <b>Action Center & Quick Settings Drawer</b>
      <br/>
      <i>Slide-out notification log + Turbo, DND, Focus, Record & Screenshot toggles.</i>
    </td>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Hardware Telemetry HUD & System Monitor Panel -->
      <!-- PLACEHOLDER: Click the CPU/Chip icon on the top bar to open the System Monitor dropdown -->
      <img src="docs/screenshots/system-monitor.png" alt="System Monitor HUD" width="100%"/>
      <br/>
      <b>Hardware Telemetry HUD (Sysmon)</b>
      <br/>
      <i>CPU/GPU thermals, network bandwidth, and vertical usage meters.</i>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Dynamic Privacy Notch & Active Privacy Panel -->
      <!-- PLACEHOLDER: Start camera/mic (e.g. ffmpeg or browser call) to capture the animated notch and panel -->
      <img src="docs/screenshots/privacy-notch.png" alt="Dynamic Privacy Notch" width="100%"/>
      <br/>
      <b>Dynamic Privacy Notch & Panel</b>
      <br/>
      <i>Hardware indicator showing active camera and microphone consumers.</i>
    </td>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Audio-Reactive Spectrum Bar & Expanded Media OSD -->
      <!-- PLACEHOLDER: Play music (Spotify / mpv) and hover over the bottom center edge -->
      <img src="docs/screenshots/media-panel.png" alt="Media Controller with Spectrum" width="100%"/>
      <br/>
      <b>Audio Spectrum & Media Controller</b>
      <br/>
      <i>Real-time 16-band Goertzel spectrum visualizer + MPRIS playback controls.</i>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Wayland Session Lock Screen -->
      <!-- PLACEHOLDER: Lock session via quickshell ipc call lockscreen lock and take a screenshot -->
      <img src="docs/screenshots/lockscreen.png" alt="Wayland Session Lock Screen" width="100%"/>
      <br/>
      <b>Wayland Session Lock Screen</b>
      <br/>
      <i>PAM authentication, user avatar, clock, weather pill, and scrubbable media seek bar.</i>
    </td>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Floating Wallpaper Picker Dialog -->
      <!-- PLACEHOLDER: Trigger wallpaper picker (quickshell ipc call wallpaper toggle) showing the 3-column grid -->
      <img src="docs/screenshots/wallpaper-picker.png" alt="Wallpaper Picker Dialog" width="100%"/>
      <br/>
      <b>Floating Wallpaper Picker</b>
      <br/>
      <i>3-column thumbnail grid with inotify directory watching and awww transitions.</i>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Native Wi-Fi Control Panel -->
      <img src="docs/screenshots/wifi-panel.png" alt="Wi-Fi Dropdown Panel" width="100%"/>
      <br/>
      <b>Native Wi-Fi Control Panel</b>
      <br/>
      <i>Interactive network scanner, inline WPA/WPA2 password prompt, and signal bars.</i>
    </td>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Native Bluetooth Control Panel -->
      <img src="docs/screenshots/bluetooth-panel.png" alt="Bluetooth Control Panel" width="100%"/>
      <br/>
      <b>Native Bluetooth Control Panel</b>
      <br/>
      <i>Device pairing, battery telemetry, and "Auto-Resume Media on Connect" toggle.</i>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Screen Time Quick-Access HUD Dialog -->
      <img src="docs/screenshots/screentime-dialog.png" alt="Screen Time Dropdown HUD" width="100%"/>
      <br/>
      <b>Screen Time Overview HUD</b>
      <br/>
      <i>Top bar dropdown with live session counter, stacked usage breakdown bar, and top apps.</i>
    </td>
    <td align="center" width="50%">
      <!-- SCREENSHOT: Screen Time Analytics Dashboard -->
      <img src="docs/screenshots/screentime-dashboard.png" alt="Screen Time Analytics Dashboard" width="100%"/>
      <br/>
      <b>Screen Time Analytics Dashboard</b>
      <br/>
      <i>Full-screen glassmorphic dashboard with date filters, nested app/tab trees, and split rules.</i>
    </td>
  </tr>
</table>

---

## Key Features

### 1. Screen-Edge Hollow Frame (`ShellFrame`)

The core architectural anchor of Rushell is the screen-edge hollow frame:

- **Mathematical Shape Masking**: Uses QtQuick Shapes (`ShapePath`, `PathLine`, `PathArc`, `CurveRenderer`) with `OddEvenFill` to create an outer rectangle aligned with display borders and an inner rounded cutout (`Theme.frameRadius = 18px`).
- **Pass-Through Input**: Built with Quickshell `Region` masking. Only the frame border, top bar, and active dropdowns capture mouse pointer events; the desktop center passes 100% of clicks and gestures to Hyprland windows and wallpaper.
- **Ambient Edge Glow Engine**:
  - **Charging Feedback**: Green rhythmic pulse when power is connected.
  - **Battery Low Warning**: Soft red border glow when battery drops below 20%.
  - **Critical Hardware Telemetry**: Red flashing pulse when CPU, RAM, or temperatures exceed sustained limits.
  - **Special Workspace Tint**: Subtle golden amber frame border whenever Hyprland switches to or toggles a special workspace / scratchpad (`special:*`).
- **Focus-Grab Auto Dismiss**: Built with `HyprlandFocusGrab` to immediately close active dropdowns or the Action Center when clicking outside.

### 2. Floating Top Bar Panel (`BarContent`)

Embedded seamlessly inside the top edge of the shell frame:

- **Far-Left Power Pill (`󰐥`)**: Direct access button to launch the full-screen glassmorphic power options dialog.
- **Dynamic Workspaces Pill (`Workspaces.qml`)**:
  - 5-workspace dynamic sliding window (1–5, 6–10, 11–15) mapped to the active workspace.
  - Elongated active workspace pill (`24px` width) with smooth cubic width and opacity animations.
  - Native dual-engine Hyprland dispatcher (supports both native Hyprland dispatch and Hyprland Lua plugins like `hl.dsp.focus`).
- **Centered macOS Glass Clock Pill (`ClockWidget.qml`)**:
  - Translucent pill displaying localized Date (`ddd, MMM d`), accent dot separator, and bold digital Time (`HH:mm`) via `SystemClock`.
- **Recording Indicator Pill**:
  - Appears automatically whenever `gpu-screen-recorder` is active. Features a pulsing red REC indicator and duration tracker. Click to immediately stop recording.
- **Privacy Pocket**:
  - Dual icons for Camera (`󰄀`) and Microphone (`󰍬`). Glows neon green whenever sensors are engaged by any application. Click to toggle the Privacy Monitor panel.
- **Screen Time Pill (`󰔟`)**:
  - Displays today's cumulative active screen time formatted dynamically (`Xh Ym` / `Xm`). Clicking toggles the Screen Time overview dropdown panel.
- **Unified Control Capsule**:
  - **System Monitor Button**: One-click toggle for the hardware stats HUD.
  - **Wi-Fi Button**: Dynamic signal strength icon (`󰤨`, `󰤥`, `󰤢`, `󰤟`) with status color.
  - **Bluetooth Button**: Status icon reflecting power, discovery, and connected device state (`󰂱`, `󰂯`, `󰂲`).
  - **Hardware Battery Glyph (`Battery.qml`)**: Custom geometric battery icon with animated fill level, charging lightning bolt, and percentage readout.
  - **StatusNotifierItem Tray (`Tray.qml`)**: Native SNI tray support with left-click activation, right-click context menu, and automatic filtering of redundant network manager applets (`nm-applet`).
  - **Notification Bell (`NotificationButton.qml`)**: Unread notification counter badge; toggles the slide-out Action Center.

### 3. Liquid Glass App Launcher (`AppLauncher`)

A clean, floating overlay launcher (`WlrLayer.Overlay`) inspired by macOS Spotlight and Launchpad:

- **Instant Search**: Real-time substring and fuzzy matching over application executable names, generic titles, and comments via `DesktopEntries.applications`.
- **MRU Recent Apps Frequency Sorting**:
  - Automatically records launched applications to `~/.local/state/rushell/recent_apps.json`.
  - Prioritizes most recently and frequently used apps at the top of the launcher grid and list before falling back to alphabetical order.
- **Dual Display Modes**:
  - **Grid Mode (Launchpad)**: High-resolution application icons with rounded borders and clean typography.
  - **List Mode (Alfred / Spotlight)**: Compact row layout with detailed application descriptions.
- **Full Keyboard Navigation**: Up / Down / Left / Right arrow navigation, Return to launch, Escape to dismiss.
- **Auto Sync**: Automatically tracks new `.desktop` files without requiring shell restarts.

### 4. Screen Time Tracker & Analytics Dashboard (`ScreenTime`)

<div align="center">

| Screen Time HUD Dropdown | Full Analytics Dashboard |
|:---:|:---:|
| ![Screen Time HUD](docs/screenshots/screentime-dialog.png) | ![Screen Time Dashboard](docs/screenshots/screentime-dashboard.png) |

</div>

A comprehensive, privacy-respecting active window telemetry daemon and analytics suite backed by a clean 2-table SQLite schema (`logs` and `rules`):

- **Lightweight Asynchronous Daemon (`screentime_daemon.py`)**:
  - Listens to Hyprland IPC events (`activewindowv2` and `windowtitlev2`) over `.socket2.sock` to capture both window focus switches and browser tab/title changes, logging unfocused periods as `"Desktop"`.
  - Immediately persists completed window/tab sessions as raw, unaggregated rows (`class`, `initial_title`, `title`, `start_ts`, `duration`) into the `logs` table at `~/.local/share/rushell/screentime.db`.
  - Serves live stats (combining historical SQLite `logs` + the currently active, unsaved session) and rule management commands over Unix domain socket `rushell-screentime.sock`.
- **Dynamic Two-Level Grouping & `< 10m` Bucketing**:
  - Evaluates user split `rules` first (promoting matching windows/websites/PWAs to their own top-level row), then falls back to `class` as top-level with trailing-browser-stripped segment extraction (after `-`, `—`, or `|`) for level-2 child items.
  - Automatically buckets non-promoted top-level apps under 10 minutes (`< 600s`) into an expandable `"Others"` row.
- **Quick-Access Screen Time HUD (`ScreenTimePanel`)**:
  - Polls today's live total (including the active session) every 5 seconds, renders a color-coded stacked usage bar and top-6 breakdown, and opens the full dashboard on click.
- **Full-Screen Glassmorphic Analytics Dashboard (`ScreenTimeDashboard`)**:
  - **Calendar-Based Per-Day Viewer**: Monthly calendar grid displaying each day's compact screen time total and activity bar, with month navigation, `Today` jump, and `< Prev` / `Next >` day stepping to inspect any individual day.
  - **Separate Aggregate Views**: Dedicated `7 Days` and `30 Days` aggregate buttons (independent of the daily calendar) rendering the dynamic two-level tree with expandable rows.
  - **One-Click "Promote" / "Unpromote"**: Promote any child item (such as `YouTube` under `firefox`) to its own top-level row—retroactively updating all historical logs—or unpromote it to merge back under its parent app.
  - **Manual "Add Rule" Form**: Create custom rules matching `match_class` (or `*`), `title` or `initial_title`, substring `pattern`, and `custom_label`, plus manage/delete active split rules.

### 5. Glassmorphic Power Options Dialog (`PowerDialog`)

Full-screen blurred session dialog (`WlrLayer.Overlay`, namespace `rushell-backdrop-power`):

- **Actions**: Shutdown (`systemctl poweroff`), Reboot (`systemctl reboot`), Sleep (`systemctl suspend`), and Cancel.
- **Safety First**: Defaults selection to "Cancel" to prevent accidental power-offs.
- **Complete Keyboard & Mouse Control**: Supports Left / Right / Tab arrow navigation, Enter / Return to confirm, Escape to cancel, and click outside the card to dismiss.

### 6. Desktop Clock & Weather Engine (`Clock` & `Weather`)

Rendered directly on `WlrLayer.Bottom`, positioned cleanly over your wallpaper behind open windows:

- **Bold Hero Typography**: Large numeric hours (`hh`), animated breathing colon separator (`:`), minutes (`mm`), seconds (`ss`), and AM/PM tag with tabular figure alignments (`tnum`).
- **Live Seconds Bar**: Real-time progress bar smoothly indicating progress through the current minute.
- **Reactive Weather Integration (`Weather.qml`)**:
  - Connects to the `wttr.in` JSON API over `curl`.
  - Maps weather codes to Nerd Font glyphs (sunny `󰖙`, cloudy `󰖐`, rain `󰖗`, thunderstorm `󰖓`, snow `󰖘`, fog `󰖑`).
  - Displays current temperature (°C), feels-like temperature, condition description, and location.
  - **Interactive Location Editor**: Click the weather text to open an inline editor. Enter any city name (e.g. `Tokyo`, `London`, `New York`) or clear it to use automatic IP geolocation. Saved persistently in `~/.cache/rushell/weather_location`.

### 7. Slide-Out Action Center (`ActionCenter`)

Expanding right-edge panel (`360px`) integrated into the shell frame geometry:

- **Notification Inbox**:
  - List of tracked desktop notifications with application icon, title, message body, and individual dismiss buttons (`✕`).
  - Supports interactive notification actions (click executes default action and dismisses notification).
  - Global "Clear All" button.
- **Quick Action Toggles**:
  - **󰈐 Turbo Mode**: Toggle HP-WMI fan profiles (`0 = Max Speed`, `2 = Auto`) with multi-tier privilege fallback (direct udev write, passwordless sudo, or pkexec).
  - **󰂛 Do Not Disturb (DND)**: Suppresses popup toast alerts while quietly retaining notifications in the history list.
  - **󰈈 Focus Mode**: Mutes the bottom audio spectrum visualizer for a distraction-free workspace.
  - **󰑊 Screen Record**: Starts GPU-accelerated 60 FPS screen recording via `gpu-screen-recorder` outputting to `~/Videos/Recordings/`.
  - **󰄀 Screenshot**: Triggers frozen-region screenshot capture via `hyprshot` outputting to `~/Pictures/Screenshots/`.
  - **󰅶 Keep Awake**: Inhibits idle locking via Wayland `IdleInhibitor` + `IdleMonitor` (also activates automatically when watching video in browsers or media players).

### 8. Hardware Telemetry & System Monitor HUD (`SystemMonitorPanel`)

Top-right expanding dropdown providing real-time hardware telemetry:

- **Hardware Autodetection**: Automatically reads CPU model name from `/proc/cpuinfo` and GPU model name via `lspci`.
- **Thermal Status Screen**: Color-coded CPU and GPU temperature meters (`<50°C` Green, `50–79°C` Yellow, `80°C+` Red) read directly from `/sys/class/hwmon/`.
- **Network Throughput Meter**: Real-time download and upload bandwidth in `KB/s` and `MB/s` calculated from `/proc/net/dev`.
- **Vertical Usage Pillars**:
  - Vertical fill meters for CPU, RAM, and GPU.
  - Interactive hover details displaying exact hardware models and detailed memory breakdown (`Used / Total GB`).
- **Threshold Alert Daemon (`ShellAlertMonitor.qml`)**:
  - Monitored continuously in the background.
  - Features sustained breach detection (requires 6s above 80% load or 70°C) and hysteresis recovery (10s normal before reset) to eliminate transient spike noise.
  - Automatically triggers the shell frame's ambient red glow on sustained critical load.

### 9. Dynamic Privacy Notch & Sensor Monitor (`PrivacyMonitor`)

- **Hardware Sniffing**: Inspects both V4L2 webcam consumers (`/dev/video*` via `fuser`) and PipeWire input nodes (`pw-dump`) every 1.5 seconds.
- **Smart Filtering**: Automatically filters out desktop monitor loopbacks and visualizers (e.g. `rushell-monitor`, `rushell-visualizer`) to eliminate false alarms.
- **Animated Privacy Notch**: The top-middle edge of the shell frame physically morphs downward into a sleek hardware notch with a glowing green indicator whenever an app begins recording.
- **Detailed Privacy Panel**: Dropdown panel displaying the exact process names currently using your Camera or Microphone.

### 10. Audio Spectrum Pulse & Media Controller (`MediaMonitor`)

- **MPRIS2 Integration**: Automatically tracks active media players (Spotify, Firefox, Chromium, mpv, VLC, etc.) via `Quickshell.Services.Mpris`.
- **Real-Time 16-Band Goertzel Spectrum Analyzer**:
  - Pipes raw audio from the default sink's monitor stream (`parec`) into an embedded Python DSP script.
  - Calculates RMS audio level and 16 target frequency bands (65 Hz to 7.2 kHz) with exponential smoothing.
- **Edge Audio Pulse Bar**: When media is playing, a thin accent bar flush with the bottom screen edge dynamically pulses and expands with live music rhythm.
- **Hover-Expanded Media Panel (`MediaPanel.qml`)**:
  - Hovering over the bottom pulse bar smoothly reveals the full media controller.
  - Background live 16-band spectrum visualizer.
  - Album artwork, track title, artist, album, and controls (Previous, Play/Pause, Next).

### 11. Wayland Session Lock Screen (`LockScreen`)

A full-featured Wayland session lock screen implementing `WlSessionLock` and `WlSessionLockSurface`:

- **PAM Authentication**: Secure user verification via `PamContext` (`system-auth`). Features animated shake feedback and error messages on incorrect credentials.
- **Idle Auto-Lock (`IdleMonitor` & `IdleInhibitor`)**: Uses Quickshell's Wayland `ext-idle-notify-v1` `IdleMonitor` (default `300s` / 5 minutes, respecting active media/fullscreen idle inhibitors) to automatically lock the session on inactivity, while automatically keeping the system awake during video playback (via MPRIS and PipeWire `sink-inputs`) or when **Keep Awake** is enabled in the Action Center.
- **Sleep & Suspend Auto-Lock**: Actively monitors `org.freedesktop.login1` via D-Bus for `PrepareForSleep(true)` to automatically lock before system suspend or hibernation.
- **Screen Time Pause on Lock**: Automatically notifies `screentime_daemon.py` (`--lock` / `--unlock`) when the lock state changes so zero screen time is counted toward any app while locked (including across suspend/wake cycles).
- **Blurred Backdrop**: Overlays Hyprland's compositor blur using the `rushell-backdrop-lockscreen` layer namespace.
- **User Avatar Discovery**: Automatically searches `~/Pictures/user.*` (`.png`, `.jpg`, `.webp`) and displays your circular avatar and username.
- **Integrated Lock Screen Media HUD**: Complete with track metadata, album art, playback controls, live 16-band audio visualizer, and an interactive scrubbable seek bar.

### 12. Floating Wallpaper Picker (`WallpaperPicker`)

Floating dialog (`WlrLayer.Overlay`) with negative exclusive zone:

- **`awww` Engine Integration**: Smooth animated transitions (fade, wipe, wave, grow, center, outer, random) with configurable duration and cubic bezier curves.
- **Auto Scan & Inotify Watcher**: Automatically lists all `.jpg`, `.jpeg`, `.png`, `.webp`, and `.gif` images in `~/Pictures/Wallpapers/` and uses `inotifywait` to reload instantly when files are added or deleted.
- **Keyboard & Mouse Navigation**: 3-column thumbnail grid with arrow key navigation, Enter to apply, and Escape to dismiss.

### 13. Wi-Fi & Bluetooth Panels (`WifiPanel` & `BluetoothPanel`)

- **Wi-Fi**: Toggle wireless radio, manual rescan with rotating animation, list sorted by signal strength and connection state, inline WPA password prompt, and "Forget Network" button.
- **Bluetooth**: Toggle Bluetooth adapter, scan for discoverable devices, battery percentage readout for supported headsets/accessories, and a dedicated **"Auto-Play Media on Connect"** toggle that automatically resumes your music player when your headphones connect.

### 14. Material Design 3 Theming Engine (`Theme`)

- **Tokens Architecture**: Adheres to Material 3 surface roles: `surface`, `surfaceContainer`, `surfaceContainerHigh`, `surfaceContainerHighest`, `onSurface`, `primary`, `onPrimary`, `outline`, `outlineVariant`, `accent`, etc.
- **JSON Theme Definitions**: Themes live in `themes/dark.json` and `themes/light.json`.
- **Live Hot-Reloading**: Built with Quickshell `FileView { watchChanges: true }`. Changes saved to theme JSON files are reflected immediately on screen without restarting the shell.
- **Instant Mode Switching**: Switch themes on the fly via IPC (`quickshell ipc call theme toggle`).

### 15. Native Settings & Runtime Component Discovery (`Settings` & `ComponentRegistry`)

- **Inbuilt Core Settings (`modules/settings/`)**: Native Qt/QML `FloatingWindow` (`General`, `Appearance`, `Wallpaper`, `About`) launched via `qs ipc call rushell openSettings` or the desktop entry `/usr/share/applications/rushell-settings.desktop`.
- **Optional Component Discovery (`ComponentRegistry.qml`)**: Scans `/usr/share/rushell/` (installed mode) or `modules/` (development mode) at startup for `manifest.json` descriptors, loading installed optional components (`miner`, `watcher`, `tasks`) dynamically without static QML imports.
- **Component Settings Integration**: Discovered components with `"settings_page"` contribute their own pages under **Optional Components** in the Settings sidebar.

---

## Architecture & Project Structure

```
Rushell/
├── PKGBUILD                       # Arch Linux package definition (/usr/share/rushell & /usr/bin/rushell)
├── rushell.install                # Pacman post-install/upgrade/remove guidance
├── shell.qml                      # Main ShellRoot entry point, IPC handlers & global shortcuts
├── run.sh                         # Local development runner script
├── README.md                      # Project documentation
│
├── docs/
│   ├── PACKAGING.md               # Arch Linux packaging, dependencies & Hyprland setup guide
│   └── screenshots/               # Documentation screenshots
│
├── hypr/                          # Default Hyprland Lua configuration templates
│   ├── hyprland.lua               # Starter Hyprland Lua config for fresh installations
│   └── rushell.lua                # All-in-one Rushell integration module (`require("rushell")`)
│
├── scripts/
│   ├── rushell                    # Packaged system launcher (`/usr/bin/rushell`)
│   └── rushell-hypr-setup.sh      # Opt-in Hyprland setup helper (`--fresh`, `--integrate`, `--manual`)
│
├── themes/                        # Material 3 color schemes & metrics
│   ├── dark.json                  # Material Dark palette
│   └── light.json                 # Material Light palette
│
└── modules/                       # Modular QML components & services
    ├── qmldir                     # Root modules namespace & singleton exports (qs.modules)
    ├── ComponentRegistry.qml      # Runtime manifest.json discovery & loader registry
    ├── Theme.qml                  # Reactive theme manager singleton (JSON parser & hot-reloader)
    ├── Weather.qml                # wttr.in weather client singleton with cache & retry logic
    │
    ├── settings/                  # Inbuilt core Settings window & pages
    │   ├── qmldir                 # Settings module exports
    │   ├── Settings.qml           # Settings state & ~/.config/rushell/general/settings.json
    │   ├── SettingsWindow.qml     # FloatingWindow host with Core & Optional Components sidebar
    │   ├── components/            # Reusable SettingsCard, SettingsRow, SettingsButton, SettingsToggle
    │   └── pages/                 # General, Appearance, Wallpaper, and About pages
    │
    ├── bar/                       # Top bar components
    │   ├── qmldir                 # Bar module exports
    │   ├── BarContent.qml         # Assembled top bar panel (workspaces, clock, controls)
    │   ├── Workspaces.qml         # Hyprland dynamic 5-workspace pagination & indicators
    │   ├── ClockWidget.qml        # Centered glass date/time pill
    │   ├── Battery.qml            # Geometric battery symbol with animated level & charging bolt
    │   ├── WifiButton.qml         # Top bar Wi-Fi quick toggle & signal indicator
    │   ├── BluetoothButton.qml    # Top bar Bluetooth quick toggle & connection state
    │   └── Tray.qml               # StatusNotifierItem (SNI) system tray with menu support
    │
    ├── shell/                     # Screen-edge frame and dropdown overlays
    │   ├── qmldir                 # Shell module exports
    │   ├── ShellFrame.qml         # Hollow screen-edge frame, curve renderer & shape cutouts
    │   ├── Clock.qml              # WlrLayer.Bottom desktop clock & weather widget
    │   ├── ShellAlertMonitor.qml  # Battery, audio sink, volume, brightness & telemetry monitor
    │   ├── AlertToastList.qml     # Stacked system alert toasts
    │   ├── NotificationToastList.qml # Stacked notification toasts
    │   ├── FullscreenOsdOverlay.qml # Fullscreen OSD overlay
    │   ├── OsdBarContent.qml      # Volume/brightness OSD bar
    │   ├── OnScreenKeyboard.qml   # On-screen keyboard & emoji overlay
    │   ├── WifiPanel.qml          # Expanding Wi-Fi management panel with password input
    │   ├── BluetoothPanel.qml     # Expanding Bluetooth device manager & auto-media trigger
    │   ├── SystemMonitorPanel.qml # CPU/GPU/RAM meters, thermals & network throughput HUD
    │   ├── PrivacyMonitor.qml     # V4L2 & PipeWire camera/mic hardware sniffing daemon
    │   ├── PrivacyAlertContent.qml# Privacy notch alert indicator
    │   ├── PrivacyPanel.qml       # Active camera and microphone consumer list
    │   ├── MediaMonitor.qml       # MPRIS player tracker & Python 16-band Goertzel analyzer
    │   ├── MediaPanel.qml         # Expanded bottom media controller with live spectrum
    │   ├── PowerDialog.qml        # Full-screen dimmed + blurred power confirmation dialog
    │   │
    │   └── launcher/              # Application launcher
    │       ├── qmldir             # Launcher module exports
    │       └── AppLauncher.qml    # Liquid glass floating application launcher (Grid/List & MRU recents)
    │
    ├── screentime/                # [Git Submodule: Rushell-watcher] Screen Time telemetry & analytics
    │   ├── manifest.json          # Component discovery manifest (id: "watcher")
    │   ├── PKGBUILD               # Independent package (installs to /usr/share/rushell/watcher/)
    │   ├── qmldir                 # Screen time module exports
    │   ├── screentime_daemon.py   # Hyprland activewindowv2/windowtitlev2 listener, 2-table SQLite & IPC server
    │   ├── ScreenTimeService.qml  # Singleton coordinating live HUD polling, calendar/aggregates & rule IPC
    │   ├── ScreenTimePanel.qml    # Top-right HUD with today's live bar & application breakdown
    │   ├── ScreenTimeDashboard.qml# Full-screen calendar & two-level tree dashboard, Promote/Unpromote
    │   └── WatcherSettingsPage.qml# Settings page for custom window split rules
    │
    ├── tasks/                     # [Git Submodule: Rushell-tasks] Google Tasks & Calendar integration
    │   ├── manifest.json          # Component discovery manifest (id: "tasks")
    │   ├── PKGBUILD               # Independent package (installs to /usr/share/rushell/tasks/)
    │   ├── qmldir                 # Tasks module exports
    │   ├── google_tasks.py        # OAuth2 PKCE backend & reminder notifications
    │   ├── TasksService.qml       # Singleton coordinating sync, tasks & calendar events
    │   ├── CalendarPanel.qml      # Top-bar calendar & agenda popup
    │   ├── GoogleTasksWidget.qml  # Desktop bottom-layer tasks widget
    │   ├── GoogleTasksApp.qml     # Full-screen Google Tasks overlay
    │   └── TasksSettingsPage.qml  # Settings page for Google OAuth & sync controls
    │
    ├── miner/                     # [Git Submodule: Rushell-miner] Bitcoin lottery slot machine widget
    │   ├── manifest.json          # Component discovery manifest (id: "miner")
    │   ├── PKGBUILD               # Independent package (installs to /usr/share/rushell/miner/)
    │   ├── qmldir                 # Miner module exports
    │   ├── mining_daemon.py       # Stratum V1 solo lottery miner daemon
    │   ├── MinerService.qml       # Singleton bridging miner daemon & UI
    │   ├── LotteryMinerWidget.qml # Desktop bottom-layer slot machine widget
    │   └── MinerSettingsPage.qml  # Settings page for pool, BTC payout, and hash rates
    │
    ├── notifications/             # Notification subsystem & Action Center
    │   ├── qmldir                 # Notifications module exports
    │   ├── ActionCenter.qml       # Slide-out notification drawer + quick action buttons
    │   ├── NotificationButton.qml # Top bar bell button with unread counter badge
    │   └── NotificationPopup.qml  # Floating slide-in notification toast banner
    │
    ├── lockscreen/                # Wayland session locker
    │   ├── qmldir                 # Lock screen module exports
    │   ├── LockScreen.qml         # PAM session lock, clock, weather & media seek bar
    │   └── LooiEyes.qml           # Animated LOOI robot eyes component
    │
    └── wallpaper/                 # Wallpaper manager & picker
        ├── qmldir                 # Wallpaper module exports
        ├── Wallpaper.qml          # awww daemon controller & transition manager
        └── WallpaperPicker.qml    # Floating 3-column wallpaper thumbnail selector
```

---

## Dependencies & Prerequisites

Rushell is designed for Arch Linux running Hyprland. Install the required dependencies using `pacman` and an AUR helper (`yay` or `paru`):

### Core Runtime Packages

```bash
# Core Quickshell, Wayland, Audio and System Services
sudo pacman -S --needed \
    hyprland \
    pipewire \
    wireplumber \
    pipewire-pulse \
    upower \
    bluez \
    bluez-utils \
    networkmanager \
    inotify-tools \
    curl \
    python \
    pciutils \
    procps-ng \
    psmisc

# AUR Packages (Quickshell, Screen Recording, Wallpaper, Screenshots)
yay -S --needed \
    quickshell-git \
    awww-git \
    gpu-screen-recorder \
    hyprshot
```

> **Note on `awww` vs `swww`:** Rushell uses `awww` (a modern Rust rewrite of swww). If you prefer `swww`, you can alias `awww` to `swww` or adjust `modules/wallpaper/Wallpaper.qml`.

### Recommended Fonts

To ensure all icons, weather symbols, and typography render crisp and complete:

```bash
sudo pacman -S --needed \
    ttf-nerd-fonts-symbols \
    noto-fonts \
    noto-fonts-cjk \
    ttf-roboto
```

---

## Installation & Setup

### Arch Linux Packages & Dedicated Pacman Repository

Rushell and its modules are distributed as separate Arch Linux packages from a unified component root under `/usr/share/rushell/`:
- `rushell` → Core shell (`/usr/share/rushell/main/`, `/usr/bin/rushell`, `/usr/bin/rushell-supervisor`, `/usr/bin/rushell-hypr-setup`, `/usr/share/applications/rushell-settings.desktop`, `/etc/xdg/autostart/rushell-supervisor.desktop`)
- `rushell-files` → Maia file manager, Quick Share daemon, and Google Drive backend (`/usr/bin/maia`, `/usr/bin/rushell-quickshare`, `/usr/share/rushell/files/`)
- `rushell-miner` → Bitcoin lottery slot machine widget and daemon (`/usr/share/rushell/miner/`)
- `rushell-watcher` → Screen time tracker daemon and analytics dashboard (`/usr/share/rushell/watcher/`)
- `rushell-tasks` → Google Tasks and Calendar integration (`/usr/share/rushell/tasks/`)

User configuration and persistent state remain isolated in `~/.config/rushell/{general,files,miner,watcher,tasks}/` and `~/.local/share/rushell/`.

#### Install via the Rushell Pacman Repository (Recommended)

Hosted from the dedicated `gh-pages` branch of `rudraksha007/Rushell` at `https://rudraksha007.github.io/Rushell/` (separate from `master` and from the `rudraksha007.github.io` portfolio repository):

```bash
# 1. Import and sign the repository key (fingerprint shown on the GitHub Pages index)
curl -fsSL https://rudraksha007.github.io/Rushell/repo/rushell.gpg | sudo pacman-key --add -
sudo pacman-key --lsign-key <GPG_KEY_FINGERPRINT>

# 2. Add to /etc/pacman.conf
# [rushell]
# SigLevel = Required DatabaseOptional
# Server = https://rudraksha007.github.io/Rushell/repo/$arch

# 3. Install core shell and optional modules
sudo pacman -Sy rushell
sudo pacman -S rushell-files rushell-miner rushell-watcher rushell-tasks

# 4. Opt-in Hyprland setup (fresh, integrate existing, or manual)
rushell setup-hypr
```

#### Build Locally

```bash
./scripts/rushell-repo.sh build all          # Build all 5 .pkg.tar.zst packages
./scripts/rushell-repo.sh verify build/arch-repo/x86_64/*.pkg.tar.zst
```

See [docs/ARCH_REPO.md](docs/ARCH_REPO.md) for dedicated pacman repo setup, GPG signing, GitHub secrets, and automated publishing, and [docs/PACKAGING.md](docs/PACKAGING.md) for full packaging details.

### Manual / Development Setup

#### 1. Clone the Repository

Clone Rushell with its optional module submodules into your preferred directory:

```bash
git clone --recurse-submodules https://github.com/rudraksha007/Rushell.git ~/VSCode/Rushell
cd ~/VSCode/Rushell
```

#### 2. Verify Directory Structure

Ensure standard user directories exist for wallpapers, screenshots, and recordings:

```bash
mkdir -p ~/Pictures/Wallpapers
mkdir -p ~/Pictures/Screenshots
mkdir -p ~/Videos/Recordings
```

Add a few `.jpg` or `.png` wallpapers to `~/Pictures/Wallpapers` to populate the wallpaper picker!

#### 3. Test Run in Interactive Mode

Launch Rushell in foreground mode to verify that all modules load without errors:

```bash
chmod +x run.sh
./run.sh
```

---

## Hyprland Integration

Rushell ships ready-to-use Hyprland Lua configs under `hypr/` (installed to `/usr/share/rushell/hypr/`):

- **`hypr/rushell.lua`**: All-in-one Rushell module (autostart via `rushell --daemon`, `awww` and Qt/Wayland env vars, compositor frame/blur/lockscreen defaults, `org.quickshell` window rule, layer blur rules, and Rushell IPC keybindings).
- **`hypr/hyprland.lua`**: Complete starter Hyprland Lua config for fresh installations (loads `require("rushell")` first, then sets essential monitor, input, animation, and window/workspace defaults).

### Opt-In Setup (Arch Package)

After installing the package, choose one of three opt-in modes (existing files are never overwritten without explicit confirmation, and timestamped backups are always preserved):

```bash
rushell setup-hypr              # Interactive menu
rushell setup-hypr --integrate  # Add require("rushell") at the top of existing ~/.config/hypr/hyprland.lua
rushell setup-hypr --fresh      # Install starter hyprland.lua + rushell.lua
rushell setup-hypr --manual     # Print manual instructions without modifying files
```

### Override Order (`~/.config/hypr/hyprland.lua`)

Place `require("rushell")` at the **top** of `~/.config/hypr/hyprland.lua` so any `require(...)` or `hl.*` configuration after it overrides Rushell defaults:

```lua
require("rushell")

-- Anything required or configured below overrides Rushell defaults
require("hyprland.general")
require("hyprland.keybinds")
```

---

## Inter-Process Communication (IPC) Reference

Rushell exposes a rich IPC interface via `rushell ipc call <target> <method> [args...]` (or `quickshell ipc call <target> <method> [args...]`). You can invoke these commands from the terminal, shell scripts, or Hyprland keybindings:

| Target       | Method             | Arguments             | Description                                                  |
| :----------- | :----------------- | :-------------------- | :----------------------------------------------------------- |
| `rushell`    | `openSettings`     | —                     | Opens or activates the inbuilt Rushell Settings window.      |
| `rushell`    | `openSettingsPage` | `"<pageId>"`          | Opens Settings directly to a specific page (e.g. `miner`).   |
| `launcher`   | `toggle`        | —                     | Toggles the liquid glass app launcher open/close.            |
| `launcher`   | `open`          | —                     | Opens the launcher and focuses search input.                 |
| `launcher`   | `close`         | —                     | Closes the app launcher.                                     |
| `launcher`   | `refresh`       | —                     | Rescans system `.desktop` application files.                 |
| `power`      | `toggle`        | —                     | Toggles the glassmorphic power options dialog.               |
| `power`      | `open`          | —                     | Opens the power options dialog.                              |
| `power`      | `close`         | —                     | Closes the power options dialog.                             |
| `screentime` | `toggle`        | —                     | Toggles the full-screen Screen Time analytics dashboard.     |
| `screentime` | `open`          | —                     | Opens the Screen Time dashboard.                             |
| `screentime` | `close`         | —                     | Closes the Screen Time dashboard.                            |
| `tasks`      | `toggle`        | —                     | Toggles the Google Tasks overlay.                            |
| `tasks`      | `open`          | —                     | Opens the Google Tasks overlay.                              |
| `tasks`      | `close`         | —                     | Closes the Google Tasks overlay.                             |
| `osk`        | `toggle`        | —                     | Toggles the on-screen keyboard.                              |
| `osk`        | `open`          | —                     | Opens the on-screen keyboard.                                |
| `osk`        | `close`         | —                     | Closes the on-screen keyboard.                               |
| `osk`        | `toggleEmoji`   | —                     | Toggles the emoji picker view.                               |
| `lockscreen` | `lock`          | —                     | Immediately engages the session lock screen.                 |
| `lockscreen` | `unlock`        | —                     | Unlocks the session (called internally upon valid PAM auth). |
| `lockscreen` | `toggle`        | —                     | Toggles the lock screen state.                               |
| `wallpaper`  | `toggle`        | —                     | Toggles the floating wallpaper picker window.                |
| `theme`      | `toggle`        | —                     | Toggles between Dark Mode and Light Mode.                    |
| `theme`      | `setMode`       | `"dark"` \| `"light"` | Sets the explicit theme mode.                                |
| `weather`    | `setLocation`   | `"<city>"`            | Sets a manual weather location (e.g. `London`).              |
| `weather`    | `clearLocation` | —                     | Clears manual location, reverting to auto IP detection.      |
| `recorder`   | `toggle`        | —                     | Toggles GPU screen recording on or off.                      |
| `recorder`   | `setRecording`  | `true` \| `false`     | Manually synchronizes recording state.                       |
| `recorder`   | `sync`          | —                     | Inspects `gpu-screen-recorder` processes to sync indicator.  |
| `keepawake`  | `toggle`        | —                     | Toggles manual Keep Awake mode on or off.                    |
| `keepawake`  | `enable`        | —                     | Enables manual Keep Awake mode.                              |
| `keepawake`  | `disable`       | —                     | Disables manual Keep Awake mode.                             |

### Example CLI Invocations

```bash
# Lock the desktop
quickshell ipc call lockscreen lock

# Toggle power options dialog
quickshell ipc call power toggle

# Toggle screen time analytics dashboard
quickshell ipc call screentime toggle

# Toggle application launcher
quickshell ipc call launcher toggle

# Set weather location to Tokyo
quickshell ipc call weather setLocation "Tokyo"

# Switch to light mode
quickshell ipc call theme setMode "light"

# Start or stop screen recording
quickshell ipc call recorder toggle
```

---

## Customization & Configuration

### Color Palette & Tokens

Theme settings are defined in clean JSON files located in `themes/`:

- `themes/dark.json`
- `themes/light.json`

Because Rushell uses `FileView` with dynamic file watching, **edits to these JSON files update live in your shell without needing to restart!**

```json
{
  "name": "Material Dark",
  "mode": "dark",
  "colors": {
    "surface": "#141218",
    "surfaceContainer": "#211F26",
    "primary": "#D0BCFF",
    "accent": "#D0BCFF",
    "error": "#F2B8B5",
    "success": "#A6E3A1",
    "warning": "#F9E2AF"
  },
  "metrics": {
    "barHeight": 38,
    "cornerRadius": 12,
    "frameEdgeWidth": 10,
    "frameRadius": 18,
    "padding": 8,
    "spacing": 8
  }
}
```

### Weather Location Configuration

By default, Rushell detects your location automatically via your public IP address through `wttr.in`.
To customize your city:

1. **Interactive UI**: Simply click on the Weather text on the desktop clock widget to type your city, then press Enter.
2. **Via IPC**:
   ```bash
   quickshell ipc call weather setLocation "San Francisco"
   ```
3. **Cache File**: The active location is stored in `~/.cache/rushell/weather_location`.

### Turbo Mode (HP-WMI Fan Boost) Permissions

The Action Center includes a **Turbo** button designed for HP laptops supporting `hp-wmi` fan control (`/sys/devices/platform/hp-wmi/hwmon/hwmon*/pwm1_enable`).

To allow toggling Turbo Mode without prompting for a password each time, create a udev rule:

```bash
sudo tee /etc/udev/rules.d/99-hp-wmi.rules << 'EOF'
ACTION=="add|change", SUBSYSTEM=="hwmon", ATTR{name}=="hp-wmi", RUN+="/bin/chmod 0666 /sys/devices/platform/hp-wmi/hwmon/%k/pwm1_enable"
EOF
sudo udevadm control --reload-rules && sudo udevadm trigger
```

### User Avatar Customization

The lock screen automatically looks for your user avatar image in `~/Pictures`:

- Supported names: `~/Pictures/user.png`, `~/Pictures/user.jpg`, `~/Pictures/user.webp`.
- Recommended size: Square aspect ratio (`300x300` or higher).

---

## Troubleshooting & FAQ

### 1. The lock screen rejects my password or says "Authentication unavailable"

- Ensure your user has access to PAM. Rushell uses the standard PAM service config `system-auth` (`/etc/pam.d/system-auth`), which is default on Arch Linux.
- If you use a custom PAM service name, adjust `pam.config` in `modules/lockscreen/LockScreen.qml`.

### 2. The audio visualizer is flat / not reacting to music

- Ensure `parec` (part of `pulseaudio-utils` or `pipewire-pulse`) is installed.
- Check that PipeWire's default audio sink is active:
  ```bash
  pactl get-default-sink
  ```
- Make sure **Focus Mode** is not enabled in the Action Center (Focus Mode intentionally mutes the bottom visualizer to prevent distractions).

### 3. Screen recording fails to start

- Verify that `gpu-screen-recorder` is installed:
  ```bash
  gpu-screen-recorder --version
  ```
- Rushell records desktop audio using `default_output` and saves recordings to `~/Videos/Recordings/`. Ensure that directory is writable.

### 4. Wallpapers are not changing or transition fails

- Check that `awww-daemon` (or `swww-daemon`) is able to run:
  ```bash
  awww-daemon &
  awww img /path/to/image.jpg
  ```
- Verify images are placed in `~/Pictures/Wallpapers/`.

### 5. Hotkeys not registering in Hyprland

- Check if your running Quickshell instance matches your script path:
  ```bash
  quickshell list
  ```
- Use `./run.sh` to restart the shell and re-bind global shortcuts.

---

## License & Acknowledgments

- **Engine**: Powered by [Quickshell](https://outfoxxed.me/quickshell/) by Outfoxxed.
- **Compositor**: Built for [Hyprland](https://hyprland.org/) by Vaxry.
- **Icons**: [Nerd Fonts](https://www.nerdfonts.com/) & Material Design Symbols.
- **Weather**: [wttr.in](https://github.com/chubin/wttr.in) by Igor Chubin.
- **Screen Recording**: [gpu-screen-recorder](https://git.dec05eba.com/gpu-screen-recorder/about/) by dec05eba.

---

<div align="center">
  <b>Crafted with ❤️ for the Wayland & Linux Desktop Community.</b>
</div>
