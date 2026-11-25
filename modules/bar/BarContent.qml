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
    property bool isRecording: false
    signal toggleActionCenter()
    signal toggleWifi()
    signal toggleBluetooth()
    signal toggleSysmon()
    signal togglePrivacy()
    signal toggleRecording()

    implicitHeight: Theme.barHeight

    // 1. LEFT: Workspaces frosted pill
    Rectangle {
        anchors {
            left: parent.left
            leftMargin: 10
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

    // 2. CENTER: Futuristic macOS-style Clock pill
    Rectangle {
        anchors.centerIn: parent
        implicitWidth: clockWidget.implicitWidth + 28
        implicitHeight: 30
        radius: 15
        color: Qt.rgba(1, 1, 1, 0.06)
        border.color: Qt.rgba(1, 1, 1, 0.11)
        border.width: 1

        ClockWidget {
            id: clockWidget
            anchors.centerIn: parent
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
        readonly property color activeGreen: "#4ADE80"
        anchors {
            right: rightControlPill.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        implicitWidth: privacyRow.implicitWidth + 16
        implicitHeight: 32
        radius: 16
        color: anyActive
            ? (privacyMouse.containsMouse ? Qt.rgba(0.29, 0.87, 0.50, 0.30) : Qt.rgba(0.29, 0.87, 0.50, 0.20))
            : (privacyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05))
        border.color: anyActive
            ? (privacyMouse.containsMouse ? "#86EFAC" : activeGreen)
            : (privacyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.09))
        border.width: anyActive ? 1.5 : 1

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: privacyRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: "󰄀"
                font.family: Theme.fontFamily
                font.pixelSize: barContent.camActive ? 17 : 16
                font.bold: barContent.camActive
                color: barContent.camActive
                    ? privacyPocket.activeGreen
                    : (privacyMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
                Behavior on color { ColorAnimation { duration: 150 } }
            }

            Text {
                text: "󰍬"
                font.family: Theme.fontFamily
                font.pixelSize: barContent.micActive ? 17 : 16
                font.bold: barContent.micActive
                color: barContent.micActive
                    ? privacyPocket.activeGreen
                    : (privacyMouse.containsMouse ? Theme.textPrimary : Theme.textMuted)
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
                width: 1
                height: 14
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            Battery {
                id: batteryIndicator
            }

            Tray {
                id: systemTray
            }

            NotificationButton {
                id: notifBtn
                notificationServer: barContent.notificationServer
                onTogglePanel: barContent.toggleActionCenter()
            }
        }
    }
}
