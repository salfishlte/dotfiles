import QtQuick
Label {
    id: s
    property string value: ""
    property string shown: ""
    property real maxWidth: 0
    property real shift: 0
    readonly property real shownWidth: Math.ceil(shownMetrics.advanceWidth) + 2
    width: maxWidth > 0 ? Math.min(shownWidth, maxWidth) : shownWidth
    text: shown
    elide: Text.ElideRight
    transform: Translate { x: s.shift }
    TextMetrics { id: shownMetrics; font: s.font; text: s.shown }
    Component.onCompleted: shown = value
    onValueChanged: {
        if (shown === "" || value === "" || !visible) {
            swap.stop()
            shown = value
            shift = 0
            opacity = 1
            return
        }
        swap.restart()
    }
    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: s; property: "opacity"; to: 0; duration: 90; easing.type: Easing.InQuad }
            NumberAnimation { target: s; property: "shift"; to: -14; duration: 90; easing.type: Easing.InQuad }
        }
        ScriptAction { script: { s.shown = s.value; s.shift = 14 } }
        ParallelAnimation {
            NumberAnimation { target: s; property: "opacity"; to: 1; duration: 120 }
            Settle { target: s; property: "shift"; to: 0; duration: 260 }
        }
    }
}
