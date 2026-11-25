pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Desktop clock rendered on the Bottom layer so it only appears over the wallpaper
WlrLayershell {
    id: root

    // Appearance configuration
    property color surfaceColor: Theme.glassSurface
    property color borderColor: Theme.glassBorder
    property color dateColor: Theme.textSecondary
    property color dayColor: Theme.accent
    property color timeColor: Theme.textPrimary

    property int horizontalPadding: 24
    property int verticalPadding: 20

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 16
        right: Theme.frameEdgeWidth + 16
    }

    layer: WlrLayer.Bottom
    exclusiveZone: -1
    keyboardFocus: WlrKeyboardFocus.None
    namespace: "rushell-backdrop-clock"
    color: "transparent"

    implicitWidth: glassCard.implicitWidth
    implicitHeight: glassCard.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Rectangle {
        id: glassCard

        anchors.centerIn: parent
        implicitWidth: Math.max(250, content.implicitWidth + root.horizontalPadding * 2)
        implicitHeight: content.implicitHeight + root.verticalPadding * 2

        radius: 24
        color: root.surfaceColor
        border.color: root.borderColor
        border.width: 1
        clip: true

        // Subtle glass sheen overlay
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.08) }
            }
        }

        // Soft corner accent glow
        Rectangle {
            width: 120
            height: 120
            radius: 60
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: -50
            anchors.rightMargin: -50
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
        }

        ColumnLayout {
            id: content

            anchors {
                fill: parent
                leftMargin: root.horizontalPadding
                rightMargin: root.horizontalPadding
                topMargin: root.verticalPadding
                bottomMargin: root.verticalPadding
            }
            spacing: 12

            // 1. Header row: tracked uppercase day + date badge
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: Qt.formatDate(clock.date, "dddd").toUpperCase()
                    color: root.dayColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.letterSpacing: 2.2
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: dateLabel.implicitWidth + 16
                    implicitHeight: dateLabel.implicitHeight + 8
                    radius: 10
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
                    border.width: 1

                    Text {
                        id: dateLabel
                        anchors.centerIn: parent
                        text: Qt.formatDate(clock.date, "MMM dd")
                        color: root.timeColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.5
                    }
                }
            }

            // 2. Hero time row: bold hours, breathing colon, light minutes + stacked seconds/AM-PM
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 4

                Text {
                    text: Qt.formatTime(clock.date, "hh")
                    color: root.timeColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 60
                    font.weight: Font.Bold
                    font.letterSpacing: -1.5
                    font.features: { "tnum": 1 }
                }

                Text {
                    text: ":"
                    color: root.dayColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 54
                    font.weight: Font.Light
                    opacity: (clock.date.getSeconds() % 2 === 0) ? 0.95 : 0.35
                    Layout.bottomMargin: 6

                    Behavior on opacity {
                        NumberAnimation { duration: 250; easing.type: Easing.InOutQuad }
                    }
                }

                Text {
                    text: Qt.formatTime(clock.date, "mm")
                    color: root.timeColor
                    font.family: Theme.fontFamily
                    font.pixelSize: 60
                    font.weight: Font.Light
                    font.letterSpacing: -1.5
                    font.features: { "tnum": 1 }
                }

                ColumnLayout {
                    Layout.leftMargin: 6
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    Text {
                        text: Qt.formatTime(clock.date, "ss")
                        color: root.dayColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                    }

                    Text {
                        text: Qt.formatTime(clock.date, "AP")
                        color: root.dateColor
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 1.0
                    }
                }
            }

            // 3. Subtle live seconds progress bar
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 3
                radius: 1.5
                color: Qt.rgba(1, 1, 1, 0.08)

                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    width: Math.max(4, parent.width * (clock.date.getSeconds() / 59.0))
                    color: root.dayColor

                    Behavior on width {
                        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }
}
