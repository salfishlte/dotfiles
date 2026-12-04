pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property real value: 0.5
    property bool has: true
    property bool initialized: false
    property double suppressProbeUntil: 0
    property int requestSeq: 0

    property string sysDir: "/sys/class/backlight/intel_backlight"

    FileView {
        id: brightWatch
        path: root.sysDir !== "" ? (root.sysDir + "/brightness") : ""
        watchChanges: true
        printErrors: false
        onFileChanged: {
            if (Date.now() > root.suppressProbeUntil) {
                root.probe()
            }
        }
    }

    function clamp(v) {
        return Math.max(0.01, Math.min(1.0, Math.round(v * 100) / 100))
    }

    function probe() {
        if (probeProc.running) return
        probeProc.startSeq = root.requestSeq
        probeProc.running = true
    }

    function applyTarget(v) {
        initialized = true
        const next = clamp(v)
        const pct = Math.max(1, Math.round(next * 100))
        requestSeq += 1
        suppressProbeUntil = Date.now() + 260
        value = next
        Quickshell.execDetached(["brightnessctl", "-q", "set", pct + "%"])
        probeDelay.restart()
    }

    function step(delta) {
        applyTarget(value + delta)
    }

    function set(v) {
        applyTarget(v)
    }

    Timer {
        id: probeDelay
        interval: 280
        onTriggered: root.probe()
    }

    Process {
        id: probeProc
        property int startSeq: 0
        command: ["sh", "-c", "d=/sys/class/backlight/intel_backlight; [ -d \"$d\" ] || d=$(ls -d /sys/class/backlight/* 2>/dev/null | head -n1); [ -n \"$d\" ] && printf '%s %s %s' \"$d\" \"$(cat \"$d/brightness\")\" \"$(cat \"$d/max_brightness\")\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (probeProc.startSeq !== root.requestSeq) return
                const parts = text.trim().split(/\s+/)
                if (parts.length >= 3) {
                    const curVal = parseFloat(parts[1])
                    const maxVal = parseFloat(parts[2])
                    if (!isNaN(maxVal) && maxVal > 0 && !isNaN(curVal)) {
                        root.sysDir = parts[0]
                        root.value = root.clamp(curVal / maxVal)
                        root.initialized = true
                        return
                    }
                }
                fallbackProc.running = true
            }
        }
    }

    Process {
        id: fallbackProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n")[0] || ""
                const pct = parseInt((line.split(",")[3] || "").replace("%", ""))
                if (!isNaN(pct)) {
                    root.value = root.clamp(pct / 100)
                } else {
                    root.has = false
                }
                root.initialized = true
            }
        }
    }

    Component.onCompleted: probe()
}
