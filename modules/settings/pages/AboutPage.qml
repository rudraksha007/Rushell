import QtQuick
import QtQuick.Layouts
import qs.modules
import "../components"

ColumnLayout {
    id: page

    spacing: 14

    SettingsCard {
        Layout.fillWidth: true
        title: "Rushell Desktop Shell"
        subtitle: "Modular Wayland shell built with Quickshell for Hyprland."

        SettingsRow {
            title: "Version"
            description: "0.1.0"
        }

        SettingsRow {
            title: "Discovery Mode"
            description: ComponentRegistry.discoveryMode || "initializing"
        }

        SettingsRow {
            title: "Component Root"
            description: ComponentRegistry.componentRoot || "/usr/share/rushell"
        }
    }

    SettingsCard {
        Layout.fillWidth: true
        title: "Registered Optional Components"
        subtitle: "Discovered via ComponentRegistry at startup."

        Text {
            Layout.fillWidth: true
            text: "No optional components installed."
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.textMuted
            visible: ComponentRegistry.componentIds.length === 0
        }

        Repeater {
            model: ComponentRegistry.componentIds

            delegate: SettingsRow {
                id: compRow
                required property string modelData
                readonly property var comp: ComponentRegistry.getComponent(compRow.modelData)
                title: comp ? (comp.name + " (" + comp.id + ")") : compRow.modelData
                description: comp ? ("v" + comp.version + " • " + comp.dir) : ""

                Text {
                    text: ComponentRegistry.getStatus(compRow.modelData) || "discovered"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.accent
                }
            }
        }
    }
}
