import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Networking
import Quickshell.Services.SystemTray
import "../../core"

Item {
    id: mod
    property string name
    property var pill
    property var ctx
    property int slot: 0
    readonly property bool present: {
        if (!loader.item) return false
        if (loader.item.visible === false) return false
        if (loader.item.on !== undefined) return !!loader.item.on
        return loader.item.implicitWidth > 0
    }
    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    implicitHeight: pill.pillH
    width: implicitWidth
    height: implicitHeight

    Loader {
        id: loader
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: ({
            user: userC,
            workspaces: workspacesC,
            media: mediaC,
            datetime: datetimeC,
            battery: batteryC,
            keyboard: kbdC,
            tray: trayC,
            network: networkC,
            audio: audioC,
            power: powerC,
            "|": dividerC
        })[mod.name] ?? null
    }

    Component {
        id: userC
        Item {
            implicitWidth: userText.implicitWidth + 14
            implicitHeight: mod.pill.pillH
            Text {
                id: userText
                anchors.centerIn: parent
                text: (Quickshell.env("USER") || "user").toLowerCase()
                font.family: Theme.sans
                font.pixelSize: 12
                color: Theme.fg
            }
        }
    }

    Component {
        id: workspacesC
        Item {
            id: wsContainer
            implicitWidth: wsRow.implicitWidth
            implicitHeight: mod.pill.pillH

            HoverHandler {
                onHoveredChanged: hovered ? mod.pill.rest("workspaces", null, mod) : mod.pill.unrest(mod)
            }

            Row {
                id: wsRow
                anchors.centerIn: parent
                spacing: 2
                readonly property int activeWsId: Hyprland.focusedWorkspace?.id ?? 1

                Repeater {
                    model: [1, 2, 3, 4, 5]

                    Rectangle {
                        id: wsBtn
                        required property int modelData
                        readonly property bool active: modelData === wsRow.activeWsId
                        width: wsText.implicitWidth + 14
                        height: mod.pill.pillH
                        color: {
                            if (active) return Theme.panel_hover
                            if (wsArea.containsMouse) return Theme.alpha(Theme.bright, 0.08)
                            return "transparent"
                        }

                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            id: wsText
                            anchors.centerIn: parent
                            text: String(wsBtn.modelData)
                            font.family: Theme.sans
                            font.pixelSize: 11
                            font.bold: wsBtn.active
                            color: (wsBtn.active || wsArea.containsMouse) ? Theme.bright : Theme.fg

                            Behavior on color { ColorAnimation { duration: 120 } }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            radius: 1
                            visible: wsBtn.active
                            color: Theme.bright
                        }

                        MouseArea {
                            id: wsArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hypr.dispatch("hl.dsp.focus({ workspace = " + wsBtn.modelData + " })")
                        }
                    }
                }
            }
        }
    }

    Component {
        id: datetimeC
        Item {
            id: dtRoot
            readonly property var days: ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
            readonly property var months: ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
            readonly property string formattedDateTime: {
                const d = mod.ctx.now
                const hours = String(d.getHours()).padStart(2, "0")
                const mins = String(d.getMinutes()).padStart(2, "0")
                return `${hours}:${mins} ${days[d.getDay()]}, ${months[d.getMonth()]} ${d.getDate()}`
            }

            readonly property bool showingNotif: Notifs.isShowing
            implicitWidth: (showingNotif ? notifRow.implicitWidth : dtText.implicitWidth) + 14
            implicitHeight: mod.pill.pillH
            clip: true

            Text {
                id: dtText
                x: 7
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: dtRoot.showingNotif ? -14 : 0
                text: dtRoot.formattedDateTime
                font.family: Theme.sans
                font.pixelSize: 11
                color: Theme.fg
                opacity: dtRoot.showingNotif ? 0 : 1

                Behavior on opacity { NumberAnimation { duration: 200 } }
                Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            }

            Row {
                id: notifRow
                x: 7
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: dtRoot.showingNotif ? 0 : 14
                spacing: 6
                opacity: dtRoot.showingNotif ? 1 : 0

                Behavior on opacity { NumberAnimation { duration: 200 } }
                Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰍡"
                    font.family: Theme.iconFont
                    font.pixelSize: 12
                    color: Theme.bright
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Notifs.senderName + ":"
                    font.family: Theme.sans
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.bright
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Notifs.previewText
                    font.family: Theme.sans
                    font.pixelSize: 11
                    color: Theme.fg
                }
            }

            Hover {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onContainsMouseChanged: containsMouse ? mod.pill.rest("calendar", null, dtRoot) : mod.pill.unrest(dtRoot)
                onClicked: m => {
                    if (m.button === Qt.RightButton && Notifs.isShowing) {
                        Notifs.isShowing = false
                        Notifs.activeNotif = null
                    } else {
                        mod.pill.toggle("calendar")
                    }
                }
            }
        }
    }

    Component {
        id: mediaC
        Item {
            readonly property bool on: !!mod.ctx.player && !!mod.ctx.track.title
            implicitWidth: on ? media.implicitWidth + 8 : 0
            implicitHeight: mod.pill.pillH
            visible: on
            Row {
                id: media
                anchors.centerIn: parent
                spacing: 5
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: mod.ctx.playing ? "▶" : "󰏤"
                    font.pixelSize: 10
                    color: mod.ctx.playing ? Theme.bright : Theme.dim
                }
                SwapText {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: 12
                    font.bold: true
                    color: mod.ctx.playing ? Theme.fg : Theme.dim
                    readonly property string songTitle: mod.ctx.player?.trackTitle || mod.ctx.track.title || ""
                    value: songTitle.length > 20 ? songTitle.slice(0, 19) + "…" : songTitle
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (mod.ctx.player) mod.ctx.player.togglePlaying()
                }
            }
        }
    }

    Component {
        id: batteryC
        Chip {
            readonly property bool showText: BarState.showBat
            readonly property int batPct: Power.hasBattery ? Math.round(Power.charge * 100) : 100
            pill: mod.pill
            page: "battery"
            hoverable: true
            glyphColor: Theme.fg
            glyph: Power.glyph()
            text: showText ? (batPct + "%") : ""
            clickOpens: true
            onClicked: b => {
                if (b === Qt.RightButton) BarState.toggleBat()
            }
        }
    }

    Component {
        id: kbdC
        Chip {
            pill: mod.pill
            glyph: "󰌌"
            glyphColor: Theme.fg
            text: KbdLayout.shortName
            clickOpens: false
            onClicked: KbdLayout.toggle()
        }
    }

    Component {
        id: audioC
        Chip {
            readonly property bool showText: BarState.showVol
            readonly property real volume: Audio.volume
            readonly property int pct: Math.round(volume * 100)
            readonly property bool muted: Audio.muted
            pill: mod.pill
            hoverable: true
            clickOpens: false
            visible: !!Audio.sink
            glyph: Audio.volumeGlyph(volume, muted)
            glyphColor: muted ? Theme.dim : Theme.fg
            text: showText ? (pct + "%") : ""
            onClicked: b => {
                if (b === Qt.LeftButton) BarState.toggleVol()
                else if (b === Qt.MiddleButton) Audio.toggleMute()
            }
            onWheel: dir => Audio.nudge(dir)
        }
    }

    Component {
        id: powerC
        Chip {
            pill: mod.pill
            glyph: ""
            glyphColor: Theme.fg
            clickOpens: false
            onClicked: b => {
                if (b === Qt.LeftButton) Hypr.dispatch("hl.dsp.exit()")
            }
        }
    }

    Component {
        id: trayC
        Row {
            id: trayWrapper
            spacing: 4
            property bool expanded: false

            Chip {
                pill: mod.pill
                glyph: trayWrapper.expanded ? "" : ""
                glyphColor: Theme.fg
                clickOpens: false
                hoverable: true
                visible: SystemTray.items.values.length > 0
                onClicked: trayWrapper.expanded = !trayWrapper.expanded
            }

            Fold {
                on: SystemTray.items.values.length > 0 && trayWrapper.expanded
                Row {
                    spacing: 4
                    Repeater {
                        model: SystemTray.items
                        Chip {
                            required property SystemTrayItem modelData
                            pill: mod.pill
                            page: ""
                            tray: modelData
                            icon: modelData.icon
                            hoverable: true
                            clickOpens: false
                            onClicked: b => {
                                const item = modelData
                                if (b === Qt.LeftButton) {
                                    item.activate()
                                } else if (b === Qt.RightButton || item.onlyMenu) {
                                    if (typeof item.showMenu === "function") item.showMenu()
                                    else mod.pill.toggle("tray", item)
                                } else if (b === Qt.MiddleButton) {
                                    item.secondaryActivate()
                                }
                            }
                            onWheel: dir => modelData.scroll(dir * 120, false)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: dividerC
        Fold {
            on: mod.pill.dividerOn(mod.slot)
            Item {
                implicitWidth: 10
                implicitHeight: mod.pill.pillH
                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: 12
                    color: Theme.edge
                }
            }
        }
    }

    Component {
        id: networkC
        Chip {
            readonly property var netInfo: Theme.networkStatus(Networking.devices.values, Networking.wifiEnabled)
            pill: mod.pill
            page: "network"
            hoverable: true
            glyphColor: Theme.fg
            clickOpens: true
            faded: !netInfo.dev
            glyph: netInfo.glyph
            text: ""
        }
    }

    component Chip: Item {
        id: chip
        property var pill
        property string page: ""
        property var tray: null
        property string glyph: ""
        property string icon: ""
        property string text: ""
        property real maxText: 120
        property bool faded: false
        property bool clickOpens: true
        property bool hoverable: false
        readonly property bool lit: page !== "" && pill.open && pill.shownPage === page && (page !== "tray" || pill.shownTray === tray)
        property color glyphColor: Theme.fg
        default property alias extra: row.data
        signal clicked(int button)
        signal wheel(int dir)
        implicitWidth: bg.width + 1
        implicitHeight: pill.pillH
        Rectangle {
            id: bg
            anchors.centerIn: parent
            height: chip.pill.pillH - 4
            width: row.implicitWidth + 10
            radius: 4
            color: {
                if (chip.lit) return Theme.panel_hover
                if (chip.hoverable && area.containsMouse) return Theme.alpha(Theme.bright, 0.08)
                return "transparent"
            }
            Behavior on color { ColorAnimation { duration: 140 } }
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 4
                opacity: chip.faded ? 0.5 : 1
                IconImage {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: chip.icon !== ""
                    implicitSize: 13
                    source: chip.icon
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: chip.glyph !== ""
                    text: chip.glyph
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    horizontalAlignment: Text.AlignHCenter
                    color: (chip.hoverable && area.containsMouse) ? Theme.bright : chip.glyphColor
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: chip.text !== ""
                    width: Math.min(implicitWidth, chip.maxText)
                    text: chip.text
                    elide: Text.ElideRight
                    font.pixelSize: 11
                    color: (chip.lit || (chip.hoverable && area.containsMouse)) ? Theme.bright : Theme.fg
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
            }
        }
        Hover {
            id: area
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onContainsMouseChanged: {
                if (chip.page === "") return
                if (containsMouse) chip.pill.rest(chip.page, chip.tray, chip)
                else chip.pill.unrest(chip)
            }
            onClicked: m => {
                if (m.button === Qt.LeftButton && chip.clickOpens && chip.page !== "") chip.pill.toggle(chip.page, chip.tray)
                chip.clicked(m.button)
            }
            onWheel: w => chip.wheel(w.angleDelta.y > 0 ? 1 : -1)
        }
    }

    component Fold: Item {
        id: fold
        property bool on: true
        default property alias content: inner.data
        property real f: on ? 1 : 0
        Behavior on f { NumberAnimation { duration: Theme.move; easing.type: Easing.BezierSpline; easing.bezierCurve: fold.on ? Theme.settle : Theme.leave } }
        property real full: 0
        readonly property real live: inner.implicitWidth
        onLiveChanged: if (on && live > 0) full = live
        onOnChanged: if (on) full = live
        implicitWidth: (on ? live : full) * f
        implicitHeight: inner.implicitHeight
        clip: true
        opacity: f
        visible: f > 0
        Row {
            id: inner
            anchors.verticalCenter: parent.verticalCenter
        }
    }
}
