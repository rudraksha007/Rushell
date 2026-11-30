pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Desktop Google Tasks widget rendered on the Bottom layer (replaces desktop clock)
WlrLayershell {
    id: root

    property bool editorOpen: false
    property string editingTaskId: ""
    property bool showCompleted: false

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
    keyboardFocus: (root.editorOpen || !TasksService.configured) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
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

    readonly property var completedTasks: {
        let out = [];
        let list = TasksService.tasks || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].completed) out.push(list[i]);
        }
        return out;
    }

    readonly property var visibleTasks: root.showCompleted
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
        root.editingTaskId = "";
        titleInput.text = "";
        notesInput.text = "";
        dateInput.text = "";
        timeInput.text = "";
        root.editorOpen = true;
        titleInput.forceActiveFocus();
    }

    function openEditTask(task) {
        root.editingTaskId = task.id || "";
        titleInput.text = task.title || "";
        notesInput.text = task.notes || "";
        dateInput.text = task.due_date || "";
        timeInput.text = task.due_time || "";
        root.editorOpen = true;
        titleInput.forceActiveFocus();
    }

    function submitTaskForm() {
        let t = titleInput.text.trim();
        if (!t) return;
        let d = dateInput.text.trim();
        let tm = timeInput.text.trim();
        let n = notesInput.text.trim();
        if (root.editingTaskId) {
            TasksService.updateTask(root.editingTaskId, t, n, d, tm, d.length === 0);
        } else {
            TasksService.addTask(t, n, d, tm);
        }
        root.editorOpen = false;
        root.editingTaskId = "";
    }

    function applyDuePreset(hoursFromNow, defaultTime) {
        let d = new Date();
        if (hoursFromNow > 0) {
            d = new Date(d.getTime() + hoursFromNow * 3600000);
            dateInput.text = formatDateStr(d);
            timeInput.text = formatTimeStr(d);
        } else {
            if (defaultTime === "tomorrow") {
                d.setDate(d.getDate() + 1);
                dateInput.text = formatDateStr(d);
                timeInput.text = "09:00";
            } else {
                dateInput.text = formatDateStr(d);
                timeInput.text = "18:00";
            }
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

    Rectangle {
        id: glassCard
        anchors.centerIn: parent
        implicitWidth: 356
        implicitHeight: contentCol.implicitHeight + 32
        radius: 22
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
                margins: 16
            }
            spacing: 10

            // 1. Header Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰄲"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: Theme.accent
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    Text {
                        text: "GOOGLE TASKS"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        font.letterSpacing: 1.6
                        color: Theme.accent
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 0
                        elide: Text.ElideRight
                        visible: TasksService.authenticated && TasksService.userEmail.length > 0
                        text: TasksService.userEmail
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: Theme.textSecondary
                    }
                }

                // Turbo sync indicator
                Rectangle {
                    visible: TasksService.authenticated && TasksService.turboMode
                    implicitWidth: turboRow.implicitWidth + 10
                    implicitHeight: 22
                    radius: 8
                    color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.16)
                    border.color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.35)
                    border.width: 1

                    RowLayout {
                        id: turboRow
                        anchors.centerIn: parent
                        spacing: 3
                        Text {
                            text: "󰈐"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.yellow
                        }
                        Text {
                            text: "5m"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.yellow
                        }
                    }
                }

                // Manual Sync button with loading spinner
                Rectangle {
                    visible: TasksService.authenticated
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 9
                    color: syncMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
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

                // Add Task button
                Rectangle {
                    visible: TasksService.authenticated
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 9
                    color: root.editorOpen
                        ? Theme.accent
                        : (addBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                    border.color: root.editorOpen ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.editorOpen ? "✕" : "+"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        font.bold: true
                        color: root.editorOpen ? Theme.bgBase : Theme.textPrimary
                    }

                    MouseArea {
                        id: addBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.editorOpen) {
                                root.editorOpen = false;
                            } else {
                                root.openNewTask();
                            }
                        }
                    }
                }

                // Sign out button
                Rectangle {
                    visible: TasksService.authenticated
                    implicitWidth: 28
                    implicitHeight: 28
                    radius: 9
                    color: logoutMouse.containsMouse ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.2) : Qt.rgba(1, 1, 1, 0.06)
                    border.color: Theme.outlineVariant
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰍃"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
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
            }

            // 2A. Credentials Setup View (when credentials.json not configured)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: !TasksService.configured

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: "Enter your Google Cloud Desktop OAuth Client ID (or place credentials.json in ~/.config/rushell/google_tasks/)."
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 9
                    color: Qt.rgba(1, 1, 1, 0.06)
                    border.color: cidInput.activeFocus ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    TextInput {
                        id: cidInput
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
                            text: "Google OAuth Client ID"
                            font: cidInput.font
                            color: Theme.textMuted
                            visible: cidInput.text.length === 0
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 9
                    color: Qt.rgba(1, 1, 1, 0.06)
                    border.color: csecInput.activeFocus ? Theme.accent : Theme.outlineVariant
                    border.width: 1

                    TextInput {
                        id: csecInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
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
                    Layout.fillWidth: true
                    implicitHeight: 34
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
            }

            // 2B. Sign In View (configured, not yet authenticated)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                visible: TasksService.configured && !TasksService.authenticated

                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: TasksService.loggingIn
                        ? "Complete sign-in in your browser..."
                        : "Sign in with Google to sync your tasks and receive 24h, 6h, and 1h due reminders."
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textSecondary
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 10
                    color: TasksService.loggingIn
                        ? Theme.bgElevated
                        : (loginMouse.containsMouse ? Qt.lighter(Theme.accent, 1.1) : Theme.accent)
                    border.color: Theme.accent
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: "󰊭"
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            color: TasksService.loggingIn ? Theme.accent : Theme.bgBase
                        }

                        Text {
                            text: TasksService.loggingIn ? "Waiting for Browser..." : "Sign in with Google"
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: TasksService.loggingIn ? Theme.textPrimary : Theme.bgBase
                        }
                    }

                    MouseArea {
                        id: loginMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !TasksService.loggingIn
                        cursorShape: Qt.PointingHandCursor
                        onClicked: TasksService.login()
                    }
                }
            }

            // 3. Task Lists Switcher (when > 1 list)
            Flickable {
                Layout.fillWidth: true
                implicitHeight: 28
                contentWidth: listsRow.implicitWidth
                clip: true
                visible: TasksService.authenticated && TasksService.lists && TasksService.lists.length > 1

                RowLayout {
                    id: listsRow
                    spacing: 6

                    Repeater {
                        model: TasksService.lists
                        delegate: Rectangle {
                            id: listPill
                            required property var modelData
                            readonly property bool active: modelData.id === TasksService.selectedListId

                            implicitWidth: listPillLabel.implicitWidth + 16
                            implicitHeight: 26
                            radius: 9
                            color: active
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                : Qt.rgba(1, 1, 1, 0.05)
                            border.color: active ? Theme.accent : Theme.outlineVariant
                            border.width: 1

                            Text {
                                id: listPillLabel
                                anchors.centerIn: parent
                                text: listPill.modelData.title || "Tasks"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.weight: listPill.active ? Font.DemiBold : Font.Normal
                                color: listPill.active ? Theme.accent : Theme.textSecondary
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: TasksService.selectList(listPill.modelData.id)
                            }
                        }
                    }
                }
            }

            // 4. Inline Add / Edit Task Form
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: editorCol.implicitHeight + 20
                radius: 14
                color: Qt.rgba(1, 1, 1, 0.05)
                border.color: Theme.accent
                border.width: 1
                visible: TasksService.authenticated && root.editorOpen

                ColumnLayout {
                    id: editorCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 10
                    }
                    spacing: 7

                    // Title input
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        radius: 8
                        color: Qt.rgba(0, 0, 0, 0.25)
                        border.color: titleInput.activeFocus ? Theme.accent : Theme.outlineVariant
                        border.width: 1

                        TextInput {
                            id: titleInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: Theme.textPrimary
                            clip: true
                            Keys.onReturnPressed: root.submitTaskForm()
                            Keys.onEnterPressed: root.submitTaskForm()
                            Keys.onEscapePressed: root.editorOpen = false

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

                    // Notes input
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 28
                        radius: 8
                        color: Qt.rgba(0, 0, 0, 0.25)
                        border.color: notesInput.activeFocus ? Theme.accent : Theme.outlineVariant
                        border.width: 1

                        TextInput {
                            id: notesInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textSecondary
                            clip: true
                            Keys.onEscapePressed: root.editorOpen = false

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

                    // Due Date + Time row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 8
                            color: Qt.rgba(0, 0, 0, 0.25)
                            border.color: dateInput.activeFocus ? Theme.accent : Theme.outlineVariant
                            border.width: 1

                            TextInput {
                                id: dateInput
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textPrimary
                                clip: true
                                Keys.onEscapePressed: root.editorOpen = false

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
                            Layout.preferredWidth: 78
                            implicitHeight: 28
                            radius: 8
                            color: Qt.rgba(0, 0, 0, 0.25)
                            border.color: timeInput.activeFocus ? Theme.accent : Theme.outlineVariant
                            border.width: 1

                            TextInput {
                                id: timeInput
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textPrimary
                                clip: true
                                Keys.onEscapePressed: root.editorOpen = false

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

                    // Quick due presets
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5

                        Repeater {
                            model: [
                                { label: "+1h", hrs: 1, tag: "" },
                                { label: "+6h", hrs: 6, tag: "" },
                                { label: "Today", hrs: 0, tag: "today" },
                                { label: "Tmrw", hrs: 0, tag: "tomorrow" },
                                { label: "Clear", hrs: -1, tag: "clear" }
                            ]
                            delegate: Rectangle {
                                id: presetChip
                                required property var modelData
                                implicitWidth: presetLabel.implicitWidth + 10
                                implicitHeight: 20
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
                                            root.applyDuePreset(presetChip.modelData.hrs, presetChip.modelData.tag);
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            implicitWidth: saveTaskLabel.implicitWidth + 16
                            implicitHeight: 24
                            radius: 7
                            color: Theme.accent

                            Text {
                                id: saveTaskLabel
                                anchors.centerIn: parent
                                text: root.editingTaskId ? "Update" : "Add"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.bgBase
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.submitTaskForm()
                            }
                        }
                    }
                }
            }

            // 5. Tasks List
            ListView {
                id: tasksListView
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(280, Math.max(44, contentHeight))
                clip: true
                spacing: 6
                visible: TasksService.authenticated
                model: root.visibleTasks

                delegate: Rectangle {
                    id: taskRowCard
                    required property var modelData
                    readonly property color dueClr: root.dueBadgeColor(modelData)
                    readonly property string dueTxt: root.dueBadgeText(modelData)

                    width: tasksListView.width
                    implicitHeight: taskRowLayout.implicitHeight + 14
                    radius: 11
                    color: taskMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
                    border.color: taskMouse.containsMouse ? Theme.outlineVariant : Qt.rgba(1, 1, 1, 0.06)
                    border.width: 1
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

                        // Checkbox
                        Text {
                            Layout.alignment: Qt.AlignTop
                            text: taskRowCard.modelData.completed ? "󰄲" : "󰄱"
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            color: taskRowCard.modelData.completed ? Theme.green : Theme.accent

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: TasksService.toggleTask(taskRowCard.modelData.id, !taskRowCard.modelData.completed)
                            }
                        }

                        // Task Title, Notes, Due Date/Time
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
                                font.strikeout: !!taskRowCard.modelData.completed
                                color: taskRowCard.modelData.completed ? Theme.textMuted : Theme.textPrimary
                            }

                            Text {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 0
                                elide: Text.ElideRight
                                visible: (taskRowCard.modelData.notes || "").length > 0
                                text: taskRowCard.modelData.notes || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                color: Theme.textSecondary
                            }

                            RowLayout {
                                visible: taskRowCard.dueTxt.length > 0
                                spacing: 4

                                Text {
                                    text: "󰃰"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    color: taskRowCard.dueClr
                                }

                                Text {
                                    text: taskRowCard.dueTxt
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: taskRowCard.dueClr
                                }
                            }
                        }

                        // Edit & Delete actions (visible on hover)
                        RowLayout {
                            Layout.alignment: Qt.AlignTop
                            spacing: 4
                            visible: taskMouse.containsMouse

                            Text {
                                text: "󰏫"
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                color: Theme.textSecondary

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.openEditTask(taskRowCard.modelData)
                                }
                            }

                            Text {
                                text: "✕"
                                font.pixelSize: 11
                                color: Theme.red

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: TasksService.deleteTask(taskRowCard.modelData.id)
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.visibleTasks.length === 0
                    text: TasksService.syncing ? "Syncing tasks..." : "No tasks"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }

            // 6. Footer: Completed Toggle + Last Sync / Error
            RowLayout {
                Layout.fillWidth: true
                visible: TasksService.authenticated
                spacing: 8

                Text {
                    visible: root.completedTasks.length > 0
                    text: (root.showCompleted ? "▾ " : "▸ ") + "Completed (" + root.completedTasks.length + ")"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Theme.textSecondary

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showCompleted = !root.showCompleted
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: TasksService.syncing
                        ? "Syncing..."
                        : (TasksService.lastSync ? ("Synced " + TasksService.lastSync) : "")
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    color: Theme.textMuted
                }
            }

            // Error banner (if any)
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                visible: TasksService.errorMessage.length > 0
                text: TasksService.errorMessage
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.red
            }
        }
    }
}
