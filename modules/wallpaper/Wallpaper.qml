import QtQuick
import Quickshell.Io

Item {
    id: root

    // Path to wallpaper image or directory
    property string currentWallpaper: ""
    
    // Transition settings
    // Types: "simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "outer", "random"
    property string transitionType: "random"
    property real transitionDuration: 1.5
    property int transitionFps: 60
    property string transitionPos: "center"
    property string transitionBezier: ".54,0,.34,.99"

    // Process to initialize awww-daemon if not already running
    Process {
        id: daemonProc
        command: ["awww-daemon"]
    }

    // Process to run the wallpaper change command
    Process {
        id: setWallpaperProc

        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) {
                console.warn("awww img failed with exit code:", exitCode);
            }
        }
    }

    // Function to ensure daemon is active
    function ensureDaemon() {
        if (!daemonProc.running) {
            daemonProc.running = true;
        }
    }

    // Function to set wallpaper with transition
    function setWallpaper(imagePath, type, duration, pos) {
        if (!imagePath || imagePath.length === 0) return;

        ensureDaemon();
        root.currentWallpaper = imagePath;

        let tType = type || root.transitionType;
        let tDuration = duration !== undefined ? duration.toString() : root.transitionDuration.toString();
        let tPos = pos || root.transitionPos;

        let args = [
            "awww", "img", imagePath,
            "--transition-type", tType,
            "--transition-duration", tDuration,
            "--transition-fps", root.transitionFps.toString(),
            "--transition-bezier", root.transitionBezier
        ];

        if (tType === "grow" || tType === "outer") {
            args.push("--transition-pos", tPos);
        }

        setWallpaperProc.command = args;
        setWallpaperProc.running = true;
    }

    // Initialize daemon on startup
    Component.onCompleted: {
        ensureDaemon();
        if (root.currentWallpaper.length > 0) {
            root.setWallpaper(root.currentWallpaper);
        }
    }
}
