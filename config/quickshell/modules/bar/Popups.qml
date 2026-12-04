import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../core"

Item {
    id: popups
    property var pill: null
    property var ctx: null

    component TrayPopup: Column {
        id: trayMenu
        property var item: null
        readonly property bool ownHeight: true
        width: parent ? parent.width : 220
        spacing: 6
        property var stack: []
        readonly property var current: stack.length > 0 ? stack[stack.length - 1] : (item ? item.menu : null)
        onItemChanged: stack = []
        QsMenuOpener { id: opener; menu: trayMenu.current }

        Item {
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

                IconImage {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: (trayMenu.item?.icon ?? "") !== ""
                    implicitSize: 13
                    source: trayMenu.item?.icon ?? ""
                }

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (trayMenu.item ? (trayMenu.item.tooltipTitle || trayMenu.item.title || trayMenu.item.id) : "tray").toLowerCase()
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.bright
                    elide: Text.ElideRight
                    width: trayMenu.width - 60
                }
            }

            Label {
                visible: trayMenu.stack.length > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "< back"
                font.pixelSize: 10
                color: backArea.hovered ? Theme.bright : Theme.dim
                HoverHandler { id: backArea }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (trayMenu.stack.length > 0) {
                            trayMenu.stack = trayMenu.stack.slice(0, -1)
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
            id: menuRect
            width: parent.width
            readonly property int itemCount: opener.children ? (opener.children.count ?? (opener.children.values ? opener.children.values.length : 0)) : 0
            implicitHeight: Math.min(260, Math.max(28, itemCount > 0 ? menuCol.implicitHeight : 24))
            height: implicitHeight
            radius: 2
            color: "transparent"

            Label {
                visible: menuRect.itemCount === 0
                anchors.centerIn: parent
                text: "no menu items"
                font.pixelSize: 10
                color: Theme.dim
            }

            Flickable {
                anchors.fill: parent
                contentHeight: menuCol.implicitHeight
                clip: true
                visible: menuRect.itemCount > 0

                Column {
                    id: menuCol
                    width: parent.width
                    spacing: 1

                    Repeater {
                        model: opener.children
                        Rectangle {
                            required property var modelData
                            width: parent.width
                            height: modelData.isSeparator ? 7 : 24
                            radius: 2
                            color: itemArea.containsMouse && !modelData.isSeparator ? Theme.panel_hover : "transparent"

                            Rectangle {
                                visible: modelData.isSeparator
                                anchors.centerIn: parent
                                width: parent.width - 8
                                height: 1
                                color: Theme.edge_subtle
                            }

                            Row {
                                visible: !modelData.isSeparator
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 8

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: (modelData.icon ?? "") !== ""
                                    implicitSize: 12
                                    source: modelData.icon ?? ""
                                }

                                Label {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (modelData.text ?? "").replace(/&/g, "").toLowerCase()
                                    font.pixelSize: 10
                                    color: itemArea.containsMouse ? Theme.bright : (modelData.enabled ? Theme.fg : Theme.dim)
                                    elide: Text.ElideRight
                                    width: parent.width - ((modelData.icon ?? "") !== "" ? 32 : 16) - (modelData.hasChildren ? 14 : 0)
                                }

                                Label {
                                    visible: modelData.hasChildren
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ">"
                                    font.pixelSize: 9
                                    color: Theme.dim
                                }
                            }

                            MouseArea {
                                id: itemArea
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !modelData.isSeparator && modelData.enabled
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (modelData.hasChildren) {
                                        trayMenu.stack = trayMenu.stack.concat([modelData])
                                    } else {
                                        if (typeof modelData.triggered === "function") modelData.triggered()
                                        if (popups.pill) popups.pill.close()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
