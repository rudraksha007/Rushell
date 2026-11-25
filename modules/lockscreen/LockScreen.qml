pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../shell"

// Wayland session lock screen with Clock, PAM password login, and Media Controls + Seek
Item {
    id: root

    property bool locked: false
    property bool contentVisible: false
    property string avatarUrl: ""
    readonly property string currentUser: Quickshell.env("USER") || "user"

    Process {
        id: avatarLookupProc
        running: true
        command: [
            "sh", "-c",
            "for f in \"$1\"/user.*; do [ -f \"$f\" ] && printf 'file://%s' \"$f\" && break; done",
            "sh", (Quickshell.env("HOME") || "") + "/Pictures"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                let url = (text || "").trim();
                if (url.length > 0) {
                    root.avatarUrl = url;
                }
            }
        }
    }

    function lock(): void {
        unlockTimer.stop();
        if (!avatarLookupProc.running) avatarLookupProc.running = true;
        locked = true;
        contentVisible = true;
    }

    function unlock(): void {
        if (!locked) return;
        contentVisible = false;
        unlockTimer.restart();
    }

    function toggle(): void {
        if (locked) {
            unlock();
        } else {
            lock();
        }
    }

    Timer {
        id: unlockTimer
        interval: 260
        repeat: false
        onTriggered: root.locked = false
    }

    // Auto-lock on systemd-logind PrepareForSleep(true) before suspend / hibernation
    Process {
        id: sleepMonitorProc
        running: true
        command: [
            "gdbus", "monitor", "--system",
            "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1"
        ]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("PrepareForSleep (true,)") !== -1) {
                    root.lock();
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            sleepRestartTimer.restart();
        }
    }

    Timer {
        id: sleepRestartTimer
        interval: 3000
        repeat: false
        onTriggered: sleepMonitorProc.running = true
    }

    function formatTime(secs) {
        let s = Math.max(0, Math.floor(secs || 0));
        let m = Math.floor(s / 60);
        let rem = s % 60;
        return m + ":" + (rem < 10 ? "0" + rem : rem);
    }

    // Active MPRIS player lookup
    property var activePlayer: null
    property real trackPosition: 0

    function pickActivePlayer() {
        if (!Mpris.players || !Mpris.players.values) {
            activePlayer = null;
            return;
        }
        let list = Mpris.players.values;
        let playing = null;
        let fallback = null;
        for (let i = 0; i < list.length; i++) {
            let p = list[i];
            if (!p) continue;
            if (!fallback) fallback = p;
            if (p.playbackState === MprisPlaybackState.Playing) {
                playing = p;
                break;
            }
        }
        activePlayer = playing || fallback;
        trackPosition = activePlayer ? (activePlayer.position || 0) : 0;
    }

    Timer {
        interval: 500
        running: root.locked
        repeat: true
        triggeredOnStart: true
        onTriggered: root.pickActivePlayer()
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    MediaMonitor {
        id: lockMediaMonitor
        focusMode: !root.locked
    }

    // Blurred translucent backdrop layer matched by Hyprland `.*rushell-backdrop.*` layer rule
    WlrLayershell {
        id: blurBackdrop
        visible: root.locked
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        layer: WlrLayer.Overlay
        exclusiveZone: -1
        keyboardFocus: WlrKeyboardFocus.None
        namespace: "rushell-backdrop-lockscreen"
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.55)
            opacity: root.contentVisible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: root.locked

        WlSessionLockSurface {
            id: lockSurface
            color: "transparent"

            property string pendingPassword: ""
            property string errorMessage: ""
            property bool authenticating: false
            property bool showPassword: false

            function submitPassword() {
                if (authenticating || passwordInput.text.length === 0) return;
                errorMessage = "";
                pendingPassword = passwordInput.text;
                authenticating = true;
                if (!pam.start()) {
                    authenticating = false;
                    pendingPassword = "";
                    errorMessage = "Authentication unavailable";
                }
            }

            PamContext {
                id: pam
                config: "system-auth"
                user: root.currentUser

                onPamMessage: {
                    if (pam.responseRequired) {
                        pam.respond(lockSurface.pendingPassword);
                    }
                }

                onCompleted: result => {
                    lockSurface.authenticating = false;
                    lockSurface.pendingPassword = "";
                    if (result === PamResult.Success) {
                        passwordInput.text = "";
                        lockSurface.errorMessage = "";
                        root.unlock();
                    } else {
                        passwordInput.text = "";
                        lockSurface.errorMessage = pam.message && pam.message.length > 0
                            ? pam.message
                            : "Incorrect password";
                        shakeAnim.restart();
                        passwordInput.forceActiveFocus();
                    }
                }

                onError: error => {
                    lockSurface.authenticating = false;
                    lockSurface.pendingPassword = "";
                    lockSurface.errorMessage = "Authentication error";
                    shakeAnim.restart();
                }
            }

            Component.onCompleted: passwordInput.forceActiveFocus()

            // Fullscreen translucent overlay + fade-in/out container
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(Theme.bgBase.r, Theme.bgBase.g, Theme.bgBase.b, 0.35)
                opacity: root.contentVisible ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }

                // Absorb all pointer events on the lock background and keep focus on password input
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onPressed: passwordInput.forceActiveFocus()
                }

                // Subtle ambient gradient
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) }
                        GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.0) }
                        GradientStop { position: 1.0; color: Qt.rgba(Theme.secondary.r, Theme.secondary.g, Theme.secondary.b, 0.10) }
                    }
                }

                // 1. Top-Center Clock Widget
                ColumnLayout {
                    anchors {
                        top: parent.top
                        topMargin: 72
                        horizontalCenter: parent.horizontalCenter
                    }
                    spacing: 10

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 10

                        Text {
                            text: Qt.formatDate(clock.date, "dddd").toUpperCase()
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            font.letterSpacing: 2.6
                        }

                        Rectangle {
                            implicitWidth: datePillText.implicitWidth + 16
                            implicitHeight: datePillText.implicitHeight + 8
                            radius: 10
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.30)
                            border.width: 1

                            Text {
                                id: datePillText
                                anchors.centerIn: parent
                                text: Qt.formatDate(clock.date, "MMM dd")
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 4

                        Text {
                            text: Qt.formatTime(clock.date, "hh")
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 84
                            font.weight: Font.Bold
                            font.letterSpacing: -2
                            font.features: { "tnum": 1 }
                        }

                        Text {
                            text: ":"
                            color: Theme.accent
                            font.family: Theme.fontFamily
                            font.pixelSize: 76
                            font.weight: Font.Light
                            opacity: (clock.date.getSeconds() % 2 === 0) ? 0.95 : 0.35
                            Layout.bottomMargin: 8
                            Behavior on opacity { NumberAnimation { duration: 250 } }
                        }

                        Text {
                            text: Qt.formatTime(clock.date, "mm")
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: 84
                            font.weight: Font.Light
                            font.letterSpacing: -2
                            font.features: { "tnum": 1 }
                        }

                        Text {
                            Layout.leftMargin: 6
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 16
                            text: Qt.formatTime(clock.date, "AP")
                            color: Theme.textSecondary
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            font.letterSpacing: 1.2
                        }
                    }

                    // Weather Pill below Lock Screen Clock
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        implicitWidth: lockWeatherRow.implicitWidth + 24
                        implicitHeight: lockWeatherRow.implicitHeight + 12
                        radius: 14
                        color: Theme.glassSurface
                        border.color: Theme.glassBorder
                        border.width: 1

                        RowLayout {
                            id: lockWeatherRow
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: Weather.icon
                                color: Theme.accent
                                font.family: Theme.fontFamily
                                font.pixelSize: 17
                            }

                            Text {
                                text: Weather.loaded ? (Weather.tempC + "°C") : "--°C"
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }

                            Text {
                                text: Weather.loaded
                                    ? (Weather.location.length > 0 ? (Weather.condition + " · " + Weather.location) : Weather.condition)
                                    : Weather.condition
                                color: Theme.textSecondary
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                            }
                        }
                    }
                }

                // 2. Center User + Password Login Card
                Rectangle {
                    id: loginCard
                    anchors.centerIn: parent
                    width: 340
                    implicitHeight: loginCol.implicitHeight + 44
                    radius: 24
                    color: Theme.glassSurface
                    border.color: lockSurface.errorMessage.length > 0 ? Theme.red : Theme.glassBorder
                    border.width: 1

                    property real shakeOffset: 0
                    transform: Translate { x: loginCard.shakeOffset }

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: loginCard; property: "shakeOffset"; to: -10; duration: 50 }
                        NumberAnimation { target: loginCard; property: "shakeOffset"; to: 10; duration: 50 }
                        NumberAnimation { target: loginCard; property: "shakeOffset"; to: -8; duration: 50 }
                        NumberAnimation { target: loginCard; property: "shakeOffset"; to: 8; duration: 50 }
                        NumberAnimation { target: loginCard; property: "shakeOffset"; to: 0; duration: 50 }
                    }

                    ColumnLayout {
                        id: loginCol
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: 22
                        }
                        spacing: 14

                        // User avatar + name
                        ClippingRectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 154
                            Layout.preferredHeight: 154
                            radius: 77
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.18)
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰀄"
                                font.family: Theme.fontFamily
                                font.pixelSize: 44
                                color: Theme.accent
                                visible: avatarImg.status !== Image.Ready
                            }

                            Image {
                                id: avatarImg
                                anchors.fill: parent
                                source: root.avatarUrl
                                fillMode: Image.PreserveAspectCrop
                                visible: status === Image.Ready
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.currentUser
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: Theme.textPrimary
                        }

                        // Password input pill
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            radius: 14
                            color: Theme.bgElevated
                            border.color: passwordInput.activeFocus ? Theme.accent : Theme.outlineVariant
                            border.width: 1

                            RowLayout {
                                anchors {
                                    fill: parent
                                    leftMargin: 14
                                    rightMargin: 8
                                }
                                spacing: 8

                                TextInput {
                                    id: passwordInput
                                    Layout.fillWidth: true
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: Theme.textPrimary
                                    echoMode: lockSurface.showPassword ? TextInput.Normal : TextInput.Password
                                    passwordCharacter: "•"
                                    clip: true
                                    enabled: !lockSurface.authenticating
                                    Keys.onReturnPressed: lockSurface.submitPassword()
                                    Keys.onEnterPressed: lockSurface.submitPassword()

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: lockSurface.authenticating ? "Unlocking..." : "Enter password"
                                        font: passwordInput.font
                                        color: Theme.textMuted
                                        visible: passwordInput.text.length === 0
                                    }
                                }

                                // Toggle password visibility
                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    radius: 14
                                    color: eyeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: lockSurface.showPassword ? "󰈉" : "󰈈"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 15
                                        color: Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: eyeMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: lockSurface.showPassword = !lockSurface.showPassword
                                    }
                                }

                                // Submit button
                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    radius: 15
                                    color: submitMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰁔"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 16
                                        color: Theme.bgBase
                                    }

                                    MouseArea {
                                        id: submitMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: lockSurface.submitPassword()
                                    }
                                }
                            }
                        }

                        // Error message
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: lockSurface.errorMessage
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.red
                            visible: text.length > 0
                        }
                    }
                }

                // 3. Bottom-Center Media Controls + Seek Bar Widget + Background Visualizer
                Rectangle {
                    id: mediaCard
                    visible: root.activePlayer !== null
                    anchors {
                        bottom: parent.bottom
                        bottomMargin: 48
                        horizontalCenter: parent.horizontalCenter
                    }
                    width: 440
                    implicitHeight: mediaCol.implicitHeight + 28
                    radius: 20
                    color: Theme.glassSurface
                    border.color: Theme.glassBorder
                    border.width: 1
                    clip: true

                    // Background 16-band music visualizer (matching MediaPanel)
                    Row {
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 12
                            topMargin: 14
                            bottomMargin: 0
                        }
                        spacing: 5
                        z: 0

                        Repeater {
                            model: 16
                            delegate: Item {
                                id: lockVisSlot
                                required property int index
                                width: (parent.width - 15 * 5) / 16
                                height: parent.height

                                readonly property real bandVal: (lockMediaMonitor.bands && index < lockMediaMonitor.bands.length)
                                    ? lockMediaMonitor.bands[index]
                                    : 0.0

                                Rectangle {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        bottom: parent.bottom
                                    }
                                    height: Math.max(4, parent.height * (0.08 + 0.92 * lockVisSlot.bandVal))
                                    topLeftRadius: 4
                                    topRightRadius: 4
                                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)

                                    Behavior on height {
                                        NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
                                    }
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        id: mediaCol
                        z: 1
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: 14
                        }
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            // Album art
                            Rectangle {
                                Layout.preferredWidth: 48
                                Layout.preferredHeight: 48
                                radius: 12
                                color: Theme.bgElevated
                                border.color: Theme.outlineVariant
                                border.width: 1
                                clip: true

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰎈"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 22
                                    color: Theme.accent
                                    visible: lockArt.status !== Image.Ready
                                }

                                Image {
                                    id: lockArt
                                    anchors.fill: parent
                                    source: root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    visible: status === Image.Ready
                                }
                            }

                            // Track info
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    Layout.fillWidth: true
                                    text: root.activePlayer ? (root.activePlayer.trackTitle || "Unknown Track") : ""
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeTitle
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.activePlayer ? (root.activePlayer.trackArtist || root.activePlayer.identity || "") : ""
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.textSecondary
                                }
                            }

                            // Prev / Play-Pause / Next
                            RowLayout {
                                spacing: 6

                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    radius: 15
                                    color: lockPrevMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒮"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 18
                                        color: (root.activePlayer && root.activePlayer.canGoPrevious) ? Theme.textPrimary : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: lockPrevMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer && root.activePlayer.canGoPrevious) root.activePlayer.previous()
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: 18
                                    color: lockPlayMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: (root.activePlayer && root.activePlayer.playbackState === MprisPlaybackState.Playing) ? "󰏤" : "󰐊"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 20
                                        color: Theme.bgBase
                                    }

                                    MouseArea {
                                        id: lockPlayMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer && root.activePlayer.canTogglePlaying) root.activePlayer.togglePlaying()
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    radius: 15
                                    color: lockNextMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒭"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 18
                                        color: (root.activePlayer && root.activePlayer.canGoNext) ? Theme.textPrimary : Theme.textMuted
                                    }

                                    MouseArea {
                                        id: lockNextMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: if (root.activePlayer && root.activePlayer.canGoNext) root.activePlayer.next()
                                    }
                                }
                            }
                        }

                        // Seek Bar Row
                        RowLayout {
                            id: seekRow
                            Layout.fillWidth: true
                            spacing: 10
                            visible: root.activePlayer && (root.activePlayer.length || 0) > 0

                            readonly property real trackLen: root.activePlayer ? (root.activePlayer.length || 0) : 0
                            readonly property real ratio: trackLen > 0 ? Math.max(0, Math.min(1, root.trackPosition / trackLen)) : 0

                            Text {
                                text: root.formatTime(root.trackPosition)
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textSecondary
                                font.features: { "tnum": 1 }
                            }

                            Item {
                                id: seekContainer
                                Layout.fillWidth: true
                                Layout.preferredHeight: 16

                                Rectangle {
                                    id: seekTrack
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    height: seekMouse.containsMouse ? 6 : 4
                                    radius: height / 2
                                    color: Qt.rgba(1, 1, 1, 0.14)

                                    Behavior on height { NumberAnimation { duration: 100 } }

                                    Rectangle {
                                        width: parent.width * seekRow.ratio
                                        height: parent.height
                                        radius: parent.radius
                                        color: Theme.accent
                                    }
                                }

                                Rectangle {
                                    width: 12
                                    height: 12
                                    radius: 6
                                    anchors.verticalCenter: seekTrack.verticalCenter
                                    x: Math.max(0, Math.min(seekTrack.width - width, seekTrack.width * seekRow.ratio - width / 2))
                                    color: Theme.textPrimary
                                    visible: seekMouse.containsMouse || seekMouse.pressed
                                }

                                MouseArea {
                                    id: seekMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: (root.activePlayer && root.activePlayer.canSeek) ? Qt.PointingHandCursor : Qt.ArrowCursor

                                    function seekToX(mx) {
                                        if (!root.activePlayer || !root.activePlayer.canSeek) return;
                                        let len = root.activePlayer.length || 0;
                                        if (len <= 0) return;
                                        let frac = Math.max(0, Math.min(1, mx / seekContainer.width));
                                        let target = frac * len;
                                        root.activePlayer.seek(target - (root.activePlayer.position || 0));
                                        root.trackPosition = target;
                                    }

                                    onPressed: mouse => seekToX(mouse.x)
                                    onPositionChanged: mouse => {
                                        if (pressed) seekToX(mouse.x);
                                    }
                                }
                            }

                            Text {
                                text: root.formatTime(parent.trackLen)
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textSecondary
                                font.features: { "tnum": 1 }
                            }
                        }
                    }
                }
            }
        }
    }
}
