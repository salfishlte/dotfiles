pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    property string currentWall: ""
    readonly property string wallpaper: currentWall

    Process {
        id: wallLinkProc
        running: true
        command: ["sh", "-c", "readlink -e ~/.cache/current_wallpaper || awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = text.trim()
                if (resolved !== "") root.currentWall = resolved
            }
        }
    }

    function refreshWallpaper() {
        if (!wallLinkProc.running) wallLinkProc.running = true
    }

    function dispatch(luaCmd) {
        if (luaCmd) Quickshell.execDetached(["hyprctl", "eval", "return hl.dispatch(" + luaCmd + ")"])
    }

    function keepCursor(luaCmd) {
        if (!luaCmd) return
        Quickshell.execDetached([
            "sh", "-c",
            'p=$(hyprctl cursorpos); x=${p%%,*}; y=${p##* }; hyprctl eval "hl.dispatch($1); hl.dispatch(hl.dsp.cursor.move({ x = $x, y = $y }))" >/dev/null',
            "sh", luaCmd
        ])
    }

    function run(cmd) {
        Quickshell.execDetached(["sh", "-c", cmd])
    }

    function focusedScreen() {
        return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null
    }
}
