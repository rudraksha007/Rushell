pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "modules"
import "modules/shell"
import "modules/shell/launcher"
import "modules/lockscreen"
import "modules/wallpaper"
import "modules/screentime"
import "modules/tasks"
import "modules/miner"

ShellRoot {
    id: root

    property bool dndEnabled: false
    property bool isRecording: false
    property bool manualKeepAwake: false
    property bool mprisVideoPlaying: false
    property bool sinkVideoPlaying: false
    readonly property bool autoKeepAwake: mprisVideoPlaying || sinkVideoPlaying
    readonly property bool keepAwake: manualKeepAwake || autoKeepAwake
    property real idleLockTimeout: 300 // Lock session after 5 minutes (300s) of inactivity

    function isAudioOnlyPlayer(player): bool {
        if (!player) return false;
        let info = ((player.identity || "") + " " + (player.desktopEntry || "") + " " + (player.dbusName || "")).toLowerCase();
        const audioOnly = [
            "spotify", "ncspot", "cmus", "mpd", "rhythmbox", "lollypop",
            "elisa", "amberol", "audacious", "clementine", "strawberry",
            "deadbeef", "musikcube", "feishin", "tidal"
        ];
        for (let i = 0; i < audioOnly.length; i++) {
            if (info.indexOf(audioOnly[i]) !== -1) return true;
        }
        return false;
    }

    function updateMediaKeepAwake(): void {
        let playing = false;
        if (Mpris.players && Mpris.players.values) {
            let list = Mpris.players.values;
            for (let i = 0; i < list.length; i++) {
                let p = list[i];
                if (p && p.playbackState === MprisPlaybackState.Playing && !isAudioOnlyPlayer(p)) {
                    playing = true;
                    break;
                }
            }
        }
        mprisVideoPlaying = playing;
        if (playing) {
            sinkVideoPlaying = false;
        }
    }

    function hasActiveVideoSinkInput(rawText): bool {
        if (!rawText) return false;
        let blocks = rawText.split(/Sink Input #\d+/);
        const videoApps = [
            "mpv", "vlc", "celluloid", "haruna", "totem", "clapper", "showtime",
            "smplayer", "kodi", "stremio", "freetube", "ffplay", "jellyfin",
            "firefox", "zen", "chromium", "chrome", "brave", "vivaldi", "edge",
            "opera", "librewolf", "floorp", "waterfox", "thorium", "helium", "qutebrowser"
        ];
        for (let i = 0; i < blocks.length; i++) {
            let blk = blocks[i];
            if (!/Corked:\s*no/i.test(blk)) continue;
            let lower = blk.toLowerCase();
            for (let j = 0; j < videoApps.length; j++) {
                if (lower.indexOf(videoApps[j]) !== -1) {
                    return true;
                }
            }
        }
        return false;
    }

    Process {
        id: sinkVideoProc
        command: ["sh", "-c", "LC_ALL=C pactl list sink-inputs 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.sinkVideoPlaying = root.hasActiveVideoSinkInput(text);
            }
        }
    }

    Timer {
        id: mediaKeepAwakeTimer
        interval: 2000
        repeat: true
        running: !lockScreen.locked
        triggeredOnStart: true
        property int tickCount: 0
        onTriggered: {
            root.updateMediaKeepAwake();
            tickCount = (tickCount + 1) % 2;
            if (tickCount === 0 && !root.manualKeepAwake && !root.mprisVideoPlaying && !sinkVideoProc.running) {
                sinkVideoProc.running = true;
            }
        }
    }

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

    // Desktop Google Tasks widget on the bottom layer (visible only over wallpaper)
    Variants {
        model: Quickshell.screens

        delegate: Component {
            GoogleTasksWidget {
                id: desktopTasks
                required property var modelData
                screen: desktopTasks.modelData
                onOpenFullApp: if (!lockScreen.locked) tasksApp.open()
            }
        }
    }

    // Desktop Bitcoin Lottery Slot Machine widget on the left bottom layer
    Variants {
        model: Quickshell.screens

        delegate: Component {
            LotteryMinerWidget {
                id: desktopMiner
                required property var modelData
                screen: desktopMiner.modelData
            }
        }
    }

    // Floating Full Google Tasks App Overlay
    GoogleTasksApp {
        id: tasksApp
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

    // Full-screen dimmed + blurred Power Dialog
    PowerDialog {
        id: powerDialog
    }

    // Windows-style On-Screen Keyboard & Scrollable Emoji Overlay
    OnScreenKeyboard {
        id: onScreenKeyboard
    }

    // Full-screen Screen Time Dashboard (lazy-loaded 7 days at a time)
    ScreenTimeDashboard {
        id: screenTimeDashboard
    }

    // Wayland session Lock Screen
    LockScreen {
        id: lockScreen
        onLockedChanged: {
            ScreenTimeService.setLocked(locked);
            if (locked) {
                appLauncher.closeLauncher();
                wallpaperPicker.closePicker();
                powerDialog.close();
                screenTimeDashboard.close();
                onScreenKeyboard.close();
                tasksApp.close();
            }
        }
    }

    // Wayland IdleMonitor (ext-idle-notify-v1) — locks session on inactivity unless Keep Awake or video is active
    IdleMonitor {
        id: idleMonitor
        enabled: !lockScreen.locked && !root.keepAwake
        timeout: root.idleLockTimeout
        respectInhibitors: true
        onIsIdleChanged: {
            if (idleMonitor.isIdle && !lockScreen.locked && !root.keepAwake) {
                lockScreen.lock();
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

    // IPC Handler for Google Tasks App (`quickshell ipc call tasks open|close|toggle`)
    IpcHandler {
        target: "tasks"

        function toggle(): void {
            if (!lockScreen.locked) tasksApp.toggle()
        }

        function open(): void {
            if (!lockScreen.locked) tasksApp.open()
        }

        function close(): void {
            tasksApp.close()
        }
    }

    // Hyprland Global Shortcut for On-Screen Keyboard
    // qmllint disable unresolved-type
    GlobalShortcut {
        name: "onscreen-keyboard"
        description: "Toggle on-screen keyboard"
        onPressed: {
            if (!lockScreen.locked) onScreenKeyboard.toggle()
        }
    }

    // IPC Handler for On-Screen Keyboard (`quickshell ipc call osk toggle|open|close|toggleEmoji`)
    IpcHandler {
        target: "osk"

        function toggle(): void {
            if (!lockScreen.locked) onScreenKeyboard.toggle()
        }

        function open(): void {
            if (!lockScreen.locked) onScreenKeyboard.open("keyboard")
        }

        function close(): void {
            onScreenKeyboard.close()
        }

        function toggleEmoji(): void {
            if (!lockScreen.locked) onScreenKeyboard.toggleEmoji()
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

    // IPC Handler for power dialog (`quickshell ipc call power open|close|toggle`)
    IpcHandler {
        target: "power"

        function toggle(): void {
            if (!lockScreen.locked) powerDialog.toggle()
        }

        function open(): void {
            if (!lockScreen.locked) powerDialog.open()
        }

        function close(): void {
            powerDialog.close()
        }
    }

    // IPC Handler for screen time dashboard (`quickshell ipc call screentime open|close|toggle`)
    IpcHandler {
        target: "screentime"

        function toggle(): void {
            if (!lockScreen.locked) screenTimeDashboard.toggle()
        }

        function open(): void {
            if (!lockScreen.locked) screenTimeDashboard.open()
        }

        function close(): void {
            screenTimeDashboard.close()
        }
    }

    // IPC Handler for keep-awake (`quickshell ipc call keepawake toggle|enable|disable`)
    IpcHandler {
        target: "keepawake"

        function toggle(): void {
            root.manualKeepAwake = !root.manualKeepAwake
        }

        function enable(): void {
            root.manualKeepAwake = true
        }

        function disable(): void {
            root.manualKeepAwake = false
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
                keepAwake: root.keepAwake
                manualKeepAwake: root.manualKeepAwake
                autoKeepAwake: root.autoKeepAwake
                oskOpen: onScreenKeyboard.isOpen
                onToggleDnd: root.dndEnabled = !root.dndEnabled
                onToggleRecording: root.toggleRecording()
                onToggleKeepAwake: root.manualKeepAwake = !root.manualKeepAwake
                onSyncRecording: if (!recorderSyncProc.running) recorderSyncProc.running = true
                onTogglePower: if (!lockScreen.locked) powerDialog.toggle()
                onOpenScreenTimeDashboard: if (!lockScreen.locked) screenTimeDashboard.open()
                onToggleOsk: if (!lockScreen.locked) onScreenKeyboard.toggle()
                onOpenTasksApp: if (!lockScreen.locked) tasksApp.open()
            }
        }
    }
}
