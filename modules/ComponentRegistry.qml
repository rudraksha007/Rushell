pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: registry

    readonly property int supportedApiVersion: 1

    property bool discoveryComplete: false
    property string discoveryMode: ""
    property string componentRoot: ""
    property var components: ({})
    property var statuses: ({})
    property var componentIds: []
    property var errors: []

    signal openSettingsRequested(string pageId)

    function openSettings(pageId) {
        openSettingsRequested(pageId || "general");
    }

    readonly property string _shellRoot: Qt.resolvedUrl("..").toString().replace(/^file:\/\//, "").replace(/\/+$/, "")

    function hasComponent(id) {
        return Boolean(id && components && components[id]);
    }

    function getStatus(id) {
        if (statuses && statuses[id]) return statuses[id];
        if (components && components[id]) return components[id].status || "discovered";
        return "";
    }

    function getComponent(id) {
        if (!id || !components || !components[id]) return null;
        return components[id];
    }

    function getEntryUrl(id, key) {
        let comp = getComponent(id);
        if (!comp) return "";
        let k = key || "entrypoint";
        let rel = comp[k];
        if (!rel || typeof rel !== "string") return "";
        return "file://" + comp.dir + "/" + rel;
    }

    function hasCapability(id, cap) {
        let comp = getComponent(id);
        if (!comp || !comp.capabilities) return false;
        return comp.capabilities.indexOf(cap) !== -1;
    }

    function getExternalScopes(id) {
        let comp = getComponent(id);
        if (!comp || !comp.external_scopes) return [];
        return comp.external_scopes;
    }

    function aggregateExternalScopes(enabledMap) {
        let seen = {};
        let out = [];
        let ids = componentIds || [];
        for (let i = 0; i < ids.length; i++) {
            let cid = ids[i];
            if (enabledMap && enabledMap[cid] === false) continue;
            let scopes = getExternalScopes(cid);
            for (let j = 0; j < scopes.length; j++) {
                let s = String(scopes[j] || "").trim();
                if (s && !seen[s]) {
                    seen[s] = true;
                    out.push(s);
                }
            }
        }
        return out;
    }

    function setStatus(id, status, errorMsg) {
        if (!id || !components || !components[id]) return;
        let nextStatuses = Object.assign({}, statuses);
        nextStatuses[id] = status;
        statuses = nextStatuses;
        if (errorMsg) {
            console.error("[ComponentRegistry]", id, "error:", errorMsg);
            let nextErrors = errors.slice();
            nextErrors.push({ id: id, dir: components[id].dir, error: errorMsg });
            errors = nextErrors;
        }
    }

    property Process _scanProc: Process {
        id: scanProc
        command: [
            "python3", "-c",
            `
import json, os, sys

shell_root = os.path.abspath(sys.argv[1])
override_root = sys.argv[2].strip() if len(sys.argv) > 2 else ""
supported_api = int(sys.argv[3]) if len(sys.argv) > 3 else 1

if override_root:
    comp_root = os.path.abspath(override_root)
    mode = "installed" if os.path.basename(shell_root) == "main" else "custom"
elif os.path.basename(shell_root) == "main":
    comp_root = os.path.dirname(shell_root)
    mode = "installed"
else:
    comp_root = os.path.join(shell_root, "modules")
    mode = "development"

components = {}
errors = []

if os.path.isdir(comp_root):
    entries = sorted(os.scandir(comp_root), key=lambda e: e.name)
    for entry in entries:
        if not entry.is_dir():
            continue
        if entry.name == "main" or entry.name.startswith("."):
            continue
        manifest_path = os.path.join(entry.path, "manifest.json")
        if not os.path.isfile(manifest_path):
            continue

        try:
            with open(manifest_path, "r", encoding="utf-8") as f:
                data = json.load(f)
        except Exception as e:
            errors.append({"id": entry.name, "dir": entry.path, "error": f"Invalid manifest JSON: {e}"})
            continue

        if not isinstance(data, dict):
            errors.append({"id": entry.name, "dir": entry.path, "error": "Manifest root must be a JSON object"})
            continue

        missing = [k for k in ("id", "name", "version", "api_version", "entrypoint") if k not in data or data[k] in (None, "")]
        if missing:
            errors.append({"id": str(data.get("id") or entry.name), "dir": entry.path, "error": f"Missing required metadata: {', '.join(missing)}"})
            continue

        cid = str(data["id"])
        if cid in components:
            errors.append({"id": cid, "dir": entry.path, "error": f"Duplicate component id: {cid}"})
            continue

        api_ver = data["api_version"]
        if not isinstance(api_ver, int) or api_ver != supported_api:
            errors.append({"id": cid, "dir": entry.path, "error": f"Incompatible api_version {api_ver} (expected {supported_api})"})
            continue

        entry_ok = True
        for key in ("entrypoint", "panel", "widget", "service", "daemon", "settings_page"):
            if key in data and data[key]:
                rel = str(data[key])
                target = os.path.abspath(os.path.join(entry.path, rel))
                if not target.startswith(os.path.abspath(entry.path) + os.sep) or not os.path.isfile(target):
                    errors.append({"id": cid, "dir": entry.path, "error": f"Missing declared {key} file: {rel}"})
                    entry_ok = False
                    break
        if not entry_ok:
            continue

        caps = data.get("capabilities", [])
        if not isinstance(caps, list):
            caps = []

        raw_scopes = data.get("external-scopes", [])
        ext_scopes = []
        if isinstance(raw_scopes, list):
            for s in raw_scopes:
                val = str(s).strip()
                if val and val not in ext_scopes:
                    ext_scopes.append(val)

        components[cid] = {
            "id": cid,
            "name": str(data["name"]),
            "version": str(data["version"]),
            "api_version": api_ver,
            "dir": entry.path,
            "entrypoint": str(data["entrypoint"]),
            "panel": str(data.get("panel") or ""),
            "widget": str(data.get("widget") or ""),
            "service": str(data.get("service") or ""),
            "daemon": str(data.get("daemon") or ""),
            "settings_page": str(data.get("settings_page") or ""),
            "capabilities": [str(c) for c in caps],
            "external_scopes": ext_scopes,
            "status": "discovered",
            "error": "",
        }

print(json.dumps({
    "root": comp_root,
    "mode": mode,
    "components": components,
    "errors": errors,
}))
`,
            registry._shellRoot,
            Quickshell.env("RUSHELL_COMPONENT_ROOT") || "",
            String(registry.supportedApiVersion)
        ]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text);
                    registry.componentRoot = res.root || "";
                    registry.discoveryMode = res.mode || "";
                    registry.components = res.components || {};
                    registry.componentIds = Object.keys(registry.components);
                    registry.errors = res.errors || [];
                    for (let i = 0; i < registry.errors.length; i++) {
                        let err = registry.errors[i];
                        console.error("[ComponentRegistry]", err.id || "unknown", "skipped:", err.error);
                    }
                    console.info("[ComponentRegistry]", "Discovered", registry.componentIds.length, "component(s) in", registry.discoveryMode, "mode at", registry.componentRoot, ":", JSON.stringify(registry.componentIds));
                } catch (e) {
                    console.error("[ComponentRegistry] Failed to parse discovery output:", e);
                }
                registry.discoveryComplete = true;
            }
        }
    }

    Component.onCompleted: {
        _scanProc.running = true;
    }
}
