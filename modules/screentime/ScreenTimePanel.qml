pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Expanding Screen Time HUD: today's live stacked bar + breakdown + dashboard trigger
Item {
    id: panel

    signal openDashboard()

    property string hoveredGroup: ""
    property string hoveredDetail: ""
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
                text: "󰔟"
                font.family: Theme.fontFamily
                font.pixelSize: 16
                color: Theme.accent
            }

            Text {
                text: "Screen Time"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeTitle
                font.bold: true
                color: Theme.textPrimary
            }

            Rectangle {
                implicitWidth: todayBadge.implicitWidth + 12
                implicitHeight: todayBadge.implicitHeight + 4
                radius: 7
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)

                Text {
                    id: todayBadge
                    anchors.centerIn: parent
                    text: "Today"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.accent
                }
            }

            Item { Layout.fillWidth: true }

            Text {
                text: ScreenTimeService.formatDuration(ScreenTimeService.todayTotalSeconds)
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeTitle
                font.bold: true
                color: Theme.textPrimary
            }
        }

        // Clickable Tracker Card (Bar + Hover Breakdown)
        Rectangle {
            id: trackerCard
            Layout.fillWidth: true
            implicitHeight: trackerInner.implicitHeight + 20
            radius: 14
            color: trackerCardMouse.containsMouse ? Theme.surfaceContainerHigh : Theme.bgElevated
            border.color: trackerCardMouse.containsMouse
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                : Theme.outlineVariant
            border.width: 1

            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            MouseArea {
                id: trackerCardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.openDashboard()
            }

            ColumnLayout {
                id: trackerInner
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 10
                }
                spacing: 10

                // Stacked color-coded bar (apps < 10 min grouped into Others)
                Rectangle {
                    id: barTrack
                    Layout.fillWidth: true
                    implicitHeight: 16
                    radius: 8
                    color: Qt.rgba(1, 1, 1, 0.06)
                    clip: true

                    Row {
                        anchors.fill: parent
                        spacing: 2

                        Repeater {
                            model: ScreenTimeService.todayGroups

                            delegate: Rectangle {
                                id: segRect
                                required property var modelData

                                readonly property real share: ScreenTimeService.todayTotalSeconds > 0
                                    ? (modelData.total_duration / ScreenTimeService.todayTotalSeconds)
                                    : 0
                                readonly property int totalSegs: ScreenTimeService.todayGroups.length
                                readonly property real usableWidth: Math.max(0, barTrack.width - Math.max(0, totalSegs - 1) * 2)

                                width: Math.max(4, share * usableWidth)
                                height: barTrack.height
                                radius: 4
                                color: modelData.color || Theme.accent
                                opacity: (panel.hoveredGroup === "" || panel.hoveredGroup === modelData.name) ? 1.0 : 0.45

                                Behavior on opacity { NumberAnimation { duration: 120 } }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        panel.hoveredGroup = segRect.modelData.name;
                                        panel.hoveredDetail = segRect.modelData.name + " — " +
                                            ScreenTimeService.formatDuration(segRect.modelData.total_duration) +
                                            " (" + segRect.modelData.percent + "%)";
                                    }
                                    onExited: {
                                        if (panel.hoveredGroup === segRect.modelData.name) {
                                            panel.hoveredGroup = "";
                                            panel.hoveredDetail = "";
                                        }
                                    }
                                    onClicked: panel.openDashboard()
                                }
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: ScreenTimeService.todayGroups.length === 0
                        text: "No activity recorded today"
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.textMuted
                    }
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: panel.hoveredDetail.length > 0
                        ? panel.hoveredDetail
                        : "Apps under 10m grouped into Others · Click for dashboard"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: panel.hoveredDetail.length > 0 ? Theme.textPrimary : Theme.textMuted
                }
            }
        }

        // Color-coded legend list
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            visible: ScreenTimeService.todayGroups.length > 0

            Repeater {
                model: ScreenTimeService.todayGroups.slice(0, 6)

                delegate: Rectangle {
                    id: legendItem
                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: 8
                    color: (panel.hoveredGroup === modelData.name || legendMouse.containsMouse)
                        ? Qt.rgba(1, 1, 1, 0.07)
                        : "transparent"

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 6
                            rightMargin: 6
                        }
                        spacing: 8

                        Rectangle {
                            Layout.preferredWidth: 10
                            Layout.preferredHeight: 10
                            radius: 5
                            color: legendItem.modelData.color || Theme.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: legendItem.modelData.name
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: legendItem.modelData.is_others ? Font.Normal : Font.Medium
                            color: legendItem.modelData.is_others ? Theme.textSecondary : Theme.textPrimary
                        }

                        Text {
                            text: legendItem.modelData.percent + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }

                        Text {
                            Layout.preferredWidth: 56
                            horizontalAlignment: Text.AlignRight
                            text: ScreenTimeService.formatDuration(legendItem.modelData.total_duration)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: true
                            color: Theme.textPrimary
                        }
                    }

                    MouseArea {
                        id: legendMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            panel.hoveredGroup = legendItem.modelData.name;
                            panel.hoveredDetail = legendItem.modelData.name + " — " +
                                ScreenTimeService.formatDuration(legendItem.modelData.total_duration) +
                                " (" + legendItem.modelData.percent + "%)";
                        }
                        onExited: {
                            if (panel.hoveredGroup === legendItem.modelData.name) {
                                panel.hoveredGroup = "";
                                panel.hoveredDetail = "";
                            }
                        }
                        onClicked: panel.openDashboard()
                    }
                }
            }
        }

        // Open Dashboard Action Row
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 10
            color: dashBtnMouse.containsMouse
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
            border.width: 1

            Behavior on color { ColorAnimation { duration: 140 } }

            RowLayout {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    text: "󰄨"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: Theme.accent
                }

                Text {
                    text: "Open Full Dashboard"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.bold: true
                    color: Theme.accent
                }
            }

            MouseArea {
                id: dashBtnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: panel.openDashboard()
            }
        }
    }
}
