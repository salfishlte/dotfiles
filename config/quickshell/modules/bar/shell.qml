import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../../core"

ShellRoot {
    id: shell
    property bool stopped: false

    IpcHandler {
        target: "bar"
        function refresh(): void {
            if (bar.item) bar.item.reloadStyle()
        }
        function toggle(): void { shell.stopped = !shell.stopped }
        function menu(name: string): void {
            if (bar.item) bar.item.open(name === "wifi" || name === "bluetooth" ? "network" : name)
        }
        function workspaces(): void { menu("workspaces") }
        function close(): void { if (bar.item) bar.item.closeAll() }
    }

    LazyLoader {
        id: bar
        active: !shell.stopped
        Scope {
            id: root

            function reloadStyle() { Theme.reloadStyle() }
            readonly property var look: Theme.look

            readonly property int pillH: look.height
            readonly property int edge: look.gap
            readonly property bool attached: look.attached === true && !look.strip
            readonly property real flare: {
                if (!(attached || look.strip) || look.shape === "square") return 0
                if (look.shape === "capsule") return pillH / 2
                const r = look.rounding !== undefined ? look.rounding : Theme.rounding
                return Math.min(r, pillH / 2)
            }
            readonly property int reserve: pillH + edge * (attached ? 1 : 2)

            function pillFor(page) {
                const w = windows[Hyprland.focusedMonitor?.name ?? ""]
                return w ? w.pills.find(p => p.visible && p.has(page)) ?? null : null
            }

            function open(page) {
                const p = pillFor(page)
                if (p) p.toggle(page)
            }

            function closeAll() {
                for (const k of Object.keys(windows)) {
                    for (const p of windows[k].pills) p.close()
                }
            }

            property var windows: ({})
            readonly property date now: Clock.now

            property string pinned: ""
            readonly property var player: Media.pickPlayer(pinned)
            NowPlaying { id: nowPlaying; player: root.player }
            readonly property alias track: nowPlaying
            readonly property bool playing: Media.playing(player)

            Workspaces {
                id: spaces
                active: Object.keys(root.windows).some(k => root.windows[k].pills.some(p => p.shownPage === "workspaces"))
            }
            readonly property alias expose: spaces

            Variants {
                model: Quickshell.screens
                PanelWindow {
                    id: win
                    required property var modelData
                    screen: modelData
                    anchors {
                        top: true
                        left: true
                        right: true
                    }
                    implicitHeight: Math.min(modelData.height, root.reserve + 960)
                    exclusiveZone: root.reserve
                    color: "transparent"
                    WlrLayershell.layer: WlrLayer.Top
                    WlrLayershell.namespace: "quickshell-bar"
                    WlrLayershell.keyboardFocus: pills.some(p => p.open) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

                    mask: Region {
                        item: {
                            if (root.look.unified) return unifiedFloatingBg
                            if (root.look.strip) return fullStripBg
                            return leftPill.visible ? leftPill : null
                        }
                        Region { item: leftPill.visible && leftPill.t > 0 ? leftPill.card : null }
                        Region { item: !root.look.strip && !root.look.unified && mediaPill.visible ? mediaPill : null }
                        Region { item: mediaPill.visible && mediaPill.t > 0 ? mediaPill.card : null }
                        Region { item: !root.look.strip && !root.look.unified && centerPill.visible ? centerPill : null }
                        Region { item: centerPill.visible && centerPill.t > 0 ? centerPill.card : null }
                        Region { item: !root.look.strip && !root.look.unified && rightPill.visible ? rightPill : null }
                        Region { item: rightPill.visible && rightPill.t > 0 ? rightPill.card : null }
                    }

                    readonly property var pills: [leftPill, mediaPill, centerPill, rightPill]
                    Component.onCompleted: root.windows = Object.assign({}, root.windows, { [modelData.name]: win })
                    Component.onDestruction: {
                        const w = Object.assign({}, root.windows)
                        delete w[modelData.name]
                        root.windows = w
                    }

                    readonly property real inset: root.edge + 8
                    readonly property real gap: 8
                    readonly property real leftEnd: leftPill.visible ? leftPill.x + leftPill.width : 0
                    readonly property real rightStart: rightPill.visible ? rightPill.x : width
                    readonly property real centerRoom: leftPill.visible || rightPill.visible
                        ? width - 2 * Math.max(leftEnd, width - rightStart) - 2 * gap : width - 2 * inset

                    FocusScope {
                        id: barScope
                        anchors.fill: parent
                        focus: true
                        Keys.onEscapePressed: { for (const p of win.pills) p.close() }
                        readonly property bool anyPillOpen: win.pills.some(p => p.open)
                        onAnyPillOpenChanged: if (anyPillOpen) barScope.forceActiveFocus()

                        Rectangle {
                            id: fullStripBg
                            visible: root.look.strip === true && !root.look.unified
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: root.reserve
                            color: Theme.bg
                            border.width: 0
                        }

                        Rectangle {
                            id: unifiedFloatingBg
                            visible: root.look.unified === true
                            y: root.edge
                            x: root.edge
                            width: parent.width - root.edge * 2
                            height: root.pillH
                            radius: root.flare > 0 ? root.flare : 6
                            color: Theme.alpha(Theme.bg, 0.94)
                            border.width: 1
                            border.color: Theme.edge
                        }

                        Pill {
                            id: leftPill
                            ctx: root
                            screen: win.modelData
                            modules: root.look.left || []
                            align: "left"
                            x: win.inset
                            maxW: {
                                let rightEdge = win.rightStart
                                if (mediaPill.visible) rightEdge = mediaPill.x
                                else if (centerPill.visible) rightEdge = centerPill.x
                                return rightEdge - win.gap - x
                            }
                            hurry: centerPill.open || rightPill.open || mediaPill.open
                        }

                        Pill {
                            id: mediaPill
                            ctx: root
                            screen: win.modelData
                            modules: (root.look.left_extra || []).includes("media") ? ["media"] : []
                            align: "left"
                            x: leftPill.visible ? leftPill.x + leftPill.width + win.gap : win.inset
                            visible: modules.length > 0 && !!root.player && !!root.track.title
                            maxW: (centerPill.visible ? centerPill.x : win.rightStart) - win.gap - x
                            hurry: leftPill.open || centerPill.open || rightPill.open
                        }

                        Pill {
                            id: centerPill
                            ctx: root
                            screen: win.modelData
                            modules: root.look.center || []
                            align: "center"
                            x: (win.width - width) / 2
                            maxW: win.centerRoom
                            hurry: leftPill.open || rightPill.open
                        }

                        Pill {
                            id: rightPill
                            ctx: root
                            screen: win.modelData
                            modules: root.look.right || []
                            align: "right"
                            x: win.width - width - win.inset
                            maxW: x + width - (centerPill.visible ? centerPill.x + centerPill.width : win.leftEnd) - win.gap
                            hurry: leftPill.open || centerPill.open
                        }
                    }
                }
            }
        }
    }
}
