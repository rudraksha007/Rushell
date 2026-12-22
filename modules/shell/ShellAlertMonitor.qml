pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import ".."

// Monitors battery, audio output, Wi-Fi, Bluetooth, volume, and brightness for ShellFrame alerts & OSD
Item {
    id: monitor

    signal alertTriggered(string icon, string title, string detail, color accentColor)
    signal osdTriggered(string icon, real value, string label, color accentColor)
    signal batteryPluggedIn()
    signal metricCritical()

    readonly property real batteryPct: UPower.displayDevice ? UPower.displayDevice.percentage : 1.0
    readonly property bool isCharging: UPower.displayDevice
        ? (UPower.displayDevice.state === UPowerDeviceState.Charging)
        : false
    readonly property bool isLowBattery: UPower.displayDevice && UPower.displayDevice.isPresent
        ? (!isCharging && batteryPct < 0.20)
        : false

    readonly property var wifiDevice: {
        if (!Networking.devices || !Networking.devices.values) return null;
        let devs = Networking.devices.values;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi) return devs[i];
        }
        return null;
    }

    readonly property bool wifiConnected: wifiDevice ? wifiDevice.connected : false
    readonly property string wifiSsid: {
        if (!wifiDevice || !wifiDevice.networks || !wifiDevice.networks.values) return "";
        let nets = wifiDevice.networks.values;
        for (let i = 0; i < nets.length; i++) {
            if (nets[i] && nets[i].connected) return nets[i].name || "";
        }
        return "";
    }

    readonly property var btConnectedList: {
        let adapter = Bluetooth.defaultAdapter;
        if (!adapter || !adapter.devices || !adapter.devices.values) return [];
        let names = [];
        let devs = adapter.devices.values;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) {
                names.push(devs[i].name || devs[i].deviceName || devs[i].address);
            }
        }
        return names;
    }

    property bool ready: false
    property bool prevCharging: false
    property bool prevLow: false
    property bool prevWifiConnected: false
    property string prevWifiSsid: ""
    property bool pendingWifiConnectAlert: false
    property var prevBtList: []
    property string prevSinkId: ""

    Timer {
        id: wifiSsidFallbackTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (monitor.pendingWifiConnectAlert) {
                monitor.pendingWifiConnectAlert = false;
                let name = monitor.wifiSsid.length > 0 ? monitor.wifiSsid : "Wi-Fi Network";
                monitor.prevWifiSsid = monitor.wifiSsid;
                monitor.alertTriggered("󰖩", "Wi-Fi Connected", name, Theme.green);
            }
        }
    }

    Timer {
        id: initTimer
        interval: 1500
        running: true
        repeat: false
        onTriggered: {
            monitor.prevCharging = monitor.isCharging;
            monitor.prevLow = monitor.isLowBattery;
            monitor.prevWifiConnected = monitor.wifiConnected;
            monitor.prevWifiSsid = monitor.wifiSsid;
            monitor.prevBtList = monitor.btConnectedList.slice();
            if (Pipewire.defaultAudioSink) {
                monitor.prevSinkId = Pipewire.defaultAudioSink.id ? Pipewire.defaultAudioSink.id.toString() : "";
            }
            monitor.ready = true;
        }
    }

    // Track default audio sink properties
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    onIsChargingChanged: {
        if (!ready) return;
        let pct = Math.round(batteryPct * 100) + "%";
        if (isCharging && !prevCharging) {
            batteryPluggedIn();
            alertTriggered("󰂄", "Plugged In", pct + " • Charging", Theme.green);
        } else if (!isCharging && prevCharging) {
            alertTriggered("󰁿", "On Battery", pct + " remaining", Theme.yellow);
        }
        prevCharging = isCharging;
    }

    onIsLowBatteryChanged: {
        if (!ready) return;
        if (isLowBattery && !prevLow) {
            alertTriggered("󰂃", "Low Battery", Math.round(batteryPct * 100) + "% remaining", Theme.red);
        }
        prevLow = isLowBattery;
    }

    onWifiConnectedChanged: {
        if (!ready) return;
        if (wifiConnected && !prevWifiConnected) {
            if (wifiSsid.length > 0) {
                prevWifiSsid = wifiSsid;
                alertTriggered("󰖩", "Wi-Fi Connected", wifiSsid, Theme.green);
            } else {
                pendingWifiConnectAlert = true;
                wifiSsidFallbackTimer.restart();
            }
        } else if (!wifiConnected && prevWifiConnected) {
            pendingWifiConnectAlert = false;
            wifiSsidFallbackTimer.stop();
            alertTriggered("󰖪", "Wi-Fi Disconnected", prevWifiSsid.length > 0 ? prevWifiSsid : "Disconnected", Theme.red);
            prevWifiSsid = "";
        }
        prevWifiConnected = wifiConnected;
    }

    onWifiSsidChanged: {
        if (wifiConnected && wifiSsid.length > 0) {
            prevWifiSsid = wifiSsid;
            if (pendingWifiConnectAlert) {
                pendingWifiConnectAlert = false;
                wifiSsidFallbackTimer.stop();
                alertTriggered("󰖩", "Wi-Fi Connected", wifiSsid, Theme.green);
            }
        }
    }

    onBtConnectedListChanged: {
        if (!ready) return;
        let cur = btConnectedList;
        for (let i = 0; i < cur.length; i++) {
            if (prevBtList.indexOf(cur[i]) === -1) {
                alertTriggered("󰂱", "Bluetooth Connected", cur[i], Theme.accent);
            }
        }
        for (let j = 0; j < prevBtList.length; j++) {
            if (cur.indexOf(prevBtList[j]) === -1) {
                alertTriggered("󰂲", "Bluetooth Disconnected", prevBtList[j], Theme.textSecondary);
            }
        }
        prevBtList = cur.slice();
    }

    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() {
            if (!monitor.ready) return;
            let sink = Pipewire.defaultAudioSink;
            if (!sink) return;
            let sid = sink.id ? sink.id.toString() : "";
            if (sid !== monitor.prevSinkId) {
                monitor.prevSinkId = sid;
                let name = sink.nickname || sink.description || "Audio Device";
                monitor.alertTriggered("󰓃", "Audio Output Changed", name, Theme.accent);
            }
        }
    }

    // Volume OSD listener (native Pipewire)
    Connections {
        target: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null
        function onVolumeChanged() {
            if (!monitor.ready || !Pipewire.defaultAudioSink || !Pipewire.defaultAudioSink.audio) return;
            let a = Pipewire.defaultAudioSink.audio;
            let v = Math.max(0, Math.min(1, a.volume));
            let icon = a.muted || v === 0 ? "󰖁" : (v < 0.35 ? "󰕿" : (v < 0.7 ? "󰖀" : "󰕾"));
            monitor.osdTriggered(icon, a.muted ? 0 : v, a.muted ? "Muted" : Math.round(v * 100) + "%", Theme.accent);
        }
        function onMutedChanged() {
            if (!monitor.ready || !Pipewire.defaultAudioSink || !Pipewire.defaultAudioSink.audio) return;
            let a = Pipewire.defaultAudioSink.audio;
            let v = Math.max(0, Math.min(1, a.volume));
            let icon = a.muted || v === 0 ? "󰖁" : (v < 0.35 ? "󰕿" : (v < 0.7 ? "󰖀" : "󰕾"));
            monitor.osdTriggered(icon, a.muted ? 0 : v, a.muted ? "Muted" : Math.round(v * 100) + "%", Theme.accent);
        }
    }

    // Brightness OSD listener (sysfs + udevadm)
    property real maxBrightness: 255
    Process {
        id: readMaxBrightProc
        command: ["sh", "-c", "cat /sys/class/backlight/*/max_brightness 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                let val = parseFloat(text.trim());
                if (!isNaN(val) && val > 0) monitor.maxBrightness = val;
            }
        }
    }

    Process {
        id: readBrightProc
        command: ["sh", "-c", "cat /sys/class/backlight/*/brightness 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!monitor.ready) return;
                let val = parseFloat(text.trim());
                if (!isNaN(val) && monitor.maxBrightness > 0) {
                    let ratio = Math.max(0, Math.min(1, val / monitor.maxBrightness));
                    let icon = ratio < 0.35 ? "󰃞" : (ratio < 0.7 ? "󰃟" : "󰃠");
                    monitor.osdTriggered(icon, ratio, Math.round(ratio * 100) + "%", Theme.yellow);
                }
            }
        }
    }

    Process {
        id: brightWatcher
        command: ["stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=backlight"]
        stdout: SplitParser {
            onRead: (data) => {
                if (data.indexOf("change") !== -1 && !readBrightProc.running) {
                    readBrightProc.running = true;
                }
            }
        }
    }

    // Sustained breach (6s = 3x2s) + hysteresis (10s = 5x2s) state for CPU, RAM, Temps
    property real prevCpuTotal: 0
    property real prevCpuIdle: 0
    property var cpuState: ({ alerted: false, breachTicks: 0, normalTicks: 0 })
    property var ramState: ({ alerted: false, breachTicks: 0, normalTicks: 0 })
    property var tempState: ({ alerted: false, breachTicks: 0, normalTicks: 0 })

    function evaluateMetric(state, val, highLimit, lowLimit, icon, title, detail) {
        if (!state.alerted) {
            if (val > highLimit) {
                state.breachTicks += 1;
                if (state.breachTicks >= 3) { // 3 * 2s = 6s sustained breach
                    state.alerted = true;
                    state.breachTicks = 0;
                    state.normalTicks = 0;
                    monitor.metricCritical();
                    monitor.alertTriggered(icon, title, detail, Theme.red);
                }
            } else {
                state.breachTicks = 0;
            }
        } else {
            if (val <= lowLimit) {
                state.normalTicks += 1;
                if (state.normalTicks >= 5) { // 5 * 2s = 10s hysteresis
                    state.alerted = false;
                    state.normalTicks = 0;
                    state.breachTicks = 0;
                }
            } else {
                state.normalTicks = 0;
            }
        }
    }

    Process {
        id: metricsProc
        command: [
            "sh", "-c",
            "awk '/^cpu /{print \"CPU\", $2+$3+$4+$5+$6+$7+$8, $5+$6}' /proc/stat; " +
            "awk '/MemTotal:/{t=$2} /MemAvailable:/{a=$2} END{if(t>0) printf \"RAM %.3f\\n\", (t-a)/t}' /proc/meminfo; " +
            "ct=0; gt=0; for d in /sys/class/hwmon/hwmon*; do n=$(cat \"$d/name\" 2>/dev/null); " +
            "if [ \"$n\" = \"k10temp\" ] || [ \"$n\" = \"coretemp\" ]; then t=$(cat \"$d/temp1_input\" 2>/dev/null); [ -n \"$t\" ] && ct=$((t/1000)); fi; " +
            "if [ \"$n\" = \"amdgpu\" ]; then t=$(cat \"$d/temp1_input\" 2>/dev/null); [ -n \"$t\" ] && [ $((t/1000)) -gt \"$gt\" ] && gt=$((t/1000)); fi; " +
            "done; echo \"TEMP $ct $gt\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!monitor.ready) return;
                let cpuPct = 0;
                let ramPct = 0;
                let cpuT = 0;
                let gpuT = 0;
                let lines = text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    let parts = lines[i].trim().split(/\s+/);
                    if (parts[0] === "CPU" && parts.length >= 3) {
                        let total = parseFloat(parts[1]);
                        let idle = parseFloat(parts[2]);
                        if (monitor.prevCpuTotal > 0 && total > monitor.prevCpuTotal) {
                            let dTotal = total - monitor.prevCpuTotal;
                            let dIdle = idle - monitor.prevCpuIdle;
                            cpuPct = Math.max(0, Math.min(1, (dTotal - dIdle) / dTotal));
                        }
                        monitor.prevCpuTotal = total;
                        monitor.prevCpuIdle = idle;
                    } else if (parts[0] === "RAM" && parts.length >= 2) {
                        ramPct = Math.max(0, Math.min(1, parseFloat(parts[1])));
                    } else if (parts[0] === "TEMP" && parts.length >= 3) {
                        cpuT = parseInt(parts[1]) || 0;
                        gpuT = parseInt(parts[2]) || 0;
                    }
                }
                monitor.evaluateMetric(monitor.cpuState, cpuPct, 0.80, 0.70, "󰍛", "High CPU Usage", Math.round(cpuPct * 100) + "% sustained");
                monitor.evaluateMetric(monitor.ramState, ramPct, 0.80, 0.70, "󰘚", "High RAM Usage", Math.round(ramPct * 100) + "% sustained");
                let maxT = Math.max(cpuT, gpuT);
                monitor.evaluateMetric(monitor.tempState, maxT, 70, 62, "󰔏", "High Temperature", maxT + "°C sustained");
            }
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        onTriggered: {
            if (!metricsProc.running) metricsProc.running = true;
        }
    }

    Component.onCompleted: {
        readMaxBrightProc.running = true;
        brightWatcher.running = true;
    }
}
