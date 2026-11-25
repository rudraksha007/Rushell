pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: weather

    property bool loaded: false
    property string tempC: "--"
    property string feelsLikeC: "--"
    property string condition: "Loading..."
    property string location: ""
    property string icon: "󰖐"
    property string manualLocation: ""
    property bool cacheLoaded: false

    readonly property string cacheFile: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/rushell/weather_location"

    function iconForCode(code) {
        let c = parseInt(code);
        if (c === 113) return "󰖙";
        if (c === 116) return "󰖕";
        if (c === 119 || c === 122) return "󰖐";
        if (c === 143 || c === 248 || c === 260) return "󰖑";
        if (c === 200 || c === 386 || c === 389 || c === 392 || c === 395) return "󰖓";
        if ((c >= 179 && c <= 185) || c === 227 || c === 230 || (c >= 323 && c <= 338) || (c >= 368 && c <= 377)) return "󰖘";
        if ((c >= 176 && c <= 178) || (c >= 263 && c <= 320) || (c >= 353 && c <= 365)) return "󰖗";
        return "󰖐";
    }

    function setManualLocation(loc) {
        let trimmed = (loc || "").trim();
        manualLocation = trimmed;
        loaded = false;
        condition = "Loading...";
        if (trimmed.length > 0) {
            saveCacheProc.command = [
                "sh", "-c",
                "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
                "sh", weather.cacheFile, trimmed
            ];
        } else {
            saveCacheProc.command = ["rm", "-f", weather.cacheFile];
        }
        saveCacheProc.running = true;
        refresh();
    }

    function refresh() {
        if (!cacheLoaded) return;
        let query = manualLocation.length > 0
            ? ("https://wttr.in/" + encodeURIComponent(manualLocation) + "?format=j1")
            : "https://wttr.in/?format=j1";
        fetchProc.command = ["curl", "-fsSL", "--max-time", "8", query];
        if (!fetchProc.running) {
            fetchProc.running = true;
        }
    }

    property Process loadCacheProc: Process {
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null || true", "sh", weather.cacheFile]
        stdout: StdioCollector {
            onStreamFinished: {
                weather.manualLocation = (text || "").trim();
                weather.cacheLoaded = true;
                weather.refresh();
            }
        }
    }

    property Process saveCacheProc: Process {}

    property Process fetchProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = (text || "").trim();
                if (raw.length === 0) return;
                try {
                    let data = JSON.parse(raw);
                    let cur = data.current_condition && data.current_condition[0];
                    let area = data.nearest_area && data.nearest_area[0];
                    if (cur) {
                        weather.tempC = cur.temp_C !== undefined ? String(cur.temp_C) : "--";
                        weather.feelsLikeC = cur.FeelsLikeC !== undefined ? String(cur.FeelsLikeC) : "--";
                        weather.condition = (cur.weatherDesc && cur.weatherDesc[0] && cur.weatherDesc[0].value)
                            ? cur.weatherDesc[0].value
                            : "Unknown";
                        weather.icon = weather.iconForCode(cur.weatherCode);
                        let detectedArea = (area && area.areaName && area.areaName[0] && area.areaName[0].value)
                            ? area.areaName[0].value
                            : "";
                        weather.location = weather.manualLocation.length > 0 ? weather.manualLocation : detectedArea;
                        weather.loaded = true;
                        weather.retryTimer.stop();
                    }
                } catch (e) {
                    // Ignore malformed response; retryTimer will retry if not yet loaded
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 && !weather.loaded) {
                weather.retryTimer.restart();
            }
        }
    }

    property Timer pollTimer: Timer {
        interval: 20 * 60 * 1000
        running: true
        repeat: true
        onTriggered: weather.refresh()
    }

    property Timer retryTimer: Timer {
        interval: 30 * 1000
        repeat: false
        onTriggered: weather.refresh()
    }

    Component.onCompleted: loadCacheProc.running = true
}
