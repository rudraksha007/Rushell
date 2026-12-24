# CLI, IPC & Global Shortcuts Reference

All IPC handlers and global shortcuts below are defined in [shell.qml](../shell.qml).

Use `rushell ipc call <target> <method> [args...]` — [scripts/rushell](../scripts/rushell) forwards `-p "$SHELL_QML"` so commands target the active Rushell instance even if other Quickshell configs are running.

## Launcher CLI (`rushell`)

| Command | Description |
| :--- | :--- |
| `rushell` | Launch Rushell (replaces any running instance) |
| `rushell -d`, `rushell --daemon` | Launch detached in the background |
| `rushell stop`, `rushell kill` | Stop the running Rushell instance |
| `rushell ipc <args...>` | Forward IPC arguments to the active instance |
| `rushell setup-hypr [args...]` | Opt-in Hyprland Lua setup (`--fresh`, `--integrate`, `--manual`, `--yes`) |
| `rushell screentime [args...]` | Run or query `screentime_daemon.py` directly |
| `rushell supervisor [args...]` | Manage or query `rushell-supervisor` |
| `rushell -V`, `rushell --version` | Print Rushell and Quickshell versions |
| `rushell -h`, `rushell --help` | Print launcher help |

Launch flags: `--no-screentime` / `--no-supervisor` skip starting the session supervisor on launch.

## IPC Handlers

| Target | Method | Arguments | Optional Module | Description |
| :--- | :--- | :--- | :--- | :--- |
| `rushell` | `openSettings` | — | Core | Opens or focuses the Settings window |
| `rushell` | `openSettingsPage` | `"<pageId>"` | Core | Opens Settings directly to a page (e.g. `miner`, `watcher`) |
| `launcher` | `toggle` / `open` / `close` | — | Core | Controls the app launcher overlay |
| `launcher` | `refresh` | — | Core | Rescans `.desktop` applications |
| `power` | `toggle` / `open` / `close` | — | Core | Controls the power options dialog |
| `lockscreen` | `lock` / `unlock` / `toggle` | — | Core | Controls the Wayland session lock screen |
| `wallpaper` | `toggle` | — | Core | Toggles the wallpaper picker overlay |
| `osk` | `toggle` / `open` / `close` | — | Core | Controls the on-screen keyboard |
| `osk` | `toggleEmoji` | — | Core | Toggles the emoji picker view |
| `theme` | `toggle` | — | Core | Switches between dark and light mode |
| `theme` | `setMode` | `"dark"` \| `"light"` | Core | Sets the explicit theme mode |
| `weather` | `setLocation` | `"<city>"` | Core | Sets manual weather location |
| `weather` | `clearLocation` | — | Core | Clears manual location (reverts to IP geolocation) |
| `recorder` | `toggle` | — | Core | Starts or stops `gpu-screen-recorder` |
| `recorder` | `setRecording` | `true` \| `false` | Core | Sets recording indicator state |
| `recorder` | `sync` | — | Core | Checks running `gpu-screen-recorder` processes |
| `keepawake` | `toggle` / `enable` / `disable` | — | Core | Controls manual idle-lock inhibition |
| `screentime` | `toggle` / `open` / `close` | — | `watcher` | Controls the Screen Time analytics dashboard |
| `tasks` | `toggle` / `open` / `close` | — | `tasks` | Controls the Google Tasks overlay |

### Examples

```bash
rushell ipc call launcher toggle
rushell ipc call lockscreen lock
rushell ipc call theme setMode "light"
rushell ipc call weather setLocation "Tokyo"
rushell ipc call recorder toggle
rushell ipc call rushell openSettingsPage "services"
```

## Global Shortcuts

Four Quickshell `GlobalShortcut` entries are registered in [shell.qml](../shell.qml):

- `lock-screen` — Lock session
- `app-launcher` — Toggle app launcher (ignored while locked)
- `wallpaper-picker` — Toggle wallpaper picker (ignored while locked)
- `onscreen-keyboard` — Toggle on-screen keyboard (ignored while locked)

## Session Supervisor (`rushell-supervisor`)

[scripts/rushell-supervisor](../scripts/rushell-supervisor) manages background daemons (`screentime`, `quickshare`) with `flock` single-instance locking, backoff restarts, and Unix socket IPC at `$XDG_RUNTIME_DIR/rushell-supervisor.sock`.

```bash
rushell supervisor status
rushell supervisor start <screentime|quickshare>
rushell supervisor stop <screentime|quickshare>
rushell supervisor restart <screentime|quickshare>
rushell supervisor enable <screentime|quickshare>
rushell supervisor disable <screentime|quickshare>
rushell supervisor shutdown
```

Service enable/disable state is persisted in `~/.config/rushell/services.json`.
