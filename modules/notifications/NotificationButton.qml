pragma ComponentBehavior: Bound
import QtQuick
import ".."

Rectangle {
    id: notifButton

    property var notificationServer: null
    signal togglePanel()

    readonly property int unreadCount: notificationServer && notificationServer.trackedNotifications ? notificationServer.trackedNotifications.values.length : 0

    width: 28
    height: 28
    radius: 14
    color: notifMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

    // Bell icon
    Text {
        anchors.centerIn: parent
        text: "󰂚" // Material/Nerd font bell icon
        font.family: Theme.fontFamily
        font.pixelSize: 17
        color: notifButton.unreadCount > 0 ? Theme.accent : Theme.textPrimary
    }

    // Badge for unread count
    Rectangle {
        visible: notifButton.unreadCount > 0
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 2
            rightMargin: 2
        }
        width: 8
        height: 8
        radius: 4
        color: Theme.red
    }

    MouseArea {
        id: notifMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            notifButton.togglePanel();
        }
    }
}
