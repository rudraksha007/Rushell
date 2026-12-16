import QtQuick
import QtQuick.Layouts
import qs.modules

Rectangle {
    id: card

    property string title: ""
    property string subtitle: ""
    default property alias content: bodyColumn.data

    implicitWidth: parent ? parent.width : 500
    implicitHeight: mainColumn.implicitHeight + 28
    radius: Theme.cornerRadius
    color: Theme.surfaceContainer
    border.color: Theme.outlineVariant
    border.width: 1

    ColumnLayout {
        id: mainColumn
        anchors {
            fill: parent
            margins: 14
        }
        spacing: 12

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            visible: card.title.length > 0 || card.subtitle.length > 0

            Text {
                Layout.fillWidth: true
                text: card.title
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeTitle
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                visible: card.title.length > 0
            }

            Text {
                Layout.fillWidth: true
                text: card.subtitle
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textSecondary
                wrapMode: Text.WordWrap
                visible: card.subtitle.length > 0
            }
        }

        ColumnLayout {
            id: bodyColumn
            Layout.fillWidth: true
            spacing: 10
        }
    }
}
