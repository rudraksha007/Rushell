pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

// Non-exclusive Wayland overlay layer that won't resize Hyprland tiled windows
WlrLayershell {
    id: pickerWindow

    property var wallpaperController: null
    property string wallpapersPath: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    property var wallpaperList: []
    property bool isOpen: false

    // Cover full screen so clicks outside and keys are captured
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    layer: WlrLayer.Overlay
    exclusiveZone: -1 // Negative exclusive zone means no window resizing!
    keyboardFocus: WlrKeyboardFocus.OnDemand
    color: "transparent"
    visible: false
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    function toggle() {
        if (pickerWindow.isOpen) {
            closePicker();
        } else {
            openPicker();
        }
    }

    function openPicker() {
        pickerWindow.visible = true;
        pickerWindow.isOpen = true;
        grid.forceActiveFocus();
    }

    function closePicker() {
        pickerWindow.isOpen = false;
        closeTimer.start();
    }

    // Delay hiding the layer window slightly until scale-down animation finishes
    Timer {
        id: closeTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (!pickerWindow.isOpen) {
                pickerWindow.visible = false;
            }
        }
    }

    function loadWallpapers() {
        scanProcess.running = true;
    }

    // Process to scan wallpapers directory
    Process {
        id: scanProcess
        command: [
            "sh", "-c",
            "find \"" + pickerWindow.wallpapersPath + "\" -maxdepth 1 -type f \\( -iname \"*.jpg\" -o -iname \"*.jpeg\" -o -iname \"*.png\" -o -iname \"*.webp\" -o -iname \"*.gif\" \\) 2>/dev/null | sort"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n").filter(l => l.length > 0);
                pickerWindow.wallpaperList = lines;
                if (grid.currentIndex < 0 || grid.currentIndex >= lines.length) {
                    grid.currentIndex = 0;
                }
            }
        }
    }

    // Live directory watcher using inotifywait to detect when files are added, deleted, or moved
    Process {
        id: dirWatcher
        command: [
            "inotifywait", "-m", "-e", "create,delete,moved_to,moved_from", "--format", "%e", pickerWindow.wallpapersPath
        ]
        stdout: SplitParser {
            onRead: (data) => {
                // Whenever a change occurs, batch reload the wallpaper list
                pickerWindow.loadWallpapers();
            }
        }
    }

    Component.onCompleted: {
        // Batch and load wallpapers in advance immediately on shell startup
        pickerWindow.loadWallpapers();
        // Start directory watcher
        dirWatcher.running = true;
    }

    // Transparent outside area to dismiss without any screen dimming
    MouseArea {
        anchors.fill: parent
        onClicked: pickerWindow.closePicker()
    }

    // Center Floating Dialog Card with Grow Animation & Keyboard Navigation
    Rectangle {
        id: dialogCard
        width: 720
        height: 480
        anchors.centerIn: parent
        radius: Theme.cornerRadius * 1.5
        color: Theme.bgBase
        border.color: Theme.bgElevated
        border.width: 1.5

        // Growing animation on open/close from center
        transformOrigin: Item.Center
        scale: pickerWindow.isOpen ? 1.0 : 0.8
        opacity: pickerWindow.isOpen ? 1.0 : 0.0

        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutBack }
        }
        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        // Catch clicks inside dialog to prevent closing
        MouseArea {
            anchors.fill: parent
        }

        // Grid view of wallpaper thumbnails with keyboard control
        GridView {
            id: grid
            anchors {
                fill: parent
                margins: 16
            }
            clip: true
            cellWidth: Math.floor(width / 3) // 3 equal columns centered across parent width
            cellHeight: 148
            focus: true
            keyNavigationWraps: true
            model: pickerWindow.wallpaperList

                // Keyboard interactions (Arrows, Enter, Escape)
                Keys.onEscapePressed: (event) => {
                    pickerWindow.closePicker();
                    event.accepted = true;
                }

                Keys.onReturnPressed: (event) => {
                    applyCurrentWallpaper();
                    event.accepted = true;
                }

                Keys.onEnterPressed: (event) => {
                    applyCurrentWallpaper();
                    event.accepted = true;
                }

                function applyCurrentWallpaper() {
                    if (grid.currentIndex >= 0 && grid.currentIndex < pickerWindow.wallpaperList.length) {
                        let selected = pickerWindow.wallpaperList[grid.currentIndex];
                        if (pickerWindow.wallpaperController) {
                            pickerWindow.wallpaperController.setWallpaper(selected);
                        }
                        pickerWindow.closePicker();
                    }
                }

                delegate: Rectangle {
                    id: thumbCard
                    required property string modelData
                    required property int index

                    readonly property bool isSelected: (grid.currentIndex === thumbCard.index)

                    width: grid.cellWidth - 12
                    height: grid.cellHeight - 12
                    radius: Theme.cornerRadius
                    color: (thumbCard.isSelected || itemMouse.containsMouse) ? Theme.bgHover : Theme.bgSurface
                    border.color: thumbCard.isSelected ? Theme.accent : (itemMouse.containsMouse ? Theme.secondary : Theme.bgElevated)
                    border.width: thumbCard.isSelected ? 2.5 : 1

                    Behavior on border.color {
                        ColorAnimation { duration: 150 }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 6
                        spacing: 4

                        // Image Preview
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Theme.cornerRadius - 2
                            clip: true
                            color: Theme.bgBase

                            Image {
                                anchors.fill: parent
                                source: "file://" + thumbCard.modelData
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 320
                                sourceSize.height: 200
                            }
                        }

                        // File name label
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                            text: thumbCard.modelData.split("/").pop()
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: thumbCard.isSelected
                            color: thumbCard.isSelected ? Theme.accent : Theme.textPrimary
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            grid.currentIndex = thumbCard.index;
                            grid.applyCurrentWallpaper();
                        }
                    }
                }

                // Empty state message
                Text {
                    anchors.centerIn: parent
                    visible: pickerWindow.wallpaperList.length === 0
                    text: "No wallpapers found in " + pickerWindow.wallpapersPath + "\nAdd some .jpg / .png / .webp images!"
                    horizontalAlignment: Text.AlignHCenter
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeNormal
                    color: Theme.textMuted
                }
            }
        }
    }
