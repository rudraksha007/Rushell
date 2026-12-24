# Hyprland Setup

Rushell ships Hyprland Lua configuration templates under [hypr/](../hypr/) (installed to `/usr/share/rushell/main/hypr/` by the Arch package):

- [hypr/rushell.lua](../hypr/rushell.lua) — All-in-one Rushell module: environment variables, autostart (`rushell --daemon`), compositor defaults, `org.quickshell` window rule, layer blur rules, and Rushell IPC keybindings.
- [hypr/hyprland.lua](../hypr/hyprland.lua) — Starter Hyprland Lua configuration for fresh installs. It loads `require("rushell")` first and then sets monitor, input, animation, and core window/workspace binds.

Installing the Arch package **never** modifies `~/.config/hypr/`.

## Opt-In Setup Modes

Run [rushell-hypr-setup.sh](../scripts/rushell-hypr-setup.sh) via the launcher:

```bash
rushell setup-hypr              # Interactive menu
rushell setup-hypr --integrate  # Install rushell.lua and prepend require("rushell")
rushell setup-hypr --fresh      # Install starter hyprland.lua + rushell.lua
rushell setup-hypr --manual     # Print manual instructions without editing files
```

Add `--yes` (`-y`) for non-interactive scripted runs. Existing files are never replaced without confirmation, and timestamped backups (`*.bak.YYYYMMDD_HHMMSS`) are preserved before edits.

## Override Order

Place `require("rushell")` at the **top** of `~/.config/hypr/hyprland.lua` so anything required or configured after it overrides Rushell defaults:

```lua
require("rushell")

-- Everything below overrides Rushell defaults
require("hyprland.general")
require("hyprland.keybinds")
```

## Environment Variables (`hypr/rushell.lua`)

| Variable | Value |
| :--- | :--- |
| `QT_QPA_PLATFORM` | `wayland;xcb` |
| `QT_WAYLAND_DISABLE_WINDOWDECORATION` | `1` |
| `QT_AUTO_SCREEN_SCALE_FACTOR` | `1` |
| `AWWW_TRANSITION_TYPE` | `random` |
| `AWWW_TRANSITION_STEP` | `90` |
| `AWWW_TRANSITION_FPS` | `60` |

## Compositor, Window & Layer Rules

- **General**: `gaps_in = 5`, `gaps_out = 10`, `border_size = 0`
- **Decoration**: `rounding = 13`, `rounding_power = 1.5`, blur enabled (`size = 8`, `passes = 2`, `ignore_opacity = true`, `new_optimizations = true`, `popups = true`)
- **Misc**: `disable_hyprland_logo = true`, `force_default_wallpaper = 0`, `allow_session_lock_restore = true`, `session_lock_xray = true`
- **Window rule**: `class = "org.quickshell"` set to `opaque = true`, `float = true`
- **Layer rules**: blur (`ignore_alpha = 0.2`) and `fade` animation for `.*rushell-backdrop.*` and `^(rushell-(tasks-app|osk))$`

## Keybindings

### Rushell Bindings (`hypr/rushell.lua`)

| Shortcut | Trigger | Action |
| :--- | :--- | :--- |
| `SUPER + SUPER_L` | Release | `rushell ipc call launcher toggle` |
| `SUPER + Space` | Press | `rushell ipc call launcher toggle` |
| `SUPER + Escape` | Press | `rushell ipc call power toggle` |
| `SUPER + L` | Press | `rushell ipc call lockscreen lock` |
| `SUPER + ALT + S` | Press | `rushell ipc call screentime toggle` |
| `SUPER + ALT + W` | Press | `rushell ipc call wallpaper toggle` |
| `XF86Launch2` | Press | `rushell ipc call wallpaper toggle` |
| `SUPER + ALT + T` | Press | `rushell ipc call theme toggle` |
| `SUPER + ALT + G` | Press | `rushell ipc call tasks toggle` |
| `SUPER + ALT + K` | Press | `rushell ipc call osk toggle` |
| `XF86Calculator` | Press | `rushell ipc call osk toggle` |
| `SUPER + ALT + R` | Press | `rushell ipc call recorder toggle` |
| `SUPER + Print` | Press | `rushell ipc call recorder toggle` |
| `Print` | Press | Region screenshot to `~/Pictures/Screenshots` via `hyprshot -m region -z` |

### Starter Desktop Bindings (`hypr/hyprland.lua`)

Included only if you choose `--fresh`:

| Shortcut | Action |
| :--- | :--- |
| `SUPER + Return` | Launch `kitty` |
| `SUPER + E` | Launch `dolphin` |
| `SUPER + Q` | Close focused window |
| `SUPER + V` | Toggle floating |
| `SUPER + F` | Toggle fullscreen |
| `SUPER + P` | Toggle pseudo tiling |
| `SUPER + J` | Toggle dwindle split |
| `SUPER + Arrow` / `SUPER + SHIFT + Arrow` | Focus / move window |
| `SUPER + 1..0` / `SUPER + SHIFT + 1..0` | Switch / move window to workspace 1–10 |
| `SUPER + mouse_down` / `SUPER + mouse_up` | Cycle workspaces (`e+1` / `e-1`) |
| `SUPER + LMB` / `SUPER + RMB` | Drag / resize window |
| `XF86Audio*`, `XF86MonBrightness*` | Volume (`wpctl`), brightness (`brightnessctl`), media (`playerctl`) |
