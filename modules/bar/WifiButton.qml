pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Networking
import ".."

Rectangle {
    id: wifiBtn

    signal clicked()

    readonly property var wifiDevice: {
        if (!Networking.devices || !Networking.devices.values) return null;
        let devs = Networking.devices.values;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi) {
                return devs[i];
            }
        }
        return null;
    }

    readonly property bool connected: wifiDevice ? wifiDevice.connected : false

    width: 28
    height: 28
    radius: 14
    color: wifiMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

    Text {
        anchors.centerIn: parent
        text: !Networking.wifiEnabled ? "󰖪" : (wifiBtn.connected ? "󰖩" : "󰤯")
        font.family: Theme.fontFamily
        font.pixelSize: 17
        color: !Networking.wifiEnabled
               ? Theme.textMuted
               : (wifiBtn.connected ? Theme.accent : Theme.textPrimary)
    }

    MouseArea {
        id: wifiMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wifiBtn.clicked()
    }
}
