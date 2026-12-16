pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import ".."

// Full-screen dimmed + blurred Screen Time Dashboard:
// Calendar-based per-day screen time viewer, separate 7-day & 30-day aggregates,
// dynamic two-level tree, <10m "Others" bucket, One-Click Promote/Unpromote,
// and Manual Custom Split Rule form wired to screentime_daemon.py IPC.
WlrLayershell {
    id: dashboardWindow

    property bool isOpen: false
    property bool contentVisible: false
    property bool showRuleForm: false
    property string hoveredBarGroup: ""
    property string hoveredBarDetail: ""

    // Calendar state
    property int viewYear: (new Date()).getFullYear()
    property int viewMonth: (new Date()).getMonth() // 0-indexed
    readonly property string todayIso: ScreenTimeService.dateIso(0)

    readonly property string monthTitle: {
        const names = [
            "January", "February", "March", "April", "May", "June",
            "July", "August", "September", "October", "November", "December"
        ];
        return names[viewMonth] + " " + viewYear;
    }

    readonly property var calendarCells: {
        let first = new Date(viewYear, viewMonth, 1);
        let startOffset = (first.getDay() + 6) % 7; // Monday-start
        let gridStart = new Date(viewYear, viewMonth, 1 - startOffset);
        let today = dashboardWindow.todayIso;
        let calMap = ScreenTimeService.calendarDays || ({});
        let liveToday = Number(ScreenTimeService.todayTotalSeconds || 0);

        let cells = [];
        for (let i = 0; i < 42; i++) {
            let d = new Date(gridStart.getFullYear(), gridStart.getMonth(), gridStart.getDate() + i);
            let iso = ScreenTimeService.toIsoDate(d);
            let secs = Number(calMap[iso] || 0);
            if (iso === today) {
                secs = Math.max(secs, liveToday);
            }
            cells.push({
                iso: iso,
                dayNum: d.getDate(),
                year: d.getFullYear(),
                month: d.getMonth(),
                inMonth: d.getMonth() === viewMonth,
                isToday: iso === today,
                isFuture: iso > today,
                seconds: secs,
                label: ScreenTimeService.formatCalendarCompact(secs),
                intensity: Math.min(1.0, secs / (8 * 3600))
            });
        }
        return cells;
    }

    function refreshCalendarGrid(): void {
        let cells = calendarCells;
        if (cells.length === 42) {
            ScreenTimeService.loadCalendar(cells[0].iso, cells[41].iso);
        }
    }

    function syncCalendarMonthToIso(iso): void {
        let d = ScreenTimeService.parseIsoDate(iso);
        if (!d) return;
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    function prevMonth(): void {
        if (viewMonth === 0) {
            viewMonth = 11;
            viewYear -= 1;
        } else {
            viewMonth -= 1;
        }
        refreshCalendarGrid();
    }

    function nextMonth(): void {
        if (viewMonth === 11) {
            viewMonth = 0;
            viewYear += 1;
        } else {
            viewMonth += 1;
        }
        refreshCalendarGrid();
    }

    function goToday(): void {
        let today = ScreenTimeService.dateIso(0);
        syncCalendarMonthToIso(today);
        ScreenTimeService.selectDate(today);
        refreshCalendarGrid();
    }

    function selectCalendarDay(cell): void {
        if (!cell || cell.isFuture) return;
        if (cell.year !== viewYear || cell.month !== viewMonth) {
            viewYear = cell.year;
            viewMonth = cell.month;
            refreshCalendarGrid();
        }
        ScreenTimeService.selectDate(cell.iso);
    }

    function stepSelectedDay(delta): void {
        let baseIso = ScreenTimeService.rangePreset === "day"
            ? (ScreenTimeService.selectedDate || todayIso)
            : todayIso;
        let nextIso = ScreenTimeService.shiftIsoDate(baseIso, delta);
        if (nextIso > todayIso) return;
        syncCalendarMonthToIso(nextIso);
        ScreenTimeService.selectDate(nextIso);
        refreshCalendarGrid();
    }

    // Manual Rule Form state (Flow B)
    property string formMatchClass: "*"
    property string formMatchField: "title"
    property string formPattern: ""
    property string formCustomLabel: ""

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    layer: WlrLayer.Overlay
    exclusiveZone: -1
    keyboardFocus: WlrKeyboardFocus.Exclusive
    namespace: "rushell-backdrop-screentime"
    color: "transparent"
    visible: isOpen
    screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null

    function open(): void {
        closeTimer.stop();
        ScreenTimeService.statusMessage = "";
        isOpen = true;
        contentVisible = true;
        if (ScreenTimeService.rangePreset === "day") {
            syncCalendarMonthToIso(ScreenTimeService.selectedDate || todayIso);
        } else {
            syncCalendarMonthToIso(todayIso);
        }
        ScreenTimeService.refreshToday();
        ScreenTimeService.loadDashboard();
        refreshCalendarGrid();
        focusScope.forceActiveFocus();
    }

    function close(): void {
        if (!isOpen) return;
        contentVisible = false;
        showRuleForm = false;
        closeTimer.restart();
    }

    function toggle(): void {
        if (isOpen && contentVisible) {
            close();
        } else {
            open();
        }
    }

    function submitManualRule(): void {
        let pat = patternInput.text.trim();
        let lbl = labelInput.text.trim() || pat;
        let mc = classInput.text.trim() || "*";
        if (!pat) {
            ScreenTimeService.statusIsError = true;
            ScreenTimeService.statusMessage = "Enter a pattern to match (e.g. YouTube)";
            return;
        }
        ScreenTimeService.addRule(mc, dashboardWindow.formMatchField, pat, lbl);
        patternInput.text = "";
        labelInput.text = "";
    }

    Timer {
        id: closeTimer
        interval: 200
        repeat: false
        onTriggered: dashboardWindow.isOpen = false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.03, 0.03, 0.05, 0.60)
        opacity: dashboardWindow.contentVisible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            onClicked: dashboardWindow.close()
        }

        FocusScope {
            id: focusScope
            anchors.fill: parent
            focus: true

            Keys.onEscapePressed: (event) => {
                if (dashboardWindow.showRuleForm) {
                    dashboardWindow.showRuleForm = false;
                } else {
                    dashboardWindow.close();
                }
                event.accepted = true;
            }

            Rectangle {
                id: card
                width: Math.min(1040, parent.width - 64)
                height: Math.min(760, parent.height - 64)
                anchors.centerIn: parent
                radius: 22
                color: Qt.rgba(0.09, 0.09, 0.12, 0.78)
                border.color: Qt.rgba(1, 1, 1, 0.16)
                border.width: 1
                scale: dashboardWindow.contentVisible ? 1.0 : 0.95
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: parent.radius - 1
                    color: "transparent"
                    border.color: Qt.rgba(1, 1, 1, 0.05)
                    border.width: 1
                }

                MouseArea {
                    anchors.fill: parent
                }

                ColumnLayout {
                    anchors {
                        fill: parent
                        margins: 22
                    }
                    spacing: 12

                    // Top Header + Controls
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: 12
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰔟"
                                font.family: Theme.fontFamily
                                font.pixelSize: 20
                                color: Theme.accent
                            }
                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Screen Time Dashboard"
                                font.family: Theme.fontFamily
                                font.pixelSize: 17
                                font.bold: true
                                color: Theme.textPrimary
                            }

                            Text {
                                text: ScreenTimeService.rangePreset === "7d"
                                    ? ("7-Day Aggregate: " + ScreenTimeService.formatDuration(ScreenTimeService.dashboardTotalSeconds) +
                                       " · " + ScreenTimeService.startDate + " to " + ScreenTimeService.endDate)
                                    : (ScreenTimeService.rangePreset === "30d"
                                        ? ("30-Day Aggregate: " + ScreenTimeService.formatDuration(ScreenTimeService.dashboardTotalSeconds) +
                                           " · " + ScreenTimeService.startDate + " to " + ScreenTimeService.endDate)
                                        : ((ScreenTimeService.selectedDate === dashboardWindow.todayIso
                                                ? "Today"
                                                : ScreenTimeService.formatReadableDate(ScreenTimeService.selectedDate)) +
                                           " · " + ScreenTimeService.formatDuration(ScreenTimeService.dashboardTotalSeconds)))
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.textMuted
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Separate Aggregate Buttons (7 Days / 30 Days)
                        RowLayout {
                            spacing: 6

                            Text {
                                text: "Aggregate:"
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                color: Theme.textMuted
                            }

                            Repeater {
                                model: [
                                    { id: "7d", label: "7 Days" },
                                    { id: "30d", label: "30 Days" }
                                ]

                                delegate: Rectangle {
                                    id: aggBtn
                                    required property var modelData
                                    readonly property bool active: ScreenTimeService.rangePreset === modelData.id

                                    implicitWidth: aggLbl.implicitWidth + 18
                                    implicitHeight: 34
                                    radius: 10
                                    color: active
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                                        : (aggMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                                    border.color: active
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                                        : Qt.rgba(1, 1, 1, 0.12)
                                    border.width: 1

                                    Text {
                                        id: aggLbl
                                        anchors.centerIn: parent
                                        text: aggBtn.modelData.label
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.bold: aggBtn.active
                                        color: aggBtn.active ? Theme.accent : Theme.textSecondary
                                    }

                                    MouseArea {
                                        id: aggMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (aggBtn.active) {
                                                ScreenTimeService.selectDate(ScreenTimeService.selectedDate || dashboardWindow.todayIso);
                                            } else {
                                                ScreenTimeService.setRangePreset(aggBtn.modelData.id);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Flow B: Toggle Manual "Add Rule" Form
                        Rectangle {
                            implicitWidth: addRuleBtnRow.implicitWidth + 16
                            implicitHeight: 34
                            radius: 10
                            color: dashboardWindow.showRuleForm
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.24)
                                : (addRuleBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.05))
                            border.color: dashboardWindow.showRuleForm
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                                : Qt.rgba(1, 1, 1, 0.12)
                            border.width: 1

                            RowLayout {
                                id: addRuleBtnRow
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "󰐕"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 14
                                    color: Theme.accent
                                }

                                Text {
                                    text: "Add Rule (" + ScreenTimeService.dashboardRules.length + ")"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.bold: true
                                    color: dashboardWindow.showRuleForm ? Theme.accent : Theme.textPrimary
                                }
                            }

                            MouseArea {
                                id: addRuleBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dashboardWindow.showRuleForm = !dashboardWindow.showRuleForm;
                                    if (dashboardWindow.showRuleForm) {
                                        patternInput.forceActiveFocus();
                                    }
                                }
                            }
                        }

                        // Refresh button
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: 10
                            color: refreshMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                            border.color: Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰑐"
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                                color: Theme.textPrimary
                            }

                            MouseArea {
                                id: refreshMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ScreenTimeService.refreshToday();
                                    ScreenTimeService.loadDashboard();
                                    dashboardWindow.refreshCalendarGrid();
                                }
                            }
                        }

                        // Close button
                        Rectangle {
                            implicitWidth: 34
                            implicitHeight: 34
                            radius: 10
                            color: closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.05)
                            border.color: Qt.rgba(1, 1, 1, 0.10)
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 12
                                color: Theme.textPrimary
                            }

                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dashboardWindow.close()
                            }
                        }
                    }

                    // Flow B: Collapsible Manual Custom Rule Form + Active Rules List
                    Rectangle {
                        Layout.fillWidth: true
                        visible: dashboardWindow.showRuleForm
                        implicitHeight: ruleFormCol.implicitHeight + 24
                        radius: 14
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                        border.width: 1

                        ColumnLayout {
                            id: ruleFormCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: 12
                            }
                            spacing: 10

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: "Create Split Rule"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeNormal
                                    font.bold: true
                                    color: Theme.textPrimary
                                }

                                Text {
                                    text: "Promote matching windows/PWAs/terminal titles to their own top-level row"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.textMuted
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10

                                // match_class
                                ColumnLayout {
                                    Layout.preferredWidth: 140
                                    spacing: 4

                                    Text {
                                        text: "Match Class (* = any)"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        radius: 8
                                        color: Qt.rgba(0, 0, 0, 0.28)
                                        border.color: classInput.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                        border.width: 1

                                        TextInput {
                                            id: classInput
                                            anchors {
                                                fill: parent
                                                leftMargin: 10
                                                rightMargin: 10
                                            }
                                            verticalAlignment: TextInput.AlignVCenter
                                            text: "*"
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSizeSmall
                                            selectByMouse: true
                                            clip: true
                                        }
                                    }
                                }

                                // match_field
                                ColumnLayout {
                                    Layout.preferredWidth: 185
                                    spacing: 4

                                    Text {
                                        text: "Match Field"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        radius: 8
                                        color: Qt.rgba(0, 0, 0, 0.28)
                                        border.color: Qt.rgba(1, 1, 1, 0.14)
                                        border.width: 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 3
                                            spacing: 3

                                            Rectangle {
                                                readonly property bool active: dashboardWindow.formMatchField === "title"
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 6
                                                color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28) : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "title"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.bold: parent.active
                                                    color: parent.active ? Theme.accent : Theme.textSecondary
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: dashboardWindow.formMatchField = "title"
                                                }
                                            }

                                            Rectangle {
                                                readonly property bool active: dashboardWindow.formMatchField === "initial_title"
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: 6
                                                color: active ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28) : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "initial_title"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.bold: parent.active
                                                    color: parent.active ? Theme.accent : Theme.textSecondary
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: dashboardWindow.formMatchField = "initial_title"
                                                }
                                            }
                                        }
                                    }
                                }

                                // pattern
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Text {
                                        text: "Pattern (substring)"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        radius: 8
                                        color: Qt.rgba(0, 0, 0, 0.28)
                                        border.color: patternInput.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                        border.width: 1

                                        TextInput {
                                            id: patternInput
                                            anchors {
                                                fill: parent
                                                leftMargin: 10
                                                rightMargin: 10
                                            }
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSizeSmall
                                            selectByMouse: true
                                            clip: true
                                            Keys.onReturnPressed: dashboardWindow.submitManualRule()

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: !patternInput.text
                                                text: "e.g. YouTube or nvim"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSizeSmall
                                                color: Theme.textMuted
                                            }
                                        }
                                    }
                                }

                                // custom_label
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Text {
                                        text: "Custom Label"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 32
                                        radius: 8
                                        color: Qt.rgba(0, 0, 0, 0.28)
                                        border.color: labelInput.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.14)
                                        border.width: 1

                                        TextInput {
                                            id: labelInput
                                            anchors {
                                                fill: parent
                                                leftMargin: 10
                                                rightMargin: 10
                                            }
                                            verticalAlignment: TextInput.AlignVCenter
                                            color: Theme.textPrimary
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSizeSmall
                                            selectByMouse: true
                                            clip: true
                                            Keys.onReturnPressed: dashboardWindow.submitManualRule()

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: !labelInput.text
                                                text: "e.g. YouTube"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSizeSmall
                                                color: Theme.textMuted
                                            }
                                        }
                                    }
                                }

                                // Save Rule Button
                                Rectangle {
                                    Layout.alignment: Qt.AlignBottom
                                    implicitWidth: saveRuleLbl.implicitWidth + 24
                                    implicitHeight: 32
                                    radius: 8
                                    color: saveRuleMouse.containsMouse
                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.34)
                                        : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                    border.color: Theme.accent
                                    border.width: 1

                                    Text {
                                        id: saveRuleLbl
                                        anchors.centerIn: parent
                                        text: "Save Rule"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.bold: true
                                        color: Theme.accent
                                    }

                                    MouseArea {
                                        id: saveRuleMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dashboardWindow.submitManualRule()
                                    }
                                }
                            }

                            // Active Split Rules List
                            ColumnLayout {
                                Layout.fillWidth: true
                                visible: ScreenTimeService.dashboardRules.length > 0
                                spacing: 4

                                Text {
                                    text: "Active Split Rules"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.textMuted
                                }

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Repeater {
                                        model: ScreenTimeService.dashboardRules

                                        delegate: Rectangle {
                                            id: ruleChip
                                            required property var modelData

                                            implicitWidth: chipRow.implicitWidth + 14
                                            implicitHeight: 26
                                            radius: 8
                                            color: Qt.rgba(1, 1, 1, 0.06)
                                            border.color: Qt.rgba(1, 1, 1, 0.12)
                                            border.width: 1

                                            RowLayout {
                                                id: chipRow
                                                anchors.centerIn: parent
                                                spacing: 6

                                                Text {
                                                    text: ruleChip.modelData.custom_label
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    color: Theme.accent
                                                }

                                                Text {
                                                    text: "(" + ruleChip.modelData.match_class + " · " +
                                                          ruleChip.modelData.match_field + " ~ \"" +
                                                          ruleChip.modelData.pattern + "\")"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 10
                                                    color: Theme.textMuted
                                                }

                                                Text {
                                                    text: "✕"
                                                    font.pixelSize: 10
                                                    color: "#F87171"

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: ScreenTimeService.deleteRule(ruleChip.modelData.id)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Feedback Banner
                    Rectangle {
                        Layout.fillWidth: true
                        visible: ScreenTimeService.statusMessage.length > 0
                        implicitHeight: 32
                        radius: 10
                        color: ScreenTimeService.statusIsError
                            ? Qt.rgba(0.97, 0.44, 0.44, 0.16)
                            : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.14)
                        border.color: ScreenTimeService.statusIsError
                            ? Qt.rgba(0.97, 0.44, 0.44, 0.45)
                            : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.35)
                        border.width: 1

                        RowLayout {
                            anchors {
                                fill: parent
                                leftMargin: 12
                                rightMargin: 10
                            }

                            Text {
                                Layout.fillWidth: true
                                text: ScreenTimeService.statusMessage
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSmall
                                color: ScreenTimeService.statusIsError ? "#FCA5A5" : Theme.green
                            }

                            Text {
                                text: "✕"
                                font.pixelSize: 10
                                color: ScreenTimeService.statusIsError ? "#FCA5A5" : Theme.green
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ScreenTimeService.statusMessage = ""
                                }
                            }
                        }
                    }

                    // Main Split Body: Calendar (Left) + Day/Aggregate Breakdown (Right)
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 14

                        // Left Column: Per-Day Calendar Viewer
                        Rectangle {
                            id: calendarCard
                            Layout.preferredWidth: 368
                            Layout.fillHeight: true
                            radius: 14
                            color: Qt.rgba(1, 1, 1, 0.04)
                            border.color: Qt.rgba(1, 1, 1, 0.09)
                            border.width: 1

                            ColumnLayout {
                                anchors {
                                    fill: parent
                                    margins: 14
                                }
                                spacing: 10

                                // Month Navigation Header
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        radius: 8
                                        color: prevMonthMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                        border.color: Qt.rgba(1, 1, 1, 0.10)
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "‹"
                                            font.pixelSize: 16
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: prevMonthMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashboardWindow.prevMonth()
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: dashboardWindow.monthTitle
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 14
                                        font.bold: true
                                        color: Theme.textPrimary
                                    }

                                    Rectangle {
                                        implicitWidth: todayBtnLbl.implicitWidth + 14
                                        implicitHeight: 26
                                        radius: 8
                                        color: (ScreenTimeService.rangePreset === "day" && ScreenTimeService.selectedDate === dashboardWindow.todayIso)
                                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                            : (todayBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05))
                                        border.color: (ScreenTimeService.rangePreset === "day" && ScreenTimeService.selectedDate === dashboardWindow.todayIso)
                                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
                                            : Qt.rgba(1, 1, 1, 0.10)
                                        border.width: 1

                                        Text {
                                            id: todayBtnLbl
                                            anchors.centerIn: parent
                                            text: "Today"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                            color: Theme.accent
                                        }

                                        MouseArea {
                                            id: todayBtnMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashboardWindow.goToday()
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: 28
                                        implicitHeight: 28
                                        radius: 8
                                        color: nextMonthMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                        border.color: Qt.rgba(1, 1, 1, 0.10)
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "›"
                                            font.pixelSize: 16
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }

                                        MouseArea {
                                            id: nextMonthMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashboardWindow.nextMonth()
                                        }
                                    }
                                }

                                // Weekday Labels
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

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

                                // 6x7 Month Calendar Grid
                                GridLayout {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    columns: 7
                                    rowSpacing: 5
                                    columnSpacing: 4

                                    Repeater {
                                        model: dashboardWindow.calendarCells

                                        delegate: Rectangle {
                                            id: calCell
                                            required property var modelData

                                            readonly property bool isSelectedDay: ScreenTimeService.rangePreset === "day"
                                                && modelData.iso === ScreenTimeService.selectedDate
                                            readonly property bool inAggregateRange: ScreenTimeService.rangePreset !== "day"
                                                && modelData.iso >= ScreenTimeService.startDate
                                                && modelData.iso <= ScreenTimeService.endDate

                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.minimumHeight: 50
                                            radius: 9
                                            color: isSelectedDay
                                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.26)
                                                : (inAggregateRange
                                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12)
                                                    : (!modelData.isFuture && cellMouse.containsMouse
                                                        ? Qt.rgba(1, 1, 1, 0.09)
                                                        : (modelData.seconds > 0
                                                            ? Qt.rgba(1, 1, 1, 0.04)
                                                            : "transparent")))
                                            border.color: isSelectedDay
                                                ? Theme.accent
                                                : (inAggregateRange
                                                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                                                    : (modelData.isToday
                                                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                                                        : "transparent"))
                                            border.width: isSelectedDay ? 1.5 : 1
                                            opacity: modelData.isFuture
                                                ? 0.28
                                                : (modelData.inMonth ? 1.0 : 0.45)

                                            ColumnLayout {
                                                anchors {
                                                    fill: parent
                                                    topMargin: 5
                                                    bottomMargin: 5
                                                    leftMargin: 3
                                                    rightMargin: 3
                                                }
                                                spacing: 2

                                                Text {
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: calCell.modelData.dayNum
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    font.weight: (calCell.isSelectedDay || calCell.modelData.isToday) ? Font.Bold : Font.Medium
                                                    color: calCell.isSelectedDay
                                                        ? Theme.accent
                                                        : (calCell.modelData.isToday ? Theme.accent : Theme.textPrimary)
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    Layout.alignment: Qt.AlignHCenter
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: calCell.modelData.label
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    font.weight: calCell.isSelectedDay ? Font.Bold : Font.Normal
                                                    color: calCell.isSelectedDay ? Theme.textPrimary : Theme.textSecondary
                                                    visible: calCell.modelData.seconds > 0
                                                }

                                                Item {
                                                    Layout.fillHeight: true
                                                }

                                                // Subtle activity intensity bar at bottom of day cell
                                                Rectangle {
                                                    Layout.fillWidth: true
                                                    Layout.leftMargin: 4
                                                    Layout.rightMargin: 4
                                                    implicitHeight: 3
                                                    radius: 1.5
                                                    color: Qt.rgba(1, 1, 1, 0.07)
                                                    visible: calCell.modelData.seconds > 0

                                                    Rectangle {
                                                        width: Math.max(4, parent.width * calCell.modelData.intensity)
                                                        height: parent.height
                                                        radius: parent.radius
                                                        color: Theme.accent
                                                        opacity: calCell.isSelectedDay ? 1.0 : 0.72
                                                    }
                                                }
                                            }

                                            MouseArea {
                                                id: cellMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: !calCell.modelData.isFuture
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: dashboardWindow.selectCalendarDay(calCell.modelData)
                                            }
                                        }
                                    }
                                }

                                // Day Stepper Footer
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        implicitWidth: 64
                                        implicitHeight: 28
                                        radius: 8
                                        color: prevDayMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                        border.color: Qt.rgba(1, 1, 1, 0.10)
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "‹ Prev"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: prevDayMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: dashboardWindow.stepSelectedDay(-1)
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                        text: ScreenTimeService.rangePreset === "day"
                                            ? ScreenTimeService.formatReadableDate(ScreenTimeService.selectedDate)
                                            : "Click any day to inspect"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 11
                                        color: Theme.textMuted
                                    }

                                    Rectangle {
                                        readonly property bool canStepNext: ScreenTimeService.rangePreset !== "day"
                                            || (ScreenTimeService.selectedDate < dashboardWindow.todayIso)

                                        implicitWidth: 64
                                        implicitHeight: 28
                                        radius: 8
                                        opacity: canStepNext ? 1.0 : 0.35
                                        color: (canStepNext && nextDayMouse.containsMouse) ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.05)
                                        border.color: Qt.rgba(1, 1, 1, 0.10)
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Next ›"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
                                            color: Theme.textSecondary
                                        }

                                        MouseArea {
                                            id: nextDayMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            enabled: parent.canStepNext
                                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                            onClicked: dashboardWindow.stepSelectedDay(1)
                                        }
                                    }
                                }
                            }
                        }

                        // Right Column: Selected Day / Aggregate Breakdown
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 12

                            // Range / Day Stacked Bar Overview
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: summaryInner.implicitHeight + 18
                                radius: 14
                                color: Qt.rgba(1, 1, 1, 0.04)
                                border.color: Qt.rgba(1, 1, 1, 0.09)
                                border.width: 1

                                ColumnLayout {
                                    id: summaryInner
                                    anchors {
                                        top: parent.top
                                        left: parent.left
                                        right: parent.right
                                        margins: 10
                                    }
                                    spacing: 8

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        Rectangle {
                                            implicitWidth: viewBadgeLbl.implicitWidth + 12
                                            implicitHeight: viewBadgeLbl.implicitHeight + 4
                                            radius: 6
                                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                                            border.width: 1

                                            Text {
                                                id: viewBadgeLbl
                                                anchors.centerIn: parent
                                                text: ScreenTimeService.rangePreset === "7d"
                                                    ? "7-Day Aggregate"
                                                    : (ScreenTimeService.rangePreset === "30d"
                                                        ? "30-Day Aggregate"
                                                        : (ScreenTimeService.selectedDate === dashboardWindow.todayIso ? "Today" : "Daily View"))
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.accent
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: ScreenTimeService.rangePreset === "day"
                                                ? ScreenTimeService.formatReadableDate(ScreenTimeService.selectedDate)
                                                : (ScreenTimeService.startDate + " to " + ScreenTimeService.endDate)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                            font.weight: Font.DemiBold
                                            color: Theme.textPrimary
                                        }

                                        Text {
                                            text: ScreenTimeService.formatDuration(ScreenTimeService.dashboardTotalSeconds)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: Theme.textPrimary
                                        }
                                    }

                                    Rectangle {
                                        id: rangeBar
                                        Layout.fillWidth: true
                                        implicitHeight: 14
                                        radius: 7
                                        color: Qt.rgba(1, 1, 1, 0.06)
                                        clip: true

                                        Row {
                                            anchors.fill: parent
                                            spacing: 2

                                            Repeater {
                                                model: ScreenTimeService.dashboardGroups

                                                delegate: Rectangle {
                                                    id: barSeg
                                                    required property var modelData
                                                    readonly property int count: ScreenTimeService.dashboardGroups.length
                                                    readonly property real usableW: Math.max(0, rangeBar.width - Math.max(0, count - 1) * 2)
                                                    readonly property real share: ScreenTimeService.dashboardTotalSeconds > 0
                                                        ? (modelData.total_duration / ScreenTimeService.dashboardTotalSeconds)
                                                        : 0

                                                    width: Math.max(4, share * usableW)
                                                    height: rangeBar.height
                                                    radius: 4
                                                    color: modelData.color || Theme.accent
                                                    opacity: (dashboardWindow.hoveredBarGroup === "" || dashboardWindow.hoveredBarGroup === modelData.name) ? 1.0 : 0.45
                                                    Behavior on opacity { NumberAnimation { duration: 120 } }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        onEntered: {
                                                            dashboardWindow.hoveredBarGroup = barSeg.modelData.name;
                                                            dashboardWindow.hoveredBarDetail = barSeg.modelData.name + " — " +
                                                                ScreenTimeService.formatDuration(barSeg.modelData.total_duration) +
                                                                " (" + barSeg.modelData.percent + "%)";
                                                        }
                                                        onExited: {
                                                            if (dashboardWindow.hoveredBarGroup === barSeg.modelData.name) {
                                                                dashboardWindow.hoveredBarGroup = "";
                                                                dashboardWindow.hoveredBarDetail = "";
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: dashboardWindow.hoveredBarDetail.length > 0
                                            ? dashboardWindow.hoveredBarDetail
                                            : "Apps under 10m are grouped into Others · Expand any app to inspect or Promote items"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        color: dashboardWindow.hoveredBarDetail.length > 0 ? Theme.textPrimary : Theme.textMuted
                                    }
                                }
                            }

                            // Dynamic Two-Level Tree List
                            ListView {
                                id: groupListView
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true
                                spacing: 10
                                model: ScreenTimeService.dashboardGroups

                                delegate: Rectangle {
                                    id: groupBox
                                    required property var modelData
                                    required property int index

                                    property bool expanded: groupBox.index === 0

                                    width: groupListView.width
                                    implicitHeight: groupCol.implicitHeight + 18
                                    radius: 14
                                    color: Qt.rgba(1, 1, 1, 0.04)
                                    border.color: groupBox.expanded
                                        ? Qt.rgba(1, 1, 1, 0.16)
                                        : Qt.rgba(1, 1, 1, 0.08)
                                    border.width: 1

                                    ColumnLayout {
                                        id: groupCol
                                        anchors {
                                            top: parent.top
                                            left: parent.left
                                            right: parent.right
                                            margins: 10
                                        }
                                        spacing: 8

                                        // Top-Level Row Header
                                        Item {
                                            Layout.fillWidth: true
                                            implicitHeight: groupHeaderRow.implicitHeight + 4

                                            RowLayout {
                                                id: groupHeaderRow
                                                anchors {
                                                    fill: parent
                                                    leftMargin: 4
                                                    rightMargin: 4
                                                }
                                                spacing: 10

                                                MouseArea {
                                                    Layout.fillWidth: true
                                                    implicitHeight: leftGroupMeta.implicitHeight
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: groupBox.expanded = !groupBox.expanded

                                                    RowLayout {
                                                        id: leftGroupMeta
                                                        anchors.fill: parent
                                                        spacing: 10

                                                        Rectangle {
                                                            Layout.preferredWidth: 11
                                                            Layout.preferredHeight: 11
                                                            radius: 6
                                                            color: groupBox.modelData.color || Theme.accent
                                                        }

                                                        Text {
                                                            elide: Text.ElideRight
                                                            text: groupBox.modelData.name || "Unknown"
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: 14
                                                            font.bold: true
                                                            color: groupBox.modelData.is_others ? Theme.textSecondary : Theme.textPrimary
                                                        }

                                                        Rectangle {
                                                            visible: Boolean(groupBox.modelData.is_promoted)
                                                            implicitWidth: promoBadgeLbl.implicitWidth + 10
                                                            implicitHeight: promoBadgeLbl.implicitHeight + 4
                                                            radius: 6
                                                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                                                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
                                                            border.width: 1

                                                            Text {
                                                                id: promoBadgeLbl
                                                                anchors.centerIn: parent
                                                                text: "Promoted"
                                                                font.family: Theme.fontFamily
                                                                font.pixelSize: 9
                                                                font.bold: true
                                                                color: Theme.accent
                                                            }
                                                        }

                                                        Rectangle {
                                                            visible: Boolean(groupBox.modelData.is_others)
                                                            implicitWidth: othersBadgeLbl.implicitWidth + 10
                                                            implicitHeight: othersBadgeLbl.implicitHeight + 4
                                                            radius: 6
                                                            color: Qt.rgba(1, 1, 1, 0.08)

                                                            Text {
                                                                id: othersBadgeLbl
                                                                anchors.centerIn: parent
                                                                text: "< 10m (" + (groupBox.modelData.children || []).length + ")"
                                                                font.family: Theme.fontFamily
                                                                font.pixelSize: 9
                                                                color: Theme.textMuted
                                                            }
                                                        }

                                                        Item { Layout.fillWidth: true }
                                                    }
                                                }

                                                // Unpromote button on promoted top-level rows
                                                Rectangle {
                                                    visible: Boolean(groupBox.modelData.is_promoted && groupBox.modelData.rule_id > 0)
                                                    implicitWidth: unpromoLbl.implicitWidth + 14
                                                    implicitHeight: 24
                                                    radius: 6
                                                    color: unpromoMouse.containsMouse
                                                        ? Qt.rgba(0.97, 0.44, 0.44, 0.24)
                                                        : Qt.rgba(0.97, 0.44, 0.44, 0.12)
                                                    border.color: Qt.rgba(0.97, 0.44, 0.44, 0.40)
                                                    border.width: 1

                                                    Text {
                                                        id: unpromoLbl
                                                        anchors.centerIn: parent
                                                        text: "Unpromote"
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: 10
                                                        font.bold: true
                                                        color: "#FCA5A5"
                                                    }

                                                    MouseArea {
                                                        id: unpromoMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: ScreenTimeService.deleteRule(groupBox.modelData.rule_id)
                                                    }
                                                }

                                                Text {
                                                    text: groupBox.modelData.percent + "%"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    color: Theme.textMuted
                                                }

                                                Text {
                                                    Layout.preferredWidth: 68
                                                    horizontalAlignment: Text.AlignRight
                                                    text: ScreenTimeService.formatDuration(groupBox.modelData.total_duration)
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 14
                                                    font.bold: true
                                                    color: Theme.textPrimary
                                                }

                                                Text {
                                                    text: groupBox.expanded ? "󰅀" : "󰅂"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 14
                                                    color: Theme.textMuted

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: groupBox.expanded = !groupBox.expanded
                                                    }
                                                }
                                            }
                                        }

                                        // Level-2 Expandable Children
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.leftMargin: 20
                                            Layout.rightMargin: 4
                                            spacing: 4
                                            visible: groupBox.expanded && (groupBox.modelData.children || []).length > 0

                                            Repeater {
                                                model: groupBox.modelData.children || []

                                                delegate: Rectangle {
                                                    id: childRow
                                                    required property var modelData

                                                    Layout.fillWidth: true
                                                    implicitHeight: 28
                                                    radius: 7
                                                    color: childMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(1, 1, 1, 0.025)

                                                    MouseArea {
                                                        id: childMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                    }

                                                    RowLayout {
                                                        anchors {
                                                            fill: parent
                                                            leftMargin: 10
                                                            rightMargin: 8
                                                        }
                                                        spacing: 8

                                                        Text {
                                                            text: "•"
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: 12
                                                            color: groupBox.modelData.color || Theme.accent
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            elide: Text.ElideRight
                                                            text: childRow.modelData.name
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Theme.fontSizeSmall
                                                            color: Theme.textSecondary
                                                        }

                                                        // Flow A: One-Click "Promote" button
                                                        Rectangle {
                                                            visible: Boolean(childRow.modelData.can_promote)
                                                            implicitWidth: promoBtnLbl.implicitWidth + 12
                                                            implicitHeight: 20
                                                            radius: 5
                                                            color: promoBtnMouse.containsMouse
                                                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
                                                                : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                                                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.40)
                                                            border.width: 1

                                                            Text {
                                                                id: promoBtnLbl
                                                                anchors.centerIn: parent
                                                                text: "Promote"
                                                                font.family: Theme.fontFamily
                                                                font.pixelSize: 10
                                                                font.bold: true
                                                                color: Theme.accent
                                                            }

                                                            MouseArea {
                                                                id: promoBtnMouse
                                                                anchors.fill: parent
                                                                hoverEnabled: true
                                                                cursorShape: Qt.PointingHandCursor
                                                                onClicked: ScreenTimeService.addRule(
                                                                    childRow.modelData.match_class,
                                                                    "title",
                                                                    childRow.modelData.pattern,
                                                                    childRow.modelData.name
                                                                )
                                                            }
                                                        }

                                                        Text {
                                                            text: childRow.modelData.percent + "%"
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: 10
                                                            color: Theme.textMuted
                                                        }

                                                        Text {
                                                            Layout.preferredWidth: 58
                                                            horizontalAlignment: Text.AlignRight
                                                            text: ScreenTimeService.formatDuration(childRow.modelData.duration)
                                                            font.family: Theme.fontFamily
                                                            font.pixelSize: Theme.fontSizeSmall
                                                            color: Theme.textPrimary
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !ScreenTimeService.dashboardLoading && ScreenTimeService.dashboardGroups.length === 0
                                    text: ScreenTimeService.rangePreset === "day"
                                        ? ("No screen time recorded for " + ScreenTimeService.selectedDate + ".")
                                        : "No screen time recorded for this date range yet.\nStart screentime_daemon.py via Hyprland exec-once."
                                    horizontalAlignment: Text.AlignHCenter
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeNormal
                                    color: Theme.textMuted
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
