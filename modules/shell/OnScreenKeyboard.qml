pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import ".."

// Windows-style On-Screen Keyboard & Scrollable Emoji Picker Overlay
WlrLayershell {
    id: osk

    property bool isOpen: false
    property string mode: "keyboard" // "keyboard" | "emoji"
    property bool dockMode: true     // true = reserve space so tiled windows push up
    property string dockPosition: "bottom" // "bottom" | "top"
    property string activeWindowLabel: ""

    // Modifier states
    property bool shiftOnce: false
    property bool capsLock: false
    property bool ctrlOnce: false
    property bool altOnce: false
    property bool superOnce: false

    readonly property bool shifted: shiftOnce !== capsLock

    // Emoji state
    property string emojiCategory: "All"
    property var recentEmojis: ["😂", "❤️", "👍", "🔥", "😭", "🙏", "✨", "😊", "🎉", "💯", "🤔", "👀"]
    readonly property string recentFilePath: Quickshell.env("HOME") + "/.config/rushell/osk_recent_emojis.json"

    readonly property var emojiCatalog: [
        // Smileys & Faces
        { e: "😀", c: "Smileys" }, { e: "😃", c: "Smileys" }, { e: "😄", c: "Smileys" }, { e: "😁", c: "Smileys" },
        { e: "😆", c: "Smileys" }, { e: "😅", c: "Smileys" }, { e: "🤣", c: "Smileys" }, { e: "😂", c: "Smileys" },
        { e: "🙂", c: "Smileys" }, { e: "🙃", c: "Smileys" }, { e: "😉", c: "Smileys" }, { e: "😊", c: "Smileys" },
        { e: "😇", c: "Smileys" }, { e: "🥰", c: "Smileys" }, { e: "😍", c: "Smileys" }, { e: "🤩", c: "Smileys" },
        { e: "😘", c: "Smileys" }, { e: "😋", c: "Smileys" }, { e: "😛", c: "Smileys" }, { e: "😜", c: "Smileys" },
        { e: "🤪", c: "Smileys" }, { e: "🤨", c: "Smileys" }, { e: "🧐", c: "Smileys" }, { e: "🤓", c: "Smileys" },
        { e: "😎", c: "Smileys" }, { e: "🥳", c: "Smileys" }, { e: "😏", c: "Smileys" }, { e: "😒", c: "Smileys" },
        { e: "😞", c: "Smileys" }, { e: "😔", c: "Smileys" }, { e: "😟", c: "Smileys" }, { e: "😕", c: "Smileys" },
        { e: "🙁", c: "Smileys" }, { e: "😣", c: "Smileys" }, { e: "😖", c: "Smileys" }, { e: "😫", c: "Smileys" },
        { e: "😩", c: "Smileys" }, { e: "🥺", c: "Smileys" }, { e: "😢", c: "Smileys" }, { e: "😭", c: "Smileys" },
        { e: "😤", c: "Smileys" }, { e: "😠", c: "Smileys" }, { e: "😡", c: "Smileys" }, { e: "🤬", c: "Smileys" },
        { e: "🤯", c: "Smileys" }, { e: "😳", c: "Smileys" }, { e: "🥵", c: "Smileys" }, { e: "🥶", c: "Smileys" },
        { e: "😱", c: "Smileys" }, { e: "😨", c: "Smileys" }, { e: "😰", c: "Smileys" }, { e: "😓", c: "Smileys" },
        { e: "🤗", c: "Smileys" }, { e: "🤔", c: "Smileys" }, { e: "🤭", c: "Smileys" }, { e: "🤫", c: "Smileys" },
        { e: "🤥", c: "Smileys" }, { e: "😶", c: "Smileys" }, { e: "😐", c: "Smileys" }, { e: "😑", c: "Smileys" },
        { e: "😬", c: "Smileys" }, { e: "🙄", c: "Smileys" }, { e: "😯", c: "Smileys" }, { e: "😴", c: "Smileys" },
        { e: "🤤", c: "Smileys" }, { e: "😪", c: "Smileys" }, { e: "😵", c: "Smileys" }, { e: "🤐", c: "Smileys" },
        { e: "🥴", c: "Smileys" }, { e: "🤢", c: "Smileys" }, { e: "🤮", c: "Smileys" }, { e: "🤧", c: "Smileys" },
        { e: "😷", c: "Smileys" }, { e: "🤒", c: "Smileys" }, { e: "🤕", c: "Smileys" }, { e: "🤑", c: "Smileys" },
        { e: "🤠", c: "Smileys" }, { e: "😈", c: "Smileys" }, { e: "👿", c: "Smileys" }, { e: "💀", c: "Smileys" },
        { e: "☠️", c: "Smileys" }, { e: "🤡", c: "Smileys" }, { e: "👻", c: "Smileys" }, { e: "👽", c: "Smileys" },
        { e: "🤖", c: "Smileys" }, { e: "💩", c: "Smileys" },

        // Gestures & People
        { e: "👋", c: "Gestures" }, { e: "🤚", c: "Gestures" }, { e: "🖐️", c: "Gestures" }, { e: "✋", c: "Gestures" },
        { e: "🖖", c: "Gestures" }, { e: "👌", c: "Gestures" }, { e: "🤌", c: "Gestures" }, { e: "🤏", c: "Gestures" },
        { e: "✌️", c: "Gestures" }, { e: "🤞", c: "Gestures" }, { e: "🤟", c: "Gestures" }, { e: "🤘", c: "Gestures" },
        { e: "🤙", c: "Gestures" }, { e: "👈", c: "Gestures" }, { e: "👉", c: "Gestures" }, { e: "👆", c: "Gestures" },
        { e: "👇", c: "Gestures" }, { e: "☝️", c: "Gestures" }, { e: "👍", c: "Gestures" }, { e: "👎", c: "Gestures" },
        { e: "✊", c: "Gestures" }, { e: "👊", c: "Gestures" }, { e: "🤛", c: "Gestures" }, { e: "🤜", c: "Gestures" },
        { e: "👏", c: "Gestures" }, { e: "🙌", c: "Gestures" }, { e: "👐", c: "Gestures" }, { e: "🤲", c: "Gestures" },
        { e: "🤝", c: "Gestures" }, { e: "🙏", c: "Gestures" }, { e: "✍️", c: "Gestures" }, { e: "💪", c: "Gestures" },
        { e: "👀", c: "Gestures" }, { e: "🧠", c: "Gestures" }, { e: "🤷", c: "Gestures" }, { e: "🤦", c: "Gestures" },

        // Hearts & Reactions
        { e: "❤️", c: "Hearts" }, { e: "🧡", c: "Hearts" }, { e: "💛", c: "Hearts" }, { e: "💚", c: "Hearts" },
        { e: "💙", c: "Hearts" }, { e: "💜", c: "Hearts" }, { e: "🖤", c: "Hearts" }, { e: "🤍", c: "Hearts" },
        { e: "💔", c: "Hearts" }, { e: "❤️‍🔥", c: "Hearts" }, { e: "💕", c: "Hearts" }, { e: "💞", c: "Hearts" },
        { e: "💓", c: "Hearts" }, { e: "💗", c: "Hearts" }, { e: "💖", c: "Hearts" }, { e: "💘", c: "Hearts" },
        { e: "💝", c: "Hearts" }, { e: "🔥", c: "Hearts" }, { e: "✨", c: "Hearts" }, { e: "⭐", c: "Hearts" },
        { e: "🌟", c: "Hearts" }, { e: "💫", c: "Hearts" }, { e: "💥", c: "Hearts" }, { e: "💯", c: "Hearts" },
        { e: "💢", c: "Hearts" }, { e: "💦", c: "Hearts" }, { e: "💤", c: "Hearts" }, { e: "🎉", c: "Hearts" },
        { e: "🎊", c: "Hearts" }, { e: "🎈", c: "Hearts" }, { e: "🏆", c: "Hearts" }, { e: "🥇", c: "Hearts" },

        // Objects & Tech
        { e: "💻", c: "Objects" }, { e: "🖥️", c: "Objects" }, { e: "⌨️", c: "Objects" }, { e: "🖱️", c: "Objects" },
        { e: "📱", c: "Objects" }, { e: "🎧", c: "Objects" }, { e: "🎮", c: "Objects" }, { e: "📷", c: "Objects" },
        { e: "🔋", c: "Objects" }, { e: "💡", c: "Objects" }, { e: "🔌", c: "Objects" }, { e: "🔒", c: "Objects" },
        { e: "🔑", c: "Objects" }, { e: "📌", c: "Objects" }, { e: "📎", c: "Objects" }, { e: "📝", c: "Objects" },
        { e: "📅", c: "Objects" }, { e: "⏰", c: "Objects" }, { e: "☕", c: "Objects" }, { e: "🍕", c: "Objects" },
        { e: "🍔", c: "Objects" }, { e: "🍺", c: "Objects" }, { e: "🚀", c: "Objects" }, { e: "⚡", c: "Objects" },
        { e: "🌈", c: "Objects" }, { e: "☀️", c: "Objects" }, { e: "🌙", c: "Objects" }, { e: "❄️", c: "Objects" },

        // Symbols
        { e: "✅", c: "Symbols" }, { e: "❌", c: "Symbols" }, { e: "⚠️", c: "Symbols" }, { e: "❓", c: "Symbols" },
        { e: "❗", c: "Symbols" }, { e: "➕", c: "Symbols" }, { e: "➖", c: "Symbols" }, { e: "➡️", c: "Symbols" },
        { e: "⬅️", c: "Symbols" }, { e: "⬆️", c: "Symbols" }, { e: "⬇️", c: "Symbols" }, { e: "🔄", c: "Symbols" },
        { e: "🔔", c: "Symbols" }, { e: "🔕", c: "Symbols" }, { e: "🎵", c: "Symbols" }, { e: "🎶", c: "Symbols" },
        { e: "♾️", c: "Symbols" }, { e: "©️", c: "Symbols" }, { e: "™️", c: "Symbols" }, { e: "☑️", c: "Symbols" }
    ]

    readonly property var filteredEmojis: {
        if (emojiCategory === "All") return emojiCatalog;
        let out = [];
        for (let i = 0; i < emojiCatalog.length; i++) {
            if (emojiCatalog[i].c === emojiCategory) out.push(emojiCatalog[i]);
        }
        return out;
    }

    anchors {
        bottom: dockPosition === "bottom"
        top: dockPosition === "top"
    }

    margins {
        bottom: dockPosition === "bottom" ? (Theme.frameEdgeWidth + 14) : 0
        top: dockPosition === "top" ? (Theme.barHeight + 14) : 0
    }

    layer: WlrLayer.Overlay
    exclusiveZone: (isOpen && dockMode) ? (panel.implicitHeight + 14) : -1
    keyboardFocus: WlrKeyboardFocus.None // Never steal focus from the active typing target
    namespace: "rushell-osk"
    color: "transparent"
    visible: isOpen || panel.opacity > 0.01

    implicitWidth: panel.implicitWidth
    implicitHeight: panel.implicitHeight + 20

    function open(initialMode) {
        if (initialMode === "emoji" || initialMode === "keyboard") {
            mode = initialMode;
        }
        isOpen = true;
        if (!activeWinProc.running) activeWinProc.running = true;
    }

    function close() {
        isOpen = false;
        clearModifiers();
    }

    function toggle() {
        if (isOpen) close();
        else open();
    }

    function toggleEmoji() {
        if (isOpen && mode === "emoji") {
            close();
        } else {
            open("emoji");
        }
    }

    function clearModifiers() {
        shiftOnce = false;
        ctrlOnce = false;
        altOnce = false;
        superOnce = false;
    }

    function buildModArgs() {
        let args = [];
        if (ctrlOnce) { args.push("-M"); args.push("ctrl"); }
        if (altOnce) { args.push("-M"); args.push("alt"); }
        if (superOnce) { args.push("-M"); args.push("logo"); }
        return args;
    }

    function keysymForChar(ch) {
        const map = {
            "`": "grave", "-": "minus", "=": "equal",
            "[": "bracketleft", "]": "bracketright", "\\": "backslash",
            ";": "semicolon", "'": "apostrophe", ",": "comma",
            ".": "period", "/": "slash"
        };
        return map[ch] || ch;
    }

    function sendChar(normalChar, shiftChar) {
        let ch = osk.shifted ? shiftChar : normalChar;
        let args = ["wtype"];
        let mods = buildModArgs();
        for (let i = 0; i < mods.length; i++) args.push(mods[i]);
        if (mods.length > 0) {
            if (osk.shifted) {
                args.push("-M");
                args.push("shift");
            }
            args.push("-k");
            args.push(keysymForChar(normalChar));
            if (osk.shifted) {
                args.push("-m");
                args.push("shift");
            }
        } else {
            args.push("--");
            args.push(ch);
        }
        runWtype(args);
        clearModifiers();
    }

    function sendSpecialKey(keysym) {
        let args = ["wtype"];
        let mods = buildModArgs();
        for (let i = 0; i < mods.length; i++) args.push(mods[i]);
        if (shiftOnce) {
            args.push("-M");
            args.push("shift");
        }
        args.push("-k");
        args.push(keysym);
        runWtype(args);
        clearModifiers();
    }

    function sendEmoji(emoji) {
        if (!emoji) return;
        runWtype(["wtype", "--", emoji]);
        recordRecentEmoji(emoji);
    }

    function recordRecentEmoji(emoji) {
        let next = [emoji];
        for (let i = 0; i < recentEmojis.length; i++) {
            if (recentEmojis[i] !== emoji && next.length < 14) {
                next.push(recentEmojis[i]);
            }
        }
        recentEmojis = next;
        saveRecentProc.command = [
            "python3", "-c",
            "import json,os,sys; p=sys.argv[1]; os.makedirs(os.path.dirname(p),exist_ok=True); open(p,'w').write(json.dumps(json.loads(sys.argv[2])))",
            recentFilePath,
            JSON.stringify(next)
        ];
        saveRecentProc.running = true;
    }

    function runWtype(args) {
        typeProc.command = args;
        typeProc.running = true;
    }

    Process {
        id: typeProc
    }

    Process {
        id: saveRecentProc
    }

    Process {
        id: activeWinProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text.trim());
                    let cls = (data.class || "").trim();
                    let title = (data.title || "").trim();
                    if (cls && title && title.toLowerCase() !== cls.toLowerCase()) {
                        osk.activeWindowLabel = cls + " · " + title;
                    } else {
                        osk.activeWindowLabel = cls || title || "";
                    }
                } catch (e) {
                    osk.activeWindowLabel = "";
                }
            }
        }
    }

    Timer {
        interval: 1500
        running: osk.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!activeWinProc.running) activeWinProc.running = true;
        }
    }

    FileView {
        id: recentFile
        path: osk.recentFilePath
        onLoaded: {
            try {
                let parsed = JSON.parse(text());
                if (Array.isArray(parsed) && parsed.length > 0) {
                    osk.recentEmojis = parsed.slice(0, 14);
                }
            } catch (e) {}
        }
    }

    Component.onCompleted: {
        let raw = recentFile.text();
        if (raw && raw.length > 0) {
            try {
                let parsed = JSON.parse(raw);
                if (Array.isArray(parsed) && parsed.length > 0) {
                    osk.recentEmojis = parsed.slice(0, 14);
                }
            } catch (e) {}
        }
    }

    // Reusable Keycap Component
    component KeyButton: Rectangle {
        id: keyBtn
        property string label: ""
        property string shiftLabel: ""
        property string sendValue: ""
        property string sendShiftValue: ""
        property string specialKey: ""
        property bool active: false
        property bool isAccent: false
        property real keyWeight: 1.0
        property int fontPx: 13
        signal triggered()

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: keyWeight * 48
        Layout.preferredHeight: 44
        radius: 10
        color: keyBtn.active || keyBtn.isAccent
            ? Theme.accent
            : (keyMouse.pressed
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                : (keyMouse.containsMouse ? Theme.bgHover : Theme.bgElevated))
        border.color: keyBtn.active || keyBtn.isAccent
            ? Theme.accent
            : (keyMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : Theme.outlineVariant)
        border.width: 1

        scale: keyMouse.pressed ? 0.95 : 1.0
        Behavior on scale { NumberAnimation { duration: 70 } }
        Behavior on color { ColorAnimation { duration: 100 } }

        Text {
            anchors.centerIn: parent
            text: (osk.shifted && keyBtn.shiftLabel.length > 0) ? keyBtn.shiftLabel : keyBtn.label
            font.family: Theme.fontFamily
            font.pixelSize: keyBtn.fontPx
            font.weight: (keyBtn.active || keyBtn.isAccent || keyBtn.specialKey.length > 0) ? Font.DemiBold : Font.Medium
            color: (keyBtn.active || keyBtn.isAccent) ? Theme.bgBase : Theme.textPrimary
        }

        // Small secondary hint for dual-symbol keys
        Text {
            anchors {
                top: parent.top
                right: parent.right
                topMargin: 3
                rightMargin: 5
            }
            visible: keyBtn.shiftLabel.length > 0 && keyBtn.shiftLabel !== keyBtn.label.toUpperCase()
            text: osk.shifted ? keyBtn.label : keyBtn.shiftLabel
            font.family: Theme.fontFamily
            font.pixelSize: 9
            color: (keyBtn.active || keyBtn.isAccent) ? Theme.bgBase : Theme.textMuted
        }

        MouseArea {
            id: keyMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (keyBtn.specialKey.length > 0) {
                    osk.sendSpecialKey(keyBtn.specialKey);
                } else if (keyBtn.sendValue.length > 0) {
                    osk.sendChar(keyBtn.sendValue, keyBtn.sendShiftValue.length > 0 ? keyBtn.sendShiftValue : keyBtn.sendValue.toUpperCase());
                } else {
                    keyBtn.triggered();
                }
            }
        }
    }

    // Main Floating Liquid Glass Panel
    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: osk.dockPosition === "bottom" ? parent.bottom : undefined
        anchors.top: osk.dockPosition === "top" ? parent.top : undefined

        implicitWidth: 780
        implicitHeight: panelCol.implicitHeight + 24
        radius: 22
        color: Theme.bgSurfaceOpaque
        border.color: Theme.glassBorder
        border.width: 1
        clip: true

        opacity: osk.isOpen ? 1.0 : 0.0
        transform: Translate {
            y: osk.isOpen ? 0 : (osk.dockPosition === "bottom" ? 28 : -28)
            Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        // Subtle glass sheen
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.08) }
                GradientStop { position: 0.4; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.10) }
            }
        }

        ColumnLayout {
            id: panelCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 12
            }
            spacing: 10

            // 1. Top Toolbar: Mode Switcher (Keyboard / Emoji) + Active Modifier Pills + Close
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Mode Switcher Segmented Control
                Rectangle {
                    implicitWidth: modeRow.implicitWidth + 6
                    implicitHeight: 32
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.05)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        id: modeRow
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            implicitWidth: kbTabRow.implicitWidth + 16
                            implicitHeight: 26
                            radius: 8
                            color: osk.mode === "keyboard" ? Theme.accent : "transparent"

                            RowLayout {
                                id: kbTabRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: "󰌌"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: osk.mode === "keyboard" ? Theme.bgBase : Theme.textSecondary
                                }
                                Text {
                                    text: "Keyboard"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: osk.mode === "keyboard" ? Theme.bgBase : Theme.textSecondary
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: osk.mode = "keyboard"
                            }
                        }

                        Rectangle {
                            implicitWidth: emTabRow.implicitWidth + 16
                            implicitHeight: 26
                            radius: 8
                            color: osk.mode === "emoji" ? Theme.accent : "transparent"

                            RowLayout {
                                id: emTabRow
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    text: "󰞅"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: osk.mode === "emoji" ? Theme.bgBase : Theme.textSecondary
                                }
                                Text {
                                    text: "Emoji"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: osk.mode === "emoji" ? Theme.bgBase : Theme.textSecondary
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: osk.mode = "emoji"
                            }
                        }
                    }
                }

                // Active Target Window Pill
                Rectangle {
                    visible: osk.activeWindowLabel.length > 0
                    Layout.maximumWidth: 260
                    implicitWidth: targetWinRow.implicitWidth + 16
                    implicitHeight: 28
                    radius: 8
                    color: Qt.rgba(1, 1, 1, 0.05)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        id: targetWinRow
                        anchors.centerIn: parent
                        spacing: 6
                        width: Math.min(implicitWidth, 244)

                        Text {
                            text: "󰖯"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.accent
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: osk.activeWindowLabel
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textSecondary
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Dock / Float Toggle
                Rectangle {
                    implicitWidth: dockToggleRow.implicitWidth + 14
                    implicitHeight: 28
                    radius: 8
                    color: osk.dockMode
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                        : (dockMouse.containsMouse ? Theme.bgHover : Theme.bgElevated)
                    border.color: osk.dockMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        id: dockToggleRow
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: osk.dockMode ? "󰐃" : "󰖲"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: osk.dockMode ? Theme.accent : Theme.textSecondary
                        }

                        Text {
                            text: osk.dockMode ? "Dock" : "Float"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: osk.dockMode ? Theme.accent : Theme.textSecondary
                        }
                    }

                    MouseArea {
                        id: dockMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: osk.dockMode = !osk.dockMode
                    }
                }

                // Top / Bottom Position Flip
                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 8
                    color: posMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: osk.dockPosition === "bottom" ? "󰁝" : "󰁅"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        id: posMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: osk.dockPosition = (osk.dockPosition === "bottom") ? "top" : "bottom"
                    }
                }

                // Quick Backspace in Emoji mode
                Rectangle {
                    visible: osk.mode === "emoji"
                    implicitWidth: 34
                    implicitHeight: 28
                    radius: 8
                    color: emojiBsMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰁮"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textPrimary
                    }

                    MouseArea {
                        id: emojiBsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: osk.sendSpecialKey("BackSpace")
                    }
                }

                // Close Button
                Rectangle {
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 8
                    color: closeMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.22) : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 11
                        color: closeMouse.containsMouse ? Theme.red : Theme.textSecondary
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: osk.close()
                    }
                }
            }

            // 2. Fixed-height StackLayout so switching Keyboard <-> Emoji never resizes the Wayland surface
            StackLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 280
                currentIndex: osk.mode === "keyboard" ? 0 : 1

            // 2A. KEYBOARD MODE (5-Row Windows OSK Layout)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                // Row 1: Numbers
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 5

                    KeyButton { label: "`"; shiftLabel: "~"; sendValue: "`"; sendShiftValue: "~" }
                    KeyButton { label: "1"; shiftLabel: "!"; sendValue: "1"; sendShiftValue: "!" }
                    KeyButton { label: "2"; shiftLabel: "@"; sendValue: "2"; sendShiftValue: "@" }
                    KeyButton { label: "3"; shiftLabel: "#"; sendValue: "3"; sendShiftValue: "#" }
                    KeyButton { label: "4"; shiftLabel: "$"; sendValue: "4"; sendShiftValue: "$" }
                    KeyButton { label: "5"; shiftLabel: "%"; sendValue: "5"; sendShiftValue: "%" }
                    KeyButton { label: "6"; shiftLabel: "^"; sendValue: "6"; sendShiftValue: "^" }
                    KeyButton { label: "7"; shiftLabel: "&"; sendValue: "7"; sendShiftValue: "&" }
                    KeyButton { label: "8"; shiftLabel: "*"; sendValue: "8"; sendShiftValue: "*" }
                    KeyButton { label: "9"; shiftLabel: "("; sendValue: "9"; sendShiftValue: "(" }
                    KeyButton { label: "0"; shiftLabel: ")"; sendValue: "0"; sendShiftValue: ")" }
                    KeyButton { label: "-"; shiftLabel: "_"; sendValue: "-"; sendShiftValue: "_" }
                    KeyButton { label: "="; shiftLabel: "+"; sendValue: "="; sendShiftValue: "+" }
                    KeyButton { label: "󰁮"; keyWeight: 1.8; specialKey: "BackSpace"; fontPx: 16 }
                }

                // Row 2: QWERTY
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 5

                    KeyButton { label: "Tab"; keyWeight: 1.4; specialKey: "Tab"; fontPx: 11 }
                    KeyButton { label: "q"; shiftLabel: "Q"; sendValue: "q"; sendShiftValue: "Q" }
                    KeyButton { label: "w"; shiftLabel: "W"; sendValue: "w"; sendShiftValue: "W" }
                    KeyButton { label: "e"; shiftLabel: "E"; sendValue: "e"; sendShiftValue: "E" }
                    KeyButton { label: "r"; shiftLabel: "R"; sendValue: "r"; sendShiftValue: "R" }
                    KeyButton { label: "t"; shiftLabel: "T"; sendValue: "t"; sendShiftValue: "T" }
                    KeyButton { label: "y"; shiftLabel: "Y"; sendValue: "y"; sendShiftValue: "Y" }
                    KeyButton { label: "u"; shiftLabel: "U"; sendValue: "u"; sendShiftValue: "U" }
                    KeyButton { label: "i"; shiftLabel: "I"; sendValue: "i"; sendShiftValue: "I" }
                    KeyButton { label: "o"; shiftLabel: "O"; sendValue: "o"; sendShiftValue: "O" }
                    KeyButton { label: "p"; shiftLabel: "P"; sendValue: "p"; sendShiftValue: "P" }
                    KeyButton { label: "["; shiftLabel: "{"; sendValue: "["; sendShiftValue: "{" }
                    KeyButton { label: "]"; shiftLabel: "}"; sendValue: "]"; sendShiftValue: "}" }
                    KeyButton { label: "\\"; shiftLabel: "|"; keyWeight: 1.4; sendValue: "\\"; sendShiftValue: "|" }
                }

                // Row 3: ASDF
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 5

                    KeyButton {
                        label: "Caps"
                        keyWeight: 1.65
                        fontPx: 11
                        active: osk.capsLock
                        onTriggered: osk.capsLock = !osk.capsLock
                    }
                    KeyButton { label: "a"; shiftLabel: "A"; sendValue: "a"; sendShiftValue: "A" }
                    KeyButton { label: "s"; shiftLabel: "S"; sendValue: "s"; sendShiftValue: "S" }
                    KeyButton { label: "d"; shiftLabel: "D"; sendValue: "d"; sendShiftValue: "D" }
                    KeyButton { label: "f"; shiftLabel: "F"; sendValue: "f"; sendShiftValue: "F" }
                    KeyButton { label: "g"; shiftLabel: "G"; sendValue: "g"; sendShiftValue: "G" }
                    KeyButton { label: "h"; shiftLabel: "H"; sendValue: "h"; sendShiftValue: "H" }
                    KeyButton { label: "j"; shiftLabel: "J"; sendValue: "j"; sendShiftValue: "J" }
                    KeyButton { label: "k"; shiftLabel: "K"; sendValue: "k"; sendShiftValue: "K" }
                    KeyButton { label: "l"; shiftLabel: "L"; sendValue: "l"; sendShiftValue: "L" }
                    KeyButton { label: ";"; shiftLabel: ":"; sendValue: ";"; sendShiftValue: ":" }
                    KeyButton { label: "'"; shiftLabel: "\""; sendValue: "'"; sendShiftValue: "\"" }
                    KeyButton { label: "Enter"; keyWeight: 2.05; specialKey: "Return"; isAccent: true; fontPx: 12 }
                }

                // Row 4: ZXCV
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 5

                    KeyButton {
                        label: "⇧ Shift"
                        keyWeight: 2.15
                        fontPx: 11
                        active: osk.shiftOnce
                        onTriggered: osk.shiftOnce = !osk.shiftOnce
                    }
                    KeyButton { label: "z"; shiftLabel: "Z"; sendValue: "z"; sendShiftValue: "Z" }
                    KeyButton { label: "x"; shiftLabel: "X"; sendValue: "x"; sendShiftValue: "X" }
                    KeyButton { label: "c"; shiftLabel: "C"; sendValue: "c"; sendShiftValue: "C" }
                    KeyButton { label: "v"; shiftLabel: "V"; sendValue: "v"; sendShiftValue: "V" }
                    KeyButton { label: "b"; shiftLabel: "B"; sendValue: "b"; sendShiftValue: "B" }
                    KeyButton { label: "n"; shiftLabel: "N"; sendValue: "n"; sendShiftValue: "N" }
                    KeyButton { label: "m"; shiftLabel: "M"; sendValue: "m"; sendShiftValue: "M" }
                    KeyButton { label: ","; shiftLabel: "<"; sendValue: ","; sendShiftValue: "<" }
                    KeyButton { label: "."; shiftLabel: ">"; sendValue: "."; sendShiftValue: ">" }
                    KeyButton { label: "/"; shiftLabel: "?"; sendValue: "/"; sendShiftValue: "?" }
                    KeyButton {
                        label: "⇧ Shift"
                        keyWeight: 2.15
                        fontPx: 11
                        active: osk.shiftOnce
                        onTriggered: osk.shiftOnce = !osk.shiftOnce
                    }
                }

                // Row 5: Modifiers, Emoji Switch, Space, Arrows
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 5

                    KeyButton {
                        label: "Ctrl"
                        keyWeight: 1.25
                        fontPx: 11
                        active: osk.ctrlOnce
                        onTriggered: osk.ctrlOnce = !osk.ctrlOnce
                    }
                    KeyButton {
                        label: "󰌽"
                        keyWeight: 1.15
                        fontPx: 14
                        active: osk.superOnce
                        onTriggered: osk.superOnce = !osk.superOnce
                    }
                    KeyButton {
                        label: "Alt"
                        keyWeight: 1.15
                        fontPx: 11
                        active: osk.altOnce
                        onTriggered: osk.altOnce = !osk.altOnce
                    }
                    KeyButton {
                        label: "😊"
                        keyWeight: 1.15
                        fontPx: 16
                        onTriggered: osk.mode = "emoji"
                    }
                    KeyButton {
                        label: "Space"
                        keyWeight: 5.5
                        specialKey: "space"
                        fontPx: 11
                    }
                    KeyButton { label: "←"; keyWeight: 0.95; specialKey: "Left"; fontPx: 14 }
                    KeyButton { label: "↑"; keyWeight: 0.95; specialKey: "Up"; fontPx: 14 }
                    KeyButton { label: "↓"; keyWeight: 0.95; specialKey: "Down"; fontPx: 14 }
                    KeyButton { label: "→"; keyWeight: 0.95; specialKey: "Right"; fontPx: 14 }
                    KeyButton { label: "Esc"; keyWeight: 1.0; specialKey: "Escape"; fontPx: 11 }
                }
            }

            // 2B. EMOJI MODE (Top Row of Recently Used + Scrollable Emoji Grid)
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                // Top Row: Recently Used Emojis
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "RECENTLY USED"
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        font.letterSpacing: 1.2
                        color: Theme.textSecondary
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 48
                        radius: 12
                        color: Qt.rgba(1, 1, 1, 0.04)
                        border.color: Theme.outlineVariant
                        border.width: 1

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 8
                                rightMargin: 8
                            }
                            spacing: 4

                            Repeater {
                                model: osk.recentEmojis
                                delegate: Rectangle {
                                    id: recentBtn
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    radius: 9
                                    color: recentMouse.containsMouse ? Theme.bgHover : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: recentBtn.modelData
                                        font.pixelSize: 22
                                    }

                                    MouseArea {
                                        id: recentMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: osk.sendEmoji(recentBtn.modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // Category Filter Pills
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: ["All", "Smileys", "Gestures", "Hearts", "Objects", "Symbols"]
                        delegate: Rectangle {
                            id: catPill
                            required property string modelData
                            readonly property bool active: osk.emojiCategory === modelData

                            implicitWidth: catText.implicitWidth + 16
                            implicitHeight: 26
                            radius: 8
                            color: active
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                : (catMouse.containsMouse ? Theme.bgHover : Qt.rgba(1, 1, 1, 0.04))
                            border.color: active ? Theme.accent : Theme.outlineVariant
                            border.width: 1

                            Text {
                                id: catText
                                anchors.centerIn: parent
                                text: catPill.modelData
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: catPill.active ? Font.DemiBold : Font.Normal
                                color: catPill.active ? Theme.accent : Theme.textSecondary
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: osk.emojiCategory = catPill.modelData
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // Scrollable Emoji Grid
                GridView {
                    id: emojiGrid
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    cellWidth: Math.floor(width / 12)
                    cellHeight: 46
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: osk.filteredEmojis

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }

                    delegate: Item {
                        id: emojiCell
                        required property var modelData
                        width: emojiGrid.cellWidth
                        height: emojiGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            radius: 9
                            color: emojiMouse.pressed
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                                : (emojiMouse.containsMouse ? Theme.bgHover : "transparent")

                            Text {
                                anchors.centerIn: parent
                                text: emojiCell.modelData.e
                                font.pixelSize: 23
                            }

                            MouseArea {
                                id: emojiMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: osk.sendEmoji(emojiCell.modelData.e)
                            }
                        }
                    }
                }
            }
            }
        }
    }
}
