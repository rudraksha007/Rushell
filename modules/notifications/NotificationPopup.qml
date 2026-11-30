pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import ".."

// Floating Slide-in Notification Toast Popup
WlrLayershell {
    id: popupWindow

    property var notificationServer: null
    property var currentNotification: null
    property bool dndEnabled: false

    anchors {
        top: true
        right: true
    }

    width: 360
    height: Math.max(120, Theme.barHeight + 12 + card.implicitHeight + 12)
    layer: WlrLayer.Overlay
    exclusiveZone: -1 // Do not trigger window resize
    keyboardFocus: WlrKeyboardFocus.None
    namespace: "rushell-backdrop"
    color: "transparent"
    visible: false
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    // Listen to incoming notifications from the NotificationServer
    Connections {
        target: popupWindow.notificationServer

        function onNotification(notif) {
            // Track in history
            notif.tracked = true;
            // Show toast popup unless Do Not Disturb is active
            if (!popupWindow.dndEnabled) {
                popupWindow.show(notif);
            }
        }
    }

    function show(notif) {
        currentNotification = notif;
        visible = true;
        card.x = 0; // slide in
        card.opacity = 1.0;

        // Auto-dismiss after 5 seconds or expireTimeout
        let timeout = (notif.expireTimeout > 0) ? notif.expireTimeout : 5000;
        dismissTimer.interval = timeout;
        dismissTimer.restart();
    }

    function hide() {
        card.x = 380; // slide out
        card.opacity = 0.0;
        hideTimer.restart();
    }

    Timer {
        id: dismissTimer
        repeat: false
        onTriggered: popupWindow.hide()
    }

    Timer {
        id: hideTimer
        interval: 220
        repeat: false
        onTriggered: {
            popupWindow.visible = false;
            popupWindow.currentNotification = null;
        }
    }

    // Notification Toast Card
    Rectangle {
        id: card
        anchors {
            top: parent.top
            right: parent.right
            topMargin: Theme.barHeight + 12
            rightMargin: Theme.frameEdgeWidth + 12
        }
        width: 340
        implicitHeight: popupContent.implicitHeight + 24
        radius: Theme.cornerRadius * 1.2
        color: Theme.glassSurface
        border.color: Theme.glassBorder
        border.width: 1
        clip: true

        // Subtle glass sheen overlay
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.01) }
            }
        }

        // Initial off-screen position for slide-in animation
        x: 380
        opacity: 0.0

        Behavior on x {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        RowLayout {
            id: popupContent
            anchors {
                fill: parent
                margins: 12
            }
            spacing: 10

            // Icon
            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: 8
                color: Theme.bgElevated
                clip: true

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 24
                    source: popupWindow.currentNotification ? (popupWindow.currentNotification.appIcon || popupWindow.currentNotification.image || "") : ""
                    visible: source.toString().length > 0
                }

                Text {
                    anchors.centerIn: parent
                    visible: !parent.children[0].visible
                    text: "󰂚"
                    font.family: Theme.fontFamily
                    font.pixelSize: 16
                    color: Theme.accent
                }
            }

            // Text Info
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
                        text: popupWindow.currentNotification ? popupWindow.currentNotification.appName : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }

                    Text {
                        text: "✕"
                        font.pixelSize: 10
                        color: Theme.textMuted
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popupWindow.hide()
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 0
                    elide: Text.ElideRight
                    text: popupWindow.currentNotification ? popupWindow.currentNotification.summary : ""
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
                    text: popupWindow.currentNotification ? popupWindow.currentNotification.body : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.textSecondary
                    visible: text.length > 0
                }
            }
        }

        // Clicking anywhere activates the notification
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (popupWindow.currentNotification) {
                    if (popupWindow.currentNotification.actions && popupWindow.currentNotification.actions.length > 0) {
                        let defaultAct = popupWindow.currentNotification.actions.find(a => a.identifier === "default") || popupWindow.currentNotification.actions[0];
                        if (defaultAct) {
                            defaultAct.invoke();
                        }
                    }
                    popupWindow.currentNotification.dismiss();
                }
                popupWindow.hide();
            }
        }
    }
}
