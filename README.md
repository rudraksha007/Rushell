# Rusel Desktop Shell

A modern, fast, and modular desktop shell for Arch Linux (Wayland / Hyprland) built with [Quickshell](https://outfoxxed.me/quickshell/).

## Project Structure

```
Rusel/
├── shell.qml              # Main entry point (ShellRoot)
├── run.sh                 # Convenient launch script
├── modules/
│   ├── Bar.qml            # Top panel bar (multi-monitor capable)
│   ├── Workspaces.qml     # Hyprland workspace switcher & indicators
│   ├── ClockWidget.qml    # Date and time display with SystemClock
│   ├── SystemStatus.qml   # Audio (Pipewire) & Battery (UPower) integration
│   └── Theme.qml          # Color scheme (Catppuccin Mocha), metrics & typography
└── README.md
```

## Running the Shell

### Preview / Test
Run directly from this repository:
```bash
./run.sh
```
or via Quickshell CLI:
```bash
quickshell -p shell.qml
```

### Running as Daemon
```bash
./run.sh -d
```

### Autostart with Hyprland
In your `~/.config/hypr/hyprland.conf`:
```ini
exec-once = /home/rudr/VSCode/Rusel/run.sh -d
```

## Features & Services Integrated
- **Hyprland IPC**: Workspaces tracking, switching, and focused window titles.
- **Pipewire**: Audio volume display and mute toggle.
- **UPower**: Battery percentage and charging indicator.
- **SystemClock**: Reactive precision clock.
- **Multi-Monitor**: Uses `Variants` over `Quickshell.screens` so the panel is drawn on all active displays.
