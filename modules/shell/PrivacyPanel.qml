pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Expanding Privacy OSD: shows active Camera and Microphone consumers
Item {
    id: panel

    property var camApps: []
    property var micApps: []
    property bool camDisabled: false
    property bool micDisabled: false
    property bool camToggling: false
    readonly property int desiredHeight: contentCol.implicitHeight + 28

    signal toggleCam()
    signal toggleMic()

    component SensorToggleButton: Rectangle {
        id: toggleBtn
        property bool disabledState: false
        property bool busy: false
        signal clicked()

        implicitWidth: btnRow.implicitWidth + 16
        implicitHeight: 24
        radius: 8
        color: toggleBtn.disabledState
            ? (btnMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.28) : Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.18))
            : (btnMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.14) : Qt.rgba(1, 1, 1, 0.06))
        border.color: toggleBtn.disabledState
            ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.55)
            : (btnMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.35) : Theme.outlineVariant)
        border.width: 1
        opacity: toggleBtn.busy ? 0.6 : 1.0

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            id: btnRow
            anchors.centerIn: parent
            spacing: 4

            Text {
                text: toggleBtn.disabledState ? "󰄬" : "󰜺"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: toggleBtn.disabledState ? Theme.red : (btnMouse.containsMouse ? Theme.red : Theme.textSecondary)
            }

            Text {
                text: toggleBtn.busy ? "..." : (toggleBtn.disabledState ? "Disabled" : "Disable")
                font.family: Theme.fontFamily
                font.pixelSize: 10
                font.bold: true
                color: toggleBtn.disabledState ? Theme.red : (btnMouse.containsMouse ? Theme.red : Theme.textSecondary)
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !toggleBtn.busy
            cursorShape: Qt.PointingHandCursor
            onClicked: toggleBtn.clicked()
        }
    }

    ColumnLayout {
        id: contentCol
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 14
        }
        spacing: 12

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "󰒃"
                font.family: Theme.fontFamily
                font.pixelSize: 16
                color: (panel.camDisabled || panel.micDisabled)
                    ? Theme.red
                    : ((panel.camApps.length > 0 || panel.micApps.length > 0) ? Theme.green : Theme.textSecondary)
            }

            Text {
                text: "Privacy"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeTitle
                font.bold: true
                color: Theme.textPrimary
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: statusBadge.implicitWidth + 14
                implicitHeight: statusBadge.implicitHeight + 6
                radius: 8
                color: (panel.camDisabled || panel.micDisabled)
                    ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.16)
                    : ((panel.camApps.length > 0 || panel.micApps.length > 0)
                        ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16)
                        : Qt.rgba(1, 1, 1, 0.06))

                Text {
                    id: statusBadge
                    anchors.centerIn: parent
                    text: (panel.camDisabled && panel.micDisabled)
                        ? "All Blocked"
                        : ((panel.camDisabled || panel.micDisabled)
                            ? "Restricted"
                            : ((panel.camApps.length > 0 || panel.micApps.length > 0) ? "In Use" : "Idle"))
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: (panel.camDisabled || panel.micDisabled)
                        ? Theme.red
                        : ((panel.camApps.length > 0 || panel.micApps.length > 0) ? Theme.green : Theme.textMuted)
                }
            }
        }

        // Camera Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: camCol.implicitHeight + 20
            radius: 14
            color: Theme.bgElevated
            border.color: panel.camDisabled
                ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.4)
                : (panel.camApps.length > 0
                    ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.4)
                    : Theme.outlineVariant)
            border.width: 1

            ColumnLayout {
                id: camCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 10
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰄀"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: panel.camDisabled
                            ? Theme.red
                            : (panel.camApps.length > 0 ? Theme.green : Theme.textMuted)
                    }

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Camera"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        Text {
                            text: panel.camToggling
                                ? "Updating..."
                                : (panel.camDisabled
                                    ? "Disabled"
                                    : (panel.camApps.length > 0 ? "Active" : "Off"))
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: panel.camDisabled
                                ? Theme.red
                                : (panel.camApps.length > 0 ? Theme.green : Theme.textMuted)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    SensorToggleButton {
                        disabledState: panel.camDisabled
                        busy: panel.camToggling
                        onClicked: panel.toggleCam()
                    }
                }

                Repeater {
                    model: panel.camApps
                    delegate: RowLayout {
                        id: camRow
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 6
                            Layout.preferredHeight: 6
                            radius: 3
                            color: Theme.green
                        }

                        Text {
                            Layout.fillWidth: true
                            text: camRow.modelData
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }

        // Microphone Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: micCol.implicitHeight + 20
            radius: 14
            color: Theme.bgElevated
            border.color: panel.micDisabled
                ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.4)
                : (panel.micApps.length > 0
                    ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.4)
                    : Theme.outlineVariant)
            border.width: 1

            ColumnLayout {
                id: micCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 10
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: panel.micDisabled ? "󰍭" : "󰍬"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: panel.micDisabled
                            ? Theme.red
                            : (panel.micApps.length > 0 ? Theme.green : Theme.textMuted)
                    }

                    ColumnLayout {
                        spacing: 1
                        Text {
                            text: "Microphone"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                        }
                        Text {
                            text: panel.micDisabled
                                ? "Disabled"
                                : (panel.micApps.length > 0 ? "Active" : "Off")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: panel.micDisabled
                                ? Theme.red
                                : (panel.micApps.length > 0 ? Theme.green : Theme.textMuted)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    SensorToggleButton {
                        disabledState: panel.micDisabled
                        onClicked: panel.toggleMic()
                    }
                }

                Repeater {
                    model: panel.micApps
                    delegate: RowLayout {
                        id: micRow
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 6
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 6
                            Layout.preferredHeight: 6
                            radius: 3
                            color: Theme.green
                        }

                        Text {
                            Layout.fillWidth: true
                            text: micRow.modelData
                            elide: Text.ElideRight
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textSecondary
                        }
                    }
                }
            }
        }
    }
}
