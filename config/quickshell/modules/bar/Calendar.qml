import QtQuick
import "../../core"
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Widgets

Item {
    id: cal
    property bool open: false
    readonly property bool ownHeight: true
    implicitHeight: mainRow.implicitHeight + 4

    property date today: new Date()
    property date month: new Date(today.getFullYear(), today.getMonth(), 1)
    property date picked: today
    property int slide: 1
    property string uptimeStr: ""

    function shift(n) {
        slide = n
        month = new Date(month.getFullYear(), month.getMonth() + n, 1)
        flip.restart()
    }

    function refreshUptime() {
        uptimeFile.reload()
        const sec = parseFloat(uptimeFile.text().trim().split(/\s+/)[0])
        if (!isNaN(sec)) {
            const h = Math.floor(sec / 3600)
            const m = Math.floor((sec % 3600) / 60)
            uptimeStr = (h > 0 ? (h + "h ") : "") + m + "m"
        }
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        blockLoading: true
        printErrors: false
    }

    Timer {
        interval: 30000
        running: cal.open
        repeat: true
        onTriggered: cal.refreshUptime()
    }

    function syncToday() {
        const now = Clock.now
        if (now.getDate() !== today.getDate() || now.getMonth() !== today.getMonth() || now.getFullYear() !== today.getFullYear()) {
            today = now
            grid.refill()
        }
    }

    Connections {
        target: Clock
        function onNowChanged() { cal.syncToday() }
        function onResumed() {
            cal.syncToday()
            cal.refreshUptime()
        }
    }

    onOpenChanged: {
        if (!open) return
        syncToday()
        refreshUptime()
    }

    Component.onCompleted: refreshUptime()

    SequentialAnimation {
        id: flip
        NumberAnimation { target: monthCol; property: "opacity"; to: 0; duration: 70 }
        NumberAnimation { target: monthCol; property: "shift"; to: -cal.slide * 8; duration: 70 }
        ScriptAction { script: { grid.refill(); monthCol.shift = cal.slide * 8 } }
        ParallelAnimation {
            NumberAnimation { target: monthCol; property: "opacity"; to: 1; duration: 140 }
            Settle { target: monthCol; property: "shift"; to: 0; duration: 180 }
        }
    }

    Row {
        id: mainRow
        width: parent.width
        spacing: 12

        Item {
            id: notifPane
            width: 266
            height: monthCol.implicitHeight

            Item {
                id: notifHeader
                width: parent.width
                height: 20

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
                        text: "messages"
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.bright
                    }

                    Label {
                        visible: Notifs.count > 0
                        text: "(" + Notifs.count + ")"
                        font.pixelSize: 10
                        color: Theme.dim
                    }
                }

                Label {
                    visible: Notifs.count > 0
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: "[clear]"
                    font.pixelSize: 10
                    color: clearHover.hovered ? Theme.bright : Theme.dim
                    HoverHandler { id: clearHover }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.clearAll()
                    }
                }
            }

            Rectangle {
                id: notifSepTop
                anchors.top: notifHeader.bottom
                anchors.topMargin: 6
                width: parent.width
                height: 1
                color: Theme.edge_subtle
            }

            Item {
                anchors.top: notifSepTop.bottom
                anchors.topMargin: 8
                anchors.bottom: parent.bottom
                width: parent.width

                Column {
                    visible: Notifs.count === 0
                    anchors.centerIn: parent
                    spacing: 6

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰂚"
                        font.family: Theme.iconFont
                        font.pixelSize: 22
                        color: Theme.dim
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "no messages"
                        font.pixelSize: 10
                        color: Theme.dim
                    }
                }

                ListView {
                    visible: Notifs.count > 0
                    anchors.fill: parent
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: Notifs.items

                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                        readonly property string cleanSummary: Notifs.plainText(modelData.summary)
                        readonly property string cleanBody: Notifs.plainText(modelData.body)
                        readonly property string appLabel: modelData.appName || "system"
                        readonly property string iconSrc: {
                            const ico = modelData.appIcon || ""
                            if (ico.startsWith("/")) return "file://" + ico
                            if (ico !== "") return Quickshell.iconPath(ico, true)
                            const de = modelData.desktopEntry || ""
                            return de !== "" ? Quickshell.iconPath(de, true) : ""
                        }
                        width: ListView.view ? ListView.view.width : notifPane.width
                        height: cardCol.implicitHeight + 14
                        radius: 2
                        color: cardArea.hovered ? Theme.panel_hover : Theme.surface_container
                        border.width: 1
                        border.color: critical ? Theme.warn : (cardArea.hovered ? Theme.edge : Theme.edge_subtle)

                        Behavior on color { ColorAnimation { duration: Theme.fast } }
                        Behavior on border.color { ColorAnimation { duration: Theme.fast } }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: Notifs.dismiss(card.modelData)
                        }

                        HoverHandler { id: cardArea }

                        Column {
                            id: cardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 7
                            spacing: 3

                            Item {
                                width: parent.width
                                height: 14

                                Row {
                                    anchors.left: parent.left
                                    anchors.right: metaRight.left
                                    anchors.rightMargin: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 5

                                    IconImage {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: card.iconSrc !== ""
                                        implicitSize: 11
                                        source: card.iconSrc
                                    }

                                    Label {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - (card.iconSrc !== "" ? 16 : 0)
                                        text: card.appLabel
                                        font.pixelSize: 9
                                        color: Theme.dim
                                        elide: Text.ElideRight
                                    }
                                }

                                Row {
                                    id: metaRight
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6

                                    Label {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Notifs.timeFor(card.modelData)
                                        font.pixelSize: 9
                                        color: Theme.dim
                                    }

                                    Label {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "×"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: closeHover.hovered ? Theme.warn : Theme.dim
                                        HoverHandler { id: closeHover }
                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -3
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Notifs.dismiss(card.modelData)
                                        }
                                    }
                                }
                            }

                            Label {
                                visible: card.cleanSummary !== ""
                                width: parent.width
                                text: card.cleanSummary
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.bright
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Label {
                                visible: card.cleanBody !== "" && card.cleanBody !== card.cleanSummary
                                width: parent.width
                                text: card.cleanBody
                                font.pixelSize: 10
                                color: Theme.fg
                                wrapMode: Text.Wrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }

                            Flow {
                                visible: (card.modelData.actions?.length ?? 0) > 0
                                width: parent.width
                                spacing: 4
                                topPadding: 2

                                Repeater {
                                    model: card.modelData.actions ?? []
                                    Rectangle {
                                        required property var modelData
                                        width: Math.min(cardCol.width, actLbl.implicitWidth + 10)
                                        height: 18
                                        radius: 2
                                        color: actArea.containsMouse ? Theme.bright : Theme.bg
                                        border.width: 1
                                        border.color: actArea.containsMouse ? Theme.bright : Theme.edge

                                        Label {
                                            id: actLbl
                                            anchors.centerIn: parent
                                            width: Math.min(implicitWidth, parent.width - 6)
                                            text: modelData.text || ""
                                            font.pixelSize: 9
                                            color: actArea.containsMouse ? Theme.ink : Theme.fg
                                            elide: Text.ElideRight
                                        }

                                        MouseArea {
                                            id: actArea
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: modelData.invoke()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            width: 1
            height: monthCol.implicitHeight
            color: Theme.edge_subtle
        }

        Item {
            id: monthWrap
            width: Math.max(200, parent.width - notifPane.width - 25)
            height: monthCol.implicitHeight
            clip: true

            Item {
                id: monthCol
                property real shift: 0
                transform: Translate { x: monthCol.shift }
                width: parent.width
                implicitHeight: calHeader.height + 6 + sep1.height + 8 + weekHeader.height + 4 + grid.height + 8 + sep2.height + 8 + footer.height

                Item {
                    id: calHeader
                    width: parent.width
                    height: 20

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            text: "~"
                            font.family: Theme.sans
                            font.pixelSize: 11
                            color: Theme.dim
                        }

                        Text {
                            text: Qt.formatDate(cal.month, "MMMM yyyy").toLowerCase()
                            font.family: Theme.sans
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.bright
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            text: "<"
                            font.family: Theme.sans
                            font.pixelSize: 11
                            font.bold: true
                            color: prevHover.hovered ? Theme.bright : Theme.dim
                            HoverHandler { id: prevHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: cal.shift(-1)
                            }
                        }

                        Text {
                            text: ">"
                            font.family: Theme.sans
                            font.pixelSize: 11
                            font.bold: true
                            color: nextHover.hovered ? Theme.bright : Theme.dim
                            HoverHandler { id: nextHover }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: cal.shift(1)
                            }
                        }
                    }
                }

                Rectangle {
                    id: sep1
                    anchors.top: calHeader.bottom
                    anchors.topMargin: 6
                    width: parent.width
                    height: 1
                    color: Theme.edge_subtle
                }

                Row {
                    id: weekHeader
                    anchors.top: sep1.bottom
                    anchors.topMargin: 8
                    width: parent.width
                    readonly property real cellW: width / 7

                    Repeater {
                        model: ["mo", "tu", "we", "th", "fr", "sa", "su"]
                        Item {
                            width: weekHeader.cellW
                            height: 14
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: Theme.sans
                                font.pixelSize: 10
                                font.bold: index >= 5
                                color: index >= 5 ? Theme.fg_subtle : Theme.dim
                            }
                        }
                    }
                }

                Grid {
                    id: grid
                    anchors.top: weekHeader.bottom
                    anchors.topMargin: 4
                    width: parent.width
                    columns: 7
                    readonly property real cellW: width / 7
                    readonly property real cellH: 25
                    property var cells: []

                    function daysInMonth(y, m) { return new Date(y, m + 1, 0).getDate() }
                    function firstDay(y, m) { return (new Date(y, m, 1).getDay() + 6) % 7 }

                    function refill() {
                        const y = cal.month.getFullYear(), m = cal.month.getMonth()
                        const total = daysInMonth(y, m), start = firstDay(y, m)
                        const prevTotal = daysInMonth(y, m - 1)
                        const nextCells = []

                        for (let i = start - 1; i >= 0; i--) nextCells.push({ day: prevTotal - i, inMonth: false })
                        for (let i = 1; i <= total; i++) nextCells.push({ day: i, inMonth: true })
                        for (let i = 1; nextCells.length < 42; i++) nextCells.push({ day: i, inMonth: false })
                        cells = nextCells
                    }

                    Component.onCompleted: refill()

                    Repeater {
                        model: 42
                        Item {
                            required property int index
                            readonly property var cell: grid.cells[index] ?? ({ day: 1, inMonth: false })
                            width: grid.cellW
                            height: grid.cellH

                            readonly property bool isToday: {
                                const now = cal.today
                                return cell.inMonth && cell.day === now.getDate() && cal.month.getMonth() === now.getMonth() && cal.month.getFullYear() === now.getFullYear()
                            }
                            readonly property bool isPicked: {
                                const p = cal.picked
                                return cell.inMonth && cell.day === p.getDate() && cal.month.getMonth() === p.getMonth() && cal.month.getFullYear() === p.getFullYear()
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: 22
                                height: 18
                                radius: 2
                                color: isToday ? Theme.bright : (dayArea.containsMouse ? Theme.panel_hover : "transparent")
                                visible: isToday || isPicked || dayArea.containsMouse
                                border.width: isPicked && !isToday ? 1 : 0
                                border.color: Theme.bright
                            }

                            Text {
                                anchors.centerIn: parent
                                text: String(cell.day).padStart(2, " ")
                                font.family: Theme.sans
                                font.pixelSize: 11
                                font.bold: isToday
                                color: isToday ? Theme.ink : isPicked ? Theme.bright : cell.inMonth ? Theme.fg : Theme.dim
                                opacity: cell.inMonth ? 1 : 0.35
                            }

                            Hover {
                                id: dayArea
                                anchors.fill: parent
                                onClicked: {
                                    if (cell.inMonth) {
                                        cal.picked = new Date(cal.month.getFullYear(), cal.month.getMonth(), cell.day)
                                    } else {
                                        cal.shift(cell.day > 15 ? -1 : 1)
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: sep2
                    anchors.top: grid.bottom
                    anchors.topMargin: 8
                    width: parent.width
                    height: 1
                    color: Theme.edge_subtle
                }

                Item {
                    id: footer
                    anchors.top: sep2.bottom
                    anchors.topMargin: 8
                    width: parent.width
                    height: 16

                    Row {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        Text {
                            text: "~"
                            font.family: Theme.sans
                            font.pixelSize: 10
                            color: Theme.dim
                        }

                        Text {
                            text: "uptime: " + (cal.uptimeStr !== "" ? cal.uptimeStr : "...")
                            font.family: Theme.sans
                            font.pixelSize: 10
                            color: Theme.fg_subtle
                        }
                    }
                }
            }
        }
    }
}
