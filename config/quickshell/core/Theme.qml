pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking

Singleton {
    id: root

    readonly property string sans: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font Propo"
    readonly property real rounding: 0

    readonly property var settle: [0.2, 0.9, 0.3, 1, 1, 1]
    readonly property var leave: [0.2, 0.9, 0.3, 1, 1, 1]
    readonly property int fast: 160
    readonly property int move: 260

    Watched {
        id: colorsFile
        path: Quickshell.shellDir + "/colors.json"
    }

    Watched {
        id: styleFile
        path: Quickshell.shellDir + "/style.json"
    }

    function reloadStyle() { styleFile.reload() }

    readonly property var look: {
        const d = {
            left: ["workspaces"],
            center: ["datetime"],
            right: ["battery", "network", "audio", "|", "tray"],
            strip: false,
            unified: false,
            attached: false,
            height: 30,
            gap: 6,
            shape: "round"
        }
        try { return Object.assign(d, JSON.parse(styleFile.text())) } catch (e) { return d }
    }

    readonly property int barCardY: {
        const att = look.attached === true && !look.strip
        return (att ? 0 : look.gap) + look.height + 8
    }

    readonly property var c: {
        try {
            return JSON.parse(colorsFile.text())
        } catch (e) {
            return {}
        }
    }

    readonly property color bg: c.bg ?? "#232a2e"
    readonly property color surface: c.surface ?? "#232a2e"
    readonly property color surface_container: c.surface_container ?? "#283035"
    readonly property color panel_hover: c.panel_hover ?? "#2d353b"
    readonly property color edge: c.edge ?? "#3d484d"
    readonly property color edge_subtle: c.edge_subtle ?? "#2e383e"
    readonly property color fg: c.fg ?? "#d3c6aa"
    readonly property color fg_subtle: c.fg_subtle ?? "#9da9a0"
    readonly property color dim: c.dim ?? "#859289"
    readonly property color bright: c.bright ?? "#a7c080"
    readonly property color ink: c.ink ?? "#1e2326"
    readonly property color accent: c.accent ?? "#a7c080"
    readonly property color caution: c.caution ?? "#e2bbdb"
    readonly property color warn: c.warn ?? "#e67e80"

    function alpha(col, a) {
        const q = Qt.color(col)
        return Qt.rgba(q.r, q.g, q.b, a)
    }

    function wifiGlyph(s) {
        const f = s > 1 ? s / 100 : (s ?? 0)
        if (f > 0.75) return "󰤨"
        if (f > 0.5) return "󰤥"
        if (f > 0.25) return "󰤢"
        return "󰤟"
    }

    function networkStatus(devices, wifiEnabled) {
        const wired = devices.find(d => d.connected && d.type === DeviceType.Wired) ?? null
        const dev = wired ?? devices.find(d => d.connected && d.type === DeviceType.Wifi) ?? null
        if (!dev) return { dev: null, glyph: wifiEnabled ? "󰤯" : "󰤮" }
        if (dev.type === DeviceType.Wired) return { dev: dev, glyph: "" }
        const net = dev.networks.values.find(n => n.connected) ?? null
        return { dev: dev, glyph: wifiGlyph(net ? net.signalStrength : 1) }
    }
}
