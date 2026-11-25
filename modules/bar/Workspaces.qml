pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Hyprland
import ".."

Row {
    id: root
    spacing: 8

    // Track special workspace state via Hyprland rawEvent + focusedWorkspace
    property bool specialActive: false

    readonly property bool inSpecialWorkspace: specialActive
        || (Hyprland.focusedWorkspace && (Hyprland.focusedWorkspace.id < 0 || (Hyprland.focusedWorkspace.name && Hyprland.focusedWorkspace.name.startsWith("special:"))))

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial" || event.name === "activespecialv2") {
                let parts = event.data.split(",");
                root.specialActive = parts.length > 0 && parts[0].trim().length > 0;
            }
        }
    }

    // Active workspace ID (defaults to 1 if not detected yet)
    readonly property int currentWsId: (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.id > 0)
                                       ? Hyprland.focusedWorkspace.id
                                       : 1

    // Grouping: 5 workspaces per page (1-5, 6-10, 11-15, etc.)
    readonly property int baseWorkspace: Math.floor((currentWsId - 1) / 5) * 5 + 1

    Repeater {
        model: root.inSpecialWorkspace ? 0 : 5

        delegate: Rectangle {
            id: dot
            required property int index
            readonly property int targetWsId: root.baseWorkspace + index
            readonly property bool isActive: (root.currentWsId === targetWsId)

            // Dynamic width: active dot slightly elongated pill or larger dot
            width: isActive ? 24 : 12
            height: 12
            radius: 6

            // Opacity: active workspace has the highest opacity (1.0), others are dimmed
            color: isActive ? Theme.accent : Theme.textPrimary
            opacity: isActive ? 1.0 : (dotMouseArea.containsMouse ? 0.65 : 0.35)

            Behavior on width {
                NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
            }
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
            Behavior on color {
                ColorAnimation { duration: 150 }
            }

            MouseArea {
                id: dotMouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (Hyprland.usingLua) {
                        Hyprland.dispatch(`hl.dsp.focus({ workspace = "${dot.targetWsId}" })`)
                    } else {
                        Hyprland.dispatch(`workspace ${dot.targetWsId}`)
                    }
                }
            }
        }
    }
}
