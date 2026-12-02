pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import ".."

// Minimal Expanding Calendar Popup (synced with Google Calendar & Google Tasks)
Item {
    id: cal

    readonly property int desiredWidth: 340
    readonly property int desiredHeight: contentCol.implicitHeight + 24

    property int viewYear: (new Date()).getFullYear()
    property int viewMonth: (new Date()).getMonth() // 0-indexed
    property string selectedDateIso: formatDateIso(new Date())

    signal openTasksApp()

    function formatDateIso(d) {
        let y = d.getFullYear();
        let m = String(d.getMonth() + 1).padStart(2, "0");
        let day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    function prevMonth() {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
    }

    function nextMonth() {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
    }

    function goToday() {
        let now = new Date();
        viewYear = now.getFullYear();
        viewMonth = now.getMonth();
        selectedDateIso = formatDateIso(now);
    }

    readonly property string monthTitle: {
        const names = [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December"
        ];
        return names[viewMonth] + " " + viewYear;
    }

    readonly property var dayCells: {
        let first = new Date(viewYear, viewMonth, 1);
        // Monday-start offset (0 = Mon ... 6 = Sun)
        let startOffset = (first.getDay() + 6) % 7;
        let gridStart = new Date(viewYear, viewMonth, 1 - startOffset);
        let todayIso = formatDateIso(new Date());

        let eventDates = {};
        let evs = TasksService.calendarEvents || [];
        for (let i = 0; i < evs.length; i++) {
            if (evs[i].date) eventDates[evs[i].date] = true;
        }

        let taskDates = {};
        let tks = TasksService.tasks || [];
        for (let i = 0; i < tks.length; i++) {
            if (!tks[i].completed && tks[i].due_date) {
                taskDates[tks[i].due_date] = true;
            }
        }

        let cells = [];
        for (let i = 0; i < 42; i++) {
            let d = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + i);
            let iso = formatDateIso(d);
            cells.push({
                iso: iso,
                dayNum: d.getDate(),
                inMonth: d.getMonth() === viewMonth,
                isToday: iso === todayIso,
                hasEvent: !!eventDates[iso],
                hasTask: !!taskDates[iso]
            });
        }
        return cells;
    }

    readonly property var dayAgendaItems: {
        let items = [];
        let evs = TasksService.calendarEvents || [];
        for (let i = 0; i < evs.length; i++) {
            if (evs[i].date === selectedDateIso) {
                items.push({
                    kind: "event",
                    id: evs[i].id || "",
                    title: evs[i].summary || "(No title)",
                    timeText: evs[i].all_day
                        ? "All day"
                        : (evs[i].end_time ? (evs[i].start_time + " – " + evs[i].end_time) : evs[i].start_time),
                    location: evs[i].location || "",
                    completed: false
                });
            }
        }
        let tks = TasksService.tasks || [];
        for (let i = 0; i < tks.length; i++) {
            if (tks[i].due_date === selectedDateIso) {
                items.push({
                    kind: "task",
                    id: tks[i].id || "",
                    title: tks[i].title || "",
                    timeText: tks[i].due_time ? ("Due " + tks[i].due_time) : "Task",
                    location: tks[i].notes || "",
                    completed: !!tks[i].completed
                });
            }
        }
        return items;
    }

    readonly property string selectedDateHeading: {
        let parts = selectedDateIso.split("-");
        if (parts.length !== 3) return selectedDateIso;
        let d = new Date(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2]));
        return Qt.formatDate(d, "ddd, MMM d");
    }

    ColumnLayout {
        id: contentCol
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 12
        }
        spacing: 10

        // 1. Month Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 8
                color: prevMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.color: Theme.outlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "‹"
                    font.pixelSize: 15
                    font.bold: true
                    color: Theme.textPrimary
                }

                MouseArea {
                    id: prevMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.prevMonth()
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: cal.monthTitle
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
                color: Theme.textPrimary
            }

            Rectangle {
                implicitWidth: todayTxt.implicitWidth + 12
                implicitHeight: 24
                radius: 7
                color: todayMouse.containsMouse ? Theme.bgHover : Qt.rgba(1, 1, 1, 0.05)
                border.color: Theme.outlineVariant
                border.width: 1

                Text {
                    id: todayTxt
                    anchors.centerIn: parent
                    text: "Today"
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: Theme.accent
                }

                MouseArea {
                    id: todayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.goToday()
                }
            }

            Rectangle {
                implicitWidth: 26
                implicitHeight: 26
                radius: 8
                color: nextMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                border.color: Theme.outlineVariant
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "›"
                    font.pixelSize: 15
                    font.bold: true
                    color: Theme.textPrimary
                }

                MouseArea {
                    id: nextMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.nextMonth()
                }
            }
        }

        // 2. Weekday Labels
        RowLayout {
            Layout.fillWidth: true
            spacing: 2

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                delegate: Text {
                    required property string modelData
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    color: Theme.textMuted
                }
            }
        }

        // 3. Month Grid (6x7)
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: 3
            columnSpacing: 2

            Repeater {
                model: cal.dayCells
                delegate: Rectangle {
                    id: dayCell
                    required property var modelData
                    readonly property bool isSelected: modelData.iso === cal.selectedDateIso

                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    radius: 8
                    color: isSelected
                        ? Theme.accent
                        : (dayMouse.containsMouse
                            ? Theme.bgHover
                            : (modelData.isToday ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14) : "transparent"))
                    border.color: (!isSelected && modelData.isToday) ? Theme.accent : "transparent"
                    border.width: 1

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 1

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: dayCell.modelData.dayNum
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: (dayCell.isSelected || dayCell.modelData.isToday) ? Font.Bold : Font.Normal
                            color: dayCell.isSelected
                                ? Theme.bgBase
                                : (dayCell.modelData.inMonth ? Theme.textPrimary : Theme.textMuted)
                            opacity: dayCell.modelData.inMonth ? 1.0 : 0.45
                        }

                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 2
                            visible: dayCell.modelData.hasEvent || dayCell.modelData.hasTask

                            Rectangle {
                                visible: dayCell.modelData.hasEvent
                                width: 4
                                height: 4
                                radius: 2
                                color: dayCell.isSelected ? Theme.bgBase : Theme.accent
                            }

                            Rectangle {
                                visible: dayCell.modelData.hasTask
                                width: 4
                                height: 4
                                radius: 2
                                color: dayCell.isSelected ? Theme.bgBase : Theme.yellow
                            }
                        }
                    }

                    MouseArea {
                        id: dayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cal.selectedDateIso = dayCell.modelData.iso
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.outlineVariant
        }

        // 4. Selected Date Agenda Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: cal.selectedDateHeading
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.bold: true
                color: Theme.textPrimary
            }

            Item { Layout.fillWidth: true }

            Text {
                id: calSyncIcon
                visible: TasksService.authenticated
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: 13
                color: TasksService.syncing ? Theme.accent : Theme.textSecondary

                RotationAnimation on rotation {
                    running: TasksService.syncing
                    from: 0
                    to: 360
                    duration: 900
                    loops: Animation.Infinite
                    onRunningChanged: if (!running) calSyncIcon.rotation = 0
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TasksService.syncNow()
                }
            }
        }

        // 5. Scrollable Agenda List for Selected Date
        ListView {
            id: agendaList
            Layout.fillWidth: true
            Layout.preferredHeight: 132
            clip: true
            spacing: 5
            visible: TasksService.authenticated
            model: cal.dayAgendaItems

            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                id: agendaRow
                required property var modelData
                width: agendaList.width
                implicitHeight: agendaLayout.implicitHeight + 12
                radius: 9
                color: Theme.bgElevated
                border.color: Theme.outlineVariant
                border.width: 1

                RowLayout {
                    id: agendaLayout
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 8

                    // Indicator: bar for event, checkbox for task
                    Rectangle {
                        visible: agendaRow.modelData.kind === "event"
                        Layout.preferredWidth: 3
                        Layout.preferredHeight: 24
                        radius: 1.5
                        color: Theme.accent
                    }

                    Text {
                        visible: agendaRow.modelData.kind === "task"
                        text: agendaRow.modelData.completed ? "󰄲" : "󰄱"
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                        color: agendaRow.modelData.completed ? Theme.green : Theme.yellow

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TasksService.toggleTask(agendaRow.modelData.id, !agendaRow.modelData.completed)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            elide: Text.ElideRight
                            text: agendaRow.modelData.title
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            font.strikeout: agendaRow.modelData.completed
                            color: agendaRow.modelData.completed ? Theme.textMuted : Theme.textPrimary
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 0
                            elide: Text.ElideRight
                            text: agendaRow.modelData.location
                                ? (agendaRow.modelData.timeText + " · " + agendaRow.modelData.location)
                                : agendaRow.modelData.timeText
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.textSecondary
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: cal.dayAgendaItems.length === 0
                text: "Nothing scheduled"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textMuted
            }
        }

        // Prompt when not signed in
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 9
            visible: !TasksService.authenticated
            color: calSignInMouse.containsMouse ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22) : Theme.bgElevated
            border.color: Theme.outlineVariant
            border.width: 1

            Text {
                anchors.centerIn: parent
                text: "Sign in to sync Calendar & Tasks"
                font.family: Theme.fontFamily
                font.pixelSize: 11
                color: Theme.textPrimary
            }

            MouseArea {
                id: calSignInMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: cal.openTasksApp()
            }
        }
    }
}
