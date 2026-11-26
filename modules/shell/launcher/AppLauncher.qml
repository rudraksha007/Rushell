pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../.."

// Liquid glass floating App Launcher with search bar and icon grid
WlrLayershell {
    id: launcherWindow

    property bool isOpen: false
    property bool isGridMode: true
    property string searchQuery: ""
    property var allApps: []
    property var filteredApps: []
    property var recentApps: []
    readonly property string recentFilePath: (Quickshell.env("XDG_STATE_HOME") || ((Quickshell.env("HOME") || "") + "/.local/state")) + "/rushell/recent_apps.json"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    layer: WlrLayer.Overlay
    exclusiveZone: -1
    keyboardFocus: WlrKeyboardFocus.OnDemand
    namespace: "rushell-backdrop"
    color: "transparent"
    visible: false
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    function toggle() {
        if (launcherWindow.isOpen) {
            closeLauncher();
        } else {
            openLauncher();
        }
    }

    function openLauncher() {
        launcherWindow.searchQuery = "";
        searchInput.text = "";
        updateFilter();
        launcherWindow.visible = true;
        launcherWindow.isOpen = true;
        searchInput.forceActiveFocus();
    }

    function closeLauncher() {
        launcherWindow.isOpen = false;
        launcherWindow.visible = false;
    }

    function appKey(app) {
        if (!app) return "";
        return app.id || app.name || "";
    }

    function loadRecentApps(rawText) {
        if (!rawText || rawText.trim().length === 0) return;
        try {
            let parsed = JSON.parse(rawText);
            if (Array.isArray(parsed)) {
                launcherWindow.recentApps = parsed.filter(item => typeof item === "string" && item.length > 0);
                launcherWindow.sortApps();
            }
        } catch (e) {
            console.warn("Failed to parse recent apps JSON:", e);
        }
    }

    function recordRecentApp(app) {
        let key = appKey(app);
        if (!key) return;
        let updated = [key];
        for (let i = 0; i < launcherWindow.recentApps.length; i++) {
            if (launcherWindow.recentApps[i] !== key) {
                updated.push(launcherWindow.recentApps[i]);
            }
            if (updated.length >= 50) break;
        }
        launcherWindow.recentApps = updated;
        launcherWindow.sortApps();
        saveRecentProc.payload = JSON.stringify(updated);
        if (saveRecentProc.running) {
            saveRecentProc.running = false;
        }
        saveRecentProc.running = true;
    }

    function sortApps() {
        let rank = {};
        for (let i = 0; i < launcherWindow.recentApps.length; i++) {
            rank[launcherWindow.recentApps[i]] = i;
        }
        let entries = launcherWindow.allApps.slice();
        entries.sort((a, b) => {
            let ka = appKey(a);
            let kb = appKey(b);
            let ra = (rank[ka] !== undefined) ? rank[ka] : -1;
            let rb = (rank[kb] !== undefined) ? rank[kb] : -1;
            if (ra !== -1 && rb !== -1) return ra - rb;
            if (ra !== -1) return -1;
            if (rb !== -1) return 1;
            return a.name.localeCompare(b.name);
        });
        launcherWindow.allApps = entries;
        updateFilter();
    }

    function refreshApps() {
        let entries = [];
        if (DesktopEntries && DesktopEntries.applications && DesktopEntries.applications.values) {
            let raw = DesktopEntries.applications.values;
            for (let i = 0; i < raw.length; i++) {
                let app = raw[i];
                if (app && !app.noDisplay && app.name && app.name.length > 0) {
                    entries.push(app);
                }
            }
        }
        launcherWindow.allApps = entries;
        launcherWindow.sortApps();
    }

    function updateFilter() {
        let q = launcherWindow.searchQuery.trim().toLowerCase();
        if (q.length === 0) {
            launcherWindow.filteredApps = launcherWindow.allApps;
        } else {
            launcherWindow.filteredApps = launcherWindow.allApps.filter(app => {
                let nameMatch = app.name && app.name.toLowerCase().includes(q);
                let commentMatch = app.comment && app.comment.toLowerCase().includes(q);
                let genericMatch = app.genericName && app.genericName.toLowerCase().includes(q);
                return nameMatch || commentMatch || genericMatch;
            });
        }
        if (appGrid.count > 0) {
            appGrid.currentIndex = 0;
        } else {
            appGrid.currentIndex = -1;
        }
    }

    function launchSelected() {
        if (appGrid.currentIndex >= 0 && appGrid.currentIndex < launcherWindow.filteredApps.length) {
            let app = launcherWindow.filteredApps[appGrid.currentIndex];
            if (app) {
                launcherWindow.recordRecentApp(app);
                app.execute();
            }
            launcherWindow.closeLauncher();
        }
    }

    FileView {
        id: recentAppsFile
        path: launcherWindow.recentFilePath
        blockLoading: true
        onLoaded: launcherWindow.loadRecentApps(text())
    }

    Process {
        id: saveRecentProc
        property string payload: "[]"
        command: [
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "sh", launcherWindow.recentFilePath, saveRecentProc.payload
        ]
    }

    // Track changes to DesktopEntries on launch and live
    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            launcherWindow.refreshApps();
        }
    }

    Component.onCompleted: {
        launcherWindow.loadRecentApps(recentAppsFile.text());
        launcherWindow.refreshApps();
    }

    // Click outside glass panel to dismiss
    MouseArea {
        anchors.fill: parent
        onClicked: launcherWindow.closeLauncher()
    }

    // Sober dark macOS-like translucent panel
    Rectangle {
        id: glassPanel
        width: 700
        height: 500
        anchors.centerIn: parent
        radius: 20
        color: Qt.rgba(0.10, 0.10, 0.12, 0.28)
        border.color: Qt.rgba(1, 1, 1, 0.16)
        border.width: 1

        // Subtle macOS-style inner hairline rim
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            color: "transparent"
            border.color: Qt.rgba(1, 1, 1, 0.05)
            border.width: 1
        }

        // Prevent outside-click dismissal when clicking inside panel
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // Top Search Bar (seamless, borderless, directly blended with background) + Icon/List Toggle
            Item {
                id: searchBox
                Layout.fillWidth: true
                implicitHeight: 40

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 6
                        rightMargin: 4
                    }
                    spacing: 10

                    Text {
                        text: "󰍉"
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: "#F5F5F7"
                        selectionColor: Qt.rgba(1, 1, 1, 0.25)
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Type to search"
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: Qt.rgba(1, 1, 1, 0.35)
                            visible: searchInput.text.length === 0
                        }

                        onTextChanged: {
                            launcherWindow.searchQuery = text;
                            launcherWindow.updateFilter();
                        }

                        Keys.onEscapePressed: (event) => {
                            launcherWindow.closeLauncher();
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: (event) => {
                            launcherWindow.launchSelected();
                            event.accepted = true;
                        }
                        Keys.onEnterPressed: (event) => {
                            launcherWindow.launchSelected();
                            event.accepted = true;
                        }
                        Keys.onDownPressed: (event) => {
                            appGrid.moveCurrentIndexDown();
                            event.accepted = true;
                        }
                        Keys.onUpPressed: (event) => {
                            appGrid.moveCurrentIndexUp();
                            event.accepted = true;
                        }
                        Keys.onLeftPressed: (event) => {
                            if (searchInput.cursorPosition === 0) {
                                appGrid.moveCurrentIndexLeft();
                                event.accepted = true;
                            }
                        }
                        Keys.onRightPressed: (event) => {
                            if (searchInput.cursorPosition === searchInput.text.length) {
                                appGrid.moveCurrentIndexRight();
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        text: "✕"
                        font.pixelSize: 11
                        color: Qt.rgba(1, 1, 1, 0.45)
                        visible: searchInput.text.length > 0
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }

                    // Icon / List view mode toggle
                    Rectangle {
                        implicitWidth: 30
                        implicitHeight: 30
                        radius: 8
                        color: viewToggleMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)

                        Text {
                            anchors.centerIn: parent
                            text: launcherWindow.isGridMode ? "󰕰" : "󰒍"
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: Qt.rgba(1, 1, 1, 0.8)
                        }

                        MouseArea {
                            id: viewToggleMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                launcherWindow.isGridMode = !launcherWindow.isGridMode;
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Hairline divider between search and apps
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // Apps Grid / List View
            GridView {
                id: appGrid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                cellWidth: launcherWindow.isGridMode ? Math.floor(width / 4) : width
                cellHeight: launcherWindow.isGridMode ? 124 : 52
                keyNavigationWraps: true
                model: launcherWindow.filteredApps

                delegate: Rectangle {
                    id: appTile
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: appGrid.currentIndex === appTile.index

                    width: launcherWindow.isGridMode ? (appGrid.cellWidth - 8) : appGrid.cellWidth
                    height: appGrid.cellHeight - (launcherWindow.isGridMode ? 8 : 4)
                    radius: launcherWindow.isGridMode ? 14 : 10
                    color: isSelected
                           ? Qt.rgba(1, 1, 1, 0.12)
                           : (tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                    border.color: isSelected ? Qt.rgba(1, 1, 1, 0.18) : "transparent"
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    // Icon (Grid) Mode
                    ColumnLayout {
                        visible: launcherWindow.isGridMode
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 64
                            Layout.preferredHeight: 64

                            IconImage {
                                id: gridAppIcon
                                anchors.centerIn: parent
                                implicitSize: 58
                                source: appTile.modelData && appTile.modelData.icon
                                        ? Quickshell.iconPath(appTile.modelData.icon, true)
                                        : ""
                                visible: source.toString().length > 0
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: 58
                                height: 58
                                radius: 14
                                color: Qt.rgba(1, 1, 1, 0.12)
                                visible: !gridAppIcon.visible

                                Text {
                                    anchors.centerIn: parent
                                    text: appTile.modelData && appTile.modelData.name ? appTile.modelData.name.charAt(0).toUpperCase() : "?"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 24
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            maximumLineCount: 2
                            wrapMode: Text.Wrap
                            text: appTile.modelData ? appTile.modelData.name : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            font.weight: appTile.isSelected ? Font.DemiBold : Font.Normal
                            color: Theme.textPrimary
                        }
                    }

                    // List Mode
                    RowLayout {
                        visible: !launcherWindow.isGridMode
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 12
                        }
                        spacing: 12

                        Item {
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 30

                            IconImage {
                                id: listAppIcon
                                anchors.centerIn: parent
                                implicitSize: 28
                                source: appTile.modelData && appTile.modelData.icon
                                        ? Quickshell.iconPath(appTile.modelData.icon, true)
                                        : ""
                                visible: source.toString().length > 0
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: 28
                                height: 28
                                radius: 7
                                color: Qt.rgba(1, 1, 1, 0.12)
                                visible: !listAppIcon.visible

                                Text {
                                    anchors.centerIn: parent
                                    text: appTile.modelData && appTile.modelData.name ? appTile.modelData.name.charAt(0).toUpperCase() : "?"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.textPrimary
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: appTile.modelData ? appTile.modelData.name : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeTitle
                            font.weight: appTile.isSelected ? Font.DemiBold : Font.Normal
                            color: Theme.textPrimary
                        }

                        Text {
                            Layout.maximumWidth: 240
                            elide: Text.ElideRight
                            text: appTile.modelData && appTile.modelData.genericName ? appTile.modelData.genericName : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSmall
                            color: Qt.rgba(1, 1, 1, 0.45)
                            visible: text.length > 0
                        }
                    }

                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: appGrid.currentIndex = appTile.index
                        onClicked: {
                            appGrid.currentIndex = appTile.index;
                            launcherWindow.launchSelected();
                        }
                    }
                }

                // Empty State
                Text {
                    anchors.centerIn: parent
                    visible: appGrid.count === 0
                    text: "No matching applications"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeNormal
                    color: Theme.textMuted
                }
            }
        }
    }
}
