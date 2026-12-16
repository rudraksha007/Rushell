import QtQuick
import QtQuick.Layouts
import "."
import ".."
import "../notifications"

// Futuristic macOS-inspired top bar embedded in ShellFrame's top edge
Item {
    id: barContent

    property var notificationServer: null
    property bool camActive: false
    property bool micActive: false
    property bool camDisabled: false
    property bool micDisabled: false
    property bool isRecording: false
    property bool oskOpen: false
    property bool calendarOpen: false
    property var watcherService: null
    signal toggleActionCenter()
    signal toggleWifi()
    signal toggleBluetooth()
    signal toggleSysmon()
    signal togglePrivacy()
    signal toggleRecording()
    signal togglePower()
    signal toggleScreenTime()
    signal toggleOsk()
    signal toggleCalendar()

    implicitHeight: Theme.barHeight

    // 1. FAR LEFT: Power button pill
    Rectangle {
        id: powerPocket
        anchors {
            left: parent.left
            leftMargin: 10
            verticalCenter: parent.verticalCenter
        }
        implicitWidth: 32
        implicitHeight: 32
        radius: 16
        color: powerMouse.containsMouse ? Qt.rgba(0.97, 0.44, 0.44, 0.22) : Qt.rgba(1, 1, 1, 0.05)
        border.color: powerMouse.containsMouse ? "#F87171" : Qt.rgba(1, 1, 1, 0.09)
        border.width: 1

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Text {
            anchors.centerIn: parent
            text: "󰐥"
            font.family: Theme.fontFamily
            font.pixelSize: 16
            color: powerMouse.containsMouse ? "#F87171" : Theme.textPrimary
            Behavior on color { ColorAnimation { duration: 150 } }
        }

        MouseArea {
            id: powerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: barContent.togglePower()
        }
    }

    // 2. LEFT: Workspaces frosted pill
    Rectangle {
        anchors {
            left: powerPocket.right
            leftMargin: 8
            verticalCenter: parent.verticalCenter
        }
        implicitWidth: wsRow.implicitWidth + 18
        implicitHeight: 28
        radius: 14
        color: Qt.rgba(1, 1, 1, 0.05)
        border.color: Qt.rgba(1, 1, 1, 0.09)
        border.width: 1

        RowLayout {
            id: wsRow
            anchors.centerIn: parent
            spacing: Theme.spacing

            Workspaces {
                id: workspaces
            }
        }
    }

    // 2. CENTER: Futuristic macOS-style Clock pill (click to open Calendar)
    Rectangle {
        anchors.centerIn: parent
        implicitWidth: clockWidget.implicitWidth + 28
        implicitHeight: 30
        radius: 15
        color: barContent.calendarOpen
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
            : (clockMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.06))
        border.color: barContent.calendarOpen ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : Qt.rgba(1, 1, 1, 0.11)
        border.width: 1

        ClockWidget {
            id: clockWidget
            anchors.centerIn: parent
        }

        MouseArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: barContent.toggleCalendar()
        }
    }

    // 3a. RIGHT-INNER: Recording indicator pill (visible whenever gpu-screen-recorder is active)
    Rectangle {
        id: recPocket
        visible: barContent.isRecording
        anchors {
            right: privacyPocket.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        implicitWidth: recRow.implicitWidth + 16
        implicitHeight: 32
        radius: 16
        color: recMouse.containsMouse ? Qt.rgba(0.97, 0.44, 0.44, 0.30) : Qt.rgba(0.97, 0.44, 0.44, 0.20)
        border.color: recMouse.containsMouse ? "#FCA5A5" : "#F87171"
        border.width: 1.5

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: recRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: "󰑊"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                color: "#F87171"
            }

            Text {
                text: "REC"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                font.bold: true
                color: "#F87171"
            }
        }

        MouseArea {
            id: recMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: barContent.toggleRecording()
        }
    }

    // 3. RIGHT-INNER: Separate Privacy Indicators pocket (Camera + Mic)
    Rectangle {
        id: privacyPocket
        readonly property bool anyActive: barContent.camActive || barContent.micActive
        readonly property bool anyDisabled: barContent.camDisabled || barContent.micDisabled
        readonly property color activeGreen: "#4ADE80"
        readonly property color disabledRed: "#F87171"
        anchors {
            right: screenTimePocket.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        implicitWidth: privacyRow.implicitWidth + 16
        implicitHeight: 32
        radius: 16
        color: anyDisabled
            ? (privacyMouse.containsMouse ? Qt.rgba(0.97, 0.44, 0.44, 0.30) : Qt.rgba(0.97, 0.44, 0.44, 0.20))
            : (anyActive
                ? (privacyMouse.containsMouse ? Qt.rgba(0.29, 0.87, 0.50, 0.30) : Qt.rgba(0.29, 0.87, 0.50, 0.20))
                : (privacyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05)))
        border.color: anyDisabled
            ? (privacyMouse.containsMouse ? "#FCA5A5" : disabledRed)
            : (anyActive
                ? (privacyMouse.containsMouse ? "#86EFAC" : activeGreen)
                : (privacyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.09)))
        border.width: (anyActive || anyDisabled) ? 1.5 : 1

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: privacyRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: "󰄀"
                font.family: Theme.fontFamily
                font.pixelSize: (barContent.camActive || barContent.camDisabled) ? 17 : 16
                font.bold: barContent.camActive || barContent.camDisabled
                color: barContent.camDisabled
                    ? privacyPocket.disabledRed
                    : (barContent.camActive
                        ? privacyPocket.activeGreen
                        : (privacyMouse.containsMouse ? Theme.textPrimary : Theme.textMuted))
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                text: barContent.micDisabled ? "󰍭" : "󰍬"
                font.family: Theme.fontFamily
                font.pixelSize: (barContent.micActive || barContent.micDisabled) ? 17 : 16
                font.bold: barContent.micActive || barContent.micDisabled
                color: barContent.micDisabled
                    ? privacyPocket.disabledRed
                    : (barContent.micActive
                        ? privacyPocket.activeGreen
                        : (privacyMouse.containsMouse ? Theme.textPrimary : Theme.textMuted))
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }

        MouseArea {
            id: privacyMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: barContent.togglePrivacy()
        }
    }

    // 3b. RIGHT-INNER: Screen Time pill (shows today's screen time + toggles Screen Time panel)
    Rectangle {
        id: screenTimePocket
        anchors {
            right: rightControlPill.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        visible: ComponentRegistry.hasComponent("watcher")
        implicitWidth: visible ? (screenTimeRow.implicitWidth + 18) : 0
        implicitHeight: 32
        radius: 16
        color: screenTimeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05)
        border.color: screenTimeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.09)
        border.width: 1

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: screenTimeRow
            anchors.centerIn: parent
            spacing: 6

            Text {
                text: "󰔟"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                color: Theme.accent
            }

            Text {
                text: barContent.watcherService ? barContent.watcherService.formattedToday : "0m"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.Medium
                color: Theme.textPrimary
            }
        }

        MouseArea {
            id: screenTimeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: barContent.toggleScreenTime()
        }
    }

    // 4. RIGHT: Unified Control Center pill (Sysmon + Wi-Fi + Bluetooth + Battery + Tray + Action Center)
    Rectangle {
        id: rightControlPill
        anchors {
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        implicitWidth: rightControls.implicitWidth + 16
        implicitHeight: 32
        radius: 16
        color: Qt.rgba(1, 1, 1, 0.05)
        border.color: Qt.rgba(1, 1, 1, 0.09)
        border.width: 1

        RowLayout {
            id: rightControls
            anchors.centerIn: parent
            spacing: 6

            // System Monitor trigger
            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                radius: 14
                color: sysmonMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰍛"
                    font.family: Theme.fontFamily
                    font.pixelSize: 19
                    color: Theme.textPrimary
                }

                MouseArea {
                    id: sysmonMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barContent.toggleSysmon()
                }
            }

            WifiButton {
                id: wifiBtn
                onClicked: barContent.toggleWifi()
            }

            BluetoothButton {
                id: btBtn
                onClicked: barContent.toggleBluetooth()
            }

            Rectangle {
                implicitWidth: 1
                implicitHeight: 14
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            Battery {
                id: batteryIndicator
            }

            Tray {
                id: systemTray
            }

            // On-Screen Keyboard toggle button
            Rectangle {
                id: oskBtn
                implicitWidth: 34
                implicitHeight: 30
                radius: 10
                color: barContent.oskOpen
                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                    : (oskBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent")
                border.color: barContent.oskOpen ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : "transparent"
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰌌"
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    color: (barContent.oskOpen || oskBtnMouse.containsMouse) ? Theme.accent : Theme.textPrimary
                }

                MouseArea {
                    id: oskBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: barContent.toggleOsk()
                }
            }

            NotificationButton {
                id: notifBtn
                notificationServer: barContent.notificationServer
                onTogglePanel: barContent.toggleActionCenter()
            }
        }
    }
}
