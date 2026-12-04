pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    property date now: new Date()
    property string _lastKey: ""
    property double _lastWallMs: Date.now()

    signal resumed()

    function _minKey(d) {
        return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}-${d.getHours()}-${d.getMinutes()}`
    }

    function sync(forceWake) {
        const d = new Date()
        const wallMs = d.getTime()
        const jumped = !!forceWake || Math.abs(wallMs - _lastWallMs) > 2200
        _lastWallMs = wallMs

        const key = _minKey(d)
        if (jumped || key !== _lastKey) {
            _lastKey = key
            now = d
        }
        if (jumped) resumed()
    }

    SystemClock {
        id: ticker
        precision: SystemClock.Seconds
        onDateChanged: root.sync(false)
    }

    Component.onCompleted: sync(false)
}
