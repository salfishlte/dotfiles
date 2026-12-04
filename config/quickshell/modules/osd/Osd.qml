import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../core"

Scope {
    id: root

    property bool active: false
    property string kind: "volume"
    property real shownValue: 0

    readonly property real value: OsdState.value(kind)
    readonly property real clampedValue: Math.max(0, Math.min(1, shownValue))
    readonly property bool flag: OsdState.flag(kind)
    readonly property bool hasBar: kind === "volume" || kind === "brightness"

    readonly property string glyph: {
        switch (kind) {
        case "volume": return Audio.volumeGlyph(shownValue, flag)
        case "brightness": return "󰃠"
        case "layout": return "󰌌"
        case "wifi": return flag ? "󰤨" : "󰤮"
        case "bluetooth": return flag ? "󰂯" : "󰂲"
        default: return ""
        }
    }

    readonly property string title: {
        switch (kind) {
        case "layout": return KbdLayout.fullName
        case "wifi": return "wi-fi"
        case "bluetooth": return "bluetooth"
        default: return ""
        }
    }

    readonly property string readout: {
        if (hasBar) return flag ? "0%" : Math.round(shownValue * 100) + "%"
        if (kind === "wifi" || kind === "bluetooth") return flag ? "on" : "off"
        if (kind === "layout") return KbdLayout.shortName
        return ""
    }

    readonly property bool isDimmed: {
        if (kind === "volume") return root.flag
        if (kind === "wifi" || kind === "bluetooth") return !root.flag
        return false
    }

    Connections {
        target: OsdState
        function onShown(k) { root.present(k) }
    }

    function present(k) {
        kind = k
        shownValue = value
        active = true
        hideTimer.restart()
    }

    Timer {
        id: hideTimer
        interval: 1400
        onTriggered: root.active = false
    }

    PanelWindow {
        visible: root.active
        screen: Hypr.focusedScreen()
        anchors.bottom: true
        margins.bottom: 40
        implicitWidth: 260
        implicitHeight: 40
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "osd"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            radius: 3
            color: Theme.bg
            border.width: 1
            border.color: Theme.edge

            Row {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                Text {
                    id: icon
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.glyph
                    font.family: Theme.iconFont
                    font.pixelSize: 15
                    color: root.isDimmed ? Theme.dim : Theme.fg
                    width: 18
                    horizontalAlignment: Text.AlignHCenter
                }

                Item {
                    visible: root.hasBar
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - icon.width - readout.width - 24
                    height: 8

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 3
                        color: Theme.panel_hover

                        Rectangle {
                            height: parent.height
                            radius: 3
                            width: parent.width * root.clampedValue
                            color: root.isDimmed ? Theme.dim : Theme.bright
                        }
                    }

                    Rectangle {
                        visible: !root.isDimmed
                        width: 7
                        height: 8
                        radius: 3
                        color: Theme.fg
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, (parent.width * root.clampedValue) - (width / 2)))
                    }
                }

                Text {
                    visible: !root.hasBar
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - icon.width - readout.width - 24
                    text: root.title
                    font.family: Theme.iconFont
                    font.pixelSize: 11
                    color: root.isDimmed ? Theme.dim : Theme.fg
                    elide: Text.ElideRight
                }

                Text {
                    id: readout
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    horizontalAlignment: Text.AlignRight
                    text: root.readout
                    font.family: Theme.iconFont
                    font.pixelSize: 11
                    color: root.isDimmed ? Theme.dim : Theme.fg
                }
            }
        }
    }
}
