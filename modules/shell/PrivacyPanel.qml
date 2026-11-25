pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Expanding Privacy OSD: shows active Camera and Microphone consumers
Item {
    id: panel

    property var camApps: []
    property var micApps: []
    readonly property int desiredHeight: contentCol.implicitHeight + 28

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
                color: (panel.camApps.length > 0 || panel.micApps.length > 0) ? Theme.green : Theme.textSecondary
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
                color: (panel.camApps.length > 0 || panel.micApps.length > 0)
                    ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.16)
                    : Qt.rgba(1, 1, 1, 0.06)

                Text {
                    id: statusBadge
                    anchors.centerIn: parent
                    text: (panel.camApps.length > 0 || panel.micApps.length > 0) ? "In Use" : "Idle"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: (panel.camApps.length > 0 || panel.micApps.length > 0) ? Theme.green : Theme.textMuted
                }
            }
        }

        // Camera Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: camCol.implicitHeight + 20
            radius: 14
            color: Theme.bgElevated
            border.color: panel.camApps.length > 0
                ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.4)
                : Theme.outlineVariant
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
                        color: panel.camApps.length > 0 ? Theme.green : Theme.textMuted
                    }

                    Text {
                        text: "Camera"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: panel.camApps.length > 0 ? "Active" : "Off"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: panel.camApps.length > 0 ? Theme.green : Theme.textMuted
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
            border.color: panel.micApps.length > 0
                ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.4)
                : Theme.outlineVariant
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
                        text: "󰍬"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: panel.micApps.length > 0 ? Theme.green : Theme.textMuted
                    }

                    Text {
                        text: "Microphone"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: panel.micApps.length > 0 ? "Active" : "Off"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: panel.micApps.length > 0 ? Theme.green : Theme.textMuted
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
