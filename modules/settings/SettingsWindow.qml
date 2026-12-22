pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.modules
import "components"
import "pages"

FloatingWindow {
    id: win

    property var settingsController: null
    property var shellRoot: null
    property var wallpaperController: null
    property var wallpaperPicker: null

    title: "Rushell Settings"
    implicitWidth: 880
    implicitHeight: 580
    visible: false
    color: Theme.surface

    function openWindow() {
        // Force a remap if the compositor closed the toplevel while `visible` remained true.
        win.visible = false;
        win.visible = true;
        // qmllint disable missing-property
        let activateFn = win["requestActivate"];
        if (typeof activateFn === "function") {
            activateFn.call(win);
        }
        // qmllint enable missing-property
        rootFocus.forceActiveFocus();
    }

    function closeWindow() {
        win.visible = false;
    }

    onVisibleChanged: {
        if (visible) {
            rootFocus.forceActiveFocus();
        }
    }

    FocusScope {
        id: rootFocus
        anchors.fill: parent
        focus: true

        Keys.onEscapePressed: win.closeWindow()

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // Left navigation sidebar
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 220
                color: Theme.surfaceContainer

                Rectangle {
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        right: parent.right
                    }
                    width: 1
                    color: Theme.outlineVariant
                }

                ColumnLayout {
                    anchors {
                        fill: parent
                        margins: 12
                    }
                    spacing: 6

                    Text {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 8
                        Layout.leftMargin: 6
                        text: "Settings"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: Theme.textPrimary
                    }

                    Repeater {
                        model: win.settingsController ? win.settingsController.corePages : []

                        delegate: Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool active: win.settingsController && win.settingsController.activePage === modelData.id

                            Layout.fillWidth: true
                            height: 36
                            radius: 8
                            color: active
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                : (navMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")
                            border.color: active
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4)
                                : "transparent"
                            border.width: 1

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                spacing: 10

                                Text {
                                    text: navItem.modelData.icon
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: navItem.active ? Theme.accent : Theme.textSecondary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: navItem.modelData.title
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeNormal
                                    font.weight: navItem.active ? Font.DemiBold : Font.Normal
                                    color: navItem.active ? Theme.textPrimary : Theme.textSecondary
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (win.settingsController) {
                                        win.settingsController.activePage = navItem.modelData.id;
                                    }
                                }
                            }
                        }
                    }

                    // Thin horizontal separator between Core and Optional Components
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 4
                        Layout.preferredHeight: 1
                        color: Theme.outlineVariant
                        visible: win.settingsController && win.settingsController.componentPages.length > 0
                    }

                    // Optional Components section (hidden when none are discovered)
                    Text {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.leftMargin: 6
                        text: "Optional Components"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        font.weight: Font.DemiBold
                        color: Theme.textMuted
                        visible: win.settingsController && win.settingsController.componentPages.length > 0
                    }

                    Repeater {
                        model: win.settingsController ? win.settingsController.componentPages : []

                        delegate: Rectangle {
                            id: compNavItem
                            required property var modelData
                            readonly property bool active: win.settingsController && win.settingsController.activePage === modelData.id

                            Layout.fillWidth: true
                            height: 34
                            radius: 8
                            color: active
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                : (compNavMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent")

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                spacing: 10

                                Text {
                                    text: "󰏖"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    color: compNavItem.active ? Theme.accent : Theme.textSecondary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: compNavItem.modelData.title
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: compNavItem.active ? Theme.textPrimary : Theme.textSecondary
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: compNavMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (win.settingsController) {
                                        win.settingsController.activePage = compNavItem.modelData.id;
                                    }
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }
                }
            }

            // Right content area
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Header bar with active page title and Close button
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 52
                    color: "transparent"

                    Rectangle {
                        anchors {
                            left: parent.left
                            right: parent.right
                            bottom: parent.bottom
                        }
                        height: 1
                        color: Theme.outlineVariant
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: 20
                            rightMargin: 16
                        }

                        Text {
                            Layout.fillWidth: true
                            text: {
                                let pid = win.settingsController ? win.settingsController.activePage : "general";
                                if (pid === "general") return "General";
                                if (pid === "appearance") return "Appearance";
                                if (pid === "wallpaper") return "Wallpaper";
                                if (pid === "services") return "Services";
                                if (pid === "about") return "About";
                                let comp = ComponentRegistry.getComponent(pid);
                                return comp ? comp.name : pid;
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }

                        SettingsButton {
                            text: "Close"
                            onClicked: win.closeWindow()
                        }
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Item {
                        width: Math.max(400, win.width - 220)
                        implicitHeight: pageHost.implicitHeight + 40

                        ColumnLayout {
                            id: pageHost
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: 20
                            }
                            spacing: 14

                            GeneralPage {
                                Layout.fillWidth: true
                                visible: !win.settingsController || win.settingsController.activePage === "general"
                                settingsController: win.settingsController
                                shellRoot: win.shellRoot
                            }

                            AppearancePage {
                                Layout.fillWidth: true
                                visible: win.settingsController && win.settingsController.activePage === "appearance"
                                settingsController: win.settingsController
                            }

                            WallpaperPage {
                                Layout.fillWidth: true
                                visible: win.settingsController && win.settingsController.activePage === "wallpaper"
                                settingsController: win.settingsController
                                wallpaperController: win.wallpaperController
                                wallpaperPicker: win.wallpaperPicker
                            }

                            ServicesPage {
                                Layout.fillWidth: true
                                visible: win.settingsController && win.settingsController.activePage === "services"
                            }

                            AboutPage {
                                Layout.fillWidth: true
                                visible: win.settingsController && win.settingsController.activePage === "about"
                            }

                            // Dynamically loaded optional component settings page
                            Loader {
                                id: componentPageLoader
                                readonly property string activeId: win.settingsController ? win.settingsController.activePage : ""
                                readonly property string pageUrl: (activeId !== "" && activeId !== "general" && activeId !== "appearance" && activeId !== "wallpaper" && activeId !== "services" && activeId !== "about")
                                    ? ComponentRegistry.getEntryUrl(activeId, "settings_page")
                                    : ""
                                Layout.fillWidth: true
                                active: pageUrl.length > 0
                                visible: active
                                source: active ? pageUrl : ""
                                onStatusChanged: {
                                    if (status === Loader.Error) {
                                        console.error("[Settings] Failed to load settings page for:", activeId, pageUrl);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
