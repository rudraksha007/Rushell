pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import "modules"
import "modules/shell"
import "modules/shell/launcher"
import "modules/wallpaper"

ShellRoot {
    id: root

    property bool dndEnabled: false

    // Central desktop notification server instance
    NotificationServer {
        id: notifServer
        actionsSupported: true
        bodySupported: true
        imageSupported: true
    }

    // Desktop clock on the bottom layer (visible only over wallpaper)
    Variants {
        model: Quickshell.screens

        delegate: Component {
            Clock {
                id: desktopClock
                required property var modelData
                screen: desktopClock.modelData
            }
        }
    }

    // Wallpaper controller with transitions using awww
    Wallpaper {
        id: wallpaper
        // Types: "simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "outer", "random"
        transitionType: "fade"
        transitionDuration: 3
    }

    // Hovering floating wallpaper picker window (negative exclusiveZone, overlay layer)
    WallpaperPicker {
        id: wallpaperPicker
        wallpaperController: wallpaper
    }

    // Liquid glass floating App Launcher
    AppLauncher {
        id: appLauncher
    }

    // Hyprland Global Shortcut for App Launcher
    // qmllint disable unresolved-type
    GlobalShortcut {
        name: "app-launcher"
        description: "Open app launcher"
        onPressed: {
            appLauncher.toggle()
        }
    }

    // IPC Handler to allow toggling and refreshing apps via `quickshell ipc call launcher <fn>`
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            appLauncher.toggle()
        }

        function open(): void {
            appLauncher.openLauncher()
        }

        function close(): void {
            appLauncher.closeLauncher()
        }

        function refresh(): void {
            appLauncher.refreshApps()
        }
    }

    // Hyprland Global Shortcut for Win + Alt (or triggered via quickshell ipc)
    // qmllint disable unresolved-type
    GlobalShortcut {
        name: "wallpaper-picker"
        description: "Open wallpaper picker"
        onPressed: {
            wallpaperPicker.toggle()
        }
    }

    // IPC Handler to allow toggling via `quickshell ipc call wallpaper toggle`
    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            wallpaperPicker.toggle()
        }
    }

    // IPC Handler to allow switching dark/light theme via `quickshell ipc call theme toggle`
    IpcHandler {
        target: "theme"

        function toggle(): void {
            Theme.toggleMode()
        }

        function setMode(mode: string): void {
            Theme.setMode(mode)
        }
    }

    // Main Shell Frame per screen (hollow rounded-inner frame + embedded top bar + embedded Action Center)
    Variants {
        model: Quickshell.screens

        delegate: Component {
            ShellFrame {
                id: shellFrame
                required property var modelData
                screen: shellFrame.modelData
                notificationServer: notifServer
                dndEnabled: root.dndEnabled
                onToggleDnd: root.dndEnabled = !root.dndEnabled
            }
        }
    }
}
