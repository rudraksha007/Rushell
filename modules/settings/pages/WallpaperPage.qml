pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../components"

ColumnLayout {
    id: page

    property var wallpaperController: null
    property var wallpaperPicker: null
    property var settingsController: null

    readonly property var transitionTypes: ["fade", "random", "wipe", "wave", "grow", "center", "outer", "simple"]

    spacing: 14

    SettingsCard {
        Layout.fillWidth: true
        title: "Wallpaper"
        subtitle: "Manage desktop background and awww transition style."

        SettingsRow {
            title: "Wallpaper Picker"
            description: (page.wallpaperController && page.wallpaperController.currentWallpaper.length > 0)
                ? page.wallpaperController.currentWallpaper
                : "Choose an image from ~/Pictures/Wallpapers"

            SettingsButton {
                text: "Browse Wallpapers"
                primary: true
                onClicked: {
                    if (page.wallpaperPicker) {
                        page.wallpaperPicker.openPicker();
                    }
                }
            }
        }

        SettingsRow {
            title: "Transition Style"
            description: "Animation used when applying a new wallpaper."
        }

        Flow {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: page.transitionTypes

                delegate: SettingsButton {
                    id: transBtn
                    required property string modelData
                    text: transBtn.modelData
                    primary: page.wallpaperController && page.wallpaperController.transitionType === transBtn.modelData
                    onClicked: {
                        if (page.wallpaperController) {
                            page.wallpaperController.transitionType = transBtn.modelData;
                        }
                        if (page.settingsController) {
                            page.settingsController.setPref("wallpaperTransition", transBtn.modelData);
                        }
                    }
                }
            }
        }
    }
}
