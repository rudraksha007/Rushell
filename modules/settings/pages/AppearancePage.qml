import QtQuick
import QtQuick.Layouts
import qs.modules
import "../components"

ColumnLayout {
    id: page

    property var settingsController: null

    spacing: 14

    SettingsCard {
        Layout.fillWidth: true
        title: "Theme Mode"
        subtitle: "Switch between dark and light surface palettes across Rushell."

        SettingsRow {
            title: "Active Palette"
            description: Theme.mode === "dark" ? "Dark mode active" : "Light mode active"

            RowLayout {
                spacing: 8

                SettingsButton {
                    text: "Dark"
                    primary: Theme.mode === "dark"
                    onClicked: {
                        Theme.setMode("dark");
                        if (page.settingsController) page.settingsController.setPref("themeMode", "dark");
                    }
                }

                SettingsButton {
                    text: "Light"
                    primary: Theme.mode === "light"
                    onClicked: {
                        Theme.setMode("light");
                        if (page.settingsController) page.settingsController.setPref("themeMode", "light");
                    }
                }
            }
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        title: "Palette Tokens"
        subtitle: "Active colors loaded from Theme.qml."

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Repeater {
                model: [
                    { label: "Surface", swatch: Theme.surface },
                    { label: "Container", swatch: Theme.surfaceContainer },
                    { label: "Accent", swatch: Theme.accent },
                    { label: "Secondary", swatch: Theme.secondary },
                    { label: "Text", swatch: Theme.textPrimary }
                ]

                delegate: ColumnLayout {
                    id: swatchCol
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        radius: 6
                        color: swatchCol.modelData.swatch
                        border.color: Theme.outlineVariant
                        border.width: 1
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: swatchCol.modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textSecondary
                    }
                }
            }
        }
    }
}
