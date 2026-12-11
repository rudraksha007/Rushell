pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

// Monitors active Microphone (PipeWire) and Camera (PipeWire + /dev/video*) usage
Item {
    id: monitor

    property var micApps: []
    property var camApps: []
    readonly property bool micActive: micApps.length > 0
    readonly property bool camActive: camApps.length > 0

    property bool camDisabled: false
    property bool micDisabled: false
    property bool micLocked: false
    property bool camToggling: false

    property bool initialized: false
    property var prevMicApps: []
    property var prevCamApps: []

    signal privacyAlertTriggered(string deviceType, string appName)

    function toggleCam() {
        if (camToggleProc.running) return;
        camToggling = true;
        let disableTarget = !camDisabled;
        let action = disableTarget ? "disable" : "enable";
        camToggleProc.command = [
            "sh", "-c",
            "if [ -x /usr/local/bin/rushell-cam ]; then " +
            "  sudo -n /usr/local/bin/rushell-cam " + action + "; " +
            "  exit $?; " +
            "fi; " +
            (disableTarget
                ? ("cmd='mkdir -p /run/rushell-cam; for d in /sys/bus/usb/drivers/uvcvideo/*:*; do [ -e \"$d\" ] || continue; dev=$(basename \"$d\" | cut -d: -f1); echo \"$dev\" >> /run/rushell-cam/devs; echo 0 > \"/sys/bus/usb/devices/$dev/authorized\" 2>/dev/null; done; sort -u -o /run/rushell-cam/devs /run/rushell-cam/devs 2>/dev/null || true'; ")
                : ("cmd='if [ -f /run/rushell-cam/devs ]; then while read -r dev; do [ -n \"$dev\" ] && echo 1 > \"/sys/bus/usb/devices/$dev/authorized\" 2>/dev/null; done < /run/rushell-cam/devs; rm -f /run/rushell-cam/devs; fi; for a in /sys/bus/usb/devices/*/authorized; do [ -e \"$a\" ] && [ \"$(cat \"$a\" 2>/dev/null)\" = \"0\" ] && echo 1 > \"$a\" 2>/dev/null; done; for ic in /sys/bus/usb/devices/*:*/bInterfaceClass; do [ -e \"$ic\" ] && [ \"$(cat \"$ic\" 2>/dev/null)\" = \"0e\" ] && dev=$(basename \"$(dirname \"$ic\")\" | cut -d: -f1) && echo 0 > \"/sys/bus/usb/devices/$dev/authorized\" 2>/dev/null && echo 1 > \"/sys/bus/usb/devices/$dev/authorized\" 2>/dev/null; done'; ")) +
            "if sudo -n true 2>/dev/null; then sudo sh -c \"$cmd\"; else pkexec sh -c \"$cmd\"; fi"
        ];
        camToggleProc.running = true;
    }

    function runMicCommand(disableTarget) {
        let mute = disableTarget ? "1" : "0";
        micToggleProc.command = [
            "sh", "-c",
            "for s in $(pactl list short sources 2>/dev/null | awk '$2 !~ /\\.monitor$/ {print $2}'); do " +
            "pactl set-source-mute \"$s\" " + mute + " 2>/dev/null; " +
            "done; " +
            "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ " + mute + " 2>/dev/null || true"
        ];
        micToggleProc.running = true;
    }

    function toggleMic() {
        if (micToggleProc.running) return;
        let nextDisable = !micDisabled;
        micLocked = nextDisable;
        micDisabled = nextDisable;
        runMicCommand(nextDisable);
    }

    function mergeUnique(list, item) {
        let name = (item || "").trim();
        if (name.length === 0) return;
        if (list.indexOf(name) === -1) {
            list.push(name);
        }
    }

    Process {
        id: pollProc
        command: [
            "sh", "-c",
            "(for v in /dev/video*; do [ -e \"$v\" ] && exit 0; done; exit 1) && echo 'CAM_DISABLED 0' || echo 'CAM_DISABLED 1'; " +
            "wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | grep -q 'MUTED' && echo 'MIC_MUTED 1' || echo 'MIC_MUTED 0'; " +
            "for dev in /dev/video*; do " +
            "[ -e \"$dev\" ] || continue; " +
            "for pid in $(fuser \"$dev\" 2>/dev/null); do " +
            "comm=$(ps -p \"$pid\" -o comm= 2>/dev/null); " +
            "[ -n \"$comm\" ] && echo \"CAM $comm\"; " +
            "done; " +
            "done; " +
            "echo \"---PWDUMP---\"; " +
            "pw-dump 2>/dev/null"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text || "";
                let sepIdx = raw.indexOf("---PWDUMP---");
                let camSection = sepIdx >= 0 ? raw.slice(0, sepIdx) : "";
                let pwSection = sepIdx >= 0 ? raw.slice(sepIdx + 12).trim() : "";

                let nextMic = [];
                let nextCam = [];
                let nextCamDisabled = monitor.camDisabled;
                let micMuted = false;

                // 1. Hardware state & Direct V4L2 (/dev/video*) consumers
                if (camSection.trim().length > 0) {
                    let lines = camSection.trim().split("\n");
                    for (let i = 0; i < lines.length; i++) {
                        let line = lines[i].trim();
                        if (line === "CAM_DISABLED 1") {
                            nextCamDisabled = true;
                        } else if (line === "CAM_DISABLED 0") {
                            nextCamDisabled = false;
                        } else if (line === "MIC_MUTED 1") {
                            micMuted = true;
                        } else if (line === "MIC_MUTED 0") {
                            micMuted = false;
                        } else if (line.startsWith("CAM ")) {
                            monitor.mergeUnique(nextCam, line.slice(4));
                        }
                    }
                }

                monitor.camDisabled = nextCamDisabled;
                if (!micToggleProc.running) {
                    monitor.micDisabled = micMuted || monitor.micLocked;
                }

                // 2. PipeWire running input streams (Audio & Video)
                if (pwSection.length > 0) {
                    try {
                        let nodes = JSON.parse(pwSection);
                        for (let i = 0; i < nodes.length; i++) {
                            let node = nodes[i];
                            if (!node || node.type !== "PipeWire:Interface:Node") continue;
                            let info = node.info;
                            if (!info || info.state !== "running") continue;
                            let props = info.props;
                            if (!props) continue;

                            let mediaClass = props["media.class"] || "";
                            let isSinkMonitor = props["stream.capture.sink"] === true
                                || props["stream.capture.sink"] === "true"
                                || (props["node.name"] || "") === "rushell-monitor"
                                || (props["application.name"] || "") === "rushell-visualizer"
                                || (props["node.target"] || "").endsWith(".monitor");
                            let appName = props["application.name"]
                                || props["node.description"]
                                || props["node.name"]
                                || props["application.process.binary"]
                                || "";

                            if (mediaClass === "Stream/Input/Audio" && !isSinkMonitor) {
                                monitor.mergeUnique(nextMic, appName);
                            } else if (mediaClass === "Stream/Input/Video") {
                                monitor.mergeUnique(nextCam, appName);
                            }
                        }
                    } catch (e) {
                        // Ignore partial/malformed pw-dump output
                    }
                }

                // 3. Emit alerts for newly active apps after initial baseline
                if (monitor.initialized) {
                    for (let i = 0; i < nextCam.length; i++) {
                        if (monitor.prevCamApps.indexOf(nextCam[i]) === -1) {
                            monitor.privacyAlertTriggered("Camera", nextCam[i]);
                        }
                    }
                    for (let i = 0; i < nextMic.length; i++) {
                        if (monitor.prevMicApps.indexOf(nextMic[i]) === -1) {
                            monitor.privacyAlertTriggered("Microphone", nextMic[i]);
                        }
                    }
                } else {
                    monitor.initialized = true;
                }

                monitor.prevCamApps = nextCam.slice();
                monitor.prevMicApps = nextMic.slice();
                monitor.camApps = nextCam;
                monitor.micApps = nextMic;

                // 4. Enforce mic mute lock if an app/device became unmuted while micLocked
                if (monitor.micLocked && !micMuted && !micToggleProc.running) {
                    monitor.runMicCommand(true);
                }
            }
        }
    }

    Process {
        id: camToggleProc
        onExited: (exitCode, exitStatus) => {
            monitor.camToggling = false;
            if (!pollProc.running) {
                pollProc.running = true;
            }
        }
    }

    Process {
        id: micToggleProc
        onExited: (exitCode, exitStatus) => {
            if (!pollProc.running) {
                pollProc.running = true;
            }
        }
    }

    Timer {
        interval: 1500
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!pollProc.running) {
                pollProc.running = true;
            }
        }
    }
}
