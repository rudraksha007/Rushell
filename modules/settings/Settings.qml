import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules

Item {
    id: settings

    property var shellRoot: null
    property var wallpaperController: null
    property var wallpaperPicker: null

    property string activePage: "general"
    property var preferences: ({})

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/rushell/general"
    readonly property string configPath: configDir + "/settings.json"

    readonly property var corePages: [
        { id: "general", title: "General", icon: "󰒓" },
        { id: "appearance", title: "Appearance", icon: "󰏘" },
        { id: "wallpaper", title: "Wallpaper", icon: "󰸉" },
        { id: "services", title: "Services", icon: "󰒋" },
        { id: "about", title: "About", icon: "󰋽" }
    ]

    readonly property var componentPages: {
        let list = [];
        let ids = ComponentRegistry.componentIds || [];
        for (let i = 0; i < ids.length; i++) {
            let cid = ids[i];
            if (ComponentRegistry.hasComponent(cid) && (ComponentRegistry.hasCapability(cid, "settings") || ComponentRegistry.getEntryUrl(cid, "settings_page") !== "")) {
                let comp = ComponentRegistry.getComponent(cid);
                if (comp) {
                    let displayTitle = cid === "watcher" ? "ScreenTime" : comp.name.replace(/^Rushell\s+/, "");
                    list.push({ id: cid, title: displayTitle, url: ComponentRegistry.getEntryUrl(cid, "settings_page") });
                }
            }
        }
        return list;
    }

    readonly property bool isOpen: settingsWin.visible

    function open(pageId) {
        if (pageId && typeof pageId === "string") {
            activePage = pageId;
        }
        settingsWin.openWindow();
    }

    function close() {
        settingsWin.closeWindow();
    }

    function toggle() {
        if (settingsWin.visible) {
            close();
        } else {
            open();
        }
    }

    function setPref(key, value) {
        let next = Object.assign({}, preferences);
        next[key] = value;
        preferences = next;
        saveProc.command = [
            "python3", "-c",
            "import json, os, sys; p = sys.argv[1]; os.makedirs(os.path.dirname(p), exist_ok=True); open(p, 'w').write(json.dumps(json.loads(sys.argv[2]), indent=2))",
            configPath,
            JSON.stringify(next)
        ];
        saveProc.running = true;
    }

    Process {
        id: saveProc
    }

    FileView {
        id: configFile
        path: settings.configPath
        blockLoading: true
        onLoaded: settings.applyLoadedConfig(configFile.text())
    }

    function applyLoadedConfig(raw) {
        if (!raw || raw.trim().length === 0) return;
        try {
            let parsed = JSON.parse(raw);
            if (parsed && typeof parsed === "object") {
                preferences = parsed;
                if (parsed.themeMode === "dark" || parsed.themeMode === "light") {
                    Theme.setMode(parsed.themeMode);
                }
                if (parsed.wallpaperTransition && wallpaperController) {
                    wallpaperController.transitionType = parsed.wallpaperTransition;
                }
            }
        } catch (e) {
            console.warn("[Settings] Failed to parse", configPath, e);
        }
    }

    Component.onCompleted: {
        applyLoadedConfig(configFile.text());
    }

    SettingsWindow {
        id: settingsWin
        settingsController: settings
        shellRoot: settings.shellRoot
        wallpaperController: settings.wallpaperController
        wallpaperPicker: settings.wallpaperPicker
    }
}
