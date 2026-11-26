pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Full-screen dimmed + blurred power confirmation dialog
WlrLayershell {
    id: powerDialog

    property bool isOpen: false
    property bool contentVisible: false
    property int selectedIndex: 3 // Default to Cancel for safety

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    layer: WlrLayer.Overlay
    exclusiveZone: -1
    keyboardFocus: WlrKeyboardFocus.Exclusive
    namespace: "rushell-backdrop-power"
    color: "transparent"
    visible: isOpen
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    readonly property var actions: [
        { id: "shutdown", label: "Shutdown", icon: "󰐥", accent: "#F87171", cmd: ["systemctl", "poweroff"] },
        { id: "reboot",   label: "Reboot",   icon: "󰜉", accent: "#FBBF24", cmd: ["systemctl", "reboot"] },
        { id: "sleep",    label: "Sleep",    icon: "󰤄", accent: "#60A5FA", cmd: ["systemctl", "suspend"] },
        { id: "cancel",   label: "Cancel",   icon: "󰅖", accent: "#E6E0E9", cmd: [] }
    ]

    function open(): void {
        closeTimer.stop();
        selectedIndex = 3;
        isOpen = true;
        contentVisible = true;
        dialogFocusScope.forceActiveFocus();
    }

    function close(): void {
        if (!isOpen) return;
        contentVisible = false;
        closeTimer.restart();
    }

    function toggle(): void {
        if (isOpen && contentVisible) {
            close();
        } else {
            open();
        }
    }

    function triggerAction(idx: int): void {
        if (idx < 0 || idx >= actions.length) return;
        let act = actions[idx];
        close();
        if (act.cmd && act.cmd.length > 0) {
            powerProc.command = act.cmd;
            powerProc.running = true;
        }
    }

    Timer {
        id: closeTimer
        interval: 200
        repeat: false
        onTriggered: powerDialog.isOpen = false
    }

    Process {
        id: powerProc
    }

    // Dimmed full-screen overlay (Hyprland blurs via namespace "rushell-backdrop-power")
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.03, 0.03, 0.05, 0.62)
        opacity: powerDialog.contentVisible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            onClicked: powerDialog.close()
        }

        FocusScope {
            id: dialogFocusScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: (event) => {
                powerDialog.close();
                event.accepted = true;
            }
            Keys.onLeftPressed: (event) => {
                powerDialog.selectedIndex = (powerDialog.selectedIndex + powerDialog.actions.length - 1) % powerDialog.actions.length;
                event.accepted = true;
            }
            Keys.onRightPressed: (event) => {
                powerDialog.selectedIndex = (powerDialog.selectedIndex + 1) % powerDialog.actions.length;
                event.accepted = true;
            }
            Keys.onTabPressed: (event) => {
                powerDialog.selectedIndex = (powerDialog.selectedIndex + 1) % powerDialog.actions.length;
                event.accepted = true;
            }
            Keys.onReturnPressed: (event) => {
                powerDialog.triggerAction(powerDialog.selectedIndex);
                event.accepted = true;
            }
            Keys.onEnterPressed: (event) => {
                powerDialog.triggerAction(powerDialog.selectedIndex);
                event.accepted = true;
            }

            // Centered glass dialog card
            Rectangle {
                id: card
                width: 520
                height: 224
                anchors.centerIn: parent
                radius: 22
                color: Qt.rgba(0.10, 0.10, 0.12, 0.48)
                border.color: Qt.rgba(1, 1, 1, 0.16)
                border.width: 1
                scale: powerDialog.contentVisible ? 1.0 : 0.94
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                // Subtle inner hairline rim
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: parent.radius - 1
                    color: "transparent"
                    border.color: Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
                }

                // Eat clicks inside card so outside MouseArea doesn't dismiss
                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    anchors {
                        fill: parent
                        margins: 24
                    }
                    spacing: 18

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Power Options"
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            font.bold: true
                            color: "#F5F5F7"
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Choose an action for this session"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Qt.rgba(1, 1, 1, 0.55)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 12

                        Repeater {
                            model: powerDialog.actions

                            delegate: Rectangle {
                                id: actionBtn
                                required property var modelData
                                required property int index

                                readonly property bool isSelected: powerDialog.selectedIndex === actionBtn.index
                                readonly property bool isHovered: btnMouse.containsMouse
                                readonly property bool highlighted: isSelected || isHovered
                                readonly property color accentColor: actionBtn.modelData.accent

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 16
                                color: highlighted
                                    ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18)
                                    : Qt.rgba(1, 1, 1, 0.05)
                                border.color: highlighted
                                    ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.65)
                                    : Qt.rgba(1, 1, 1, 0.10)
                                border.width: highlighted ? 1.5 : 1

                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 10

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: actionBtn.modelData.icon
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 28
                                        color: actionBtn.highlighted ? actionBtn.accentColor : "#E6E0E9"
                                        Behavior on color { ColorAnimation { duration: 140 } }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: actionBtn.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeNormal
                                        font.weight: actionBtn.highlighted ? Font.DemiBold : Font.Normal
                                        color: actionBtn.highlighted ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.80)
                                    }
                                }

                                MouseArea {
                                    id: btnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: powerDialog.selectedIndex = actionBtn.index
                                    onClicked: powerDialog.triggerAction(actionBtn.index)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
