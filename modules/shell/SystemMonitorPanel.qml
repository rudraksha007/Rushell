pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import ".."

// Expanding System Monitor OSD: vertical filled metric rectangles + hover info + color-coded temp screen
Item {
    id: sysmon

    property real cpuPct: 0.0
    property real ramPct: 0.0
    property real gpuPct: 0.0
    property real diskPct: 0.0
    property int cpuTemp: 0
    property int gpuTemp: 0
    property real netDownBps: 0
    property real netUpBps: 0

    property string cpuName: "CPU"
    property string gpuName: "GPU"
    property string ramDetail: "0.0 / 0.0 GB"
    property string diskDetail: "0.0 / 0.0 GB"
    property string hoveredDetail: ""
    readonly property int desiredHeight: contentCol.implicitHeight + 28

    property real prevCpuTotal: 0
    property real prevCpuIdle: 0
    property real prevNetRx: 0
    property real prevNetTx: 0
    property double prevNetTime: 0

    function tempColor(t) {
        if (t < 50) return Theme.green;
        if (t >= 80) return Theme.red;
        return Theme.yellow;
    }

    function formatRate(bps) {
        if (bps >= 1048576) {
            return (bps / 1048576).toFixed(1) + " MB/s";
        }
        return (bps / 1024).toFixed(1) + " KB/s";
    }

    // One-shot hardware name lookup (CPU & GPU model names)
    Process {
        id: hwInfoProc
        command: [
            "sh", "-c",
            "awk -F: '/model name/{gsub(/^[ \\t]+/,\"\",$2); print \"CPUNAME \" $2; exit}' /proc/cpuinfo; " +
            "g=$(lspci 2>/dev/null | awk -F: '/VGA|3D|Display/{print $3; exit}' | sed 's/^[ \\t]*//; s/ (rev .*//'); " +
            "[ -n \"$g\" ] && echo \"GPUNAME $g\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i].startsWith("CPUNAME ")) {
                        sysmon.cpuName = lines[i].slice(8).trim();
                    } else if (lines[i].startsWith("GPUNAME ")) {
                        sysmon.gpuName = lines[i].slice(8).trim();
                    }
                }
            }
        }
    }

    // Live stats polling every 2s
    Process {
        id: statsProc
        command: [
            "sh", "-c",
            "awk '/^cpu /{print \"CPU\", $2+$3+$4+$5+$6+$7+$8, $5+$6}' /proc/stat; " +
            "awk '/MemTotal:/{t=$2} /MemAvailable:/{a=$2} END{if(t>0) printf \"RAM %.3f %.1f %.1f\\n\", (t-a)/t, (t-a)/1048576, t/1048576}' /proc/meminfo; " +
            "gmax=0; for f in /sys/class/drm/card*/device/gpu_busy_percent; do [ -r \"$f\" ] && v=$(cat \"$f\" 2>/dev/null) && [ \"$v\" -gt \"$gmax\" ] 2>/dev/null && gmax=$v; done; echo \"GPU $gmax\"; " +
            "ct=0; gt=0; for d in /sys/class/hwmon/hwmon*; do n=$(cat \"$d/name\" 2>/dev/null); " +
            "if [ \"$n\" = \"k10temp\" ] || [ \"$n\" = \"coretemp\" ]; then t=$(cat \"$d/temp1_input\" 2>/dev/null); [ -n \"$t\" ] && ct=$((t/1000)); fi; " +
            "if [ \"$n\" = \"amdgpu\" ]; then t=$(cat \"$d/temp1_input\" 2>/dev/null); [ -n \"$t\" ] && [ $((t/1000)) -gt \"$gt\" ] && gt=$((t/1000)); fi; " +
            "done; echo \"TEMP $ct $gt\"; " +
            "awk 'NR>2 {gsub(/:/,\" \",$0); if($1!=\"lo\"){rx+=$2; tx+=$10}} END {printf \"NET %.0f %.0f\\n\", rx, tx}' /proc/net/dev; " +
            "df -Pk / | awk 'NR==2{t=$(NF-4); u=$(NF-3); if(t>0) printf \"DISK %.3f %.1f %.1f\\n\", u/t, u/1048576, t/1048576}'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    let parts = lines[i].trim().split(/\s+/);
                    if (parts[0] === "CPU" && parts.length >= 3) {
                        let total = parseFloat(parts[1]);
                        let idle = parseFloat(parts[2]);
                        if (sysmon.prevCpuTotal > 0 && total > sysmon.prevCpuTotal) {
                            let dTotal = total - sysmon.prevCpuTotal;
                            let dIdle = idle - sysmon.prevCpuIdle;
                            sysmon.cpuPct = Math.max(0, Math.min(1, (dTotal - dIdle) / dTotal));
                        }
                        sysmon.prevCpuTotal = total;
                        sysmon.prevCpuIdle = idle;
                    } else if (parts[0] === "RAM" && parts.length >= 4) {
                        sysmon.ramPct = Math.max(0, Math.min(1, parseFloat(parts[1])));
                        sysmon.ramDetail = parts[2] + " / " + parts[3] + " GB";
                    } else if (parts[0] === "GPU" && parts.length >= 2) {
                        sysmon.gpuPct = Math.max(0, Math.min(1, parseFloat(parts[1]) / 100.0));
                    } else if (parts[0] === "DISK" && parts.length >= 4) {
                        sysmon.diskPct = Math.max(0, Math.min(1, parseFloat(parts[1])));
                        sysmon.diskDetail = parts[2] + " / " + parts[3] + " GB";
                    } else if (parts[0] === "TEMP" && parts.length >= 3) {
                        sysmon.cpuTemp = parseInt(parts[1]) || 0;
                        sysmon.gpuTemp = parseInt(parts[2]) || 0;
                    } else if (parts[0] === "NET" && parts.length >= 3) {
                        let rx = parseFloat(parts[1]) || 0;
                        let tx = parseFloat(parts[2]) || 0;
                        let now = Date.now();
                        if (sysmon.prevNetTime > 0 && now > sysmon.prevNetTime) {
                            let dt = (now - sysmon.prevNetTime) / 1000.0;
                            sysmon.netDownBps = Math.max(0, (rx - sysmon.prevNetRx) / dt);
                            sysmon.netUpBps = Math.max(0, (tx - sysmon.prevNetTx) / dt);
                        }
                        sysmon.prevNetRx = rx;
                        sysmon.prevNetTx = tx;
                        sysmon.prevNetTime = now;
                    }
                }
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statsProc.running) statsProc.running = true;
        }
    }

    Component.onCompleted: hwInfoProc.running = true

    ColumnLayout {
        id: contentCol
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 14
        }
        spacing: 12

        // 1. Bigger Color-Coded Temp Screen on top (<50: green, 80+: red, else yellow)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 60
            radius: 14
            color: Theme.bgElevated
            border.color: Theme.outlineVariant
            border.width: 1

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 16
                    rightMargin: 16
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 8

                    Text {
                        text: "󰔏"
                        font.family: Theme.fontFamily
                        font.pixelSize: 20
                        color: sysmon.tempColor(sysmon.cpuTemp)
                    }

                    Text {
                        text: "CPU"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textSecondary
                    }

                    Text {
                        text: sysmon.cpuTemp + "°C"
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                        color: sysmon.tempColor(sysmon.cpuTemp)
                    }

                    Item { Layout.fillWidth: true }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 28
                    Layout.alignment: Qt.AlignVCenter
                    color: Theme.outlineVariant
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 8

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "GPU"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textSecondary
                    }

                    Text {
                        text: sysmon.gpuTemp + "°C"
                        font.family: Theme.fontFamily
                        font.pixelSize: 22
                        font.bold: true
                        color: sysmon.tempColor(sysmon.gpuTemp)
                    }
                }
            }
        }

        // 2. Network Metrics (Download / Upload in KB/s & MB/s)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 48
            radius: 14
            color: Theme.bgElevated
            border.color: Theme.outlineVariant
            border.width: 1

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 16
                    rightMargin: 16
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 6

                    Text {
                        text: "󰁅"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: Theme.green
                    }

                    Text {
                        text: "DOWN"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }

                    Text {
                        text: sysmon.formatRate(sysmon.netDownBps)
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 24
                    Layout.alignment: Qt.AlignVCenter
                    color: Theme.outlineVariant
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 6

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "󰁝"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: Theme.accent
                    }

                    Text {
                        text: "UP"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }

                    Text {
                        text: sysmon.formatRate(sysmon.netUpBps)
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }
            }
        }

        // 3. Disk Usage Progress Bar
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: diskCol.implicitHeight + 20
            radius: 14
            color: Theme.bgElevated
            border.color: diskMouse.containsMouse ? Theme.yellow : Theme.outlineVariant
            border.width: 1

            ColumnLayout {
                id: diskCol
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: 16
                    rightMargin: 16
                }
                spacing: 7

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "󰋊"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: Theme.yellow
                    }

                    Text {
                        text: "DISK (/)"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: sysmon.diskDetail + " (" + Math.round(sysmon.diskPct * 100) + "%)"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 7
                    radius: 3.5
                    color: Qt.rgba(1, 1, 1, 0.08)
                    clip: true

                    Rectangle {
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        width: Math.max(0, parent.width * sysmon.diskPct)
                        radius: 3.5
                        color: Theme.yellow
                        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    }
                }
            }

            MouseArea {
                id: diskMouse
                anchors.fill: parent
                hoverEnabled: true
                onEntered: sysmon.hoveredDetail = "Disk (/): " + sysmon.diskDetail
                onExited: if (sysmon.hoveredDetail.startsWith("Disk (/):")) sysmon.hoveredDetail = ""
            }
        }

        // 4. Vertical metric rectangles in a RowLayout (fixed height so hover detail expands the frame instead)
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 170
            spacing: 12

            // CPU Vertical Pillar
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 14
                color: Theme.bgElevated
                border.color: cpuMouse.containsMouse ? Theme.accent : Theme.outlineVariant
                border.width: 1
                clip: true

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        margins: 1
                    }
                    height: Math.max(0, (parent.height - 2) * sysmon.cpuPct)
                    radius: 13
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                    Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰍛"
                        font.family: Theme.fontFamily
                        font.pixelSize: 32
                        color: Theme.accent
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(sysmon.cpuPct * 100) + "%"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                MouseArea {
                    id: cpuMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: sysmon.hoveredDetail = sysmon.cpuName
                    onExited: if (sysmon.hoveredDetail === sysmon.cpuName) sysmon.hoveredDetail = ""
                }
            }

            // RAM Vertical Pillar
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 14
                color: Theme.bgElevated
                border.color: ramMouse.containsMouse ? Theme.secondary : Theme.outlineVariant
                border.width: 1
                clip: true

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        margins: 1
                    }
                    height: Math.max(0, (parent.height - 2) * sysmon.ramPct)
                    radius: 13
                    color: Qt.rgba(Theme.secondary.r, Theme.secondary.g, Theme.secondary.b, 0.35)
                    Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰘚"
                        font.family: Theme.fontFamily
                        font.pixelSize: 32
                        color: Theme.secondary
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(sysmon.ramPct * 100) + "%"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                MouseArea {
                    id: ramMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: sysmon.hoveredDetail = "RAM: " + sysmon.ramDetail
                    onExited: if (sysmon.hoveredDetail.startsWith("RAM:")) sysmon.hoveredDetail = ""
                }
            }

            // GPU Vertical Pillar
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 14
                color: Theme.bgElevated
                border.color: gpuMouse.containsMouse ? Theme.green : Theme.outlineVariant
                border.width: 1
                clip: true

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                        margins: 1
                    }
                    height: Math.max(0, (parent.height - 2) * sysmon.gpuPct)
                    radius: 13
                    color: Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.35)
                    Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰢮"
                        font.family: Theme.fontFamily
                        font.pixelSize: 32
                        color: Theme.green
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Math.round(sysmon.gpuPct * 100) + "%"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.textPrimary
                    }
                }

                MouseArea {
                    id: gpuMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: sysmon.hoveredDetail = sysmon.gpuName
                    onExited: if (sysmon.hoveredDetail === sysmon.gpuName) sysmon.hoveredDetail = ""
                }
            }
        }

        // 3. Expanding full-name hover detail pill
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: hoverText.implicitHeight + 14
            radius: 10
            color: Qt.rgba(1, 1, 1, 0.06)
            border.color: Theme.outlineVariant
            border.width: 1
            visible: sysmon.hoveredDetail.length > 0

            Text {
                id: hoverText
                anchors {
                    fill: parent
                    margins: 7
                }
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: sysmon.hoveredDetail
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: Theme.textPrimary
            }
        }
    }
}
