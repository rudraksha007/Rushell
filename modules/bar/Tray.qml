import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import ".."


RowLayout {
    id: root
    spacing: 6
    visible: SystemTray.items.values.length > 0

    Repeater {
        model: SystemTray.items

        delegate: Rectangle {
            id: trayBtn
            required property var modelData

            readonly property bool isHiddenNetworkIcon: {
                if (!modelData) return false;
                let info = ((modelData.id || "") + " " + (modelData.title || "") + " " + (modelData.icon || "")).toLowerCase();
                return info.includes("nm-applet") || info.includes("network-manager") || info.includes("networkmanager");
            }

            visible: !isHiddenNetworkIcon
            width: visible ? 26 : 0
            height: 26
            radius: 13
            color: trayMouseArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

            IconImage {
                anchors.centerIn: parent
                implicitSize: 18
                source: trayBtn.modelData ? (trayBtn.modelData.icon || "") : ""
            }

            MouseArea {
                id: trayMouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton

                onClicked: (mouse) => {
                    if (!trayBtn.modelData) return;
                    if (mouse.button === Qt.RightButton) {
                        if (trayBtn.modelData.hasMenu) {
                            trayBtn.modelData.display(trayBtn, mouse.x, mouse.y);
                        } else {
                            trayBtn.modelData.secondaryActivate();
                        }
                    } else {
                        trayBtn.modelData.activate();
                    }
                }
            }
        }
    }
}
