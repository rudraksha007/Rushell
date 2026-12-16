pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Overlay-layer OSD, notifications, alerts, and privacy pill shown only over fullscreen windows
// qmllint disable uncreatable-type
WlrLayershell {
    id: overlayWindow

    property bool fullscreenActive: false
    property var activeNotifications: []
    property var activeAlerts: []

    property bool osdOpen: false
    property string osdIcon: ""
    property real osdValue: 0.0
    property string osdLabel: ""
    property color osdAccent: Theme.accent

    property bool privacyNotchOpen: false
    property string privacyNotchDevice: ""
    property string privacyNotchApp: ""

    signal dismissNotification(int uid)

    readonly property bool hasActiveSource: overlayWindow.osdOpen
        || overlayWindow.activeNotifications.length > 0
        || overlayWindow.activeAlerts.length > 0
        || overlayWindow.privacyNotchOpen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    layer: WlrLayer.Overlay
    exclusiveZone: -1
    keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {}
    visible: overlayWindow.fullscreenActive
        && (overlayWindow.hasActiveSource
            || notifContainer.visible
            || alertContainer.visible
            || osdContainer.visible
            || privacyContainer.visible)

    // Floating top-right desktop notifications
    Rectangle {
        id: notifContainer
        anchors {
            top: parent.top
            right: parent.right
            topMargin: 16
            rightMargin: 16
        }
        width: 360
        height: notifList.implicitHeight + 16
        radius: 14
        color: Theme.bgSurface
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true
        visible: opacity > 0.01
        opacity: (overlayWindow.fullscreenActive && overlayWindow.activeNotifications.length > 0) ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        NotificationToastList {
            id: notifList
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: 8
                leftMargin: 10
                rightMargin: 10
            }
            interactive: false
            notifications: overlayWindow.activeNotifications
            onDismissRequested: uid => overlayWindow.dismissNotification(uid)
        }
    }

    // Floating bottom-right system alerts
    Rectangle {
        id: alertContainer
        anchors {
            bottom: parent.bottom
            right: parent.right
            bottomMargin: 16
            rightMargin: 16
        }
        width: 340
        height: alertList.implicitHeight + 14
        radius: 14
        color: Theme.bgSurface
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true
        visible: opacity > 0.01
        opacity: (overlayWindow.fullscreenActive && overlayWindow.activeAlerts.length > 0) ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        AlertToastList {
            id: alertList
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: 7
                leftMargin: 10
                rightMargin: 10
            }
            alerts: overlayWindow.activeAlerts
        }
    }

    // Floating bottom-middle Volume & Brightness OSD
    Rectangle {
        id: osdContainer
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: 24
        }
        width: 240
        height: 46
        radius: 14
        color: Theme.bgSurface
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true
        visible: opacity > 0.01
        opacity: (overlayWindow.fullscreenActive && overlayWindow.osdOpen) ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        OsdBarContent {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            icon: overlayWindow.osdIcon
            value: overlayWindow.osdValue
            label: overlayWindow.osdLabel
            accentColor: overlayWindow.osdAccent
        }
    }

    // Floating top-middle Camera/Mic privacy alert pill
    Rectangle {
        id: privacyContainer
        anchors {
            top: parent.top
            horizontalCenter: parent.horizontalCenter
            topMargin: 16
        }
        width: 280
        height: 44
        radius: 14
        color: Theme.bgSurface
        border.color: Theme.outlineVariant
        border.width: 1
        clip: true
        visible: opacity > 0.01
        opacity: (overlayWindow.fullscreenActive && overlayWindow.privacyNotchOpen) ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        PrivacyAlertContent {
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 16
            }
            deviceType: overlayWindow.privacyNotchDevice
            appName: overlayWindow.privacyNotchApp
        }
    }
}
