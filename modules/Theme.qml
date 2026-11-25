pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: theme

    // Active theme mode: "dark" or "light"
    property string mode: "dark"
    property var themeData: ({})

    readonly property string themeFilePath: Qt.resolvedUrl("../themes/" + mode + ".json").toString().replace(/^file:\/\//, "")

    property FileView themeFile: FileView {
        path: theme.themeFilePath
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: theme.applyJson(text())
    }

    Component.onCompleted: {
        let raw = themeFile.text();
        if (raw && raw.length > 0) {
            applyJson(raw);
        }
    }

    function applyJson(rawText) {
        try {
            themeData = JSON.parse(rawText);
        } catch (e) {
            console.warn("Failed to parse theme JSON:", themeFilePath, e);
        }
    }

    function setMode(newMode) {
        if (newMode === "dark" || newMode === "light") {
            mode = newMode;
        }
    }

    function toggleMode() {
        mode = (mode === "dark") ? "light" : "dark";
    }

    function pickColor(key, fallback) {
        if (themeData && themeData.colors && themeData.colors[key] !== undefined) {
            return themeData.colors[key];
        }
        return fallback;
    }

    function pickMetric(key, fallback) {
        if (themeData && themeData.metrics && themeData.metrics[key] !== undefined) {
            return themeData.metrics[key];
        }
        return fallback;
    }

    function pickTypography(key, fallback) {
        if (themeData && themeData.typography && themeData.typography[key] !== undefined) {
            return themeData.typography[key];
        }
        return fallback;
    }

    // Material UI Surface & Core Palette
    readonly property color surface: pickColor("surface", "#141218")
    readonly property color surfaceContainer: pickColor("surfaceContainer", "#211F26")
    readonly property color surfaceContainerHigh: pickColor("surfaceContainerHigh", "#2B2930")
    readonly property color surfaceContainerHighest: pickColor("surfaceContainerHighest", "#36343B")
    readonly property color onSurface: pickColor("onSurface", "#E6E0E9")
    readonly property color onSurfaceVariant: pickColor("onSurfaceVariant", "#CAC4D0")
    readonly property color outline: pickColor("outline", "#938F99")
    readonly property color outlineVariant: pickColor("outlineVariant", "#49454F")
    readonly property color primary: pickColor("primary", "#D0BCFF")
    readonly property color onPrimary: pickColor("onPrimary", "#381E72")

    // Legacy & Semantic Colors (sourced from JSON)
    readonly property color bgBase: pickColor("bgBase", "#141218")
    readonly property color bgSurface: pickColor("bgSurface", "#E6141218")
    readonly property color bgSurfaceOpaque: pickColor("bgSurfaceOpaque", "#F2211F26")
    readonly property color bgElevated: pickColor("bgElevated", "#2B2930")
    readonly property color bgHover: pickColor("bgHover", "#36343B")

    readonly property color accent: pickColor("accent", "#D0BCFF")
    readonly property color secondary: pickColor("secondary", "#CCC2DC")
    readonly property color green: pickColor("green", "#A6E3A1")
    readonly property color red: pickColor("red", "#F2B8B5")
    readonly property color yellow: pickColor("yellow", "#F9E2AF")

    readonly property color textPrimary: pickColor("textPrimary", "#E6E0E9")
    readonly property color textSecondary: pickColor("textSecondary", "#CAC4D0")
    readonly property color textMuted: pickColor("textMuted", "#938F99")

    readonly property color glassSurface: pickColor("glassSurface", "#8C1C1B22")
    readonly property color glassBorder: pickColor("glassBorder", "#2EFFFFFF")

    // Metrics
    readonly property int barHeight: pickMetric("barHeight", 38)
    readonly property int cornerRadius: pickMetric("cornerRadius", 12)
    readonly property int frameEdgeWidth: pickMetric("frameEdgeWidth", 10)
    readonly property int frameRadius: pickMetric("frameRadius", 18)
    readonly property int padding: pickMetric("padding", 8)
    readonly property int spacing: pickMetric("spacing", 8)

    // Fonts
    readonly property string fontFamily: pickTypography("fontFamily", "Sans, system-ui, Roboto, Noto Sans")
    readonly property int fontSizeNormal: pickTypography("fontSizeNormal", 12)
    readonly property int fontSizeSmall: pickTypography("fontSizeSmall", 11)
    readonly property int fontSizeTitle: pickTypography("fontSizeTitle", 13)
}
