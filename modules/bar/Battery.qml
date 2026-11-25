import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import ".."

Rectangle {
    id: root

    // Only visible if system has battery device
    visible: UPower.displayDevice && UPower.displayDevice.isPresent

    readonly property real percentage: UPower.displayDevice ? UPower.displayDevice.percentage : 1.0
    readonly property bool isCharging: UPower.displayDevice
        ? (UPower.displayDevice.state === UPowerDeviceState.Charging)
        : false
    readonly property bool isLow: percentage <= 0.2 && !isCharging

    // Dynamic color based on battery state
    readonly property color batteryFillColor: {
        if (isCharging) return Theme.accent;
        if (isLow) return Theme.red;
        if (percentage <= 0.35) return Theme.yellow;
        return Theme.green;
    }

    implicitWidth: contentRow.implicitWidth + 10
    implicitHeight: 24
    radius: 12
    color: "transparent"

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        spacing: 6

        // Visual Battery Icon Symbol
        Item {
            id: batteryIcon
            Layout.preferredWidth: 26
            Layout.preferredHeight: 14
            Layout.alignment: Qt.AlignVCenter

            // Outer battery shell/body
            Rectangle {
                id: body
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }
                width: 22
                height: 12
                radius: 3
                color: "transparent"
                border.width: 1.5
                border.color: root.batteryFillColor

                // Inner fill container (with 2px inner padding)
                Item {
                    anchors {
                        fill: parent
                        margins: 2
                    }

                    // Level fill rectangle with width animated according to battery percentage
                    Rectangle {
                        id: fillBar
                        anchors {
                            left: parent.left
                            top: parent.top
                            bottom: parent.bottom
                        }
                        // Available inner width is (22 - 4) = 18px
                        width: Math.max(2, Math.round(parent.width * Math.min(1.0, Math.max(0.0, root.percentage))))
                        radius: 1.5
                        color: root.batteryFillColor

                        Behavior on width {
                            NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                        }
                        Behavior on color {
                            ColorAnimation { duration: 200 }
                        }
                    }
                }
            }

            // Battery positive terminal tip on the right
            Rectangle {
                anchors {
                    left: body.right
                    leftMargin: 1
                    verticalCenter: body.verticalCenter
                }
                width: 2
                height: 5
                radius: 1
                color: root.batteryFillColor
            }

            // Charging lightning bolt overlay
            Text {
                visible: root.isCharging
                anchors.centerIn: body
                text: "⚡"
                font.pixelSize: 9
                color: Theme.bgBase
                style: Text.Outline
                styleColor: root.batteryFillColor
            }
        }

        // Percentage text
        Text {
            text: Math.round(root.percentage * 100) + "%"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeNormal
            font.bold: true
            color: root.isLow ? Theme.red : Theme.textPrimary
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
