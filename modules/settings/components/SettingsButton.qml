import QtQuick
import qs.modules

Rectangle {
    id: btn

    property string text: ""
    property bool primary: false
    signal clicked()

    implicitWidth: labelText.implicitWidth + 24
    implicitHeight: 32
    radius: 8
    color: btn.primary
        ? (mouseArea.containsMouse ? Qt.lighter(Theme.accent, 1.08) : Theme.accent)
        : (mouseArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh)
    border.color: btn.primary ? "transparent" : Theme.outlineVariant
    border.width: btn.primary ? 0 : 1

    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        id: labelText
        anchors.centerIn: parent
        text: btn.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSizeSmall
        font.weight: Font.Medium
        color: btn.primary ? Theme.onPrimary : Theme.textPrimary
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: btn.clicked()
    }
}
