pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Singleton {
    id: root

    property bool wifiOn: Networking.wifiEnabled
    property bool btOn: true
    property var btSwitches: ({})
    property double lastBtShownAt: 0
    property bool startupReady: false
    property bool audioSettling: false
    property bool wifiLock: false

    Timer {
        interval: 400
        running: true
        onTriggered: root.startupReady = true
    }

    Timer {
        id: audioSettleTimer
        interval: 150
        onTriggered: root.audioSettling = false
    }

    Timer {
        id: wifiLockTimer
        interval: 350
        onTriggered: root.wifiLock = false
    }

    Timer {
        id: btSyncTimer
        interval: 80
        onTriggered: {
            if (Date.now() - root.lastBtShownAt > 250) {
                root.lastBtShownAt = Date.now()
                root.shown("bluetooth")
            }
        }
    }

    Timer {
        id: rfkillRestartTimer
        interval: 1000
        onTriggered: if (!rfkillMonitor.running) rfkillMonitor.running = true
    }

    signal shown(string kind)

    function value(kind) {
        switch (kind) {
        case "volume": return Audio.volume
        case "brightness": return Brightness.value
        default: return 0
        }
    }

    function flag(kind) {
        switch (kind) {
        case "volume": return Audio.muted
        case "wifi": return wifiOn
        case "bluetooth": return btOn
        default: return false
        }
    }

    function showAudio(kind) {
        if (startupReady && !audioSettling) shown(kind)
    }

    function handleRfkillLine(line) {
        const m = line.match(/idx\s+(\d+)\s+type\s+(\d+)\s+op\s+(\d+)\s+soft\s+(\d+)\s+hard\s+(\d+)/)
        if (!m || parseInt(m[2]) !== 2) return

        const idx = m[1]
        const op = parseInt(m[3])
        const soft = parseInt(m[4])
        const hard = parseInt(m[5])

        const map = Object.assign({}, root.btSwitches)
        if (op === 1) delete map[idx]
        else map[idx] = { soft: soft, hard: hard }
        root.btSwitches = map

        const keys = Object.keys(map)
        const next = keys.length > 0 && keys.every(k => map[k].soft === 0 && map[k].hard === 0)
        if (next !== root.btOn) {
            root.btOn = next
            if (root.startupReady) {
                btSyncTimer.stop()
                root.lastBtShownAt = Date.now()
                root.shown("bluetooth")
            }
        }
    }

    Connections {
        target: Audio
        function onSinkChanged() {
            root.audioSettling = true
            audioSettleTimer.restart()
        }
        function onVolumeChanged() { root.showAudio("volume") }
        function onMutedChanged() { root.showAudio("volume") }
    }

    Connections {
        target: Brightness
        function onValueChanged() { if (Brightness.initialized && root.startupReady) root.shown("brightness") }
    }

    Connections {
        target: KbdLayout
        function onShortNameChanged() { if (KbdLayout.initialized && root.startupReady) root.shown("layout") }
    }

    Connections {
        target: Networking
        function onWifiEnabledChanged() {
            root.wifiOn = Networking.wifiEnabled
            if (root.startupReady && !root.wifiLock) root.shown("wifi")
        }
    }

    function act(a) {
        startupReady = true
        audioSettling = false
        switch (a) {
        case "vol-up":
        case "vol-down": {
            const prev = Audio.volume
            const prevMuted = Audio.muted
            Audio.nudge(a === "vol-up" ? 1 : -1)
            if (Audio.volume === prev && Audio.muted === prevMuted) shown("volume")
            return
        }
        case "vol-mute":
            if (Audio.sink?.audio) Audio.toggleMute()
            return
        case "bright-up":
        case "bright-down": {
            const prev = Brightness.value
            Brightness.step(a === "bright-up" ? 0.01 : -0.01)
            if (Brightness.value === prev) shown("brightness")
            return
        }
        case "wifi-toggle": {
            const next = !Networking.wifiEnabled
            wifiLock = true
            wifiLockTimer.restart()
            wifiOn = next
            Networking.wifiEnabled = next
            shown("wifi")
            return
        }
        case "bt-sync":
            btSyncTimer.restart()
            return
        case "bt-toggle":
            if (!btToggleProc.running) btToggleProc.running = true
            return
        }
    }

    function brightness(v) {
        startupReady = true
        const prev = Brightness.value
        Brightness.set(v)
        if (Brightness.value === prev) shown("brightness")
    }

    Process {
        id: btToggleProc
        command: ["sh", "-c", "if rfkill -n -o SOFT list bluetooth 2>/dev/null | awk 'NF{a=1; if($0==\"blocked\") b=1} END{exit !(a && !b)}'; then rfkill block bluetooth; else rfkill unblock bluetooth; fi"]
    }

    Process {
        id: rfkillMonitor
        running: true
        command: ["sh", "-c", "[ -c /dev/rfkill ] && exec stdbuf -oL rfkill event || exit 0"]
        stdout: SplitParser {
            onRead: data => root.handleRfkillLine(data)
        }
        onExited: code => { if (code !== 0) rfkillRestartTimer.restart() }
    }
}
