import QtQuick
import "../../core"

Item {
    id: self
    property var ctx
    property var screen
    property var modules: []
    property string align: "center"
    property real maxW: 10000
    property bool hurry: false
    readonly property real pillH: ctx.pillH

    function radius(h) {
        const shape = ctx.look.shape
        if (shape === "capsule") return h / 2
        if (shape === "square") return 0
        const r = ctx.look.rounding !== undefined ? ctx.look.rounding : Theme.rounding
        return Math.min(r, h / 2)
    }

    readonly property var opens: ({
        workspaces: "workspaces",
        datetime: "calendar",
        battery: "battery",
        network: "network"
    })

    function has(page) {
        return modules.some(m => opens[m] === page)
    }

    function dividerOn(i) {
        const showing = j => {
            const m = moduleList.count > j ? moduleList.itemAt(j) : null
            return !!m && m.name !== "|" && m.present
        }
        let before = false, after = false
        for (let j = i - 1; j >= 0 && modules[j] !== "|"; j--) before = before || showing(j)
        for (let j = i + 1; j < modules.length && modules[j] !== "|"; j++) after = after || showing(j)
        return before && after
    }

    readonly property var widths: ({ workspaces: 560, network: 280, calendar: 560, battery: 280, tray: 220 })
    readonly property var widest: ({ workspaces: 640, network: 300, calendar: 600, battery: 300, tray: 260 })
    readonly property int pad: 16
    property string page: ""
    property var tray: null
    property bool pinned: false
    readonly property bool open: page !== ""
    readonly property string shownPage: front.page
    readonly property var shownTray: front.tray

    function show(p, t, pin) {
        closeDelay.stop()
        openDelay.stop()
        if (p === "") { close(); return }
        pinned = !!pin
        place(p, t ?? null)
    }

    function place(p, t) {
        page = p
        tray = t
        if (front.page === p && front.tray === t) return
        if (self.t > 0) {
            back.page = p
            back.tray = t
            frontIsA = !frontIsA
        } else {
            front.page = p
            front.tray = t
        }
    }

    function close() {
        openDelay.stop()
        closeDelay.stop()
        pinned = false
        page = ""
    }

    function toggle(p, t) {
        if (open && page === p && (p !== "tray" || tray === t)) {
            if (!pinned) pinned = true
            else close()
        } else {
            show(p, t, true)
        }
    }

    property string pending: ""
    property var pendingTray: null
    property var pendingFrom: null

    function rest(p, t, from) {
        closeDelay.stop()
        pendingFrom = from ?? null
        if (open) {
            if (!pinned) show(p, t, false)
        } else {
            pending = p
            pendingTray = t ?? null
            openDelay.restart()
        }
    }

    function unrest(from) {
        if (pendingFrom === (from ?? null)) openDelay.stop()
    }

    readonly property bool hovered: hover.hovered || barHover.hovered
    readonly property bool holdOpen: pinned || (open && !!front.item?.holdOpen)

    onHoveredChanged: {
        if (hovered) closeDelay.stop()
        else { openDelay.stop(); if (open && !holdOpen) closeDelay.restart() }
    }
    onHoldOpenChanged: if (!holdOpen && !hovered && open) closeDelay.restart()

    Timer { id: openDelay; interval: 140; onTriggered: self.show(self.pending, self.pendingTray, false) }
    Timer { id: closeDelay; interval: 250; onTriggered: if (!self.holdOpen && !self.hovered) self.close() }

    readonly property real rawW: row.implicitWidth + (ctx.look.strip ? 0 : 12)
    property real slack: 0
    Behavior on slack { Settle { duration: Theme.fast } }
    onRawWChanged: if (!ctx.look.strip) settleWait.restart()
    Timer { id: settleWait; interval: Theme.move + 80; onTriggered: self.slack = self.ctx.look.strip ? 0 : (2 * Math.ceil(self.rawW / 2) - self.rawW) }
    Component.onCompleted: if (!ctx.look.strip) settleWait.restart()

    readonly property real rowW: rawW + slack
    readonly property real targetW: Math.min(maxW, widths[shownPage] ?? Math.max(rowW, 340))
    property real bodyW: targetW
    readonly property bool ownHeight: !!front.item && !!front.item.ownHeight
    property real bodyH: front.item ? (ownHeight ? front.item.implicitHeight : Math.ceil(front.item.implicitHeight)) + 28 : 0
    Behavior on bodyW { enabled: self.t === 1; Settle { duration: Theme.move } }
    Behavior on bodyH { enabled: self.t === 1 && !self.ownHeight; Settle { duration: Theme.move } }

    property real t: open ? 1 : 0
    Behavior on t {
        NumberAnimation {
            duration: self.hurry && !self.open ? Theme.fast : Theme.move
            easing.type: Easing.BezierSpline
            easing.bezierCurve: self.open ? Theme.settle : Theme.leave
        }
    }
    onTChanged: if (t === 0 && !open) {
        pinned = false
        a.page = ""
        a.tray = null
        b.page = ""
        b.tray = null
    }

    y: ctx.attached ? 0 : ctx.edge
    width: rowW
    height: pillH
    visible: modules.length > 0
    z: open ? 2 : (t > 0 ? 1 : 0)
    readonly property alias card: card
    property bool frontIsA: true
    readonly property Item front: frontIsA ? a : b
    readonly property Item back: frontIsA ? b : a

    Item {
        id: barPill
        x: 0
        y: 0
        width: self.rowW
        height: self.pillH

        HoverHandler { id: barHover }

        Rectangle {
            anchors.fill: parent
            radius: self.radius(self.pillH)
            color: (self.ctx.look.unified || self.ctx.look.strip) ? "transparent" : Theme.bg
            border.width: (self.ctx.look.unified || self.ctx.look.strip) ? 0 : 1
            border.color: (self.ctx.look.unified || self.ctx.look.strip) ? "transparent" : Theme.edge
        }

        Row {
            id: row
            x: self.ctx.look.strip ? 0 : (6 + self.slack / 2)
            y: 0
            height: self.pillH
            spacing: 0
            Repeater {
                id: moduleList
                model: self.modules
                Module {
                    required property string modelData
                    required property int index
                    slot: index
                    name: modelData
                    pill: self
                    ctx: self.ctx
                }
            }
        }
    }

    Item {
        id: card
        readonly property real popupW: Math.min(self.widest[self.shownPage] ?? 600, self.widths[self.shownPage] ?? self.bodyW)
        x: {
            if (self.align === "left") return 0
            if (self.align === "right") return self.rowW - popupW
            return Math.round((self.rowW - popupW) / 2)
        }
        y: self.pillH + 8
        width: popupW
        height: Math.round(self.bodyH)
        visible: self.t > 0
        opacity: self.t
        transform: Translate { y: (1 - self.t) * -8 }

        Item {
            anchors.bottom: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 8
        }

        HoverHandler { id: hover; margin: 4 }

        Rectangle {
            anchors.fill: parent
            radius: 3
            color: Theme.bg
            border.width: 1
            border.color: Theme.edge
        }

        Item {
            anchors.fill: parent
            clip: true
            Slot { id: a; front: self.frontIsA }
            Slot { id: b; front: !self.frontIsA }
        }
    }

    component Slot: Loader {
        id: slot
        property string page: ""
        property var tray: null
        property bool front: false
        property real f: front ? 1 : 0
        Behavior on f { Settle { duration: Theme.move } }
        x: Math.round((parent.width - width) / 2)
        y: 14
        property real held: 0
        Binding on held {
            when: slot.front
            value: 2 * Math.floor((Math.min(self.widest[slot.page] ?? Infinity,
                self.widths[slot.page] ?? self.bodyW) - self.pad * 2) / 2)
            restoreMode: Binding.RestoreNone
        }
        width: held
        opacity: Math.max(0, self.t * 2 - 1) * f
        visible: opacity > 0
        z: front ? 1 : 0
        transform: Translate { y: (1 - slot.f) * 8 }
        Rise { target: slot.item }
        sourceComponent: ({ workspaces: workspacesC, tray: trayC, calendar: calendarC, battery: batteryPopupC, network: networkPopupC })[page] ?? null
    }

    Popups { id: popups; pill: self; ctx: self.ctx }
    Component { id: workspacesC; Workspaces.Page { expose: self.ctx.expose; screen: self.screen; onPicked: self.close() } }
    Component { id: calendarC; Calendar { open: self.open && self.page === "calendar" } }
    Component { id: trayC; Popups.TrayPopup { item: parent ? parent.tray : null } }
    Component { id: batteryPopupC; BatteryPopup { open: self.open && self.page === "battery" } }
    Component { id: networkPopupC; NetworkPopup { open: self.open && self.page === "network" } }
}
