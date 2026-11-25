import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

Item {
    id: root

    implicitWidth: mainRow.implicitWidth
    implicitHeight: mainRow.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    RowLayout {
        id: mainRow
        anchors.centerIn: parent
        spacing: 9

        Text {
            text: Qt.formatDate(clock.date, "ddd, MMM d")
            font.family: Theme.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
            color: Theme.textSecondary
        }

        Rectangle {
            Layout.preferredWidth: 4
            Layout.preferredHeight: 4
            radius: 2
            color: Theme.accent
        }

        Text {
            text: Qt.formatTime(clock.date, "HH:mm")
            font.family: Theme.fontFamily
            font.pixelSize: 15
            font.weight: Font.Bold
            color: Theme.textPrimary
        }
    }
}
