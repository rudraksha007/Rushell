pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Widgets
import ".."

// Embedded Action Center placed inside ShellFrame's expandable right edge
Item {
    id: actionCenter

    property var notificationServer: null
    property bool dndEnabled: false
    property bool turboEnabled: false
    property bool focusMode: false
    property bool isRecording: false
    property bool keepAwakeEnabled: false
    property bool autoKeepAwake: false

    signal closeRequested()
    signal toggleDnd()
    signal toggleFocusMode()
    signal toggleRecording()
    signal toggleKeepAwake()

    // Read current hp-wmi pwm1_enable status (0 = Turbo/Full speed, 2 = Auto)
    Process {
        id: turboStatusProc
        command: ["sh", "-c", "cat /sys/devices/platform/hp-wmi/hwmon/hwmon*/pwm1_enable 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                let val = text.trim();
                actionCenter.turboEnabled = (val === "0");
            }
        }
    }

    // Toggle turbo mode: direct write if permitted (e.g. via udev rule), else passwordless sudo, else pkexec
    Process {
        id: turboToggleProc
        command: [
            "sh", "-c",
            "f=$(ls /sys/devices/platform/hp-wmi/hwmon/hwmon*/pwm1_enable 2>/dev/null | head -n1); " +
            "[ -z \"$f\" ] && exit 1; " +
            "cur=$(cat \"$f\" 2>/dev/null); " +
            "next=$([ \"$cur\" = \"0\" ] && echo 2 || echo 0); " +
            "if [ -w \"$f\" ]; then echo \"$next\" > \"$f\"; " +
            "elif sudo -n true 2>/dev/null; then echo \"$next\" | sudo tee \"$f\" >/dev/null; " +
            "else echo \"$next\" | pkexec tee \"$f\" >/dev/null; fi"
        ]
        onExited: (exitCode, exitStatus) => {
            turboStatusProc.running = true;
        }
    }

    Timer {
        interval: 4000
        running: actionCenter.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            turboStatusProc.running = true;
        }
    }

    // Take frozen region screenshot via hyprshot into ~/Pictures/Screenshots
    Process {
        id: screenshotProc
        command: [
            "sh", "-c",
            "sleep 0.2; mkdir -p \"$HOME/Pictures/Screenshots\" && hyprshot -m region -z -o \"$HOME/Pictures/Screenshots\""
        ]
    }

    Component.onCompleted: {
        turboStatusProc.running = true;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 12

        // 1. Heading ("Notifications") + Top-Right Clear Button
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            spacing: 8

            Text {
                text: "Notifications"
                font.family: Theme.fontFamily
                font.pixelSize: 16
                font.bold: true
                color: Theme.textPrimary
            }

            Item { Layout.fillWidth: true }

            // Clear button (top right besides heading)
            Rectangle {
                implicitWidth: clearBtnRow.implicitWidth + 16
                implicitHeight: 28
                radius: Theme.cornerRadius / 2
                color: clearMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.color: Theme.outlineVariant
                border.width: 1
                opacity: (actionCenter.notificationServer && actionCenter.notificationServer.trackedNotifications && actionCenter.notificationServer.trackedNotifications.values.length > 0) ? 1.0 : 0.5

                RowLayout {
                    id: clearBtnRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        text: "Clear"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.Medium
                        color: Theme.textPrimary
                    }
                }

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (actionCenter.notificationServer && actionCenter.notificationServer.trackedNotifications) {
                            let list = actionCenter.notificationServer.trackedNotifications.values;
                            for (let i = list.length - 1; i >= 0; i--) {
                                list[i].dismiss();
                            }
                        }
                    }
                }
            }
        }

        // 2. Notification List View
        ListView {
            id: notifListView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            model: actionCenter.notificationServer ? actionCenter.notificationServer.trackedNotifications : null

            delegate: Rectangle {
                id: notifItem
                required property var modelData
                required property int index

                width: notifListView.width
                implicitHeight: itemLayout.implicitHeight + 20
                radius: Theme.cornerRadius
                color: notifMouseArea.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.color: notifMouseArea.containsMouse ? Theme.accent : Theme.outlineVariant
                border.width: 1
                clip: true

                Behavior on border.color { ColorAnimation { duration: 150 } }
                Behavior on color { ColorAnimation { duration: 150 } }

                RowLayout {
                    id: itemLayout
                    anchors {
                        fill: parent
                        margins: 10
                    }
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: 8
                        color: Theme.surfaceContainerHigh
                        clip: true

                        IconImage {
                            id: appIconImg
                            anchors.centerIn: parent
                            implicitSize: 22
                            source: notifItem.modelData ? (notifItem.modelData.appIcon || notifItem.modelData.image || "") : ""
                            visible: source.toString().length > 0
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !appIconImg.visible
                            text: "󰂚"
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            color: Theme.primary
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 0
                                elide: Text.ElideRight
                                text: notifItem.modelData ? notifItem.modelData.appName : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: Theme.primary
                            }

                            Text {
                                text: "✕"
                                font.pixelSize: 10
                                color: Theme.textMuted
                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (notifItem.modelData) {
                                            notifItem.modelData.dismiss();
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            elide: Text.ElideRight
                            text: notifItem.modelData ? notifItem.modelData.summary : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: true
                            color: Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: notifItem.modelData ? notifItem.modelData.body : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textSecondary
                            visible: text.length > 0
                        }
                    }
                }

                MouseArea {
                    id: notifMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (!notifItem.modelData) return;
                        if (notifItem.modelData.actions && notifItem.modelData.actions.length > 0) {
                            let defaultAct = notifItem.modelData.actions.find(a => a.identifier === "default") || notifItem.modelData.actions[0];
                            if (defaultAct) {
                                defaultAct.invoke();
                            }
                        }
                        notifItem.modelData.dismiss();
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !actionCenter.notificationServer || !actionCenter.notificationServer.trackedNotifications || actionCenter.notificationServer.trackedNotifications.values.length === 0
                text: "No notifications"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeNormal
                color: Theme.textMuted
            }
        }

        // 3. Quick Actions Section (Bottom of Action Center)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                Layout.leftMargin: 4
                text: "Quick Actions"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: Theme.textSecondary
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 8
                rowSpacing: 8

                // a. Turbo Mode (Fan Boost)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: Theme.cornerRadius
                    color: actionCenter.turboEnabled
                           ? Theme.accent
                           : (turboMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    border.color: actionCenter.turboEnabled ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰈐"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: actionCenter.turboEnabled ? Theme.bgBase : Theme.textPrimary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Turbo"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: actionCenter.turboEnabled ? Theme.bgBase : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: turboMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!turboToggleProc.running) {
                                turboToggleProc.running = true;
                            }
                        }
                    }
                }

                // b. DND (Mute Notifications)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: Theme.cornerRadius
                    color: actionCenter.dndEnabled
                           ? Theme.accent
                           : (dndMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    border.color: actionCenter.dndEnabled ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: actionCenter.dndEnabled ? "󰂛" : "󰂚"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: actionCenter.dndEnabled ? Theme.bgBase : Theme.textPrimary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "DND"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: actionCenter.dndEnabled ? Theme.bgBase : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: dndMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: actionCenter.toggleDnd()
                    }
                }

                // c. Focus Mode (hide bottom music visualization)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: Theme.cornerRadius
                    color: actionCenter.focusMode
                           ? Theme.accent
                           : (focusMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    border.color: actionCenter.focusMode ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: actionCenter.focusMode ? "󰈉" : "󰈈"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: actionCenter.focusMode ? Theme.bgBase : Theme.textPrimary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Focus"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: actionCenter.focusMode ? Theme.bgBase : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: focusMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: actionCenter.toggleFocusMode()
                    }
                }

                // d. Screen Record (gpu-screen-recorder -> ~/Videos/Recordings)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: Theme.cornerRadius
                    color: actionCenter.isRecording
                           ? Theme.red
                           : (recordMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    border.color: actionCenter.isRecording ? Theme.red : Theme.outlineVariant
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: actionCenter.isRecording ? "󰑊" : "󰻃"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: actionCenter.isRecording ? Theme.bgBase : Theme.textPrimary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: actionCenter.isRecording ? "Stop Rec" : "Record"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: actionCenter.isRecording ? Theme.bgBase : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: recordMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!actionCenter.isRecording) {
                                actionCenter.closeRequested();
                            }
                            actionCenter.toggleRecording();
                        }
                    }
                }

                // e. Screenshot (hyprshot -z -> ~/Pictures/Screenshots)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: Theme.cornerRadius
                    color: shotMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰄀"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: Theme.textPrimary
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Screenshot"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: shotMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            actionCenter.closeRequested();
                            if (!screenshotProc.running) {
                                screenshotProc.running = true;
                            }
                        }
                    }
                }

                // f. Keep Awake (inhibit idle lock manually; also shows auto-active state during video playback)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 64
                    radius: Theme.cornerRadius
                    color: actionCenter.keepAwakeEnabled
                           ? Theme.accent
                           : (awakeMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    border.color: (actionCenter.keepAwakeEnabled || actionCenter.autoKeepAwake)
                           ? Theme.accent
                           : Theme.outlineVariant
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: (actionCenter.keepAwakeEnabled || actionCenter.autoKeepAwake) ? "󰅶" : "󰛊"
                            font.family: Theme.fontFamily
                            font.pixelSize: 18
                            color: actionCenter.keepAwakeEnabled
                                   ? Theme.bgBase
                                   : (actionCenter.autoKeepAwake ? Theme.accent : Theme.textPrimary)
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: actionCenter.keepAwakeEnabled
                                  ? "Keep Awake"
                                  : (actionCenter.autoKeepAwake ? "Auto Awake" : "Keep Awake")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: Font.Medium
                            color: actionCenter.keepAwakeEnabled
                                   ? Theme.bgBase
                                   : (actionCenter.autoKeepAwake ? Theme.accent : Theme.textPrimary)
                        }
                    }

                    MouseArea {
                        id: awakeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: actionCenter.toggleKeepAwake()
                    }
                }
            }
        }
    }
}
