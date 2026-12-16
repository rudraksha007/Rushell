-- Rushell Integration for Hyprland Lua Configuration (Hyprland >= 0.57)
-- Packaged reference: /usr/share/rushell/main/hypr/rushell.lua
--
-- Usage in ~/.config/hypr/hyprland.lua:
--   Place `require("rushell")` BEFORE your own `require(...)` or `hl.*` overrides:
--
--     require("rushell")
--     -- Anything required or configured below acts as your override
--     require("hyprland.general")
--     require("hyprland.keybinds")

-- ---------------------------------------------------------------------------
-- Environment Variables (Qt/Wayland & awww wallpaper transitions)
-- ---------------------------------------------------------------------------
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("AWWW_TRANSITION_TYPE", "random")
hl.env("AWWW_TRANSITION_STEP", "90")
hl.env("AWWW_TRANSITION_FPS", "60")

-- ---------------------------------------------------------------------------
-- Autostart (Rushell Quickshell + Screen Time Daemon)
-- ---------------------------------------------------------------------------
hl.on("hyprland.start", function()
    hl.exec_cmd("rushell --daemon")
end)

-- ---------------------------------------------------------------------------
-- Compositor Defaults for Rushell Frame & Glass Overlays
-- ---------------------------------------------------------------------------
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 10,
        border_size = 0,
    },

    decoration = {
        rounding       = 13,
        rounding_power = 1.5,

        blur = {
            enabled           = true,
            ignore_opacity    = true,
            new_optimizations = true,
            popups            = true,
            size              = 8,
            passes            = 2,
        },
    },

    misc = {
        disable_hyprland_logo      = true,
        force_default_wallpaper    = 0,
        allow_session_lock_restore = true,
        session_lock_xray          = true,
    },
})

-- ---------------------------------------------------------------------------
-- Window Rules
-- ---------------------------------------------------------------------------
hl.window_rule({
    match  = { class = "org.quickshell" },
    opaque = true,
    float  = true,
})

-- ---------------------------------------------------------------------------
-- Layer Rules (Liquid Glass Blur & Fade Animations)
-- ---------------------------------------------------------------------------
hl.layer_rule({
    match        = { namespace = ".*rushell-backdrop.*" },
    blur         = true,
    ignore_alpha = 0.2,
    animation    = "fade",
})

hl.layer_rule({
    match        = { namespace = "^(rushell-(tasks-app|osk))$" },
    blur         = true,
    ignore_alpha = 0.2,
    animation    = "fade",
})

-- ---------------------------------------------------------------------------
-- Rushell Keybindings (via `rushell ipc call ...`)
-- ---------------------------------------------------------------------------
local release = { release = true }

-- App Launcher
hl.bind("SUPER + SUPER_L", hl.dsp.exec_cmd("rushell ipc call launcher toggle"), release)
hl.bind("SUPER + Space", hl.dsp.exec_cmd("rushell ipc call launcher toggle"))

-- Power Dialog
hl.bind("SUPER + Escape", hl.dsp.exec_cmd("rushell ipc call power toggle"))

-- Lock Screen
hl.bind("SUPER + L", hl.dsp.exec_cmd("rushell ipc call lockscreen lock"))

-- Screen Time Dashboard
hl.bind("SUPER + ALT + S", hl.dsp.exec_cmd("rushell ipc call screentime toggle"))

-- Wallpaper Picker
hl.bind("SUPER + ALT + W", hl.dsp.exec_cmd("rushell ipc call wallpaper toggle"))
hl.bind("XF86Launch2", hl.dsp.exec_cmd("rushell ipc call wallpaper toggle"))

-- Dark / Light Theme Switcher
hl.bind("SUPER + ALT + T", hl.dsp.exec_cmd("rushell ipc call theme toggle"))

-- Google Tasks & Calendar Overlay
hl.bind("SUPER + ALT + G", hl.dsp.exec_cmd("rushell ipc call tasks toggle"))

-- On-Screen Keyboard & Emoji Picker
hl.bind("SUPER + ALT + K", hl.dsp.exec_cmd("rushell ipc call osk toggle"))
hl.bind("XF86Calculator", hl.dsp.exec_cmd("rushell ipc call osk toggle"))

-- Screen Recorder & Screenshot (matching Action Center paths)
hl.bind("SUPER + ALT + R", hl.dsp.exec_cmd("rushell ipc call recorder toggle"))
hl.bind("SUPER + Print", hl.dsp.exec_cmd("rushell ipc call recorder toggle"))
hl.bind("Print", hl.dsp.exec_raw('mkdir -p "$HOME/Pictures/Screenshots" && hyprshot -m region -z -o "$HOME/Pictures/Screenshots"'))
