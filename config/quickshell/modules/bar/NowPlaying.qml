import QtQuick
import "../../core"

Item {
    id: np
    property var player: null
    property string title: ""
    property string artist: ""
    property string album: ""
    property string art: ""

    readonly property var raw: {
        const p = player
        if (!p) return { title: "", artist: "", album: "", art: "" }
        return {
            title: p.trackTitle || "",
            artist: p.trackArtist || "",
            album: p.trackAlbum || "",
            art: p.trackArtUrl || ""
        }
    }

    function take() {
        const r = raw
        title = r.title
        artist = r.artist
        album = r.album
        art = r.art
    }

    onRawChanged: {
        settle.interval = !title ? 0 : 300
        settle.restart()
    }
    onPlayerChanged: {
        settle.stop()
        take()
    }
    Component.onCompleted: take()

    Timer { id: settle; onTriggered: np.take() }
}
