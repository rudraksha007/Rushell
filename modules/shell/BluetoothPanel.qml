pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import ".."

// Native Quickshell.Bluetooth dropdown panel with Auto Media on Connect
Item {
    id: btPanel

    property bool autoMediaOnConnect: true
    readonly property var adapter: Bluetooth.defaultAdapter

    readonly property var sortedDevices: {
        if (!adapter || !adapter.devices || !adapter.devices.values) return [];
        let list = [];
        let raw = adapter.devices.values;
        for (let i = 0; i < raw.length; i++) {
            let d = raw[i];
            if (d && ((d.name && d.name.length > 0) || (d.deviceName && d.deviceName.length > 0))) {
                list.push(d);
            }
        }
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.paired !== b.paired) return a.paired ? -1 : 1;
            let nameA = a.name || a.deviceName || "";
            let nameB = b.name || b.deviceName || "";
            return nameA.localeCompare(nameB);
        });
        return list;
    }

    function triggerAutoMedia() {
        if (!btPanel.autoMediaOnConnect) return;
        if (!Mpris.players || !Mpris.players.values) return;
        let players = Mpris.players.values;
        for (let i = 0; i < players.length; i++) {
            let p = players[i];
            if (p && p.canPlay) {
                p.play();
                break;
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Header: Title + Auto Media Toggle + Scan + Power
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Bluetooth"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.bold: true
                color: Theme.textPrimary
            }

            Item { Layout.fillWidth: true }

            // Auto Media on Connect icon toggle
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 8
                color: btPanel.autoMediaOnConnect ? Theme.accent : Theme.bgElevated
                border.color: btPanel.autoMediaOnConnect ? Theme.accent : Theme.outlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰎈"
                    font.family: Theme.fontFamily
                    font.pixelSize: 14
                    color: btPanel.autoMediaOnConnect ? Theme.bgBase : Theme.textPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: btPanel.autoMediaOnConnect = !btPanel.autoMediaOnConnect
                }
            }

            // Scan icon toggle with persistent discovering spinner
            Rectangle {
                visible: btPanel.adapter ? btPanel.adapter.enabled : false
                readonly property bool isScanning: btPanel.adapter ? btPanel.adapter.discovering : false
                implicitWidth: 28
                implicitHeight: 28
                radius: 8
                color: isScanning
                       ? Theme.accent
                       : (btScanMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                border.color: isScanning ? Theme.accent : Theme.outlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰑓"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: (btPanel.adapter && btPanel.adapter.discovering) ? Theme.bgBase : Theme.textPrimary

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: btPanel.adapter ? btPanel.adapter.discovering : false
                    }
                }

                MouseArea {
                    id: btScanMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (btPanel.adapter) {
                            btPanel.adapter.discovering = !btPanel.adapter.discovering;
                        }
                    }
                }
            }

            // Bluetooth Power Icon Toggle
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 8
                color: (btPanel.adapter && btPanel.adapter.enabled) ? Theme.accent : Theme.bgElevated
                border.color: (btPanel.adapter && btPanel.adapter.enabled) ? Theme.accent : Theme.outlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: (btPanel.adapter && btPanel.adapter.enabled) ? "󰂯" : "󰂲"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: (btPanel.adapter && btPanel.adapter.enabled) ? Theme.bgBase : Theme.textSecondary
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (btPanel.adapter) {
                            btPanel.adapter.enabled = !btPanel.adapter.enabled;
                        }
                    }
                }
            }
        }

        // Devices List
        ListView {
            id: devList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: (btPanel.adapter && btPanel.adapter.enabled) ? btPanel.sortedDevices : []

            delegate: Rectangle {
                id: devRow
                required property var modelData

                readonly property bool isConnecting: modelData ? modelData.state === BluetoothDeviceState.Connecting : false
                readonly property bool isDisconnecting: modelData ? modelData.state === BluetoothDeviceState.Disconnecting : false
                readonly property bool isPairing: modelData ? modelData.pairing : false
                readonly property bool isBusy: isConnecting || isDisconnecting || isPairing

                width: devList.width
                implicitHeight: 46
                radius: Theme.cornerRadius
                color: devMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.color: (modelData && (modelData.connected || devRow.isBusy)) ? Theme.accent : Theme.outlineVariant
                border.width: 1

                // Auto-play media when device transitions to connected
                Connections {
                    target: devRow.modelData
                    function onConnectedChanged() {
                        if (devRow.modelData && devRow.modelData.connected) {
                            btPanel.triggerAutoMedia();
                        }
                    }
                }

                MouseArea {
                    id: devMouse
                    anchors.fill: parent
                    hoverEnabled: true
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 8
                    }
                    spacing: 8

                    Text {
                        text: (devRow.modelData && devRow.modelData.connected) ? "󰂱" : "󰂯"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: (devRow.modelData && devRow.modelData.connected) ? Theme.accent : Theme.textPrimary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: devRow.modelData ? (devRow.modelData.name || devRow.modelData.deviceName || devRow.modelData.address) : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: devRow.modelData ? devRow.modelData.connected : false
                            color: Theme.textPrimary
                        }

                        Text {
                            text: {
                                let d = devRow.modelData;
                                if (!d) return "";
                                if (devRow.isPairing) return "Pairing...";
                                if (devRow.isConnecting) return "Connecting...";
                                if (devRow.isDisconnecting) return "Disconnecting...";
                                let status = d.connected ? "Connected" : (d.paired ? "Paired" : "Available");
                                if (d.connected && d.batteryAvailable) {
                                    return status + " • " + Math.round(d.battery * 100) + "%";
                                }
                                return status;
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: (devRow.isBusy || (devRow.modelData && devRow.modelData.connected)) ? Theme.accent : Theme.textMuted
                        }
                    }

                    // Connect / Disconnect icon button with persistent loading spinner
                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 8
                        color: devRow.isBusy
                               ? Theme.accent
                               : ((devRow.modelData && devRow.modelData.connected)
                                  ? (btConnMouse.containsMouse ? Theme.red : Theme.bgBase)
                                  : (btConnMouse.containsMouse ? Theme.accent : Theme.bgBase))
                        border.color: (devRow.isBusy || (devRow.modelData && devRow.modelData.connected)) ? Theme.accent : Theme.outlineVariant
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: devRow.isBusy
                                  ? "󰑓"
                                  : ((devRow.modelData && devRow.modelData.connected) ? "󰌸" : "󰌷")
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: (devRow.isBusy || btConnMouse.containsMouse) ? Theme.bgBase : Theme.textPrimary

                            RotationAnimator on rotation {
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                                running: devRow.isBusy
                            }
                        }

                        MouseArea {
                            id: btConnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: devRow.isBusy ? Qt.BusyCursor : Qt.PointingHandCursor
                            onClicked: {
                                if (devRow.isBusy) return;
                                let d = devRow.modelData;
                                if (!d) return;
                                if (d.connected) {
                                    d.disconnect();
                                } else {
                                    d.trusted = true;
                                    if (!d.paired) {
                                        d.pair();
                                    }
                                    d.connect();
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !btPanel.adapter || !btPanel.adapter.enabled || devList.count === 0
                text: (!btPanel.adapter || !btPanel.adapter.enabled) ? "Bluetooth is turned off" : "No devices found"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeNormal
                color: Theme.textMuted
            }
        }
    }
}
