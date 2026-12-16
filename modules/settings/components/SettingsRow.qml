import QtQuick
import QtQuick.Layouts
import qs.modules

Item {
    id: row

    property string title: ""
    property string description: ""
    default property alias control: controlSlot.data

    Layout.fillWidth: true
    implicitHeight: Math.max(labelCol.implicitHeight, controlSlot.implicitHeight, 36)

    RowLayout {
        anchors.fill: parent
        spacing: 12

        ColumnLayout {
            id: labelCol
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: row.title
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeNormal
                font.weight: Font.Medium
                color: Theme.textPrimary
            }

            Text {
                Layout.fillWidth: true
                text: row.description
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
                wrapMode: Text.WordWrap
                visible: row.description.length > 0
            }
        }

        RowLayout {
            id: controlSlot
            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
            spacing: 8
        }
    }
}
