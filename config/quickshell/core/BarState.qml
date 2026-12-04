pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    readonly property string filePath: Quickshell.shellDir + "/state.json"

    Watched {
        id: stateFile
        path: root.filePath
        atomicWrites: true
    }

    readonly property var data: {
        try {
            return JSON.parse(stateFile.text())
        } catch (e) {
            return { showBat: true, showVol: true }
        }
    }

    readonly property bool showBat: data.showBat !== undefined ? !!data.showBat : true
    readonly property bool showVol: data.showVol !== undefined ? !!data.showVol : true

    function save(bat, vol) {
        stateFile.setText(JSON.stringify({ showBat: bat, showVol: vol }))
    }

    function toggleBat() {
        save(!showBat, showVol)
    }

    function toggleVol() {
        save(showBat, !showVol)
    }
}
