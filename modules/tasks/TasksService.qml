pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: service

    readonly property string backendScript: Qt.resolvedUrl("google_tasks.py").toString().replace(/^file:\/\//, "")

    property bool configured: false
    property bool authenticated: false
    property string userEmail: ""
    property var lists: []
    property string selectedListId: ""
    property var tasks: []
    property var calendarEvents: []
    property string lastSync: ""
    property string errorMessage: ""

    property bool syncing: false
    property bool loggingIn: false
    property bool mutating: false
    property bool turboMode: false

    readonly property int syncIntervalMs: turboMode ? 300000 : 30000

    function applyState(rawText) {
        let trimmed = (rawText || "").trim();
        if (!trimmed) return;
        try {
            let data = JSON.parse(trimmed);
            if (data.configured !== undefined) configured = !!data.configured;
            if (data.authenticated !== undefined) authenticated = !!data.authenticated;
            if (data.user_email !== undefined) userEmail = String(data.user_email || "");
            if (data.lists !== undefined) lists = data.lists || [];
            if (data.selected_list !== undefined) selectedListId = String(data.selected_list || "");
            if (data.tasks !== undefined) tasks = data.tasks || [];
            if (data.events !== undefined) calendarEvents = data.events || [];
            if (data.last_sync !== undefined) lastSync = String(data.last_sync || "");
            errorMessage = data.error ? String(data.error) : "";
        } catch (e) {
            errorMessage = "Failed to parse tasks response";
        }
    }

    function loadStatus() {
        if (!statusProc.running) statusProc.running = true;
    }

    function saveCredentials(clientId, clientSecret) {
        if (mutating || !clientId.trim()) return;
        mutating = true;
        actionProc.command = [
            "python3", backendScript, "save-credentials",
            "--client-id", clientId.trim(),
            "--client-secret", (clientSecret || "").trim()
        ];
        actionProc.running = true;
    }

    function login() {
        if (loggingIn) return;
        errorMessage = "";
        loggingIn = true;
        loginProc.running = true;
    }

    function logout() {
        if (mutating) return;
        mutating = true;
        actionProc.command = ["python3", backendScript, "logout"];
        actionProc.running = true;
    }

    function syncNow(listId) {
        if (!authenticated || syncing || loggingIn) return;
        let targetList = (listId !== undefined && listId !== null) ? String(listId) : selectedListId;
        syncing = true;
        syncProc.command = targetList
            ? ["python3", backendScript, "sync", "--list-id", targetList]
            : ["python3", backendScript, "sync"];
        syncProc.running = true;
    }

    function selectList(listId) {
        if (!listId || listId === selectedListId) return;
        selectedListId = listId;
        syncNow(listId);
    }

    function addTask(title, notes, dueDate, dueTime) {
        if (!authenticated || mutating || !title.trim()) return;
        mutating = true;
        let cmd = [
            "python3", backendScript, "add",
            "--list-id", selectedListId || "@default",
            "--title", title.trim(),
            "--notes", (notes || "").trim()
        ];
        if (dueDate && dueDate.trim()) {
            cmd.push("--due-date", dueDate.trim());
            if (dueTime && dueTime.trim()) {
                cmd.push("--due-time", dueTime.trim());
            }
        }
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function updateTask(taskId, title, notes, dueDate, dueTime, clearDue) {
        if (!authenticated || mutating || !taskId) return;
        mutating = true;
        let cmd = [
            "python3", backendScript, "update",
            "--list-id", selectedListId || "@default",
            "--task-id", taskId
        ];
        if (title !== undefined && title !== null) {
            cmd.push("--title", title.trim());
        }
        if (notes !== undefined && notes !== null) {
            cmd.push("--notes", notes.trim());
        }
        if (clearDue) {
            cmd.push("--clear-due");
        } else if (dueDate && dueDate.trim()) {
            cmd.push("--due-date", dueDate.trim());
            if (dueTime && dueTime.trim()) {
                cmd.push("--due-time", dueTime.trim());
            }
        }
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function toggleTask(taskId, completed) {
        if (!authenticated || mutating || !taskId) return;
        mutating = true;
        actionProc.command = [
            "python3", backendScript, "toggle",
            "--list-id", selectedListId || "@default",
            "--task-id", taskId,
            "--completed", completed ? "1" : "0"
        ];
        actionProc.running = true;
    }

    function deleteTask(taskId) {
        if (!authenticated || mutating || !taskId) return;
        mutating = true;
        actionProc.command = [
            "python3", backendScript, "delete",
            "--list-id", selectedListId || "@default",
            "--task-id", taskId
        ];
        actionProc.running = true;
    }

    function checkReminders() {
        if (!authenticated || reminderProc.running) return;
        reminderProc.running = true;
    }

    property Process statusProc: Process {
        command: ["python3", service.backendScript, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                service.applyState(text);
                if (service.authenticated) {
                    service.syncNow();
                }
            }
        }
    }

    property Process loginProc: Process {
        command: ["python3", service.backendScript, "login"]
        stdout: StdioCollector {
            onStreamFinished: {
                service.loggingIn = false;
                service.applyState(text);
                if (service.authenticated) {
                    service.checkReminders();
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (service.loggingIn) service.loggingIn = false;
        }
    }

    property Process syncProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                service.syncing = false;
                service.applyState(text);
                if (service.authenticated) {
                    service.checkReminders();
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (service.syncing) service.syncing = false;
        }
    }

    property Process actionProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                service.mutating = false;
                service.applyState(text);
                if (service.authenticated) {
                    service.checkReminders();
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (service.mutating) service.mutating = false;
        }
    }

    property Process reminderProc: Process {
        command: ["python3", service.backendScript, "check-reminders"]
    }

    // Detect turbo mode from hp-wmi pwm1_enable (0 = Turbo)
    property Process turboProc: Process {
        command: ["sh", "-c", "cat /sys/devices/platform/hp-wmi/hwmon/hwmon*/pwm1_enable 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                service.turboMode = (text.trim() === "0");
            }
        }
    }

    property Timer turboTimer: Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!service.turboProc.running) service.turboProc.running = true;
        }
    }

    // Near real-time sync: 30s normal, 5m in turbo mode
    property Timer syncTimer: Timer {
        interval: service.syncIntervalMs
        running: service.authenticated && !service.loggingIn
        repeat: true
        onTriggered: service.syncNow()
    }

    // Local reminder evaluation every 30s (independent of turbo sync interval)
    property Timer reminderTimer: Timer {
        interval: 30000
        running: service.authenticated
        repeat: true
        onTriggered: service.checkReminders()
    }

    Component.onCompleted: loadStatus()
}
