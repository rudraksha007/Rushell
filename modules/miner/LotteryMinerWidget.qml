pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import ".."

// Compact Bitcoin Lottery Slot Machine widget rendered on the Bottom layer (left side of desktop)
WlrLayershell {
    id: root

    anchors {
        top: true
        left: true
    }

    margins {
        top: Theme.barHeight + 16
        left: Theme.frameEdgeWidth + 16
    }

    layer: WlrLayer.Bottom
    exclusiveZone: -1
    keyboardFocus: settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    namespace: "rushell-backdrop-miner"
    color: "transparent"

    implicitWidth: glassCard.implicitWidth
    implicitHeight: glassCard.implicitHeight

    property bool settingsOpen: false

    Rectangle {
        id: glassCard
        anchors.centerIn: parent
        implicitWidth: 316
        implicitHeight: contentCol.implicitHeight + 28
        radius: 20
        color: Theme.glassSurface
        border.color: {
            if (MinerService.lastOutcome === "jackpot") return Theme.green;
            if (MinerService.lastOutcome === "nearmiss") return Theme.yellow;
            return Theme.glassBorder;
        }
        border.width: MinerService.lastOutcome === "jackpot" ? 2 : 1
        clip: true

        Behavior on border.color {
            ColorAnimation { duration: 220 }
        }

        // Subtle glass sheen overlay
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09) }
                GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.08) }
            }
        }

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 14
            }
            spacing: 10

            // Header: Title + Mode Toggle (TEST / LIVE) + Settings button
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: {
                        if (MinerService.testMode) return Theme.accent;
                        if (MinerService.connected && MinerService.authorized) return Theme.green;
                        if (MinerService.connecting) return Theme.yellow;
                        return Theme.red;
                    }
                }

                Text {
                    text: "JACKPOT"
                    color: Theme.textPrimary
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    Layout.fillWidth: true
                }

                // TEST / LIVE mode pill
                Rectangle {
                    implicitWidth: modeText.implicitWidth + 14
                    implicitHeight: 22
                    radius: 11
                    color: MinerService.testMode
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                        : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.22)
                    border.color: MinerService.testMode ? Theme.accent : Theme.green
                    border.width: 1

                    Text {
                        id: modeText
                        anchors.centerIn: parent
                        text: MinerService.testMode ? "TEST" : "LIVE"
                        color: MinerService.testMode ? Theme.accent : Theme.green
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !MinerService.spinning
                        onClicked: MinerService.setTestMode(!MinerService.testMode)
                    }
                }

                // Settings toggle button
                Rectangle {
                    width: 24
                    height: 24
                    radius: 12
                    color: root.settingsOpen ? Theme.bgHover : "transparent"
                    border.color: Theme.glassBorder
                    border.width: root.settingsOpen ? 1 : 0

                    Text {
                        anchors.centerIn: parent
                        text: "⚙"
                        color: Theme.textSecondary
                        font.pixelSize: 13
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.settingsOpen = !root.settingsOpen
                    }
                }
            }

            // 5-Reel Fancy Slot Machine Window
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 74
                radius: 14
                color: Qt.rgba(0, 0, 0, 0.34)
                border.color: {
                    if (MinerService.lastOutcome === "jackpot") return Theme.green;
                    if (MinerService.lastOutcome === "nearmiss") return Theme.yellow;
                    return Theme.glassBorder;
                }
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 6

                    Repeater {
                        model: 5
                        delegate: Rectangle {
                            id: reelBox
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            clip: true

                            readonly property int cellHeight: 56
                            readonly property int targetStopIndex: 14 + index * 3
                            readonly property bool isMatched: !MinerService.spinning && MinerService.matchedMask[index] === true
                            readonly property bool isNearMissUnmatched: !MinerService.spinning && MinerService.lastOutcome === "nearmiss" && !isMatched
                            readonly property int currentStaticSymbol: MinerService.slots[index] !== undefined ? MinerService.slots[index] : index

                            property var stripSymbols: [currentStaticSymbol]
                            property real stripY: 0
                            property bool reelSpinning: false

                            color: {
                                if (MinerService.lastOutcome === "jackpot" && !MinerService.spinning) {
                                    return Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.24);
                                }
                                if (isMatched && MinerService.lastOutcome === "nearmiss") {
                                    return Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.22);
                                }
                                return Qt.rgba(1, 1, 1, 0.06);
                            }
                            border.color: {
                                if (MinerService.lastOutcome === "jackpot" && !MinerService.spinning) return Theme.green;
                                if (isMatched && MinerService.lastOutcome === "nearmiss") return Theme.yellow;
                                if (reelSpinning) return Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45);
                                return Theme.glassBorder;
                            }
                            border.width: isMatched ? 1.5 : 1
                            opacity: isNearMissUnmatched ? 0.42 : 1.0

                            Behavior on opacity {
                                NumberAnimation { duration: 200 }
                            }

                            function startReelSpin(targetSym) {
                                let n = MinerService.symbols.length;
                                let list = [];
                                // Start with current visible symbol at index 0
                                list.push(reelBox.currentStaticSymbol);
                                for (let k = 1; k < reelBox.targetStopIndex; k++) {
                                    list.push(Math.floor(Math.random() * n));
                                }
                                list.push(targetSym);
                                stripAnim.stop();
                                reelBox.stripSymbols = list;
                                reelBox.stripY = 0;
                                reelBox.reelSpinning = true;
                                stripAnim.to = -(reelBox.targetStopIndex * reelBox.cellHeight);
                                stripAnim.start();
                            }

                            Connections {
                                target: MinerService
                                function onSpinStarted(targetSlots, outcome) {
                                    let sym = targetSlots[reelBox.index] !== undefined ? targetSlots[reelBox.index] : 0;
                                    reelBox.startReelSpin(sym);
                                }
                            }

                            NumberAnimation {
                                id: stripAnim
                                target: reelBox
                                property: "stripY"
                                duration: 750 + reelBox.index * 240
                                easing.type: Easing.OutBack
                                easing.overshoot: 1.25
                                onFinished: {
                                    reelBox.reelSpinning = false;
                                    if (reelBox.index === 4 && MinerService.spinning) {
                                        MinerService.finishFancySpin();
                                    }
                                }
                            }

                            // Vertical scrolling symbol strip (active during spin)
                            Column {
                                visible: reelBox.reelSpinning
                                width: parent.width
                                y: reelBox.stripY

                                Repeater {
                                    model: reelBox.stripSymbols
                                    delegate: Item {
                                        required property int modelData
                                        width: reelBox.width
                                        height: reelBox.cellHeight

                                        Text {
                                            anchors.centerIn: parent
                                            text: MinerService.symbols[modelData] || "₿"
                                            font.pixelSize: 25
                                            color: modelData === 0 ? Theme.yellow : Theme.textPrimary
                                        }
                                    }
                                }
                            }

                            // Settled symbol display (active when idle / silent auto)
                            Item {
                                visible: !reelBox.reelSpinning
                                anchors.fill: parent

                                Text {
                                    anchors.centerIn: parent
                                    text: MinerService.symbols[reelBox.currentStaticSymbol] || "₿"
                                    font.pixelSize: 25
                                    color: reelBox.currentStaticSymbol === 0 ? Theme.yellow : Theme.textPrimary
                                }
                            }

                            // Subtle top & bottom reel cylinder shading
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 12
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.38) }
                                    GradientStop { position: 1.0; color: "transparent" }
                                }
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 12
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "transparent" }
                                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.38) }
                                }
                            }
                        }
                    }
                }
            }

            // Outcome / Status Banner
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 26
                radius: 8
                color: {
                    if (MinerService.lastOutcome === "jackpot") return Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.20);
                    if (MinerService.lastOutcome === "nearmiss") return Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.18);
                    return Qt.rgba(1, 1, 1, 0.04);
                }

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: MinerService.lastError ? MinerService.lastError : MinerService.statusBanner
                    color: {
                        if (MinerService.lastError) return Theme.red;
                        if (MinerService.lastOutcome === "jackpot") return Theme.green;
                        if (MinerService.lastOutcome === "nearmiss") return Theme.yellow;
                        return Theme.textSecondary;
                    }
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: (MinerService.lastOutcome === "jackpot" || MinerService.lastOutcome === "nearmiss")
                        ? Font.Bold : Font.Medium
                }
            }

            // Test Mode Outcome Selector (visible only in Test Mode)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: MinerService.testMode

                Text {
                    text: "TEST OUTCOME"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Repeater {
                        model: [
                            { key: "normal", label: "Normal" },
                            { key: "nearmiss", label: "4/5 Miss" },
                            { key: "jackpot", label: "5/5 Jackpot" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool selected: MinerService.testOutcome === modelData.key
                            Layout.fillWidth: true
                            implicitHeight: 26
                            radius: 8
                            color: selected
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                : Qt.rgba(1, 1, 1, 0.05)
                            border.color: selected ? Theme.accent : Theme.glassBorder
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: selected ? Theme.accent : Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: selected ? Font.Bold : Font.Normal
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MinerService.testOutcome = modelData.key
                            }
                        }
                    }
                }
            }

            // Action Buttons: SPIN (disabled in Auto mode) + AUTO
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Rectangle {
                    id: spinBtn
                    readonly property bool canSpin: !MinerService.spinning && !MinerService.autoEnabled
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 10
                    opacity: canSpin ? 1.0 : 0.42
                    color: canSpin
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30)
                        : Qt.rgba(1, 1, 1, 0.06)
                    border.color: canSpin ? Theme.accent : Theme.glassBorder
                    border.width: 1

                    Behavior on opacity {
                        NumberAnimation { duration: 150 }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: MinerService.autoEnabled
                            ? "SPIN DISABLED"
                            : (MinerService.spinning ? "SPINNING..." : "SPIN")
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: spinBtn.canSpin ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                        enabled: spinBtn.canSpin
                        onClicked: MinerService.roll()
                    }
                }

                Rectangle {
                    id: autoBtn
                    implicitWidth: 104
                    implicitHeight: 34
                    radius: 10
                    color: MinerService.autoEnabled
                        ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.25)
                        : Qt.rgba(1, 1, 1, 0.06)
                    border.color: MinerService.autoEnabled ? Theme.green : Theme.glassBorder
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: MinerService.autoEnabled ? "AUTO: ON" : "AUTO: OFF"
                        color: MinerService.autoEnabled ? Theme.green : Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: MinerService.autoEnabled ? Font.Bold : Font.Medium
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !MinerService.spinning
                        onClicked: MinerService.toggleAuto()
                    }
                }
            }

            // Collapsible Pool & BTC Address Settings
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: root.settingsOpen

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.glassBorder
                }

                Text {
                    text: "LOTTERY POOL SETTINGS"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 9
                    font.weight: Font.Bold
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    TextField {
                        id: hostInput
                        Layout.fillWidth: true
                        text: MinerService.poolHost
                        placeholderText: "public-pool.io"
                        color: Theme.textPrimary
                        placeholderTextColor: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        background: Rectangle {
                            radius: 7
                            color: Qt.rgba(0, 0, 0, 0.25)
                            border.color: Theme.glassBorder
                        }
                    }

                    TextField {
                        id: portInput
                        implicitWidth: 56
                        text: String(MinerService.poolPort)
                        placeholderText: "3333"
                        color: Theme.textPrimary
                        placeholderTextColor: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        background: Rectangle {
                            radius: 7
                            color: Qt.rgba(0, 0, 0, 0.25)
                            border.color: Theme.glassBorder
                        }
                    }
                }

                TextField {
                    id: addrInput
                    Layout.fillWidth: true
                    text: MinerService.btcAddress
                    placeholderText: "BTC Payout Address (bc1q...)"
                    color: Theme.textPrimary
                    placeholderTextColor: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    background: Rectangle {
                        radius: 7
                        color: Qt.rgba(0, 0, 0, 0.25)
                        border.color: Theme.glassBorder
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: 8
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                    border.color: Theme.accent
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Save & Go Live"
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            MinerService.applyConfig(
                                hostInput.text,
                                portInput.text,
                                addrInput.text,
                                MinerService.worker,
                                false
                            );
                            MinerService.connectPool();
                            root.settingsOpen = false;
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.glassBorder
                }

                // Auto Hash Rate Slider (1 - 1000 H/s)
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Auto Hash Rate"
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        Layout.fillWidth: true
                    }
                    Text {
                        text: MinerService.autoHashRate + " H/s"
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }

                Item {
                    id: autoRateSlider
                    Layout.fillWidth: true
                    implicitHeight: 22

                    readonly property real ratio: Math.max(0, Math.min(1, (MinerService.autoHashRate - 1) / 999.0))

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Qt.rgba(1, 1, 1, 0.12)

                        Rectangle {
                            width: Math.max(6, parent.width * autoRateSlider.ratio)
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, autoRateSlider.ratio * (parent.width - width)))
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.textPrimary
                        border.color: Theme.accent
                        border.width: 2
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyX(mx) {
                            let r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            let v = Math.round(1 + r * 999);
                            MinerService.setRates(v, MinerService.manualHashes);
                        }
                        onPressed: (mouse) => applyX(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) applyX(mouse.x); }
                    }
                }

                // Hashes per Manual Spin Slider (1 - 30)
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Hashes / Manual Spin"
                        color: Theme.textSecondary
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        Layout.fillWidth: true
                    }
                    Text {
                        text: String(MinerService.manualHashes)
                        color: Theme.accent
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.weight: Font.Bold
                    }
                }

                Item {
                    id: manualHashesSlider
                    Layout.fillWidth: true
                    implicitHeight: 22

                    readonly property real ratio: Math.max(0, Math.min(1, (MinerService.manualHashes - 1) / 29.0))

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Qt.rgba(1, 1, 1, 0.12)

                        Rectangle {
                            width: Math.max(6, parent.width * manualHashesSlider.ratio)
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, manualHashesSlider.ratio * (parent.width - width)))
                        width: 14
                        height: 14
                        radius: 7
                        color: Theme.textPrimary
                        border.color: Theme.accent
                        border.width: 2
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        function applyX(mx) {
                            let r = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            let v = Math.round(1 + r * 29);
                            MinerService.setRates(MinerService.autoHashRate, v);
                        }
                        onPressed: (mouse) => applyX(mouse.x)
                        onPositionChanged: (mouse) => { if (pressed) applyX(mouse.x); }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.glassBorder
                }

                // Analytics (visible only in settings)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Spins: " + MinerService.totalSpins
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                    Text {
                        text: "•"
                        color: Theme.textMuted
                        font.pixelSize: 10
                    }
                    Text {
                        text: "Near Misses: " + MinerService.nearMisses
                        color: MinerService.nearMisses > 0 ? Theme.yellow : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                    Text {
                        text: "•"
                        color: Theme.textMuted
                        font.pixelSize: 10
                    }
                    Text {
                        text: "Jackpots: " + MinerService.jackpots
                        color: MinerService.jackpots > 0 ? Theme.green : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
