pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root
    readonly property var sink: Pipewire.defaultAudioSink

    property real pendingVol: -1
    readonly property real rawVolume: Math.round((sink?.audio?.volume ?? 0) * 100) / 100
    readonly property real volume: pendingVol >= 0 ? pendingVol : rawVolume
    readonly property bool muted: !!sink?.audio?.muted

    PwObjectTracker { objects: [root.sink] }

    Timer {
        id: settleTimer
        interval: 250
        onTriggered: root.pendingVol = -1
    }

    onSinkChanged: pendingVol = -1

    function setVolume(v) {
        if (!sink?.audio) return
        const target = Math.max(0, Math.min(1, Math.round(v * 100) / 100))
        pendingVol = target
        settleTimer.restart()
        sink.audio.volume = target
        if (target > 0) sink.audio.muted = false
    }

    function nudge(dir) {
        setVolume(volume + dir * 0.01)
    }

    function toggleMute() {
        if (sink?.audio) sink.audio.muted = !sink.audio.muted
    }

    function volumeGlyph(v, isMuted) {
        if (isMuted || v < 0.005) return "󰝟"
        if (v < 0.33) return "󰕿"
        if (v < 0.66) return "󰖀"
        return "󰕾"
    }
}
