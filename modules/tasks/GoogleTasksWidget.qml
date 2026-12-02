pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Minimal desktop To-Do widget rendered on the Bottom layer
WlrLayershell {
    id: root

    signal openFullApp()

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 16
        right: Theme.frameEdgeWidth + 16
    }

    layer: WlrLayer.Bottom
    exclusiveZone: -1
    keyboardFocus: WlrKeyboardFocus.None
    namespace: "rushell-backdrop-tasks"
    color: "transparent"

    implicitWidth: glassCard.implicitWidth
    implicitHeight: glassCard.implicitHeight

    readonly property var incompleteTasks: {
        let out = [];
        let list = TasksService.tasks || [];
        for (let i = 0; i < list.length; i++) {
            if (!list[i].completed) out.push(list[i]);
        }
        return out;
    }

    property int nowTick: 0

    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: root.nowTick += 1
    }

    function isOverdue(task, _tick) {
        if (!task || task.completed || task.due_ms === null || task.due_ms === undefined) return false;
        return task.due_ms <= Date.now();
    }

    function dueColor(task, _tick) {
        if (!task || task.completed || task.due_ms === null || task.due_ms === undefined) {
            return Theme.textSecondary;
        }
        let diffH = (task.due_ms - Date.now()) / 3600000.0;
        if (diffH <= 1.0) return Theme.red;
        if (diffH <= 6.0) return Theme.yellow;
        if (diffH <= 24.0) return Theme.accent;
        return Theme.textSecondary;
    }

    function dueText(task, _tick) {
        if (!task || !task.due_date) return "";
        let label = task.due_time ? (task.due_date + " " + task.due_time) : task.due_date;
        if (task.completed || task.due_ms === null || task.due_ms === undefined) return label;

        let diffMs = task.due_ms - Date.now();
        if (diffMs <= 0) return label + " · Overdue";
        let mins = Math.round(diffMs / 60000);
        if (mins < 60) return label + " · " + mins + "m";
        let hrs = Math.floor(mins / 60);
        let remM = mins % 60;
        if (hrs < 48) {
            return label + " · " + hrs + "h" + (remM > 0 ? (" " + remM + "m") : "");
        }
        let days = Math.floor(hrs / 24);
        return label + " · " + days + "d";
    }

    Rectangle {
        id: glassCard
        anchors.centerIn: parent
        implicitWidth: 300
        implicitHeight: contentCol.implicitHeight + 28
        radius: 20
        color: Theme.glassSurface
        border.color: Theme.glassBorder
        border.width: 1
        clip: true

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

            // Minimal Header: "To do" + Sync button
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "To do"
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    color: titleMouse.containsMouse ? Theme.accent : Theme.textPrimary

                    MouseArea {
                        id: titleMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openFullApp()
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: syncMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        id: syncIcon
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: TasksService.syncing ? Theme.accent : Theme.textPrimary

                        RotationAnimation on rotation {
                            running: TasksService.syncing
                            from: 0
                            to: 360
                            duration: 900
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) syncIcon.rotation = 0
                        }
                    }

                    MouseArea {
                        id: syncMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (TasksService.authenticated) TasksService.syncNow();
                            else root.openFullApp();
                        }
                    }
                }

                // Pop-out button to open full Google Tasks app
                Rectangle {
                    implicitWidth: 26
                    implicitHeight: 26
                    radius: 8
                    color: popoutMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰏌"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        color: popoutMouse.containsMouse ? Theme.accent : Theme.textPrimary
                    }

                    MouseArea {
                        id: popoutMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openFullApp()
                    }
                }
            }

            // Minimal prompt when not signed in
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 34
                radius: 10
                visible: !TasksService.authenticated
                color: openAppMouse.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25) : Qt.rgba(1, 1, 1, 0.05)
                border.color: Theme.outlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "Sign in to Google Tasks"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.textPrimary
                }

                MouseArea {
                    id: openAppMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openFullApp()
                }
            }

            // Selected Group's Incomplete Tasks Only
            ListView {
                id: tasksListView
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(260, Math.max(36, contentHeight))
                clip: true
                spacing: 6
                visible: TasksService.authenticated
                model: root.incompleteTasks

                delegate: Rectangle {
                    id: taskRowCard
                    required property var modelData
                    readonly property bool overdue: root.isOverdue(modelData, root.nowTick)
                    readonly property color dClr: root.dueColor(modelData, root.nowTick)
                    readonly property string dTxt: root.dueText(modelData, root.nowTick)

                    width: tasksListView.width
                    implicitHeight: taskRowLayout.implicitHeight + 12
                    radius: 10
                    color: taskMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
                    border.color: taskRowCard.overdue ? Theme.red : Qt.rgba(1, 1, 1, 0.06)
                    border.width: taskRowCard.overdue ? 1.5 : 1
                    clip: true

                    MouseArea {
                        id: taskMouse
                        anchors.fill: parent
                        hoverEnabled: true
                    }

                    RowLayout {
                        id: taskRowLayout
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: 8
                        }
                        spacing: 8

                        Text {
                            Layout.alignment: Qt.AlignTop
                            text: "󰄱"
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            color: Theme.accent

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: TasksService.toggleTask(taskRowCard.modelData.id, true)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 2

                            Text {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 0
                                elide: Text.ElideRight
                                text: taskRowCard.modelData.title || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                color: Theme.textPrimary
                            }

                            RowLayout {
                                visible: taskRowCard.dTxt.length > 0
                                spacing: 4

                                Text {
                                    text: "󰃰"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: taskRowCard.dClr
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 0
                                    elide: Text.ElideRight
                                    text: taskRowCard.dTxt
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: taskRowCard.dClr
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.incompleteTasks.length === 0
                    text: TasksService.syncing ? "Syncing..." : "All caught up"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }
        }
    }
}
