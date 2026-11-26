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
    property bool actionCenterOpen: false
    readonly property int actionCenterWidth: 360
    property real rightEdgeWidth: actionCenterOpen ? (Theme.frameEdgeWidth + actionCenterWidth) : Theme.frameEdgeWidth

    // Expanding top-right slot: Wi-Fi / Bluetooth dropdown OR Normal Notification toast
    property string activeDropdown: ""
    property bool notifToastOpen: false
    property var currentNotification: null

    readonly property int topRightW: activeDropdown === "sysmon" ? 380 : (activeDropdown === "privacy" ? 300 : (activeDropdown === "screentime" ? 360 : (activeDropdown !== "" ? 340 : 360)))
    property real topRightH: activeDropdown === "sysmon" ? sysmonPanel.desiredHeight : (activeDropdown === "privacy" ? privacyPanel.desiredHeight : (activeDropdown === "screentime" ? screenTimePanel.desiredHeight : (activeDropdown !== "" ? 360 : (notifToastOpen ? 88 : 0))))

    function toggleDropdown(name) {
        if (activeDropdown === name) {
            activeDropdown = "";
        } else {
            notifToastOpen = false;
            activeDropdown = name;
        }
    }

    Behavior on topRightH {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Timer {
        id: notifHideTimer
        interval: 5000
        repeat: false
        onTriggered: frameWindow.notifToastOpen = false
    }

    function showNotification(notif) {
        currentNotification = notif;
        if (activeDropdown === "") {
            notifToastOpen = true;
            notifHideTimer.interval = (notif && notif.expireTimeout > 0) ? notif.expireTimeout : 5000;
            notifHideTimer.restart();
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

    // Expanding bottom-right system alert state (charging, on battery, wifi/bt, media device)
    property bool alertOpen: false
    readonly property int alertW: 340
    property real alertH: alertOpen ? 58 : 0
    property string alertIcon: ""
    property string alertTitle: ""
    property string alertDetail: ""
    property color alertAccent: Theme.accent

    Behavior on alertH {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Timer {
        id: alertHideTimer
        interval: 3000
        repeat: false
        onTriggered: frameWindow.alertOpen = false
    }

    function showAlert(icon, title, detail, accent) {
        alertIcon = icon;
        alertTitle = title;
        alertDetail = detail;
        alertAccent = accent;
        alertOpen = true;
        alertHideTimer.restart();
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

    // Expanding top-middle Privacy Notch state (new Camera / Microphone access alert)
    property bool privacyNotchOpen: false
    readonly property int privacyNotchW: 280
    property real privacyNotchH: privacyNotchOpen ? 44 : 0
    property string privacyNotchDevice: ""
    property string privacyNotchApp: ""

    Behavior on privacyNotchH {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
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

    // Auto-close Wi-Fi, Bluetooth, System Monitor, or Action Center when focus leaves
    HyprlandFocusGrab {
        active: frameWindow.activeDropdown !== "" || frameWindow.actionCenterOpen
        windows: [ frameWindow ]
        onCleared: {
            frameWindow.activeDropdown = "";
            frameWindow.actionCenterOpen = false;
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

    // Wayland idle inhibitor (idle-inhibit-unstable-v1) active during Keep Awake or video playback
    IdleInhibitor {
        window: frameWindow
        enabled: frameWindow.keepAwake
    }

    Behavior on rightEdgeWidth {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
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
        isRecording: frameWindow.isRecording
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
            visible: frameWindow.activeDropdown === "wifi"
            opacity: frameWindow.activeDropdown === "wifi" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        BluetoothPanel {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 360
            visible: frameWindow.activeDropdown === "bluetooth"
            opacity: frameWindow.activeDropdown === "bluetooth" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        SystemMonitorPanel {
            id: sysmonPanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            visible: frameWindow.activeDropdown === "sysmon"
            opacity: frameWindow.activeDropdown === "sysmon" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        PrivacyPanel {
            id: privacyPanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            camApps: privacyMonitor.camApps
            micApps: privacyMonitor.micApps
            visible: frameWindow.activeDropdown === "privacy"
            opacity: frameWindow.activeDropdown === "privacy" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        ScreenTimePanel {
            id: screenTimePanel
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: desiredHeight
            visible: frameWindow.activeDropdown === "screentime"
            opacity: frameWindow.activeDropdown === "screentime" ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            onOpenDashboard: {
                frameWindow.activeDropdown = "";
                frameWindow.openScreenTimeDashboard();
            }
        }

        // Normal Desktop Notification Content (top-right)
        Item {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 88
            visible: frameWindow.activeDropdown === "" && frameWindow.notifToastOpen
            opacity: (frameWindow.activeDropdown === "" && frameWindow.notifToastOpen) ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 14
                    rightMargin: 14
                    topMargin: 10
                    bottomMargin: 10
                }
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: 10
                    color: Theme.bgElevated
                    clip: true

                    IconImage {
                        id: notifIconImg
                        anchors.centerIn: parent
                        implicitSize: 26
                        source: frameWindow.currentNotification ? (frameWindow.currentNotification.appIcon || frameWindow.currentNotification.image || "") : ""
                        visible: source.toString().length > 0
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !notifIconImg.visible
                        text: "󰂚"
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        color: Theme.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: frameWindow.currentNotification ? frameWindow.currentNotification.appName : ""
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.accent
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "✕"
                            font.pixelSize: 10
                            color: Theme.textMuted
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: frameWindow.notifToastOpen = false
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: frameWindow.currentNotification ? frameWindow.currentNotification.summary : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeNormal
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: frameWindow.currentNotification ? frameWindow.currentNotification.body : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textSecondary
                        visible: text.length > 0
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (frameWindow.currentNotification) {
                        let n = frameWindow.currentNotification;
                        if (n.actions && n.actions.length > 0) {
                            let defAct = n.actions.find(a => a.identifier === "default") || n.actions[0];
                            if (defAct) defAct.invoke();
                        }
                        n.dismiss();
                    }
                    frameWindow.notifToastOpen = false;
                }
            }
        }
    }

    // Embedded bottom-right system alert slot (charging, on battery, wifi/bt, media device)
    Item {
        id: alertSlot
        x: frameWindow.width - frameWindow.rightEdgeWidth - frameWindow.alertW
        y: frameWindow.height - Theme.frameEdgeWidth - frameWindow.alertH
        width: frameWindow.alertW
        height: frameWindow.alertH
        clip: true
        visible: frameWindow.alertH > 1

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 18
                rightMargin: 16
            }
            spacing: 12
            opacity: frameWindow.alertOpen ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Text {
                text: frameWindow.alertIcon
                font.family: Theme.fontFamily
                font.pixelSize: 22
                color: frameWindow.alertAccent
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: frameWindow.alertTitle
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeTitle
                    font.weight: Font.DemiBold
                    color: Theme.textPrimary
                }

                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: frameWindow.alertDetail
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.textSecondary
                    visible: text.length > 0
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

    // Embedded top-middle Privacy Notch slot (new Camera / Microphone access alert)
    Item {
        id: privacyNotchSlot
        x: (frameWindow.width - frameWindow.privacyNotchW) / 2
        y: Theme.barHeight
        width: frameWindow.privacyNotchW
        height: frameWindow.privacyNotchH
        clip: true
        visible: frameWindow.privacyNotchH > 1

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            spacing: 10
            opacity: frameWindow.privacyNotchOpen ? 1.0 : 0.0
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
