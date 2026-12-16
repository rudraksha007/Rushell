import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page

    property var settingsController: null
    property var shellRoot: null

    spacing: 14

    SettingsCard {
        Layout.fillWidth: true
        title: "Session & Power"
        subtitle: "Core desktop shell behavior and idle protection."

        SettingsRow {
            title: "Keep Awake"
            description: "Prevent automatic screen locking while active."

            SettingsToggle {
                checked: page.shellRoot ? page.shellRoot.manualKeepAwake : false
                onToggled: value => {
                    if (page.shellRoot) {
                        page.shellRoot.manualKeepAwake = value;
                    }
                }
            }
        }

        SettingsRow {
            title: "Do Not Disturb"
            description: "Silence incoming desktop notification popups."

            SettingsToggle {
                checked: page.shellRoot ? page.shellRoot.dndEnabled : false
                onToggled: value => {
                    if (page.shellRoot) {
                        page.shellRoot.dndEnabled = value;
                    }
                }
            }
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        title: "Configuration Storage"
        subtitle: "User preferences remain isolated from system package directories."

        SettingsRow {
            title: "Settings File"
            description: page.settingsController ? page.settingsController.configPath : "~/.config/rushell/general/settings.json"
        }
    }
}
