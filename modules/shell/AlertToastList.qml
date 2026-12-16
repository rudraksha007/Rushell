pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

// Shared stacked system alert cards used by ShellFrame and FullscreenOsdOverlay
ColumnLayout {
    id: root

    property var alerts: []

    spacing: 6

    Repeater {
        model: root.alerts

        delegate: Rectangle {
            id: alertCard
            required property var modelData

            Layout.fillWidth: true
            implicitHeight: Math.max(48, alertRow.implicitHeight + 12)
            radius: 10
            color: Qt.rgba(1, 1, 1, 0.04)
            border.color: Theme.outlineVariant
            border.width: 1

            RowLayout {
                id: alertRow
                anchors {
                    fill: parent
                    leftMargin: 12
                    rightMargin: 12
                    topMargin: 6
                    bottomMargin: 6
                }
                spacing: 10

                Text {
                    text: alertCard.modelData ? alertCard.modelData.icon : ""
                    font.family: Theme.fontFamily
                    font.pixelSize: 20
                    color: alertCard.modelData ? alertCard.modelData.accent : Theme.accent
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: alertCard.modelData ? alertCard.modelData.title : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeTitle
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: alertCard.modelData ? alertCard.modelData.detail : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textSecondary
                        visible: text.length > 0
                    }
                }
            }
        }
    }
}
