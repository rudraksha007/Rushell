pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import ".."

Rectangle {
    id: btBtn

    signal clicked()

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btEnabled: adapter ? adapter.enabled : false
    readonly property bool hasConnectedDevice: {
        if (!adapter || !adapter.devices || !adapter.devices.values) return false;
        let devs = adapter.devices.values;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) return true;
        }
        return false;
    }

    width: 28
    height: 28
    radius: 14
    color: btMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

    Text {
        anchors.centerIn: parent
        text: !btBtn.btEnabled ? "󰂲" : (btBtn.hasConnectedDevice ? "󰂱" : "󰂯")
        font.family: Theme.fontFamily
        font.pixelSize: 17
        color: !btBtn.btEnabled
               ? Theme.textMuted
               : (btBtn.hasConnectedDevice ? Theme.accent : Theme.textPrimary)
    }

    MouseArea {
        id: btMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btBtn.clicked()
    }
}
