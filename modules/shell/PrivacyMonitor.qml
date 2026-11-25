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

    property bool initialized: false
    property var prevMicApps: []
    property var prevCamApps: []

    signal privacyAlertTriggered(string deviceType, string appName)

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

                // 1. Direct V4L2 (/dev/video*) consumers
                if (camSection.trim().length > 0) {
                    let lines = camSection.trim().split("\n");
                    for (let i = 0; i < lines.length; i++) {
                        let line = lines[i].trim();
                        if (line.startsWith("CAM ")) {
                            monitor.mergeUnique(nextCam, line.slice(4));
                        }
                    }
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
