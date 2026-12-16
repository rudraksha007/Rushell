pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Shared Volume & Brightness OSD bar content used by ShellFrame and FullscreenOsdOverlay
RowLayout {
    id: root

    property string icon: ""
    property real value: 0.0
    property string label: ""
    property color accentColor: Theme.accent

    implicitWidth: 240
    implicitHeight: 46
    spacing: 10

    Text {
        text: root.icon
        font.family: Theme.fontFamily
        font.pixelSize: 18
        color: root.accentColor
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 6
        radius: 3
        color: Theme.bgElevated

        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.value))
            height: parent.height
            radius: 3
            color: root.accentColor

            Behavior on width {
                NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
            }
        }
    }

    Text {
        text: root.label
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.DemiBold
        color: Theme.textPrimary
        Layout.preferredWidth: 36
        horizontalAlignment: Text.AlignRight
    }
}
