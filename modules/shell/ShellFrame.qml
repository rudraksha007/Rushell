pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Wayland
import Quickshell.Widgets
import ".."
import "../bar"
import "../notifications"
import "../screentime"
import "../tasks"

// Main screen-edge hollow frame with embedded top bar and expandable right edge
// qmllint disable uncreatable-type
PanelWindow {
    id: frameWindow

    property var notificationServer: null
    property bool dndEnabled: false
    property bool isRecording: false
    property bool keepAwake: false
    property bool manualKeepAwake: false
    property bool autoKeepAwake: false
    property bool oskOpen: false
    property bool actionCenterOpen: false
    readonly property int actionCenterWidth: 360
    property real rightEdgeWidth: actionCenterOpen ? (Theme.frameEdgeWidth + actionCenterWidth) : Theme.frameEdgeWidth

    // Expanding top-right slot: Wi-Fi / Bluetooth / Sysmon / Privacy / ScreenTime OR Stacked Notifications
    property string activeDropdown: ""
    property string lastDropdown: ""
    property var activeNotifications: []
    property int nextNotifUid: 1

    onActiveDropdownChanged: {
        if (activeDropdown !== "") {
            lastDropdown = activeDropdown;
        }
    }

    onTopRightHChanged: {
        if (topRightH <= 1 && activeDropdown === "") {
            lastDropdown = "";
        }
    }

    function dropdownWidthFor(name) {
        if (name === "sysmon") return 380;
        if (name === "privacy") return 300;
        if (name === "screentime") return 360;
        if (name !== "") return 340;
        return 360;
    }

    readonly property real notifStackH: activeNotifications.length > 0 ? (notifStackCol.implicitHeight + 16) : 0

    property real topRightW: activeDropdown !== ""
        ? dropdownWidthFor(activeDropdown)
        : (activeNotifications.length > 0
            ? 360
            : ((topRightH > 1 && lastDropdown !== "") ? dropdownWidthFor(lastDropdown) : 360))

    property real topRightH: activeDropdown === "sysmon"
        ? sysmonPanel.desiredHeight
        : (activeDropdown === "privacy"
            ? privacyPanel.desiredHeight
            : (activeDropdown === "screentime"
                ? screenTimePanel.desiredHeight
                : (activeDropdown !== ""
                    ? 360
                    : notifStackH)))

    function toggleDropdown(name) {
        if (activeDropdown === name) {
            activeDropdown = "";
        } else {
            activeDropdown = name;
        }
    }

    Behavior on topRightW {
        enabled: frameWindow.topRightH > 1 && (frameWindow.activeDropdown !== "" || frameWindow.activeNotifications.length > 0)
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    Behavior on topRightH {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    Timer {
        id: notifExpiryTimer
        interval: 250
        repeat: true
        running: frameWindow.activeNotifications.length > 0
        onTriggered: {
            let now = Date.now();
            let list = frameWindow.activeNotifications;
            let kept = [];
            let changed = false;
            for (let i = 0; i < list.length; i++) {
                if (list[i].expiresAt > now) {
                    kept.push(list[i]);
                } else {
                    changed = true;
                }
            }
            if (changed) {
                frameWindow.activeNotifications = kept;
            }
        }
    }

    function showNotification(notif) {
        if (!notif) return;
        if (activeDropdown === "") {
            lastDropdown = "";
        }
        let timeoutMs = (notif.expireTimeout > 0) ? notif.expireTimeout : 5000;
        let now = Date.now();
        let next = frameWindow.activeNotifications.filter(item => item.notif !== notif);
        next.push({
            uid: frameWindow.nextNotifUid++,
            notif: notif,
            expiresAt: now + timeoutMs
        });
        if (next.length > 5) {
            next = next.slice(next.length - 5);
        }
        frameWindow.activeNotifications = next;
    }

    function removeNotification(uid) {
        let next = frameWindow.activeNotifications.filter(item => item.uid !== uid);
        if (next.length !== frameWindow.activeNotifications.length) {
            frameWindow.activeNotifications = next;
        }
    }

    Connections {
        target: frameWindow.notificationServer
        function onNotification(notif) {
            notif.tracked = true;
            if (!frameWindow.dndEnabled) {
                frameWindow.showNotification(notif);
            }
        }
    }

    // Expanding bottom-right stacked system alerts (charging, on battery, wifi/bt, media device)
    property var activeAlerts: []
    property int nextAlertUid: 1
    readonly property int alertW: 340
    property real alertH: activeAlerts.length > 0 ? (alertStackCol.implicitHeight + 14) : 0

    Behavior on alertH {
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    Timer {
        id: alertExpiryTimer
        interval: 250
        repeat: true
        running: frameWindow.activeAlerts.length > 0
        onTriggered: {
            let now = Date.now();
            let list = frameWindow.activeAlerts;
            let kept = [];
            let changed = false;
            for (let i = 0; i < list.length; i++) {
                if (list[i].expiresAt > now) {
                    kept.push(list[i]);
                } else {
                    changed = true;
                }
            }
            if (changed) {
                frameWindow.activeAlerts = kept;
            }
        }
    }

    function showAlert(icon, title, detail, accent) {
        let now = Date.now();
        let next = frameWindow.activeAlerts.slice();
        let updatedExisting = false;
        for (let i = 0; i < next.length; i++) {
            if (next[i].title === title && next[i].detail === detail) {
                next[i] = {
                    uid: next[i].uid,
                    icon: icon,
                    title: title,
                    detail: detail,
                    accent: accent,
                    expiresAt: now + 3000
                };
                updatedExisting = true;
                break;
            }
        }
        if (!updatedExisting) {
            next.push({
                uid: frameWindow.nextAlertUid++,
                icon: icon,
                title: title,
                detail: detail,
                accent: accent,
                expiresAt: now + 3000
            });
        }
        if (next.length > 4) {
            next = next.slice(next.length - 4);
        }
        frameWindow.activeAlerts = next;
    }

    // Expanding bottom-middle OSD state (volume & brightness)
    property bool osdOpen: false
    readonly property int osdW: 240
    property real osdH: osdOpen ? 46 : 0
    property string osdIcon: ""
    property real osdValue: 0.0
    property string osdLabel: ""
    property color osdAccent: Theme.accent

    Behavior on osdH {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    // Bottom-middle Media Monitor (thin edge bar when player exists + hover-expanding OSD)
    property bool focusMode: false
    readonly property bool mediaActive: !osdOpen && shellMediaMonitor.hasPlayer
    readonly property bool mediaExpanded: mediaActive && (mediaBarHover.hovered || mediaPanelHover.hovered)
    readonly property int mediaW: 380
    property real mediaH: mediaExpanded ? 104 : 0

    Behavior on mediaH {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    readonly property int bottomCenterW: osdOpen ? osdW : mediaW
    readonly property real bottomCenterH: osdOpen ? osdH : mediaH

    Timer {
        id: osdHideTimer
        interval: 1800
        repeat: false
        onTriggered: frameWindow.osdOpen = false
    }

    function showOsd(icon, value, label, accent) {
        osdIcon = icon;
        osdValue = value;
        osdLabel = label;
        osdAccent = accent;
        osdOpen = true;
        osdHideTimer.restart();
    }

    // Expanding top-middle Notch state (Calendar popup OR Camera/Mic access alert)
    property bool calendarOpen: false
    property bool privacyNotchOpen: false
    property real privacyNotchW: calendarOpen ? calendarPanel.desiredWidth : 280
    property real privacyNotchH: calendarOpen ? calendarPanel.desiredHeight : (privacyNotchOpen ? 44 : 0)
    property string privacyNotchDevice: ""
    property string privacyNotchApp: ""

    Behavior on privacyNotchW {
        enabled: frameWindow.privacyNotchH > 1
        NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
    }

    Behavior on privacyNotchH {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    Timer {
        id: privacyNotchTimer
        interval: 3500
        repeat: false
        onTriggered: frameWindow.privacyNotchOpen = false
    }

    function showPrivacyNotch(deviceType, appName) {
        privacyNotchDevice = deviceType;
        privacyNotchApp = appName;
        privacyNotchOpen = true;
        privacyNotchTimer.restart();
    }

    // Ambient edge-light feedback along the outer edges of the main frame (smooth fade in/out)
    property real blinkIntensity: 0.0
    property bool isRedBlink: false
    readonly property bool isBlinking: blinkAnim.running
    property real steadyIntensity: (alertMonitor.isLowBattery || inSpecialWorkspace) ? 1.0 : 0.0
    Behavior on steadyIntensity {
        NumberAnimation { duration: 350; easing.type: Easing.InOutCubic }
    }
    property color feedbackColor: isBlinking
        ? (isRedBlink ? "#F87171" : "#4ADE80")
        : (alertMonitor.isLowBattery
           ? "#F87171"
           : (inSpecialWorkspace ? "#FBBF24" : "#00000000"))
    Behavior on feedbackColor {
        ColorAnimation { duration: 280 }
    }
    readonly property real feedbackIntensity: isBlinking ? blinkIntensity : steadyIntensity

    // Auto-close Wi-Fi, Bluetooth, System Monitor, Calendar, or Action Center when focus leaves
    HyprlandFocusGrab {
        active: frameWindow.activeDropdown !== "" || frameWindow.actionCenterOpen || frameWindow.calendarOpen
        windows: [ frameWindow ]
        onCleared: {
            frameWindow.activeDropdown = "";
            frameWindow.actionCenterOpen = false;
            frameWindow.calendarOpen = false;
        }
    }

    SequentialAnimation {
        id: blinkAnim
        NumberAnimation { target: frameWindow; property: "blinkIntensity"; from: 0.0; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
        NumberAnimation { target: frameWindow; property: "blinkIntensity"; to: 0.15; duration: 220; easing.type: Easing.InOutCubic }
        NumberAnimation { target: frameWindow; property: "blinkIntensity"; to: 1.0; duration: 220; easing.type: Easing.InOutCubic }
        NumberAnimation { target: frameWindow; property: "blinkIntensity"; to: 0.15; duration: 220; easing.type: Easing.InOutCubic }
        NumberAnimation { target: frameWindow; property: "blinkIntensity"; to: 1.0; duration: 220; easing.type: Easing.InOutCubic }
        NumberAnimation { target: frameWindow; property: "blinkIntensity"; to: 0.0; duration: 350; easing.type: Easing.OutCubic }
    }

    ShellAlertMonitor {
        id: alertMonitor
        onAlertTriggered: (icon, title, detail, accentColor) => frameWindow.showAlert(icon, title, detail, accentColor)
        onOsdTriggered: (icon, value, label, accentColor) => frameWindow.showOsd(icon, value, label, accentColor)
        onBatteryPluggedIn: {
            frameWindow.isRedBlink = false;
            blinkAnim.restart();
        }
        onMetricCritical: {
            frameWindow.isRedBlink = true;
            blinkAnim.restart();
        }
    }

    PrivacyMonitor {
        id: privacyMonitor
        onPrivacyAlertTriggered: (deviceType, appName) => frameWindow.showPrivacyNotch(deviceType, appName)
    }

    MediaMonitor {
        id: shellMediaMonitor
        focusMode: frameWindow.focusMode && !frameWindow.mediaExpanded
    }

    // Special workspace detection for subtle golden frame tint
    property bool specialWorkspaceActive: false
    readonly property bool inSpecialWorkspace: specialWorkspaceActive
        || (Hyprland.focusedWorkspace && (Hyprland.focusedWorkspace.id < 0 || (Hyprland.focusedWorkspace.name && Hyprland.focusedWorkspace.name.startsWith("special:"))))

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activespecial" || event.name === "activespecialv2") {
                let parts = event.data.split(",");
                frameWindow.specialWorkspaceActive = parts.length > 0 && parts[0].trim().length > 0;
            }
        }
    }

    signal toggleDnd()
    signal toggleRecording()
    signal syncRecording()
    signal togglePower()
    signal toggleKeepAwake()
    signal openScreenTimeDashboard()
    signal toggleOsk()
    signal openTasksApp()

    // Wayland idle inhibitor (idle-inhibit-unstable-v1) active during Keep Awake or video playback
    IdleInhibitor {
        window: frameWindow
        enabled: frameWindow.keepAwake
    }

    Behavior on rightEdgeWidth {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    // Only capture pointer input on the frame edges, top bar, and open notification area;
    // the hollow center passes all clicks through to windows and wallpaper.
    mask: Region {
        regions: [
            Region {
                x: 0
                y: 0
                width: frameWindow.width
                height: Theme.barHeight
            },
            Region {
                x: 0
                y: 0
                width: Theme.frameEdgeWidth
                height: frameWindow.height
            },
            Region {
                x: 0
                y: frameWindow.height - Theme.frameEdgeWidth
                width: frameWindow.width
                height: Theme.frameEdgeWidth
            },
            Region {
                x: frameWindow.width - Math.ceil(frameWindow.rightEdgeWidth)
                y: 0
                width: Math.ceil(frameWindow.rightEdgeWidth)
                height: frameWindow.height
            },
            Region {
                x: frameWindow.width - Math.ceil(frameWindow.rightEdgeWidth) - frameWindow.topRightW
                y: Theme.barHeight
                width: frameWindow.topRightH > 1 ? frameWindow.topRightW : 0
                height: Math.ceil(frameWindow.topRightH)
            },
            Region {
                x: (frameWindow.width - frameWindow.privacyNotchW) / 2
                y: Theme.barHeight
                width: frameWindow.privacyNotchH > 1 ? frameWindow.privacyNotchW : 0
                height: Math.ceil(frameWindow.privacyNotchH)
            },
            Region {
                x: (frameWindow.width - frameWindow.bottomCenterW) / 2
                y: frameWindow.height - Theme.frameEdgeWidth - Math.ceil(frameWindow.bottomCenterH)
                width: frameWindow.bottomCenterH > 1 ? frameWindow.bottomCenterW : 0
                height: Math.ceil(frameWindow.bottomCenterH)
            }
        ]
    }

    // Reserve top bar exclusive zone for Hyprland tiled windows without blocking input
    PanelWindow {
        screen: frameWindow.screen
        anchors {
            top: true
            left: true
            right: true
        }
        implicitHeight: Theme.barHeight - 6
        color: "transparent"
        mask: Region {}
    }

    // Thin ambient glow along the OUTSIDE edges of the main frame
    Shape {
        id: outerEdgeGlow
        anchors.fill: parent
        z: 1
        visible: frameWindow.feedbackIntensity > 0.01
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(frameWindow.feedbackColor.r, frameWindow.feedbackColor.g, frameWindow.feedbackColor.b, 0.22 * frameWindow.feedbackIntensity)
            strokeWidth: 10
            startX: 0; startY: 0
            PathLine { x: outerEdgeGlow.width; y: 0 }
            PathLine { x: outerEdgeGlow.width; y: outerEdgeGlow.height }
            PathLine { x: 0; y: outerEdgeGlow.height }
            PathLine { x: 0; y: 0 }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(frameWindow.feedbackColor.r, frameWindow.feedbackColor.g, frameWindow.feedbackColor.b, 0.48 * frameWindow.feedbackIntensity)
            strokeWidth: 4
            startX: 0; startY: 0
            PathLine { x: outerEdgeGlow.width; y: 0 }
            PathLine { x: outerEdgeGlow.width; y: outerEdgeGlow.height }
            PathLine { x: 0; y: outerEdgeGlow.height }
            PathLine { x: 0; y: 0 }
        }

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(frameWindow.feedbackColor.r, frameWindow.feedbackColor.g, frameWindow.feedbackColor.b, 0.85 * frameWindow.feedbackIntensity)
            strokeWidth: 2
            startX: 0; startY: 0
            PathLine { x: outerEdgeGlow.width; y: 0 }
            PathLine { x: outerEdgeGlow.width; y: outerEdgeGlow.height }
            PathLine { x: 0; y: outerEdgeGlow.height }
            PathLine { x: 0; y: 0 }
        }
    }

    // Hollow outer-square, inner-rounded rectangle filled with Theme.surface
    Shape {
        id: hollowFrame
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property real l: Theme.frameEdgeWidth
        readonly property real t: Theme.barHeight
        readonly property real r: frameWindow.rightEdgeWidth
        readonly property real b: Theme.frameEdgeWidth
        readonly property real rad: Theme.frameRadius
        readonly property real w: width
        readonly property real h: height
        readonly property real dH: frameWindow.topRightH
        readonly property real dLeft: w - r - frameWindow.topRightW
        readonly property real dRad: Math.min(rad, Math.max(0, dH / 2))
        readonly property real aH: frameWindow.alertH
        readonly property real aLeft: w - r - frameWindow.alertW
        readonly property real aRad: Math.min(rad, Math.max(0, aH / 2))
        readonly property real oH: frameWindow.bottomCenterH
        readonly property real oLeft: (w - frameWindow.bottomCenterW) / 2
        readonly property real oRight: (w + frameWindow.bottomCenterW) / 2
        readonly property real oRad: Math.min(14, Math.max(0, oH / 2))
        readonly property real nH: frameWindow.privacyNotchH
        readonly property real nLeft: (w - frameWindow.privacyNotchW) / 2
        readonly property real nRight: (w + frameWindow.privacyNotchW) / 2
        readonly property real nRad: Math.min(14, Math.max(0, nH / 2))

        ShapePath {
            fillColor: frameWindow.feedbackIntensity > 0.01
                ? Qt.tint(Theme.surface, Qt.rgba(frameWindow.feedbackColor.r, frameWindow.feedbackColor.g, frameWindow.feedbackColor.b, 0.09 * frameWindow.feedbackIntensity))
                : Theme.surface
            strokeColor: "transparent"
            strokeWidth: 0
            fillRule: ShapePath.OddEvenFill

            // Outer rectangle (screen edges)
            startX: 0
            startY: 0
            PathLine { x: hollowFrame.w; y: 0 }
            PathLine { x: hollowFrame.w; y: hollowFrame.h }
            PathLine { x: 0; y: hollowFrame.h }
            PathLine { x: 0; y: 0 }

            // Inner rounded cutout (top-middle privacy notch + top-right dropdown + bottom-right toast)
            PathMove { x: hollowFrame.l + hollowFrame.rad; y: hollowFrame.t }
            // Top-middle Privacy Notch protrusion
            PathLine { x: hollowFrame.nH > 1 ? (hollowFrame.nLeft - hollowFrame.nRad) : hollowFrame.nLeft; y: hollowFrame.t }
            PathArc {
                x: hollowFrame.nLeft; y: hollowFrame.t + (hollowFrame.nH > 1 ? hollowFrame.nRad : 0)
                radiusX: hollowFrame.nH > 1 ? hollowFrame.nRad : 0; radiusY: hollowFrame.nH > 1 ? hollowFrame.nRad : 0
            }
            PathLine { x: hollowFrame.nLeft; y: hollowFrame.t + (hollowFrame.nH > 1 ? (hollowFrame.nH - hollowFrame.nRad) : 0) }
            PathArc {
                x: hollowFrame.nLeft + (hollowFrame.nH > 1 ? hollowFrame.nRad : 0); y: hollowFrame.t + hollowFrame.nH
                radiusX: hollowFrame.nH > 1 ? hollowFrame.nRad : 0; radiusY: hollowFrame.nH > 1 ? hollowFrame.nRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: hollowFrame.nRight - (hollowFrame.nH > 1 ? hollowFrame.nRad : 0); y: hollowFrame.t + hollowFrame.nH }
            PathArc {
                x: hollowFrame.nRight; y: hollowFrame.t + (hollowFrame.nH > 1 ? (hollowFrame.nH - hollowFrame.nRad) : 0)
                radiusX: hollowFrame.nH > 1 ? hollowFrame.nRad : 0; radiusY: hollowFrame.nH > 1 ? hollowFrame.nRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: hollowFrame.nRight; y: hollowFrame.t + (hollowFrame.nH > 1 ? hollowFrame.nRad : 0) }
            PathArc {
                x: hollowFrame.nRight + (hollowFrame.nH > 1 ? hollowFrame.nRad : 0); y: hollowFrame.t
                radiusX: hollowFrame.nH > 1 ? hollowFrame.nRad : 0; radiusY: hollowFrame.nH > 1 ? hollowFrame.nRad : 0
            }
            PathLine {
                x: hollowFrame.dH > 1
                   ? (hollowFrame.dLeft - hollowFrame.dRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.t
            }
            PathArc {
                x: hollowFrame.dH > 1
                   ? hollowFrame.dLeft
                   : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.t + (hollowFrame.dH > 1 ? hollowFrame.dRad : hollowFrame.rad)
                radiusX: hollowFrame.dH > 1 ? hollowFrame.dRad : hollowFrame.rad
                radiusY: hollowFrame.dH > 1 ? hollowFrame.dRad : hollowFrame.rad
            }
            PathLine {
                x: hollowFrame.dH > 1 ? hollowFrame.dLeft : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.dH > 1
                   ? (hollowFrame.t + hollowFrame.dH - hollowFrame.dRad)
                   : (hollowFrame.t + hollowFrame.rad)
            }
            PathArc {
                x: hollowFrame.dH > 1 ? (hollowFrame.dLeft + hollowFrame.dRad) : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.dH > 1 ? (hollowFrame.t + hollowFrame.dH) : (hollowFrame.t + hollowFrame.rad)
                radiusX: hollowFrame.dH > 1 ? hollowFrame.dRad : 0
                radiusY: hollowFrame.dH > 1 ? hollowFrame.dRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: hollowFrame.dH > 1
                   ? (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                   : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.dH > 1
                   ? (hollowFrame.t + hollowFrame.dH)
                   : (hollowFrame.t + hollowFrame.rad)
            }
            PathArc {
                x: hollowFrame.w - hollowFrame.r
                y: hollowFrame.t + hollowFrame.dH + hollowFrame.rad
                radiusX: hollowFrame.dH > 1 ? hollowFrame.rad : 0
                radiusY: hollowFrame.dH > 1 ? hollowFrame.rad : 0
            }
            PathLine {
                x: hollowFrame.w - hollowFrame.r
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH - hollowFrame.aRad)
                   : (hollowFrame.h - hollowFrame.b - hollowFrame.rad)
            }
            PathArc {
                x: hollowFrame.aH > 1
                   ? (hollowFrame.w - hollowFrame.r - hollowFrame.aRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH)
                   : (hollowFrame.h - hollowFrame.b)
                radiusX: hollowFrame.aH > 1 ? hollowFrame.aRad : hollowFrame.rad
                radiusY: hollowFrame.aH > 1 ? hollowFrame.aRad : hollowFrame.rad
            }
            PathLine {
                x: hollowFrame.aH > 1
                   ? (hollowFrame.aLeft + hollowFrame.aRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH)
                   : (hollowFrame.h - hollowFrame.b)
            }
            PathArc {
                x: hollowFrame.aH > 1
                   ? hollowFrame.aLeft
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH + hollowFrame.aRad)
                   : (hollowFrame.h - hollowFrame.b)
                radiusX: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
                radiusY: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: hollowFrame.aH > 1 ? hollowFrame.aLeft : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aRad)
                   : (hollowFrame.h - hollowFrame.b)
            }
            PathArc {
                x: hollowFrame.aH > 1
                   ? (hollowFrame.aLeft - hollowFrame.aRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.h - hollowFrame.b
                radiusX: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
                radiusY: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
            }
            // Bottom-middle OSD protrusion
            PathLine { x: hollowFrame.oH > 1 ? (hollowFrame.oRight + hollowFrame.oRad) : hollowFrame.oRight; y: hollowFrame.h - hollowFrame.b }
            PathArc {
                x: hollowFrame.oRight; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0)
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
            }
            PathLine { x: hollowFrame.oRight; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? (hollowFrame.oH - hollowFrame.oRad) : 0) }
            PathArc {
                x: hollowFrame.oRight - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0); y: hollowFrame.h - hollowFrame.b - hollowFrame.oH
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: hollowFrame.oLeft + (hollowFrame.oH > 1 ? hollowFrame.oRad : 0); y: hollowFrame.h - hollowFrame.b - hollowFrame.oH }
            PathArc {
                x: hollowFrame.oLeft; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? (hollowFrame.oH - hollowFrame.oRad) : 0)
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: hollowFrame.oLeft; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0) }
            PathArc {
                x: hollowFrame.oLeft - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0); y: hollowFrame.h - hollowFrame.b
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
            }
            PathLine { x: hollowFrame.l + hollowFrame.rad; y: hollowFrame.h - hollowFrame.b }
            PathArc {
                x: hollowFrame.l
                y: hollowFrame.h - hollowFrame.b - hollowFrame.rad
                radiusX: hollowFrame.rad
                radiusY: hollowFrame.rad
            }
            PathLine { x: hollowFrame.l; y: hollowFrame.t + hollowFrame.rad }
            PathArc {
                x: hollowFrame.l + hollowFrame.rad
                y: hollowFrame.t
                radiusX: hollowFrame.rad
                radiusY: hollowFrame.rad
            }
        }

        // Subtle inner outline around the cutout
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.outlineVariant
            strokeWidth: 1

            startX: hollowFrame.l + hollowFrame.rad
            startY: hollowFrame.t
            PathLine {
                x: hollowFrame.dH > 1
                   ? (hollowFrame.dLeft - hollowFrame.dRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.t
            }
            PathArc {
                x: hollowFrame.dH > 1
                   ? hollowFrame.dLeft
                   : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.t + (hollowFrame.dH > 1 ? hollowFrame.dRad : hollowFrame.rad)
                radiusX: hollowFrame.dH > 1 ? hollowFrame.dRad : hollowFrame.rad
                radiusY: hollowFrame.dH > 1 ? hollowFrame.dRad : hollowFrame.rad
            }
            PathLine {
                x: hollowFrame.dH > 1 ? hollowFrame.dLeft : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.dH > 1
                   ? (hollowFrame.t + hollowFrame.dH - hollowFrame.dRad)
                   : (hollowFrame.t + hollowFrame.rad)
            }
            PathArc {
                x: hollowFrame.dH > 1 ? (hollowFrame.dLeft + hollowFrame.dRad) : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.dH > 1 ? (hollowFrame.t + hollowFrame.dH) : (hollowFrame.t + hollowFrame.rad)
                radiusX: hollowFrame.dH > 1 ? hollowFrame.dRad : 0
                radiusY: hollowFrame.dH > 1 ? hollowFrame.dRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: hollowFrame.dH > 1
                   ? (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                   : (hollowFrame.w - hollowFrame.r)
                y: hollowFrame.dH > 1
                   ? (hollowFrame.t + hollowFrame.dH)
                   : (hollowFrame.t + hollowFrame.rad)
            }
            PathArc {
                x: hollowFrame.w - hollowFrame.r
                y: hollowFrame.t + hollowFrame.dH + hollowFrame.rad
                radiusX: hollowFrame.dH > 1 ? hollowFrame.rad : 0
                radiusY: hollowFrame.dH > 1 ? hollowFrame.rad : 0
            }
            PathLine {
                x: hollowFrame.w - hollowFrame.r
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH - hollowFrame.aRad)
                   : (hollowFrame.h - hollowFrame.b - hollowFrame.rad)
            }
            PathArc {
                x: hollowFrame.aH > 1
                   ? (hollowFrame.w - hollowFrame.r - hollowFrame.aRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH)
                   : (hollowFrame.h - hollowFrame.b)
                radiusX: hollowFrame.aH > 1 ? hollowFrame.aRad : hollowFrame.rad
                radiusY: hollowFrame.aH > 1 ? hollowFrame.aRad : hollowFrame.rad
            }
            PathLine {
                x: hollowFrame.aH > 1
                   ? (hollowFrame.aLeft + hollowFrame.aRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH)
                   : (hollowFrame.h - hollowFrame.b)
            }
            PathArc {
                x: hollowFrame.aH > 1
                   ? hollowFrame.aLeft
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aH + hollowFrame.aRad)
                   : (hollowFrame.h - hollowFrame.b)
                radiusX: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
                radiusY: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine {
                x: hollowFrame.aH > 1 ? hollowFrame.aLeft : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.aH > 1
                   ? (hollowFrame.h - hollowFrame.b - hollowFrame.aRad)
                   : (hollowFrame.h - hollowFrame.b)
            }
            PathArc {
                x: hollowFrame.aH > 1
                   ? (hollowFrame.aLeft - hollowFrame.aRad)
                   : (hollowFrame.w - hollowFrame.r - hollowFrame.rad)
                y: hollowFrame.h - hollowFrame.b
                radiusX: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
                radiusY: hollowFrame.aH > 1 ? hollowFrame.aRad : 0
            }
            // Bottom-middle OSD protrusion
            PathLine { x: hollowFrame.oH > 1 ? (hollowFrame.oRight + hollowFrame.oRad) : hollowFrame.oRight; y: hollowFrame.h - hollowFrame.b }
            PathArc {
                x: hollowFrame.oRight; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0)
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
            }
            PathLine { x: hollowFrame.oRight; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? (hollowFrame.oH - hollowFrame.oRad) : 0) }
            PathArc {
                x: hollowFrame.oRight - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0); y: hollowFrame.h - hollowFrame.b - hollowFrame.oH
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: hollowFrame.oLeft + (hollowFrame.oH > 1 ? hollowFrame.oRad : 0); y: hollowFrame.h - hollowFrame.b - hollowFrame.oH }
            PathArc {
                x: hollowFrame.oLeft; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? (hollowFrame.oH - hollowFrame.oRad) : 0)
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
                direction: PathArc.Counterclockwise
            }
            PathLine { x: hollowFrame.oLeft; y: hollowFrame.h - hollowFrame.b - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0) }
            PathArc {
                x: hollowFrame.oLeft - (hollowFrame.oH > 1 ? hollowFrame.oRad : 0); y: hollowFrame.h - hollowFrame.b
                radiusX: hollowFrame.oH > 1 ? hollowFrame.oRad : 0; radiusY: hollowFrame.oH > 1 ? hollowFrame.oRad : 0
            }
            PathLine { x: hollowFrame.l + hollowFrame.rad; y: hollowFrame.h - hollowFrame.b }
            PathArc {
                x: hollowFrame.l
                y: hollowFrame.h - hollowFrame.b - hollowFrame.rad
                radiusX: hollowFrame.rad
                radiusY: hollowFrame.rad
            }
            PathLine { x: hollowFrame.l; y: hollowFrame.t + hollowFrame.rad }
            PathArc {
                x: hollowFrame.l + hollowFrame.rad
                y: hollowFrame.t
                radiusX: hollowFrame.rad
                radiusY: hollowFrame.rad
            }
        }
    }

    // Embedded top bar hanging directly in the top edge of the shell frame
    BarContent {
        id: topBar
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: Theme.frameEdgeWidth
            rightMargin: Theme.frameEdgeWidth
        }
        height: Theme.barHeight
        notificationServer: frameWindow.notificationServer
        camActive: privacyMonitor.camActive
        micActive: privacyMonitor.micActive
        camDisabled: privacyMonitor.camDisabled
        micDisabled: privacyMonitor.micDisabled
        isRecording: frameWindow.isRecording
        oskOpen: frameWindow.oskOpen
        calendarOpen: frameWindow.calendarOpen
        onToggleOsk: frameWindow.toggleOsk()
        onToggleCalendar: {
            frameWindow.activeDropdown = "";
            frameWindow.actionCenterOpen = false;
            frameWindow.calendarOpen = !frameWindow.calendarOpen;
        }
        onToggleActionCenter: {
            frameWindow.activeDropdown = "";
            frameWindow.actionCenterOpen = !frameWindow.actionCenterOpen;
            if (frameWindow.actionCenterOpen) {
                frameWindow.syncRecording();
            }
        }
        onToggleRecording: frameWindow.toggleRecording()
        onToggleWifi: {
            frameWindow.actionCenterOpen = false;
            frameWindow.toggleDropdown("wifi");
        }
        onToggleBluetooth: {
            frameWindow.actionCenterOpen = false;
            frameWindow.toggleDropdown("bluetooth");
        }
        onToggleSysmon: {
            frameWindow.actionCenterOpen = false;
            frameWindow.toggleDropdown("sysmon");
        }
        onTogglePrivacy: {
            frameWindow.actionCenterOpen = false;
            frameWindow.toggleDropdown("privacy");
        }
        onTogglePower: {
            frameWindow.actionCenterOpen = false;
            frameWindow.activeDropdown = "";
            frameWindow.togglePower();
        }
        onToggleScreenTime: {
            frameWindow.actionCenterOpen = false;
            ScreenTimeService.refreshToday();
            frameWindow.toggleDropdown("screentime");
        }
    }

    // Embedded top-right expanding slot: Wi-Fi / Bluetooth dropdown OR Normal Notification toast
    Item {
        id: topRightSlot
        x: frameWindow.width - frameWindow.rightEdgeWidth - frameWindow.topRightW
        y: Theme.barHeight
        width: frameWindow.topRightW
        height: frameWindow.topRightH
        clip: true
        visible: frameWindow.topRightH > 1

        WifiPanel {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 360
            visible: opacity > 0.01
            opacity: frameWindow.activeDropdown === "wifi" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        BluetoothPanel {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 360
            visible: opacity > 0.01
            opacity: frameWindow.activeDropdown === "bluetooth" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        SystemMonitorPanel {
            id: sysmonPanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            visible: opacity > 0.01
            opacity: frameWindow.activeDropdown === "sysmon" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        PrivacyPanel {
            id: privacyPanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            camApps: privacyMonitor.camApps
            micApps: privacyMonitor.micApps
            camDisabled: privacyMonitor.camDisabled
            micDisabled: privacyMonitor.micDisabled
            camToggling: privacyMonitor.camToggling
            onToggleCam: privacyMonitor.toggleCam()
            onToggleMic: privacyMonitor.toggleMic()
            visible: opacity > 0.01
            opacity: frameWindow.activeDropdown === "privacy" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }

        ScreenTimePanel {
            id: screenTimePanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            visible: opacity > 0.01
            opacity: frameWindow.activeDropdown === "screentime" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            onOpenDashboard: {
                frameWindow.activeDropdown = "";
                frameWindow.openScreenTimeDashboard();
            }
        }

        // Stacked Desktop Notifications (top-right)
        Item {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: notifStackCol.implicitHeight + 16
            visible: frameWindow.activeDropdown === "" && frameWindow.activeNotifications.length > 0
            opacity: (frameWindow.activeDropdown === "" && frameWindow.activeNotifications.length > 0) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: notifStackCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: 8
                    leftMargin: 10
                    rightMargin: 10
                }
                spacing: 8

                Repeater {
                    model: frameWindow.activeNotifications

                    delegate: Rectangle {
                        id: notifToastCard
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: Math.max(72, notifRow.implicitHeight + 18)
                        radius: 12
                        color: notifCardMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
                        border.color: Theme.outlineVariant
                        border.width: 1
                        clip: true

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Connections {
                            target: notifToastCard.modelData ? notifToastCard.modelData.notif : null
                            function onClosed() {
                                if (notifToastCard.modelData) {
                                    frameWindow.removeNotification(notifToastCard.modelData.uid);
                                }
                            }
                        }

                        MouseArea {
                            id: notifCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let n = notifToastCard.modelData ? notifToastCard.modelData.notif : null;
                                if (n) {
                                    if (n.actions && n.actions.length > 0) {
                                        let defAct = n.actions.find(a => a.identifier === "default") || n.actions[0];
                                        if (defAct) defAct.invoke();
                                    }
                                    n.dismiss();
                                }
                                if (notifToastCard.modelData) {
                                    frameWindow.removeNotification(notifToastCard.modelData.uid);
                                }
                            }
                        }

                        RowLayout {
                            id: notifRow
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                                topMargin: 9
                                bottomMargin: 9
                            }
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                radius: 10
                                color: Theme.bgElevated
                                clip: true

                                IconImage {
                                    id: notifIconImg
                                    anchors.centerIn: parent
                                    implicitSize: 24
                                    source: (notifToastCard.modelData && notifToastCard.modelData.notif)
                                        ? (notifToastCard.modelData.notif.appIcon || notifToastCard.modelData.notif.image || "")
                                        : ""
                                    visible: source.toString().length > 0
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !notifIconImg.visible
                                    text: "󰂚"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 17
                                    color: Theme.accent
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 0
                                        elide: Text.ElideRight
                                        text: (notifToastCard.modelData && notifToastCard.modelData.notif)
                                            ? notifToastCard.modelData.notif.appName
                                            : ""
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        color: Theme.accent
                                    }

                                    Text {
                                        text: "✕"
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (notifToastCard.modelData) {
                                                    frameWindow.removeNotification(notifToastCard.modelData.uid);
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 0
                                    elide: Text.ElideRight
                                    text: (notifToastCard.modelData && notifToastCard.modelData.notif)
                                        ? notifToastCard.modelData.notif.summary
                                        : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeNormal
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 0
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    text: (notifToastCard.modelData && notifToastCard.modelData.notif)
                                        ? notifToastCard.modelData.notif.body
                                        : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.textSecondary
                                    visible: text.length > 0
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Embedded bottom-right stacked system alert slot (charging, on battery, wifi/bt, media device)
    Item {
        id: alertSlot
        x: frameWindow.width - frameWindow.rightEdgeWidth - frameWindow.alertW
        y: frameWindow.height - Theme.frameEdgeWidth - frameWindow.alertH
        width: frameWindow.alertW
        height: frameWindow.alertH
        clip: true
        visible: frameWindow.alertH > 1

        ColumnLayout {
            id: alertStackCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: 7
                leftMargin: 10
                rightMargin: 10
            }
            spacing: 6
            opacity: frameWindow.activeAlerts.length > 0 ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            Repeater {
                model: frameWindow.activeAlerts

                delegate: Rectangle {
                    id: alertCard
                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: Math.max(48, alertRow.implicitHeight + 12)
                    radius: 10
                    color: Qt.rgba(1, 1, 1, 0.04)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    RowLayout {
                        id: alertRow
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 12
                            topMargin: 6
                            bottomMargin: 6
                        }
                        spacing: 10

                        Text {
                            text: alertCard.modelData ? alertCard.modelData.icon : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 20
                            color: alertCard.modelData ? alertCard.modelData.accent : Theme.accent
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: alertCard.modelData ? alertCard.modelData.title : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeTitle
                                font.weight: Font.DemiBold
                                color: Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: alertCard.modelData ? alertCard.modelData.detail : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.textSecondary
                                visible: text.length > 0
                            }
                        }
                    }
                }
            }
        }
    }

    // Thin audio-reactive bar flush with the bottom-middle frame edge when media is playing
    Item {
        id: mediaThinBarHit
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        width: frameWindow.mediaExpanded
            ? frameWindow.mediaW
            : Math.min(frameWindow.width / 2, Math.max(120, mediaBarFill.width + 24))
        height: Theme.frameEdgeWidth
        visible: frameWindow.mediaActive

        HoverHandler {
            id: mediaBarHover
        }

        Rectangle {
            id: mediaBarFill
            anchors.centerIn: parent
            readonly property real maxLen: frameWindow.width / 2
            readonly property real minLen: 84
            width: frameWindow.focusMode ? minLen : (minLen + (maxLen - minLen) * shellMediaMonitor.audioLevel)
            height: Math.max(4, Theme.frameEdgeWidth - 4)
            radius: height / 2
            color: Theme.accent
            visible: !frameWindow.mediaExpanded

            Behavior on width {
                NumberAnimation { duration: 70; easing.type: Easing.OutQuad }
            }
        }
    }

    // Embedded bottom-middle expanded Media Monitor slot (opens on hover)
    Item {
        id: mediaSlot
        x: (frameWindow.width - frameWindow.mediaW) / 2
        y: frameWindow.height - Theme.frameEdgeWidth - frameWindow.mediaH
        width: frameWindow.mediaW
        height: frameWindow.mediaH
        clip: true
        visible: !frameWindow.osdOpen && frameWindow.mediaH > 1

        HoverHandler {
            id: mediaPanelHover
        }

        MediaPanel {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 104
            mediaMonitor: shellMediaMonitor
            opacity: frameWindow.mediaExpanded ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    // Embedded bottom-middle OSD slot (Volume & Brightness)
    Item {
        id: osdSlot
        x: (frameWindow.width - frameWindow.osdW) / 2
        y: frameWindow.height - Theme.frameEdgeWidth - frameWindow.osdH
        width: frameWindow.osdW
        height: frameWindow.osdH
        clip: true
        visible: frameWindow.osdH > 1

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            spacing: 10
            opacity: frameWindow.osdOpen ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 120 } }

            Text {
                text: frameWindow.osdIcon
                font.family: Theme.fontFamily
                font.pixelSize: 18
                color: frameWindow.osdAccent
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 6
                radius: 3
                color: Theme.bgElevated

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, frameWindow.osdValue))
                    height: parent.height
                    radius: 3
                    color: frameWindow.osdAccent

                    Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                }
            }

            Text {
                text: frameWindow.osdLabel
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: Theme.textPrimary
                Layout.preferredWidth: 36
                horizontalAlignment: Text.AlignRight
            }
        }
    }

    // Embedded top-middle Notch slot (Calendar popup OR Privacy access alert)
    Item {
        id: privacyNotchSlot
        x: (frameWindow.width - frameWindow.privacyNotchW) / 2
        y: Theme.barHeight
        width: frameWindow.privacyNotchW
        height: frameWindow.privacyNotchH
        clip: true
        visible: frameWindow.privacyNotchH > 1

        CalendarPanel {
            id: calendarPanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            visible: opacity > 0.01
            opacity: frameWindow.calendarOpen ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            onOpenTasksApp: {
                frameWindow.calendarOpen = false;
                frameWindow.openTasksApp();
            }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            spacing: 10
            visible: !frameWindow.calendarOpen && frameWindow.privacyNotchOpen
            opacity: (!frameWindow.calendarOpen && frameWindow.privacyNotchOpen) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Rectangle {
                Layout.preferredWidth: 8
                Layout.preferredHeight: 8
                radius: 4
                color: "#4ADE80"
            }

            Text {
                text: frameWindow.privacyNotchDevice === "Camera" ? "󰄀" : "󰍬"
                font.family: Theme.fontFamily
                font.pixelSize: 16
                color: "#4ADE80"
            }

            Text {
                Layout.fillWidth: true
                text: frameWindow.privacyNotchApp + " using " + frameWindow.privacyNotchDevice
                elide: Text.ElideRight
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }
        }
    }

    // Embedded Action Center clipped strictly inside the expandable right edge space
    Item {
        id: rightEdgeSlot
        anchors {
            top: topBar.bottom
            bottom: parent.bottom
            right: parent.right
            bottomMargin: Theme.frameEdgeWidth
            rightMargin: Theme.frameEdgeWidth
        }
        width: Math.max(0, frameWindow.rightEdgeWidth - Theme.frameEdgeWidth)
        clip: true
        visible: width > 1

        ActionCenter {
            id: embeddedActionCenter
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
            }
            width: frameWindow.actionCenterWidth - Theme.frameEdgeWidth
            opacity: frameWindow.actionCenterOpen ? 1.0 : 0.0
            notificationServer: frameWindow.notificationServer
            dndEnabled: frameWindow.dndEnabled
            focusMode: frameWindow.focusMode
            isRecording: frameWindow.isRecording
            keepAwakeEnabled: frameWindow.manualKeepAwake
            autoKeepAwake: frameWindow.autoKeepAwake
            onToggleDnd: frameWindow.toggleDnd()
            onToggleFocusMode: frameWindow.focusMode = !frameWindow.focusMode
            onToggleRecording: frameWindow.toggleRecording()
            onToggleKeepAwake: frameWindow.toggleKeepAwake()
            onCloseRequested: frameWindow.actionCenterOpen = false

            Behavior on opacity {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }
        }
    }
}
