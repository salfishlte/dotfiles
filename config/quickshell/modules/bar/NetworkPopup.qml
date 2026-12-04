import QtQuick
import "../../core"
import Quickshell
import Quickshell.Io
import Quickshell.Networking

Item {
    id: root
    property bool open: false
    readonly property bool ownHeight: true

    readonly property var wifiDev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property string wifiDevice: wifiDev ? wifiDev.name : ""

    property var nmList: []
    property bool hasNmList: false
    property double lastScanAt: 0
    readonly property bool refreshing: scanProc.running

    readonly property var fallbackList: {
        if (!wifiDev || !wifiEnabled) return []
        const items = []
        for (const n of wifiDev.networks.values) {
            if (!n.name) continue
            const sig = Math.round(n.signalStrength > 1 ? n.signalStrength : n.signalStrength * 100)
            items.push({
                name: n.name,
                signal: sig,
                connected: !!n.connected,
                security: n.security !== WifiSecurityType.Open ? "sec" : ""
            })
        }
        items.sort((a, b) => (b.connected - a.connected) || (b.signal - a.signal))
        return items
    }

    readonly property var netList: wifiEnabled ? (hasNmList ? nmList : fallbackList) : []
    readonly property var activeNet: netList.find(i => i.connected) ?? null

    readonly property string heroTitle: {
        if (activeNet) return activeNet.name.toLowerCase()
        return wifiEnabled ? "no connection" : "wi-fi disabled"
    }

    readonly property string heroSubtitle: {
        if (activeNet) return "connected"
        return wifiEnabled ? "select network below" : "toggle switch above"
    }

    readonly property string emptyText: {
        if (refreshing) return "scanning..."
        return wifiEnabled ? "no networks found" : "wi-fi is turned off"
    }

    function splitNmcliLine(line) {
        const parts = []
        let cur = ""
        let esc = false
        for (let i = 0; i < line.length; i++) {
            const ch = line[i]
            if (esc) {
                cur += ch
                esc = false
            } else if (ch === "\\") {
                esc = true
            } else if (ch === ":") {
                parts.push(cur)
                cur = ""
            } else {
                cur += ch
            }
        }
        parts.push(cur)
        return parts
    }

    function parseNmcli(text) {
        const bySsid = {}
        for (const line of text.split("\n")) {
            if (!line) continue
            const p = splitNmcliLine(line)
            if (p.length < 3) continue
            const inUse = (p[0].trim() === "*")
            const ssid = p[1].trim()
            if (!ssid || ssid === "--") continue
            const sig = parseInt(p[2].trim()) || 0
            const sec = (p[3] || "").trim()
            const prev = bySsid[ssid]
            if (!prev || (inUse && !prev.connected) || (!prev.connected && sig > prev.signal)) {
                bySsid[ssid] = { name: ssid, signal: sig, connected: inUse, security: sec }
            }
        }
        const items = Object.keys(bySsid).map(k => bySsid[k])
        items.sort((a, b) => (b.connected - a.connected) || (b.signal - a.signal))
        return items
    }

    function mergeList(items) {
        if (!hasNmList || items.length >= nmList.length) {
            nmList = items
            hasNmList = true
            return
        }
        const bySsid = {}
        for (const item of items) bySsid[item.name] = item
        const merged = []
        const seen = {}
        for (const prev of nmList) {
            const cur = bySsid[prev.name]
            merged.push(cur ?? { name: prev.name, signal: prev.signal, connected: false, security: prev.security })
            seen[prev.name] = true
        }
        for (const item of items) {
            if (!seen[item.name]) merged.push(item)
        }
        merged.sort((a, b) => (b.connected - a.connected) || (b.signal - a.signal))
        nmList = merged
        hasNmList = true
    }

    Process {
        id: listProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.wifiEnabled) return
                root.mergeList(root.parseNmcli(text))
            }
        }
    }

    Process {
        id: scanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "yes"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.wifiEnabled) return
                const items = root.parseNmcli(text)
                if (items.length === 0 && root.hasNmList) return
                root.nmList = items
                root.hasNmList = true
                root.lastScanAt = Date.now()
            }
        }
    }

    function resetState() {
        nmList = []
        hasNmList = false
        lastScanAt = 0
    }

    function refreshList() {
        if (!wifiEnabled) {
            resetState()
            return
        }
        listProc.running = true
        if (Date.now() - lastScanAt > 15000 || nmList.length <= 1) fullScan()
    }

    function fullScan() {
        if (!wifiEnabled || scanProc.running) return
        scanProc.running = true
    }

    onWifiEnabledChanged: {
        if (!wifiEnabled) {
            resetState()
        } else if (open) {
            refreshList()
            pollTimer.restart()
        }
    }

    onOpenChanged: if (open) refreshList()
    Component.onCompleted: if (open) refreshList()

    Connections {
        target: root.wifiDev
        function onConnectedChanged() { if (root.open) root.refreshList() }
    }

    implicitHeight: col.implicitHeight + 4

    Column {
        id: col
        width: parent.width
        spacing: 12

        Item {
            id: header
            width: parent.width
            height: 18

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Label {
                    text: "~"
                    font.pixelSize: 11
                    color: Theme.dim
                }

                Label {
                    text: "network"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.bright
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 18
                radius: 2
                color: toggleArea.containsMouse ? Theme.panel_hover : (root.wifiEnabled ? Theme.surface_container : "transparent")
                border.width: 1
                border.color: root.wifiEnabled ? Theme.bright : Theme.edge

                Behavior on color { ColorAnimation { duration: Theme.fast } }
                Behavior on border.color { ColorAnimation { duration: Theme.fast } }

                Label {
                    anchors.centerIn: parent
                    text: root.wifiEnabled ? "on" : "off"
                    font.pixelSize: 10
                    font.bold: root.wifiEnabled
                    color: root.wifiEnabled ? Theme.bright : Theme.dim
                }

                MouseArea {
                    id: toggleArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const target = !root.wifiEnabled
                        Networking.wifiEnabled = target
                        if (!target) root.resetState()
                        else pollTimer.restart()
                    }
                }
            }
        }

        Timer {
            id: pollTimer
            interval: 600
            onTriggered: root.refreshList()
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.edge_subtle
        }

        Rectangle {
            width: parent.width
            height: 48
            radius: 2
            color: root.activeNet ? Theme.panel_hover : Theme.surface_container
            border.width: 1
            border.color: root.activeNet ? Theme.edge : Theme.edge_subtle

            Item {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                Label {
                    id: heroGlyph
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    horizontalAlignment: Text.AlignHCenter
                    text: root.activeNet ? Theme.wifiGlyph(root.activeNet.signal) : "󰤮"
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                    color: root.activeNet ? Theme.bright : Theme.dim
                }

                Column {
                    anchors.left: heroGlyph.right
                    anchors.leftMargin: 10
                    anchors.right: heroPct.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Label {
                        width: parent.width
                        text: root.heroTitle
                        font.pixelSize: 11
                        font.bold: true
                        color: root.activeNet ? Theme.bright : Theme.dim
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: root.heroSubtitle
                        font.pixelSize: 9
                        color: Theme.dim
                    }
                }

                Label {
                    id: heroPct
                    visible: !!root.activeNet
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.activeNet ? (root.activeNet.signal + "%") : ""
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.bright
                }
            }
        }

        Item {
            width: parent.width
            height: 14

            Label {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "available networks"
                font.pixelSize: 9
                font.bold: true
                color: Theme.dim
            }

            Label {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: String(root.netList.length)
                font.pixelSize: 9
                color: Theme.dim
            }
        }

        Rectangle {
            width: parent.width
            height: 152
            radius: 2
            color: "transparent"

            Label {
                visible: root.netList.length === 0
                anchors.centerIn: parent
                text: root.emptyText
                font.pixelSize: 10
                color: Theme.dim
            }

            Flickable {
                anchors.fill: parent
                contentHeight: netCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: netCol
                    width: parent.width
                    spacing: 3

                    Repeater {
                        model: root.netList

                        Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 28
                            radius: 2
                            color: modelData.connected ? Theme.panel_hover : (netArea.containsMouse ? Theme.surface_container : "transparent")
                            border.width: 1
                            border.color: modelData.connected ? Theme.bright : (netArea.containsMouse ? Theme.edge : "transparent")

                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                            Behavior on border.color { ColorAnimation { duration: Theme.fast } }

                            Item {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8

                                Label {
                                    id: rowGlyph
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16
                                    horizontalAlignment: Text.AlignHCenter
                                    text: Theme.wifiGlyph(modelData.signal)
                                    font.family: Theme.iconFont
                                    font.pixelSize: 13
                                    color: (modelData.connected || netArea.containsMouse) ? Theme.bright : Theme.fg
                                }

                                Label {
                                    anchors.left: rowGlyph.right
                                    anchors.leftMargin: 8
                                    anchors.right: rowBadge.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name.toLowerCase()
                                    font.pixelSize: 10
                                    font.bold: modelData.connected
                                    color: (modelData.connected || netArea.containsMouse) ? Theme.bright : Theme.fg
                                    elide: Text.ElideRight
                                }

                                Item {
                                    id: rowBadge
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 14
                                    height: 14

                                    Label {
                                        visible: modelData.security !== "" && !modelData.connected
                                        anchors.centerIn: parent
                                        text: "󰌾"
                                        font.family: Theme.iconFont
                                        font.pixelSize: 12
                                        color: Theme.dim
                                    }

                                    Label {
                                        visible: modelData.connected
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.bright
                                    }
                                }
                            }

                            MouseArea {
                                id: netArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.connected) {
                                        if (root.wifiDev) root.wifiDev.disconnect()
                                        else if (root.wifiDevice !== "") Quickshell.execDetached(["nmcli", "dev", "disconnect", root.wifiDevice])
                                    } else {
                                        Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", modelData.name])
                                    }
                                    pollTimer.restart()
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.edge_subtle
        }

        Rectangle {
            id: scanBtn
            width: parent.width
            height: 28
            radius: 2
            color: scanArea.containsMouse ? Theme.panel_hover : Theme.surface_container
            border.width: 1
            border.color: scanArea.containsMouse ? Theme.bright : Theme.edge

            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Behavior on border.color { ColorAnimation { duration: Theme.fast } }

            Row {
                anchors.centerIn: parent
                spacing: 6

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󰑐"
                    font.family: Theme.iconFont
                    font.pixelSize: 13
                    color: scanArea.containsMouse ? Theme.bright : Theme.fg
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.refreshing ? "scanning..." : "refresh"
                    font.pixelSize: 10
                    font.bold: true
                    color: scanArea.containsMouse ? Theme.bright : Theme.fg
                }
            }

            MouseArea {
                id: scanArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.fullScan()
            }
        }
    }
}
