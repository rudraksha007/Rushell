pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import "modules"
import "modules/shell"
import "modules/shell/launcher"
import "modules/lockscreen"
import "modules/wallpaper"

ShellRoot {
    id: root

    property bool dndEnabled: false
    property bool isRecording: false

    function toggleRecording(): void {
        if (isRecording || recorderProc.running) {
            if (!recorderStopProc.running) {
                recorderStopProc.running = true;
            }
        } else {
            isRecording = true;
            recorderProc.running = true;
        }
    }

    Process {
        id: recorderProc
        command: [
            "sh", "-c",
            "mkdir -p \"$HOME/Videos/Recordings\" && exec gpu-screen-recorder -w screen -f 60 -a default_output -o \"$HOME/Videos/Recordings/rec_$(date +%Y%m%d_%H%M%S).mp4\""
        ]
        onExited: (exitCode, exitStatus) => {
            root.isRecording = false;
        }
    }

    Process {
        id: recorderStopProc
        command: ["sh", "-c", "pkill -INT -f '[g]pu-screen-recorder'"]
        onExited: (exitCode, exitStatus) => {
            recorderSyncProc.running = true;
        }
    }

    Process {
        id: recorderSyncProc
        command: ["sh", "-c", "pgrep -f '[g]pu-screen-recorder' >/dev/null 2>&1 && echo 1 || echo 0"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.isRecording = (text.trim() === "1") || recorderProc.running;
            }
        }
    }

    Component.onCompleted: recorderSyncProc.running = true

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

    // Wayland session Lock Screen
    LockScreen {
        id: lockScreen
        onLockedChanged: {
            if (locked) {
                appLauncher.closeLauncher();
                wallpaperPicker.closePicker();
            }
        }
    }

    // Hyprland Global Shortcut for Lock Screen
    // qmllint disable unresolved-type
    GlobalShortcut {
        name: "lock-screen"
        description: "Lock screen"
        onPressed: {
            lockScreen.lock()
        }
    }

    // IPC Handler for Lock Screen (`quickshell ipc call lockscreen lock|unlock|toggle`)
    IpcHandler {
        target: "lockscreen"

        function lock(): void {
            lockScreen.lock()
        }

        function unlock(): void {
            lockScreen.unlock()
        }

        function toggle(): void {
            lockScreen.toggle()
        }
    }

    // Hyprland Global Shortcut for App Launcher
    // qmllint disable unresolved-type
    GlobalShortcut {
        name: "app-launcher"
        description: "Open app launcher"
        onPressed: {
            if (!lockScreen.locked) appLauncher.toggle()
        }
    }

    // IPC Handler to allow toggling and refreshing apps via `quickshell ipc call launcher <fn>`
    IpcHandler {
        target: "launcher"

        function toggle(): void {
            if (!lockScreen.locked) appLauncher.toggle()
        }

        function open(): void {
            if (!lockScreen.locked) appLauncher.openLauncher()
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
            if (!lockScreen.locked) wallpaperPicker.toggle()
        }
    }

    // IPC Handler to allow toggling via `quickshell ipc call wallpaper toggle`
    IpcHandler {
        target: "wallpaper"

        function toggle(): void {
            if (!lockScreen.locked) wallpaperPicker.toggle()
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

    // IPC Handler for manual weather location (`quickshell ipc call weather setLocation <city>`)
    IpcHandler {
        target: "weather"

        function setLocation(location: string): void {
            Weather.setManualLocation(location)
        }

        function clearLocation(): void {
            Weather.setManualLocation("")
        }
    }

    // IPC Handler to allow external scripts (e.g. capture.sh) to sync or toggle recording state
    IpcHandler {
        target: "recorder"

        function toggle(): void {
            root.toggleRecording()
        }

        function setRecording(active: bool): void {
            root.isRecording = active
        }

        function sync(): void {
            if (!recorderSyncProc.running) {
                recorderSyncProc.running = true
            }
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
                isRecording: root.isRecording
                onToggleDnd: root.dndEnabled = !root.dndEnabled
                onToggleRecording: root.toggleRecording()
                onSyncRecording: if (!recorderSyncProc.running) recorderSyncProc.running = true
            }
        }
    }
}
