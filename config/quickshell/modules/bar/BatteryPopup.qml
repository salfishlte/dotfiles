import QtQuick
import "../../core"

Item {
    id: root
    property bool open: false
    readonly property bool ownHeight: true

    readonly property real chargePct: Power.hasBattery ? (Power.charge * 100) : 100
    readonly property string rateStr: (Power.rateW > 0.05 ? Power.rateW.toFixed(1) : "0.0") + " w"

    readonly property string timeStr: {
        const sec = Power.timeSec
        if (!sec || sec <= 0 || isNaN(sec)) return ""
        const h = Math.floor(sec / 3600)
        const m = Math.floor((sec % 3600) / 60)
        const suffix = Power.charging ? "to full" : "left"
        return h > 0 ? `${h}h ${m}m ${suffix}` : `${m}m ${suffix}`
    }

    readonly property string stateLabel: {
        if (Power.charging) return "charging"
        if (Power.full) return "fully charged"
        return "discharging"
    }

    readonly property string badgeStr: {
        if (Power.charging) return "charging"
        if (Power.full) return "full"
        return "on battery"
    }

    readonly property string statusStr: root.timeStr !== "" ? root.timeStr : root.stateLabel

    Timer {
        interval: 3000
        running: root.open
        repeat: true
        onTriggered: Power.refresh()
    }

    onOpenChanged: if (open) Power.refresh()

    implicitHeight: col.implicitHeight + 4

    component DetailRow: Item {
        property string label: ""
        property string value: ""
        width: parent ? parent.width : 0
        height: 14

        Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            font.pixelSize: 10
            color: Theme.dim
        }

        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: parent.value
            font.pixelSize: 10
            font.bold: true
            color: Theme.bright
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: 12

        Item {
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
                    text: "battery"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.bright
                }
            }

            Label {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.badgeStr
                font.pixelSize: 10
                color: Power.charging ? Theme.bright : Theme.dim
            }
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
            color: Theme.panel_hover
            border.width: 1
            border.color: Theme.edge

            Item {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                Label {
                    id: iconLabel
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    horizontalAlignment: Text.AlignHCenter
                    text: Power.glyph()
                    font.family: Theme.iconFont
                    font.pixelSize: 18
                    color: Theme.bright
                }

                Column {
                    anchors.left: iconLabel.right
                    anchors.leftMargin: 10
                    anchors.right: chargeLabel.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Label {
                        width: parent.width
                        text: (Power.modelName || "internal battery").toLowerCase()
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.bright
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: root.statusStr
                        font.pixelSize: 9
                        color: Theme.dim
                        elide: Text.ElideRight
                    }
                }

                Label {
                    id: chargeLabel
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root.chargePct) + "%"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.bright
                }
            }
        }

        Rectangle {
            id: track
            width: parent.width
            height: 4
            radius: 2
            color: Theme.surface_container
            border.width: 1
            border.color: Theme.edge_subtle

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                radius: 2
                width: Math.max(0, Math.min(track.width, track.width * (root.chargePct / 100)))
                color: Theme.bright

                Behavior on width {
                    NumberAnimation { duration: Theme.move; easing.type: Easing.OutCubic }
                }
            }
        }

        Item {
            width: parent.width
            height: 14

            Label {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "details"
                font.pixelSize: 9
                font.bold: true
                color: Theme.dim
            }
        }

        Rectangle {
            width: parent.width
            height: detailsCol.implicitHeight + 16
            radius: 2
            color: Theme.surface_container
            border.width: 1
            border.color: Theme.edge_subtle

            Column {
                id: detailsCol
                anchors.fill: parent
                anchors.margins: 8
                spacing: 6

                DetailRow {
                    label: Power.charging ? "charge power" : "power usage"
                    value: root.rateStr
                }

                DetailRow {
                    label: "health"
                    value: Power.healthPct !== "" ? Power.healthPct : "--"
                }

                DetailRow {
                    visible: Power.cycleCount > 0
                    label: "cycle count"
                    value: String(Power.cycleCount)
                }
            }
        }
    }
}
