import QtQuick
import qs.modules

Rectangle {
    id: toggle

    property bool checked: false
    signal toggled(bool value)

    implicitWidth: 44
    implicitHeight: 24
    radius: 12
    color: toggle.checked ? Theme.accent : Theme.surfaceContainerHighest
    border.color: toggle.checked ? Theme.accent : Theme.outlineVariant
    border.width: 1

    Behavior on color { ColorAnimation { duration: 150 } }

    Rectangle {
        width: 18
        height: 18
        radius: 9
        y: 2
        x: toggle.checked ? (parent.width - width - 3) : 3
        color: toggle.checked ? Theme.onPrimary : Theme.textSecondary

        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: toggle.toggled(!toggle.checked)
    }
}
