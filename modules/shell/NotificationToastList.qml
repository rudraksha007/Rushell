pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import ".."

// Shared stacked desktop notification cards used by ShellFrame and FullscreenOsdOverlay
ColumnLayout {
    id: root

    property var notifications: []
    property bool interactive: true

    signal dismissRequested(int uid)

    spacing: 8

    Repeater {
        model: root.notifications

        delegate: Rectangle {
            id: notifToastCard
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: Math.max(72, notifRow.implicitHeight + 18)
            radius: 12
            color: (root.interactive && notifCardMouse.containsMouse)
                ? Qt.rgba(1, 1, 1, 0.08)
                : Qt.rgba(1, 1, 1, 0.04)
            border.color: Theme.outlineVariant
            border.width: 1
            clip: true

            Behavior on color { ColorAnimation { duration: 140 } }

            Connections {
                target: notifToastCard.modelData ? notifToastCard.modelData.notif : null
                function onClosed() {
                    if (notifToastCard.modelData) {
                        root.dismissRequested(notifToastCard.modelData.uid);
                    }
                }
            }

            MouseArea {
                id: notifCardMouse
                anchors.fill: parent
                enabled: root.interactive
                hoverEnabled: root.interactive
                cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    let n = notifToastCard.modelData ? notifToastCard.modelData.notif : null;
                    if (n) {
                        if (n.actions && n.actions.length > 0) {
                            let defAct = n.actions.find(a => a.identifier === "default") || n.actions[0];
                            if (defAct) defAct.invoke();
                        }
                        n.dismiss();
                    }
                    if (notifToastCard.modelData) {
                        root.dismissRequested(notifToastCard.modelData.uid);
                    }
                }
            }

            RowLayout {
                id: notifRow
                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 10
                    topMargin: 9
                    bottomMargin: 9
                }
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 10
                    color: Theme.bgElevated
                    clip: true

                    IconImage {
                        id: notifIconImg
                        anchors.centerIn: parent
                        implicitSize: 24
                        source: (notifToastCard.modelData && notifToastCard.modelData.notif)
                            ? (notifToastCard.modelData.notif.appIcon || notifToastCard.modelData.notif.image || "")
                            : ""
                        visible: source.toString().length > 0
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !notifIconImg.visible
                        text: "󰂚"
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        color: Theme.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            elide: Text.ElideRight
                            text: (notifToastCard.modelData && notifToastCard.modelData.notif)
                                ? notifToastCard.modelData.notif.appName
                                : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.accent
                        }

                        Text {
                            visible: root.interactive
                            text: "✕"
                            font.pixelSize: 10
                            color: Theme.textMuted
                            MouseArea {
                                anchors.fill: parent
                                enabled: root.interactive
                                hoverEnabled: root.interactive
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (notifToastCard.modelData) {
                                        root.dismissRequested(notifToastCard.modelData.uid);
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        elide: Text.ElideRight
                        text: (notifToastCard.modelData && notifToastCard.modelData.notif)
                            ? notifToastCard.modelData.notif.summary
                            : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeNormal
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        text: (notifToastCard.modelData && notifToastCard.modelData.notif)
                            ? notifToastCard.modelData.notif.body
                            : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textSecondary
                        visible: text.length > 0
                    }
                }
            }
        }
    }
}
