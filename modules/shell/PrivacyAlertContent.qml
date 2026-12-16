pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Shared Camera/Mic privacy alert content used by ShellFrame and FullscreenOsdOverlay
RowLayout {
    id: root

    property string deviceType: ""
    property string appName: ""

    implicitWidth: 280
    implicitHeight: 44
    spacing: 10

    Rectangle {
        Layout.preferredWidth: 8
        Layout.preferredHeight: 8
        radius: 4
        color: "#4ADE80"
    }

    Text {
        text: root.deviceType === "Camera" ? "󰄀" : "󰍬"
        font.family: Theme.fontFamily
        font.pixelSize: 16
        color: "#4ADE80"
    }

    Text {
        Layout.fillWidth: true
        text: root.appName + " using " + root.deviceType
        elide: Text.ElideRight
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.DemiBold
        color: Theme.textPrimary
    }
}
