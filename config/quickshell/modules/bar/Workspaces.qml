import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import "../../core"

Item {
    id: ex
    property bool active: false
    property int rev: 0
    property var closing: []

    function isClosing(t) { return closing.includes(addr(t)) }

    readonly property string wallpaper: Hypr.wallpaper

    function refresh() {
        Hyprland.refreshToplevels()
        Hyprland.refreshWorkspaces()
        Hyprland.refreshMonitors()
        settle.restart()
    }

    Timer { id: settle; interval: 60; onTriggered: ex.rev++ }

    onActiveChanged: {
        if (active) {
            Hypr.refreshWallpaper()
            refresh()
        } else {
            closing = []
        }
    }

    readonly property var events: [
        "openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode",
        "windowtitle", "windowtitlev2", "activewindow", "activewindowv2", "fullscreen",
        "workspace", "workspacev2", "createworkspace", "createworkspacev2",
        "destroyworkspace", "destroyworkspacev2", "moveworkspace", "moveworkspacev2"
    ]

    Connections {
        target: Hyprland
        enabled: ex.active
        function onRawEvent(event) { if (ex.events.includes(event.name)) debounce.restart() }
    }

    Timer { id: debounce; interval: 80; onTriggered: ex.refresh() }
    Timer { running: ex.active; interval: 1500; repeat: true; onTriggered: ex.refresh() }

    function geometry(mon) {
        rev
        if (!mon) return { x: 0, y: 0, w: 1920, h: 1080 }
        const o = mon.lastIpcObject || {}
        const sc = o.scale || mon.scale || 1
        const turned = (o.transform ?? 0) % 2 === 1
        const w = (turned ? (o.height ?? mon.height) : (o.width ?? mon.width)) / sc
        const h = (turned ? (o.width ?? mon.width) : (o.height ?? mon.height)) / sc
        return { x: o.x ?? mon.x, y: o.y ?? mon.y, w: w, h: h }
    }

    function windowsOn(id) {
        rev
        return Hyprland.toplevels.values
            .filter(t => t.workspace && t.workspace.id === id && t.lastIpcObject && t.lastIpcObject.at
                && t.lastIpcObject.mapped !== false && !t.lastIpcObject.hidden)
            .sort((a, b) => (b.lastIpcObject.focusHistoryID ?? 0) - (a.lastIpcObject.focusHistoryID ?? 0))
    }

    function workspacesOn(screenName) {
        rev
        return Hyprland.workspaces.values
            .filter(w => w.id > 0 && w.monitor && w.monitor.name === screenName)
            .map(w => w.id)
            .sort((a, b) => a - b)
    }

    function iconFor(cls) {
        const c = cls || ""
        const e = DesktopEntries.heuristicLookup(c) || DesktopEntries.heuristicLookup(c.split("-")[0])
        return Quickshell.iconPath(e && e.icon ? e.icon : c.toLowerCase(), true)
            || Quickshell.iconPath("application-x-executable", true)
    }

    function appName(cls) {
        const e = DesktopEntries.heuristicLookup(cls || "")
        return ((e && e.name ? e.name : (cls || "window"))).toLowerCase()
    }

    function addr(t) {
        return t.lastIpcObject?.address ?? ("0x" + t.address)
    }

    function focusWindow(t) {
        Hypr.dispatch("hl.dsp.focus({ window = \"address:" + addr(t) + "\" })")
    }

    function moveTo(t, ws, mon) {
        const w = typeof ws === "string" ? "\"" + ws + "\"" : ws
        Hypr.dispatch("hl.dsp.window.move({ workspace = " + w + ", window = \"address:" + addr(t) + "\", follow = false })")
        if (mon && typeof ws === "number") {
            Hypr.dispatch("hl.dsp.workspace.move({ workspace = " + ws + ", monitor = \"" + mon + "\" })")
        }
        debounce.restart()
    }

    function keepCursor(luaCmd) {
        Hypr.keepCursor(luaCmd)
        debounce.restart()
    }

    function swap(a, b) {
        keepCursor("hl.dsp.window.swap({ window = 'address:" + addr(a) + "', target = 'address:" + addr(b) + "' })")
    }

    function place(t, x, y) {
        const rx = Math.round(x), ry = Math.round(y)
        keepCursor("hl.dsp.window.move({ x = " + rx + ", y = " + ry + ", window = 'address:" + addr(t) + "' })")
    }

    function closeWindow(t) {
        const kill = /kitty/i.test(t.lastIpcObject ? t.lastIpcObject.class : "")
        closing = closing.concat(addr(t))
        Hypr.dispatch("hl.dsp.window." + (kill ? "kill" : "close") + "({ window = \"address:" + addr(t) + "\" })")
    }

    function clear(id, ids, activeId) {
        windowsOn(id).forEach(w => closeWindow(w))
        const other = ids.find(i => i !== id)
        if (id === activeId && other !== undefined) goTo(other)
    }

    function goTo(id) {
        Hypr.dispatch("hl.dsp.focus({ workspace = " + id + " })")
    }

    component SpaceTile: Item {
        id: tile
        property var expose
        property int wsId: 1
        property var monitor: null
        property bool current: false
        property Item ghost: null
        signal windowPicked(var toplevel)
        signal workspacePicked(int id)
        readonly property var geom: expose.geometry(monitor)
        readonly property real k: width / geom.w
        readonly property var windows: expose.windowsOn(wsId)
        implicitHeight: width * geom.h / geom.w

        ClippingRectangle {
            id: screen
            anchors.fill: parent
            radius: 3
            color: Theme.surface_container
            scale: drop.containsDrag || area.containsMouse ? 1.02 : 1
            Behavior on scale { Settle { duration: Theme.fast } }

            Image {
                anchors.fill: parent
                visible: tile.expose.wallpaper !== ""
                source: tile.expose.wallpaper !== "" ? ("file://" + tile.expose.wallpaper) : ""
                sourceSize: Qt.size(Math.max(1, Math.ceil(tile.width * 2)), Math.max(1, Math.ceil(tile.height * 2)))
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                opacity: area.containsMouse ? 0.9 : 0.7
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }

            Hover {
                id: area
                anchors.fill: parent
                onClicked: tile.workspacePicked(tile.wsId)
            }

            Repeater {
                model: ScriptModel { values: tile.windows }
                Item {
                    id: win
                    required property var modelData
                    readonly property var o: modelData.lastIpcObject
                    readonly property bool hot: hover.hovered
                    opacity: tile.ghost && tile.ghost.dragging && tile.ghost.toplevel === modelData ? 0.25 : 1
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                    Behavior on x { Settle { duration: Theme.move } }
                    Behavior on y { Settle { duration: Theme.move } }
                    Behavior on width { Settle { duration: Theme.move } }
                    Behavior on height { Settle { duration: Theme.move } }
                    x: (o.at[0] - tile.geom.x) * tile.k
                    y: (o.at[1] - tile.geom.y) * tile.k
                    width: Math.max(8, (o.size?.[0] ?? 100) * tile.k)
                    height: Math.max(8, (o.size?.[1] ?? 100) * tile.k)

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 2
                        color: Theme.alpha(Theme.bg, 0.85)
                        ScreencopyView {
                            id: shot
                            anchors.fill: parent
                            captureSource: tile.expose.active && !tile.expose.isClosing(win.modelData) ? win.modelData.wayland : null
                            live: tile.expose.active
                            constraintSize: Qt.size(
                                Math.max(1, Math.ceil((win.o?.size?.[0] ?? 100) * tile.k * 2)),
                                Math.max(1, Math.ceil((win.o?.size?.[1] ?? 100) * tile.k * 2))
                            )
                        }
                        IconImage {
                            readonly property real full: Math.min(48, Math.min(win.width, win.height) * 0.4)
                            implicitSize: shot.hasContent ? Math.min(full, 14) : full
                            x: shot.hasContent ? 4 : (win.width - implicitSize) / 2
                            y: shot.hasContent ? win.height - implicitSize - 4 : (win.height - implicitSize) / 2
                            visible: implicitSize >= 8
                            source: tile.expose.iconFor(win.o.class)
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 2
                        color: "transparent"
                        border.width: 1
                        border.color: win.hot ? Theme.bright : Theme.edge
                        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
                    }

                    Rectangle {
                        visible: win.hot
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        width: Math.min(label.implicitWidth + 16, Math.max(40, win.width - 8))
                        height: 16
                        radius: 2
                        color: Theme.alpha(Theme.bg, 0.90)
                        border.width: 1
                        border.color: Theme.edge
                        Label {
                            id: label
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 12)
                            text: (win.o.title || tile.expose.appName(win.o.class)).toLowerCase()
                            elide: Text.ElideRight
                            font.pixelSize: 9
                            color: Theme.bright
                        }
                    }

                    HoverHandler { id: hover }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        drag.target: tile.ghost
                        drag.threshold: 6
                        onPressed: mouse => { if (tile.ghost) tile.ghost.start(win, win.modelData, mouse.x, mouse.y) }
                        drag.onActiveChanged: if (tile.ghost) drag.active ? tile.ghost.dragging = true : tile.ghost.end()
                        onClicked: tile.windowPicked(win.modelData)
                    }

                    IconButton {
                        visible: win.hot && win.width >= 24
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 3
                        text: "\uf00d"
                        font.pixelSize: 9
                        hot: Theme.warn
                        idle: Theme.bright
                        onClicked: tile.expose.closeWindow(win.modelData)
                    }
                }
            }
        }

        DropArea {
            id: drop
            anchors.fill: parent
            keys: ["window"]
            onDropped: d => {
                const src = d.source || tile.ghost
                const t = src?.toplevel
                if (!t) return
                const o = t.lastIpcObject || {}
                const currentWs = t.workspace ? t.workspace.id : (o.workspace ? o.workspace.id : -1)
                if (currentWs !== tile.wsId) {
                    return tile.expose.moveTo(t, tile.wsId, "")
                }
                const px = tile.geom.x + d.x / tile.k, py = tile.geom.y + d.y / tile.k
                if (o.floating) return tile.expose.place(t, px - (o.size?.[0] || 400) / 2, py - (o.size?.[1] || 300) / 2)
                const under = tile.windows.find(w => w !== t && w.lastIpcObject?.at && px >= w.lastIpcObject.at[0] && px < w.lastIpcObject.at[0] + w.lastIpcObject.size[0]
                    && py >= w.lastIpcObject.at[1] && py < w.lastIpcObject.at[1] + w.lastIpcObject.size[1])
                if (under) tile.expose.swap(t, under)
            }
        }

        Rectangle {
            anchors.fill: parent
            scale: screen.scale
            radius: 3
            color: "transparent"
            border.width: tile.current ? 2 : 1
            border.color: tile.current ? Theme.bright : (drop.containsDrag ? Theme.accent : Theme.edge)
            Behavior on border.color { ColorAnimation { duration: Theme.fast } }
        }
    }

    component Actions: Row {
        id: acts
        property var expose
        property int wsId
        property var ids: []
        property int activeId
        property int size: 13
        spacing: size + 1
        IconButton {
            text: "\uf1f8"
            font.pixelSize: acts.size
            hot: Theme.warn
            onClicked: acts.expose.clear(acts.wsId, acts.ids, acts.activeId)
        }
    }

    component Ghost: Item {
        id: proxy
        property var toplevel: null
        property var expose: null
        property bool dragging: false
        visible: opacity > 0
        opacity: dragging ? 0.9 : 0
        scale: dragging ? 1.04 : 0.96
        Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: proxy.dragging ? Theme.settle : Theme.leave } }
        Behavior on scale { Settle { duration: Theme.move } }
        z: 10
        Drag.active: dragging
        Drag.source: proxy
        Drag.hotSpot.x: 0
        Drag.hotSpot.y: 0
        Drag.keys: ["window"]

        function start(item, t, mx, my) {
            toplevel = t
            const p = item.mapToItem(proxy.parent, 0, 0)
            Drag.hotSpot.x = mx ?? item.width / 2
            Drag.hotSpot.y = my ?? item.height / 2
            x = p.x
            y = p.y
            width = item.width
            height = item.height
        }

        function end() {
            if (dragging) Drag.drop()
            dragging = false
        }

        Item {
            anchors.fill: parent
            ClippingRectangle {
                anchors.fill: parent
                radius: Math.min(Theme.rounding, 6)
                color: Theme.alpha(Theme.bg, 0.85)
                ScreencopyView {
                    anchors.fill: parent
                    captureSource: proxy.expose && proxy.expose.active && proxy.toplevel && !proxy.expose.isClosing(proxy.toplevel) ? proxy.toplevel.wayland : null
                    live: proxy.dragging
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: Math.min(Theme.rounding, 6)
                color: "transparent"
                border.width: 1
                border.color: Theme.alpha(Theme.fg, 0.25)
            }
        }
    }

    component Page: Column {
        id: page
        property var expose
        property var screen
        signal picked()
        readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
        readonly property int activeId: monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : -1
        readonly property var cells: expose.workspacesOn(screen ? screen.name : "")
        readonly property real gap: 10
        readonly property int cols: Math.max(1, Math.min(3, cells.length, Math.floor((width + gap) / (150 + gap))))
        readonly property int rows: Math.max(1, Math.ceil(cells.length / cols))
        readonly property var geom: expose.geometry(monitor)
        readonly property real tileW: Math.min((width - (cols - 1) * gap) / cols, (420 / rows - 18) * geom.w / geom.h)
        spacing: 12

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: grid.width
            height: grid.height
            z: 1

            Grid {
                id: grid
                columns: page.cols
                spacing: page.gap
                Repeater {
                    model: page.cells
                    Column {
                        id: cell
                        required property int modelData
                        readonly property int wsId: modelData
                        readonly property var wins: page.expose.windowsOn(wsId)
                        readonly property int count: wins.length
                        readonly property string appTitle: {
                            if (wins.length === 0) return "empty"
                            const cls = wins[0].lastIpcObject?.class || ""
                            return (page.expose.appName(cls) || cls).toLowerCase()
                        }
                        spacing: 5

                        SpaceTile {
                            width: page.tileW
                            expose: page.expose
                            monitor: page.monitor
                            wsId: cell.wsId
                            ghost: proxy
                            current: cell.wsId === page.activeId
                            onWindowPicked: t => { page.picked(); page.expose.focusWindow(t) }
                            onWorkspacePicked: id => { page.picked(); page.expose.goTo(id) }
                        }

                        Item {
                            width: page.tileW
                            height: 18
                            Rectangle {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(wsLabel.implicitWidth + 10, page.tileW - (actionsItem.visible ? 40 : 4))
                                height: 16
                                radius: 2
                                color: cell.wsId === page.activeId ? Theme.bright : Theme.surface_container
                                border.width: 1
                                border.color: cell.wsId === page.activeId ? Theme.bright : Theme.edge_subtle
                                Label {
                                    id: wsLabel
                                    anchors.centerIn: parent
                                    width: parent.width - 8
                                    text: cell.appTitle
                                    elide: Text.ElideRight
                                    font.pixelSize: 9
                                    font.bold: cell.wsId === page.activeId
                                    color: cell.wsId === page.activeId ? Theme.ink : Theme.fg
                                }
                            }
                            Actions {
                                id: actionsItem
                                visible: cell.count > 0
                                anchors.right: parent.right
                                anchors.rightMargin: 2
                                size: 10
                                expose: page.expose
                                wsId: cell.wsId
                                ids: page.cells
                                activeId: page.activeId
                            }
                        }
                    }
                }
            }

            Ghost { id: proxy; expose: page.expose }
        }
    }
}
