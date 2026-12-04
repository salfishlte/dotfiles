pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    function isExcluded(p) {
        if (!p) return true
        return (p.dbusName || "").toLowerCase().includes("playerctld")
    }

    readonly property var players: Mpris.players.values.filter(p => !isExcluded(p) && p.trackTitle)

    function pickPlayer(pinned) {
        const ps = players
        return ps.find(p => pinned && p.dbusName === pinned)
            ?? ps.find(p => p.playbackState === MprisPlaybackState.Playing)
            ?? ps[0] ?? null
    }

    function playing(p) {
        return !!p && p.playbackState === MprisPlaybackState.Playing
    }
}
