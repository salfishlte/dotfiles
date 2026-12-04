pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property var activeNotif: null
    property string senderName: ""
    property string previewText: ""
    property bool isShowing: false

    property var _times: ({})
    property int _rev: 0

    readonly property var items: {
        _rev
        return [...server.trackedNotifications.values].reverse()
    }
    readonly property int count: items.length

    function plainText(raw) {
        if (!raw) return ""
        return raw
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<[^>]*>/g, "")
            .replace(/&amp;/g, "&")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">")
            .replace(/&quot;/g, "\"")
            .replace(/&#39;/g, "'")
            .replace(/&nbsp;/g, " ")
            .trim()
    }

    function fitText(raw, limit) {
        const s = plainText(raw).replace(/\s+/g, " ").trim()
        return s.length > limit ? s.substring(0, limit - 1) + "…" : s
    }

    function timeFor(n) {
        _rev
        return (n && _times[n.id]) ? _times[n.id] : ""
    }

    function dismiss(n) {
        if (!n) return
        if (activeNotif === n) {
            dismissTimer.stop()
            isShowing = false
            activeNotif = null
        }
        n.dismiss()
    }

    function clearAll() {
        dismissTimer.stop()
        isShowing = false
        activeNotif = null
        for (const n of [...server.trackedNotifications.values]) {
            n.dismiss()
        }
        _times = ({})
        _rev++
    }

    Timer {
        id: dismissTimer
        interval: 5000
        repeat: false
        onTriggered: {
            root.isShowing = false
            root.activeNotif = null
        }
    }

    function received(n) {
        n.tracked = true
        const firstSeen = !(_times[n.id])
        _times[n.id] = Qt.formatTime(new Date(), "hh:mm")
        _rev++

        if (firstSeen) {
            n.closed.connect(() => {
                if (root.activeNotif === n) {
                    dismissTimer.stop()
                    root.isShowing = false
                    root.activeNotif = null
                }
                delete root._times[n.id]
                root._rev++
            })
        }

        root.activeNotif = n
        root.senderName = fitText(n.summary || n.appName || "notification", 20)
        root.previewText = fitText(n.body, 30) || fitText(n.summary, 30)
        root.isShowing = true
        dismissTimer.restart()
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => root.received(n)
    }
}
