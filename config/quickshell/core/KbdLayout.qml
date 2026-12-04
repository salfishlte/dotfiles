pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    property string shortName: "en"
    property string fullName: "english (us)"
    property string deviceName: "at-translated-set-2-keyboard"

    function updateFromHypr(keymap) {
        if (!keymap) return
        fullName = keymap.toLowerCase()
        shortName = (fullName.includes("russian") || fullName.includes("ru")) ? "ru" : "en"
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded") {
                initProc.running = true
                return
            }
            if (event.name !== "activelayout") return
            const comma = event.data.indexOf(",")
            if (comma === -1) return
            const kbd = event.data.substring(0, comma).trim()
            const map = event.data.substring(comma + 1).trim()
            if (kbd === root.deviceName) {
                root.updateFromHypr(map)
            }
        }
    }

    property bool initialized: false

    Process {
        id: initProc
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    try {
                        const devs = JSON.parse(text)
                        const kbds = devs.keyboards || []
                        const mainKbd = kbds.find(k => k.main) || kbds[0]
                        if (mainKbd) {
                            if (mainKbd.name) root.deviceName = mainKbd.name
                            if (mainKbd.active_keymap) root.updateFromHypr(mainKbd.active_keymap)
                        }
                    } catch (e) {
                        console.warn("kbd devices parse error:", e)
                    }
                }
                root.initialized = true
            }
        }
    }

    function toggle() {
        Quickshell.execDetached(["hyprctl", "switchxkblayout", root.deviceName, "next"])
    }
}
