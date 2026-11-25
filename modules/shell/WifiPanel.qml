pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import ".."

// Native Quickshell.Networking Wi-Fi dropdown panel
Item {
    id: wifiPanel

    property string pskTargetSsid: ""
    property var pskTargetNetwork: null
    property bool isScanning: false

    Timer {
        id: scanTimer
        interval: 4500
        repeat: false
        onTriggered: wifiPanel.isScanning = false
    }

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

    readonly property var sortedNetworks: {
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return [];
        let list = [];
        let raw = wifiDevice.networks.values;
        for (let i = 0; i < raw.length; i++) {
            if (raw[i] && raw[i].name && raw[i].name.length > 0) {
                list.push(raw[i]);
            }
        }
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.known !== b.known) return a.known ? -1 : 1;
            return b.signalStrength - a.signalStrength;
        });
        return list;
    }

    function rescan() {
        if (wifiDevice && !wifiPanel.isScanning) {
            wifiPanel.isScanning = true;
            wifiDevice.scannerEnabled = false;
            wifiDevice.scannerEnabled = true;
            scanTimer.restart();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Header: Title + Rescan + Wi-Fi Toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Wi-Fi"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                font.bold: true
                color: Theme.textPrimary
            }

            Item { Layout.fillWidth: true }

            // Rescan icon button
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 8
                color: wifiPanel.isScanning
                       ? Theme.accent
                       : (rescanMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                border.color: wifiPanel.isScanning ? Theme.accent : Theme.outlineVariant
                border.width: 1
                visible: Networking.wifiEnabled

                Text {
                    id: rescanIcon
                    anchors.centerIn: parent
                    text: "󰑓"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: wifiPanel.isScanning ? Theme.bgBase : Theme.textPrimary

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: wifiPanel.isScanning
                    }
                }

                MouseArea {
                    id: rescanMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wifiPanel.rescan()
                }
            }

            // Wi-Fi Power Toggle (icon)
            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 8
                color: Networking.wifiEnabled ? Theme.accent : Theme.bgElevated
                border.color: Networking.wifiEnabled ? Theme.accent : Theme.outlineVariant
                border.width: 1

                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: Networking.wifiEnabled ? "󰖩" : "󰖪"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    color: Networking.wifiEnabled ? Theme.bgBase : Theme.textSecondary
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                }
            }
        }

        // Inline Password Prompt when connecting to an unknown secured network
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: pskCol.implicitHeight + 16
            radius: Theme.cornerRadius
            color: Theme.bgElevated
            border.color: Theme.accent
            border.width: 1
            visible: wifiPanel.pskTargetNetwork !== null

            ColumnLayout {
                id: pskCol
                anchors {
                    fill: parent
                    margins: 8
                }
                spacing: 6

                Text {
                    text: "Password for " + wifiPanel.pskTargetSsid
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    font.bold: true
                    color: Theme.textPrimary
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 6
                        color: Theme.bgBase
                        border.color: Theme.outlineVariant
                        border.width: 1

                        TextInput {
                            id: pskInput
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.textPrimary
                            clip: true

                            Keys.onReturnPressed: {
                                if (wifiPanel.pskTargetNetwork && text.length > 0) {
                                    wifiPanel.pskTargetNetwork.connectWithPsk(text);
                                    wifiPanel.pskTargetNetwork = null;
                                    wifiPanel.pskTargetSsid = "";
                                    text = "";
                                }
                            }
                            Keys.onEscapePressed: {
                                wifiPanel.pskTargetNetwork = null;
                                wifiPanel.pskTargetSsid = "";
                                text = "";
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: 56
                        implicitHeight: 28
                        radius: 6
                        color: Theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "Join"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: true
                            color: Theme.bgBase
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (wifiPanel.pskTargetNetwork && pskInput.text.length > 0) {
                                    wifiPanel.pskTargetNetwork.connectWithPsk(pskInput.text);
                                    wifiPanel.pskTargetNetwork = null;
                                    wifiPanel.pskTargetSsid = "";
                                    pskInput.text = "";
                                }
                            }
                        }
                    }
                }
            }
        }

        // Networks List
        ListView {
            id: netList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: Networking.wifiEnabled ? wifiPanel.sortedNetworks : []

            delegate: Rectangle {
                id: netRow
                required property var modelData

                readonly property bool isConnecting: modelData ? modelData.state === ConnectionState.Connecting : false
                readonly property bool isDisconnecting: modelData ? modelData.state === ConnectionState.Disconnecting : false
                readonly property bool isBusy: isConnecting || isDisconnecting

                width: netList.width
                implicitHeight: 46
                radius: Theme.cornerRadius
                color: rowMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.color: (modelData && (modelData.connected || netRow.isBusy)) ? Theme.accent : Theme.outlineVariant
                border.width: 1

                MouseArea {
                    id: rowMouse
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
                        text: {
                            let s = netRow.modelData ? netRow.modelData.signalStrength : 0;
                            if (s > 0.75) return "󰤨";
                            if (s > 0.5) return "󰤥";
                            if (s > 0.25) return "󰤢";
                            return "󰤟";
                        }
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        color: netRow.modelData && netRow.modelData.connected ? Theme.accent : Theme.textPrimary
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: netRow.modelData ? netRow.modelData.name : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: netRow.modelData ? netRow.modelData.connected : false
                            color: Theme.textPrimary
                        }

                        Text {
                            text: {
                                if (netRow.isConnecting) return "Connecting...";
                                if (netRow.isDisconnecting) return "Disconnecting...";
                                if (netRow.modelData && netRow.modelData.connected) return "Connected";
                                return (netRow.modelData && netRow.modelData.known) ? "Saved" : "Secured";
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: (netRow.isBusy || (netRow.modelData && netRow.modelData.connected)) ? Theme.accent : Theme.textMuted
                        }
                    }

                    // Forget icon button (for saved networks)
                    Rectangle {
                        visible: netRow.modelData ? netRow.modelData.known : false
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 8
                        color: forgetMouse.containsMouse ? Theme.red : Theme.bgBase
                        border.color: Theme.outlineVariant
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰆴"
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            color: forgetMouse.containsMouse ? Theme.bgBase : Theme.textSecondary
                        }

                        MouseArea {
                            id: forgetMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (netRow.modelData) netRow.modelData.forget();
                            }
                        }
                    }

                    // Connect / Disconnect icon button with persistent loading spinner
                    Rectangle {
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 8
                        color: netRow.isBusy
                               ? Theme.accent
                               : ((netRow.modelData && netRow.modelData.connected)
                                  ? (connMouse.containsMouse ? Theme.red : Theme.bgBase)
                                  : (connMouse.containsMouse ? Theme.accent : Theme.bgBase))
                        border.color: (netRow.isBusy || (netRow.modelData && netRow.modelData.connected)) ? Theme.accent : Theme.outlineVariant
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: netRow.isBusy
                                  ? "󰑓"
                                  : ((netRow.modelData && netRow.modelData.connected) ? "󰌸" : "󰌷")
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: (netRow.isBusy || connMouse.containsMouse) ? Theme.bgBase : Theme.textPrimary

                            RotationAnimator on rotation {
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                                running: netRow.isBusy
                            }
                        }

                        MouseArea {
                            id: connMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: netRow.isBusy ? Qt.BusyCursor : Qt.PointingHandCursor
                            onClicked: {
                                if (netRow.isBusy) return;
                                let net = netRow.modelData;
                                if (!net) return;
                                if (net.connected) {
                                    net.disconnect();
                                } else if (net.known || net.security === WifiSecurityType.Open) {
                                    net.connect();
                                } else {
                                    wifiPanel.pskTargetNetwork = net;
                                    wifiPanel.pskTargetSsid = net.name;
                                    pskInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: !Networking.wifiEnabled || netList.count === 0
                text: !Networking.wifiEnabled ? "Wi-Fi is turned off" : "No networks found"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeNormal
                color: Theme.textMuted
            }
        }
    }
}
