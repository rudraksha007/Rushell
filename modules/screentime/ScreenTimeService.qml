pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: service

    readonly property string daemonScript: Qt.resolvedUrl("screentime_daemon.py").toString().replace(/^file:\/\//, "")

    // Today's live HUD summary (includes active unsaved session)
    property int todayTotalSeconds: 0
    property var todayGroups: []
    property string formattedToday: formatCompact(todayTotalSeconds)
    property bool isLocked: false

    // Dashboard date-range state & dynamic two-level tree
    property string rangePreset: "day" // "day" | "7d" | "30d"
    property string _lastToday: dateIso(0)
    property string selectedDate: dateIso(0)
    property string startDate: dateIso(0)
    property string endDate: dateIso(0)
    property int dashboardTotalSeconds: 0
    property var dashboardGroups: []
    property var dashboardRules: []
    property bool dashboardLoading: false
    property var calendarDays: ({})
    property string calendarStartDate: ""
    property string calendarEndDate: ""
    property bool calendarLoading: false
    property string statusMessage: ""
    property bool statusIsError: false
    property string pendingRuleActionMsg: ""

    function toIsoDate(d) {
        let y = d.getFullYear();
        let m = String(d.getMonth() + 1).padStart(2, "0");
        let day = String(d.getDate()).padStart(2, "0");
        return y + "-" + m + "-" + day;
    }

    function dateIso(daysOffset) {
        let d = new Date();
        d.setDate(d.getDate() + (daysOffset || 0));
        return toIsoDate(d);
    }

    function parseIsoDate(iso) {
        let parts = String(iso || "").split("-");
        if (parts.length !== 3) return null;
        let y = parseInt(parts[0], 10);
        let m = parseInt(parts[1], 10);
        let day = parseInt(parts[2], 10);
        if (isNaN(y) || isNaN(m) || isNaN(day)) return null;
        return new Date(y, m - 1, day);
    }

    function shiftIsoDate(iso, deltaDays) {
        let d = parseIsoDate(iso) || new Date();
        d.setDate(d.getDate() + (deltaDays || 0));
        return toIsoDate(d);
    }

    function formatReadableDate(iso) {
        let d = parseIsoDate(iso);
        if (!d) return iso || "";
        return Qt.formatDate(d, "ddd, MMM d, yyyy");
    }

    function formatCalendarCompact(secs) {
        let s = Math.max(0, Math.floor(secs || 0));
        if (s <= 0) return "";
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (h > 0) return h + "h" + (m > 0 ? (m + "m") : "");
        if (m > 0) return m + "m";
        return "<1m";
    }

    function formatCompact(secs) {
        let s = Math.max(0, Math.floor(secs || 0));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        if (h > 0) return h + "h " + m + "m";
        if (m > 0) return m + "m";
        return s + "s";
    }

    function formatDuration(secs) {
        let s = Math.max(0, Math.floor(secs || 0));
        let h = Math.floor(s / 3600);
        let m = Math.floor((s % 3600) / 60);
        let rem = s % 60;
        if (h > 0) return h + "h " + m + "m";
        if (m > 0) return m + "m " + rem + "s";
        return rem + "s";
    }

    function applyTodayPayload(data) {
        if (!data || data.error) return;
        todayTotalSeconds = data.total_seconds || 0;
        todayGroups = data.groups || [];
    }

    function applyStatsPayload(data) {
        if (!data) return;
        if (data.error) {
            statusIsError = true;
            statusMessage = String(data.error);
            return;
        }
        dashboardTotalSeconds = data.total_seconds || 0;
        dashboardGroups = data.groups || [];
        dashboardRules = data.rules || [];
        if (data.today) {
            applyTodayPayload(data.today);
        }
    }

    function refreshToday() {
        if (!todayProc.running) {
            todayProc.running = true;
        }
    }

    function selectDate(iso) {
        let target = (iso || "").trim() || dateIso(0);
        selectedDate = target;
        rangePreset = "day";
        startDate = target;
        endDate = target;
        loadDashboard();
    }

    function setRangePreset(preset) {
        if (preset === "7d") {
            rangePreset = "7d";
            startDate = dateIso(-6);
            endDate = dateIso(0);
        } else if (preset === "30d") {
            rangePreset = "30d";
            startDate = dateIso(-29);
            endDate = dateIso(0);
        } else {
            if (preset === "today") {
                selectedDate = dateIso(0);
            }
            if (!selectedDate) {
                selectedDate = dateIso(0);
            }
            rangePreset = "day";
            startDate = selectedDate;
            endDate = selectedDate;
        }
        loadDashboard();
    }

    function loadDashboard() {
        let currentToday = dateIso(0);
        if (selectedDate === _lastToday && currentToday !== _lastToday) {
            selectedDate = currentToday;
        }
        _lastToday = currentToday;

        if (dashboardProc.running) {
            dashboardProc.running = false;
        }
        if (rangePreset === "7d") {
            startDate = dateIso(-6);
            endDate = dateIso(0);
        } else if (rangePreset === "30d") {
            startDate = dateIso(-29);
            endDate = dateIso(0);
        } else {
            rangePreset = "day";
            if (!selectedDate) {
                selectedDate = dateIso(0);
            }
            startDate = selectedDate;
            endDate = selectedDate;
        }
        dashboardLoading = true;
        dashboardProc.command = [
            "python3", service.daemonScript,
            "--dashboard",
            "--start-date", service.startDate,
            "--end-date", service.endDate
        ];
        dashboardProc.running = true;
    }

    function loadCalendar(startIso, endIso) {
        let s = (startIso || "").trim();
        let e = (endIso || "").trim();
        if (!s || !e) return;
        calendarStartDate = s;
        calendarEndDate = e;
        if (calendarProc.running) {
            calendarProc.running = false;
        }
        calendarLoading = true;
        calendarProc.command = [
            "python3", service.daemonScript,
            "--calendar",
            "--start-date", s,
            "--end-date", e
        ];
        calendarProc.running = true;
    }

    function addRule(matchClass, matchField, pattern, customLabel) {
        let pat = (pattern || "").trim();
        let lbl = (customLabel || "").trim() || pat;
        if (!pat) {
            statusIsError = true;
            statusMessage = "Pattern cannot be empty";
            return;
        }
        let mc = (matchClass || "*").trim() || "*";
        let mf = (matchField === "initial_title") ? "initial_title" : "title";

        statusIsError = false;
        statusMessage = "";
        if (ruleProc.running) {
            ruleProc.running = false;
        }
        service.pendingRuleActionMsg = "Added split rule: " + lbl;
        ruleProc.command = [
            "python3", service.daemonScript,
            "--add-rule",
            "--match-class", mc,
            "--match-field", mf,
            "--pattern", pat,
            "--custom-label", lbl,
            "--start-date", service.startDate,
            "--end-date", service.endDate
        ];
        ruleProc.running = true;
    }

    function deleteRule(ruleId) {
        if (!ruleId || ruleId <= 0) return;
        statusIsError = false;
        statusMessage = "";
        if (ruleProc.running) {
            ruleProc.running = false;
        }
        service.pendingRuleActionMsg = "Removed split rule";
        ruleProc.command = [
            "python3", service.daemonScript,
            "--delete-rule",
            "--rule-id", String(ruleId),
            "--start-date", service.startDate,
            "--end-date", service.endDate
        ];
        ruleProc.running = true;
    }

    function setLocked(locked) {
        let nextLocked = Boolean(locked);
        isLocked = nextLocked;
        if (lockProc.running) {
            lockProc.running = false;
        }
        lockProc.command = [
            "python3", service.daemonScript,
            nextLocked ? "--lock" : "--unlock"
        ];
        lockProc.running = true;
        if (!nextLocked) {
            refreshToday();
        }
    }

    function clearOldLogs(days) {
        let d = days || 30;
        statusIsError = false;
        statusMessage = "";
        clearProc.command = [
            "python3", service.daemonScript,
            "--clear-old",
            "--days", String(d)
        ];
        clearProc.running = true;
    }

    property Timer pollTimer: Timer {
        interval: 5000
        repeat: true
        running: !service.isLocked
        triggeredOnStart: true
        onTriggered: service.refreshToday()
    }

    property Process lockProc: Process { }

    property Process todayProc: Process {
        command: ["python3", service.daemonScript, "--today"]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = (text || "").trim();
                if (!raw) return;
                try {
                    service.applyTodayPayload(JSON.parse(raw));
                } catch (e) {
                    console.warn("Failed to parse today screen time:", e);
                }
            }
        }
    }

    property Process dashboardProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                service.dashboardLoading = false;
                let raw = (text || "").trim();
                if (!raw) return;
                try {
                    service.applyStatsPayload(JSON.parse(raw));
                } catch (e) {
                    console.warn("Failed to parse dashboard screen time:", e);
                }
            }
        }
        onExited: (exitCode, _exitStatus) => {
            if (exitCode !== 0) {
                service.dashboardLoading = false;
            }
        }
    }

    property Process calendarProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                service.calendarLoading = false;
                let raw = (text || "").trim();
                if (!raw) return;
                try {
                    let data = JSON.parse(raw);
                    if (data && !data.error) {
                        service.calendarDays = data.days || ({});
                    }
                } catch (e) {
                    console.warn("Failed to parse calendar screen time:", e);
                }
            }
        }
        onExited: (exitCode, _exitStatus) => {
            if (exitCode !== 0) {
                service.calendarLoading = false;
            }
        }
    }

    property Process ruleProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = (text || "").trim();
                if (!raw) return;
                try {
                    let data = JSON.parse(raw);
                    service.applyStatsPayload(data);
                    if (!data.error && service.pendingRuleActionMsg) {
                        service.statusIsError = false;
                        service.statusMessage = service.pendingRuleActionMsg;
                    }
                } catch (e) {
                    console.warn("Failed to parse rule response:", e);
                }
            }
        }
    }

    property Process clearProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = (text || "").trim();
                if (!raw) return;
                try {
                    let data = JSON.parse(raw);
                    let n = data.deleted || 0;
                    service.statusIsError = false;
                    service.statusMessage = n > 0
                        ? ("Cleared " + n + " log" + (n === 1 ? "" : "s") + " older than " + (data.days || 30) + " days")
                        : "No logs older than 30 days found";
                    service.refreshToday();
                    service.loadDashboard();
                    if (service.calendarStartDate && service.calendarEndDate) {
                        service.loadCalendar(service.calendarStartDate, service.calendarEndDate);
                    }
                } catch (e) {
                    console.warn("Failed to parse clear-old result:", e);
                }
            }
        }
    }
}
