pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.modules
import "../components"

ColumnLayout {
    id: page
    spacing: 14

    property bool supervisorRunning: false
    property int supervisorPid: 0
    property var servicesList: []
    property string lastError: ""

    function refreshStatus() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
    }

    function sendServiceCmd(cmdName, serviceId) {
        let proc = cmdComponent.createObject(page, {
            payloadJson: JSON.stringify({ cmd: cmdName, id: serviceId })
        });
        if (proc) {
            proc.running = true;
        }
    }

    function statusColor(statusStr) {
        if (statusStr === "Running") return Theme.accent;
        if (statusStr === "Failed") return Theme.error || "#ef4444";
        if (statusStr === "Starting") return "#f59e0b";
        return Theme.textMuted;
    }

    Process {
        id: statusProc
        command: [
            "python3", "-c",
            `
import json, os, socket
rt = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
sock = os.path.join(rt, "rushell-supervisor.sock")
if not os.path.exists(sock):
    print(json.dumps({"ok": False, "error": "Supervisor is not running"}))
else:
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(2.0)
            s.connect(sock)
            s.sendall(b'{"cmd":"status"}\\n')
            buf = b""
            while True:
                chunk = s.recv(4096)
                if not chunk:
                    break
                buf += chunk
                if b"\\n" in buf:
                    break
            print(buf.decode("utf-8", errors="replace").strip())
    except Exception as e:
        print(json.dumps({"ok": False, "error": str(e)}))
`
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text.trim() || "{}");
                    if (data.ok) {
                        page.supervisorRunning = true;
                        page.supervisorPid = data.pid || 0;
                        page.servicesList = Array.isArray(data.services) ? data.services : [];
                        page.lastError = "";
                    } else {
                        page.supervisorRunning = false;
                        page.supervisorPid = 0;
                        page.lastError = data.error || "Supervisor unavailable";
                    }
                } catch (e) {
                    page.supervisorRunning = false;
                    page.lastError = "Failed to query supervisor";
                }
            }
        }
    }

    property Component cmdComponent: Component {
        Process {
            id: svcCmdProc
            property string payloadJson: "{}"
            command: [
                "python3", "-c",
                `
import os, socket, sys
rt = os.environ.get("XDG_RUNTIME_DIR") or "/tmp"
sock = os.path.join(rt, "rushell-supervisor.sock")
if not os.path.exists(sock):
    sys.exit(1)
with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
    s.settimeout(3.0)
    s.connect(sock)
    s.sendall((sys.argv[1] + "\\n").encode("utf-8"))
    s.recv(4096)
`,
                svcCmdProc.payloadJson
            ]
            onExited: {
                page.refreshStatus();
                svcCmdProc.destroy();
            }
        }
    }

    Timer {
        interval: 2000
        running: page.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: page.refreshStatus()
    }

    Component.onCompleted: page.refreshStatus()

    SettingsCard {
        Layout.fillWidth: true
        title: "Session Supervisor"
        subtitle: page.supervisorRunning
            ? ("Managing background daemons (PID " + page.supervisorPid + ")")
            : (page.lastError || "Supervisor is not running")

        SettingsRow {
            title: "Supervisor Status"
            description: page.supervisorRunning ? "Running" : "Stopped"

            SettingsButton {
                text: "Refresh"
                onClicked: page.refreshStatus()
            }
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        title: "Managed Background Services"
        subtitle: "Each service runs as an independent process managed by rushell-supervisor."

        Text {
            Layout.fillWidth: true
            text: page.supervisorRunning ? "No managed services registered." : "Start Rushell or rushell-supervisor to inspect live service health."
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
            visible: page.servicesList.length === 0
        }

        Repeater {
            model: page.servicesList

            delegate: SettingsRow {
                id: svcRow
                required property var modelData
                readonly property string svcId: modelData.id || ""
                readonly property string svcStatus: modelData.status || "Stopped"
                readonly property bool svcEnabled: Boolean(modelData.enabled)

                title: (modelData.name || svcId) + " — " + svcStatus
                description: {
                    let parts = [];
                    if (modelData.description) parts.push(modelData.description);
                    if (modelData.pid) parts.push("PID " + modelData.pid);
                    if (modelData.restarts > 0) parts.push("Restarts: " + modelData.restarts);
                    if (modelData.error) parts.push("Error: " + modelData.error);
                    return parts.join(" • ");
                }

                RowLayout {
                    spacing: 8

                    Text {
                        text: svcRow.svcStatus
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: page.statusColor(svcRow.svcStatus)
                    }

                    SettingsButton {
                        text: svcRow.svcStatus === "Running" ? "Restart" : "Start"
                        onClicked: page.sendServiceCmd(svcRow.svcStatus === "Running" ? "restart" : "start", svcRow.svcId)
                    }

                    SettingsToggle {
                        checked: svcRow.svcEnabled
                        onToggled: value => page.sendServiceCmd(value ? "enable" : "disable", svcRow.svcId)
                    }
                }
            }
        }
    }
}
