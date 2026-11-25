pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Expanded bottom-middle Media OSD with background music visualizer + playback controls
Item {
    id: panel

    required property var mediaMonitor

    // Background 16-band music visualizer
    Row {
        anchors {
            fill: parent
            leftMargin: 12
            rightMargin: 12
            topMargin: 14
            bottomMargin: 0
        }
        spacing: 5
        z: 0

        Repeater {
            model: 16
            delegate: Item {
                id: barSlot
                required property int index
                width: (parent.width - 15 * 5) / 16
                height: parent.height

                readonly property real bandVal: (panel.mediaMonitor && panel.mediaMonitor.bands && index < panel.mediaMonitor.bands.length)
                    ? panel.mediaMonitor.bands[index]
                    : 0.0

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: Math.max(4, parent.height * (0.08 + 0.92 * barSlot.bandVal))
                    topLeftRadius: 4
                    topRightRadius: 4
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)

                    Behavior on height {
                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                    }
                }
            }
        }
    }

    // Foreground: Album Art + Track Info + Playback Controls
    RowLayout {
        anchors {
            fill: parent
            leftMargin: 16
            rightMargin: 16
            topMargin: 12
            bottomMargin: 12
        }
        spacing: 12
        z: 1

        // Album Art
        Rectangle {
            Layout.preferredWidth: 52
            Layout.preferredHeight: 52
            radius: 12
            color: Theme.bgElevated
            border.color: Theme.outlineVariant
            border.width: 1
            clip: true

            Text {
                anchors.centerIn: parent
                text: "󰎈"
                font.family: Theme.fontFamily
                font.pixelSize: 24
                color: Theme.accent
                visible: artImg.status !== Image.Ready
            }

            Image {
                id: artImg
                anchors.fill: parent
                source: panel.mediaMonitor ? panel.mediaMonitor.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
            }
        }

        // Track Title, Artist, Player
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: panel.mediaMonitor ? panel.mediaMonitor.trackTitle : "No Media"
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeTitle
                font.bold: true
                color: Theme.textPrimary
            }

            Text {
                Layout.fillWidth: true
                text: panel.mediaMonitor && panel.mediaMonitor.trackArtist.length > 0
                    ? panel.mediaMonitor.trackArtist
                    : (panel.mediaMonitor ? panel.mediaMonitor.playerIdentity : "")
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textSecondary
            }

            Text {
                Layout.fillWidth: true
                text: panel.mediaMonitor ? panel.mediaMonitor.trackAlbum : ""
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.textMuted
                visible: text.length > 0
            }
        }

        // Media Controls (Prev, Play/Pause, Next)
        RowLayout {
            spacing: 6

            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 15
                color: prevMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰒮"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: (panel.mediaMonitor && panel.mediaMonitor.canGoPrevious) ? Theme.textPrimary : Theme.textMuted
                }

                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (panel.mediaMonitor) panel.mediaMonitor.previous()
                }
            }

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: 18
                color: playMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: (panel.mediaMonitor && panel.mediaMonitor.isPlaying) ? "󰏤" : "󰐊"
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    color: Theme.bgBase
                }

                MouseArea {
                    id: playMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (panel.mediaMonitor) panel.mediaMonitor.togglePlay()
                }
            }

            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 15
                color: nextMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: "󰒭"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: (panel.mediaMonitor && panel.mediaMonitor.canGoNext) ? Theme.textPrimary : Theme.textMuted
                }

                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (panel.mediaMonitor) panel.mediaMonitor.next()
                }
            }
        }
    }
}
