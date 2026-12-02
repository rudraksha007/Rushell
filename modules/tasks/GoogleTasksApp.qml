pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Floating Full Google Tasks App Overlay
WlrLayershell {
    id: appRoot

    property bool isOpen: false
    property bool editorOpen: false
    property string editingTaskId: ""
    property bool showCompleted: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    layer: WlrLayer.Overlay
    exclusiveZone: -1
    keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    namespace: "rushell-tasks-app"
    color: "transparent"
    visible: isOpen || card.opacity > 0.01

    function open() {
        isOpen = true;
    }

    function close() {
        isOpen = false;
        editorOpen = false;
        editingTaskId = "";
    }

    function toggle() {
        if (isOpen) close();
        else open();
    }

    readonly property var incompleteTasks: {
        let out = [];
        let list = TasksService.tasks || [];
        for (let i = 0; i < list.length; i++) {
            if (!list[i].completed) out.push(list[i]);
        }
        return out;
    }

    readonly property var completedTasks: {
        let out = [];
        let list = TasksService.tasks || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].completed) out.push(list[i]);
        }
        return out;
    }

    readonly property var visibleTasks: appRoot.showCompleted
        ? incompleteTasks.concat(completedTasks)
        : incompleteTasks

    function formatDateStr(d) {
        let y = d.getFullYear();
        let m = String(d.getMonth() + 1).padStart(2, "0");
        let day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    function formatTimeStr(d) {
        let hh = String(d.getHours()).padStart(2, "0");
        let mm = String(d.getMinutes()).padStart(2, "0");
        return hh + ":" + mm;
    }

    function openNewTask() {
        editingTaskId = "";
        titleInput.text = "";
        notesInput.text = "";
        dateInput.text = "";
        timeInput.text = "";
        editorOpen = true;
        titleInput.forceActiveFocus();
    }

    function openEditTask(task) {
        editingTaskId = task.id || "";
        titleInput.text = task.title || "";
        notesInput.text = task.notes || "";
        dateInput.text = task.due_date || "";
        timeInput.text = task.due_time || "";
        editorOpen = true;
        titleInput.forceActiveFocus();
    }

    function submitTaskForm() {
        let t = titleInput.text.trim();
        if (!t) return;
        let d = dateInput.text.trim();
        let tm = timeInput.text.trim();
        let n = notesInput.text.trim();
        if (editingTaskId) {
            TasksService.updateTask(editingTaskId, t, n, d, tm, d.length === 0);
        } else {
            TasksService.addTask(t, n, d, tm);
        }
        editorOpen = false;
        editingTaskId = "";
    }

    function applyDuePreset(hoursFromNow, tag) {
        let d = new Date();
        if (hoursFromNow > 0) {
            d = new Date(d.getTime() + hoursFromNow * 3600000);
            dateInput.text = formatDateStr(d);
            timeInput.text = formatTimeStr(d);
        } else if (tag === "tomorrow") {
            d.setDate(d.getDate() + 1);
            dateInput.text = formatDateStr(d);
            timeInput.text = "09:00";
        } else {
            dateInput.text = formatDateStr(d);
            timeInput.text = "18:00";
        }
    }

    function dueBadgeColor(task) {
        if (!task || task.completed || task.due_ms === null || task.due_ms === undefined) {
            return Theme.textSecondary;
        }
        let diffH = (task.due_ms - Date.now()) / 3600000.0;
        if (diffH <= 1.0) return Theme.red;
        if (diffH <= 6.0) return Theme.yellow;
        if (diffH <= 24.0) return Theme.accent;
        return Theme.textSecondary;
    }

    function dueBadgeText(task) {
        if (!task || !task.due_date) return "";
        let label = task.due_date;
        if (task.due_time) label += " " + task.due_time;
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

    // Dimmed Backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: appRoot.isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 180 } }

        MouseArea {
            anchors.fill: parent
            onClicked: appRoot.close()
        }
    }

    // Centered Floating App Window
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(720, parent.width - 80)
        height: Math.min(580, parent.height - 80)
        radius: 22
        color: Theme.bgSurfaceOpaque
        border.color: Theme.glassBorder
        border.width: 1
        clip: true

        opacity: appRoot.isOpen ? 1.0 : 0.0
        scale: appRoot.isOpen ? 1.0 : 0.96
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        Keys.onEscapePressed: appRoot.close()

        // Prevent clicks inside card from closing backdrop
        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 12

            // 1. App Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "󰄲"
                    font.family: Theme.fontFamily
                    font.pixelSize: 22
                    color: Theme.accent
                }

                ColumnLayout {
                    spacing: 1

                    Text {
                        text: "Google Tasks"
                        font.family: Theme.fontFamily
                        font.pixelSize: 16
                        font.bold: true
                        color: Theme.textPrimary
                    }

                    Text {
                        visible: TasksService.authenticated && TasksService.userEmail.length > 0
                        text: TasksService.userEmail
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textSecondary
                    }
                }

                Item { Layout.fillWidth: true }

                // Turbo Badge
                Rectangle {
                    visible: TasksService.authenticated && TasksService.turboMode
                    implicitWidth: turboRow.implicitWidth + 12
                    implicitHeight: 26
                    radius: 8
                    color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                    border.color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.35)
                    border.width: 1

                    RowLayout {
                        id: turboRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            text: "󰈐"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.yellow
                        }
                        Text {
                            text: "Turbo 5m"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.yellow
                        }
                    }
                }

                // Add Task Button
                Rectangle {
                    visible: TasksService.authenticated
                    implicitWidth: addBtnRow.implicitWidth + 16
                    implicitHeight: 30
                    radius: 9
                    color: appRoot.editorOpen ? Theme.accent : Theme.bgElevated
                    border.color: Theme.accent
                    border.width: 1

                    RowLayout {
                        id: addBtnRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: appRoot.editorOpen ? "✕" : "+"
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: appRoot.editorOpen ? Theme.bgBase : Theme.accent
                        }
                        Text {
                            text: appRoot.editorOpen ? "Cancel" : "New Task"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: appRoot.editorOpen ? Theme.bgBase : Theme.textPrimary
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (appRoot.editorOpen) appRoot.editorOpen = false;
                            else appRoot.openNewTask();
                        }
                    }
                }

                // Sync Button
                Rectangle {
                    visible: TasksService.authenticated
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: 9
                    color: syncMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        id: syncIcon
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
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
                        onClicked: TasksService.syncNow()
                    }
                }

                // Sign Out Button
                Rectangle {
                    visible: TasksService.authenticated
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: 9
                    color: logoutMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2) : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰍃"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: logoutMouse.containsMouse ? Theme.red : Theme.textSecondary
                    }

                    MouseArea {
                        id: logoutMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TasksService.logout()
                    }
                }

                // Close App Button
                Rectangle {
                    implicitWidth: 30
                    implicitHeight: 30
                    radius: 9
                    color: closeMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.22) : Theme.bgElevated
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 12
                        color: closeMouse.containsMouse ? Theme.red : Theme.textSecondary
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: appRoot.close()
                    }
                }
            }

            // 2A. Credentials Setup View
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10
                visible: !TasksService.configured

                Item { Layout.fillHeight: true }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: "Enter your Google Cloud Desktop OAuth Client ID (or place credentials.json in ~/.config/rushell/google_tasks/)."
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    color: Theme.textSecondary
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 380
                    Layout.preferredHeight: 36
                    radius: 10
                    color: Theme.bgElevated
                    border.color: cidInput.activeFocus ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    TextInput {
                        id: cidInput
                        anchors.fill: parent
                        anchors.margins: 10
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textPrimary
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Google OAuth Client ID"
                            font: cidInput.font
                            color: Theme.textMuted
                            visible: cidInput.text.length === 0
                        }
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 380
                    Layout.preferredHeight: 36
                    radius: 10
                    color: Theme.bgElevated
                    border.color: csecInput.activeFocus ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    TextInput {
                        id: csecInput
                        anchors.fill: parent
                        anchors.margins: 10
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        color: Theme.textPrimary
                        echoMode: TextInput.Password
                        clip: true

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Client Secret (if required)"
                            font: csecInput.font
                            color: Theme.textMuted
                            visible: csecInput.text.length === 0
                        }
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 200
                    Layout.preferredHeight: 38
                    radius: 10
                    color: saveCredsMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "Save Credentials"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.bgBase
                    }

                    MouseArea {
                        id: saveCredsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TasksService.saveCredentials(cidInput.text, csecInput.text)
                    }
                }

                Item { Layout.fillHeight: true }
            }

            // 2B. Sign In View
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14
                visible: TasksService.configured && !TasksService.authenticated

                Item { Layout.fillHeight: true }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: TasksService.loggingIn
                        ? "Complete sign-in in your browser..."
                        : "Sign in with Google to sync your tasks and calendar."
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.textSecondary
                }

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 220
                    Layout.preferredHeight: 40
                    radius: 11
                    color: TasksService.loggingIn ? Theme.bgElevated : Theme.accent
                    border.color: Theme.accent
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: TasksService.loggingIn ? "Waiting for Browser..." : "Sign in with Google"
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: TasksService.loggingIn ? Theme.textPrimary : Theme.bgBase
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !TasksService.loggingIn
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TasksService.login()
                    }
                }

                Item { Layout.fillHeight: true }
            }

            // 3. Authenticated Split View: Left Group Selector + Right Tasks Area
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14
                visible: TasksService.authenticated

                // Left Sidebar: Task Groups (controls which group the Desktop Widget shows)
                Rectangle {
                    Layout.preferredWidth: 190
                    Layout.fillHeight: true
                    radius: 14
                    color: Qt.rgba(1, 1, 1, 0.03)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Text {
                            text: "GROUPS (WIDGET VIEW)"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 1.1
                            color: Theme.textMuted
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: TasksService.lists

                            delegate: Rectangle {
                                id: groupRow
                                required property var modelData
                                readonly property bool active: modelData.id === TasksService.selectedListId

                                width: ListView.view.width
                                height: 34
                                radius: 9
                                color: active
                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                    : (grpMouse.containsMouse ? Theme.bgHover : "transparent")
                                border.color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 6

                                    Text {
                                        text: groupRow.active ? "󰄲" : "󰄱"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        color: groupRow.active ? Theme.accent : Theme.textMuted
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: groupRow.modelData.title || "Tasks"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        font.weight: groupRow.active ? Font.DemiBold : Font.Normal
                                        color: groupRow.active ? Theme.accent : Theme.textPrimary
                                    }
                                }

                                MouseArea {
                                    id: grpMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: TasksService.selectList(groupRow.modelData.id)
                                }
                            }
                        }
                    }
                }

                // Right Area: Add/Edit Form + Scrollable Tasks List
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Inline Add / Edit Form
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: editorCol.implicitHeight + 20
                        radius: 14
                        color: Theme.bgElevated
                        border.color: Theme.accent
                        border.width: 1
                        visible: appRoot.editorOpen

                        ColumnLayout {
                            id: editorCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: 10
                            }
                            spacing: 7

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 32
                                radius: 8
                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: titleInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                TextInput {
                                    id: titleInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    color: Theme.textPrimary
                                    clip: true
                                    Keys.onReturnPressed: appRoot.submitTaskForm()
                                    Keys.onEnterPressed: appRoot.submitTaskForm()
                                    Keys.onEscapePressed: appRoot.editorOpen = false

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Task title..."
                                        font: titleInput.font
                                        color: Theme.textMuted
                                        visible: titleInput.text.length === 0
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 30
                                radius: 8
                                color: Qt.rgba(0, 0, 0, 0.25)
                                border.color: notesInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                border.width: 1

                                TextInput {
                                    id: notesInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textSecondary
                                    clip: true
                                    Keys.onEscapePressed: appRoot.editorOpen = false

                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        text: "Notes (optional)"
                                        font: notesInput.font
                                        color: Theme.textMuted
                                        visible: notesInput.text.length === 0
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 30
                                    radius: 8
                                    color: Qt.rgba(0, 0, 0, 0.25)
                                    border.color: dateInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    TextInput {
                                        id: dateInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.textPrimary
                                        clip: true

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "YYYY-MM-DD"
                                            font: dateInput.font
                                            color: Theme.textMuted
                                            visible: dateInput.text.length === 0
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 90
                                    implicitHeight: 30
                                    radius: 8
                                    color: Qt.rgba(0, 0, 0, 0.25)
                                    border.color: timeInput.activeFocus ? Theme.accent : Theme.outlineVariant
                                    border.width: 1

                                    TextInput {
                                        id: timeInput
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        verticalAlignment: TextInput.AlignVCenter
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.textPrimary
                                        clip: true

                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            text: "HH:MM"
                                            font: timeInput.font
                                            color: Theme.textMuted
                                            visible: timeInput.text.length === 0
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Repeater {
                                    model: [
                                        { label: "+1h", hrs: 1, tag: "" },
                                        { label: "+6h", hrs: 6, tag: "" },
                                        { label: "Today", hrs: 0, tag: "today" },
                                        { label: "Tomorrow", hrs: 0, tag: "tomorrow" },
                                        { label: "Clear", hrs: -1, tag: "clear" }
                                    ]
                                    delegate: Rectangle {
                                        id: presetChip
                                        required property var modelData
                                        implicitWidth: presetLabel.implicitWidth + 12
                                        implicitHeight: 22
                                        radius: 6
                                        color: presetMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)

                                        Text {
                                            id: presetLabel
                                            anchors.centerIn: parent
                                            text: presetChip.modelData.label
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            color: Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: presetMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (presetChip.modelData.tag === "clear") {
                                                    dateInput.text = "";
                                                    timeInput.text = "";
                                                } else {
                                                    appRoot.applyDuePreset(presetChip.modelData.hrs, presetChip.modelData.tag);
                                                }
                                            }
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Rectangle {
                                    implicitWidth: saveTaskLabel.implicitWidth + 18
                                    implicitHeight: 26
                                    radius: 7
                                    color: Theme.accent

                                    Text {
                                        id: saveTaskLabel
                                        anchors.centerIn: parent
                                        text: appRoot.editingTaskId ? "Update" : "Add Task"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.bgBase
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: appRoot.submitTaskForm()
                                    }
                                }
                            }
                        }
                    }

                    // Tasks List
                    ListView {
                        id: appTasksList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 7
                        model: appRoot.visibleTasks

                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            id: taskCard
                            required property var modelData
                            readonly property bool overdue: !modelData.completed && modelData.due_ms !== null && modelData.due_ms !== undefined && modelData.due_ms <= Date.now()
                            readonly property color dueClr: appRoot.dueBadgeColor(modelData)
                            readonly property string dueTxt: appRoot.dueBadgeText(modelData)

                            width: appTasksList.width
                            implicitHeight: taskCardLayout.implicitHeight + 16
                            radius: 12
                            color: taskCardMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                            border.color: taskCard.overdue ? Theme.red : (taskCardMouse.containsMouse ? Theme.accent : Theme.outlineVariant)
                            border.width: taskCard.overdue ? 1.5 : 1
                            clip: true

                            MouseArea {
                                id: taskCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                            }

                            RowLayout {
                                id: taskCardLayout
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    margins: 10
                                }
                                spacing: 10

                                Text {
                                    Layout.alignment: Qt.AlignTop
                                    text: taskCard.modelData.completed ? "󰄲" : "󰄱"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 18
                                    color: taskCard.modelData.completed ? Theme.green : Theme.accent

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: TasksService.toggleTask(taskCard.modelData.id, !taskCard.modelData.completed)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 3

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 0
                                        elide: Text.ElideRight
                                        text: taskCard.modelData.title || ""
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                        font.weight: Font.Medium
                                        font.strikeout: !!taskCard.modelData.completed
                                        color: taskCard.modelData.completed ? Theme.textMuted : Theme.textPrimary
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 0
                                        elide: Text.ElideRight
                                        visible: (taskCard.modelData.notes || "").length > 0
                                        text: taskCard.modelData.notes || ""
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.textSecondary
                                    }

                                    RowLayout {
                                        visible: taskCard.dueTxt.length > 0
                                        spacing: 4

                                        Text {
                                            text: "󰃰"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: taskCard.dueClr
                                        }

                                        Text {
                                            text: taskCard.dueTxt
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            color: taskCard.dueClr
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignTop
                                    spacing: 8
                                    visible: taskCardMouse.containsMouse

                                    Text {
                                        text: "󰏫"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                        color: Theme.textSecondary

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: appRoot.openEditTask(taskCard.modelData)
                                        }
                                    }

                                    Text {
                                        text: "✕"
                                        font.pixelSize: 12
                                        color: Theme.red

                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: TasksService.deleteTask(taskCard.modelData.id)
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: appRoot.visibleTasks.length === 0
                            text: TasksService.syncing ? "Syncing tasks..." : "No tasks in this group"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textMuted
                        }
                    }

                    // Footer: Completed toggle + Sync status
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Text {
                            visible: appRoot.completedTasks.length > 0
                            text: (appRoot.showCompleted ? "▾ " : "▸ ") + "Completed (" + appRoot.completedTasks.length + ")"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: Theme.textSecondary

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: appRoot.showCompleted = !appRoot.showCompleted
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: TasksService.syncing
                                ? "Syncing..."
                                : (TasksService.lastSync ? ("Last synced " + TasksService.lastSync) : "")
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }
                    }
                }
            }

            // Error banner
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                visible: TasksService.errorMessage.length > 0
                text: TasksService.errorMessage
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.red
            }
        }
    }
}
