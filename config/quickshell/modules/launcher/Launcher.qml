import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import "../../core"

PanelWindow {
    id: win
    signal done()
    property bool shown: false
    property real t: shown ? 1 : 0
    property string activeTab: "apps"
    property string filter: ""
    property int selectedIndex: 0
    property bool wallNav: false
    property var wallpapers: []

    Behavior on t {
        NumberAnimation {
            duration: Theme.move
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.shown ? Theme.settle : Theme.leave
        }
    }

    readonly property int barCardY: Theme.barCardY

    screen: Hypr.focusedScreen()
    visible: shown || t > 0
    onVisibleChanged: if (visible && shown) searchInput.forceActiveFocus()
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    HyprlandFocusGrab {
        active: win.shown
        windows: [win]
    }

    function toggle() {
        if (shown) close()
        else open()
    }

    function open() {
        filter = ""
        searchInput.text = ""
        selectedIndex = 0
        wallNav = false
        activeTab = "apps"
        shown = true
        searchInput.forceActiveFocus()
    }

    function close() {
        shown = false
        done()
    }

    function switchTab(tab) {
        if (activeTab === tab) return
        activeTab = tab
        filter = ""
        searchInput.text = ""
        selectedIndex = 0
        wallNav = false
        if (tab === "wallpapers") {
            loadWallpapers.running = true
            Hypr.refreshWallpaper()
        }
        searchInput.forceActiveFocus()
    }

    onSelectedIndexChanged: {
        if (activeTab === "apps") appsList.positionViewAtIndex(selectedIndex, ListView.Contain)
        else wallsGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
    }

    Process {
        id: loadWallpapers
        command: [
            "find", "-L", Hypr.home + "/Pictures/wallpapers", "-maxdepth", "1", "-type", "f",
            "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n").filter(l => l.trim().length > 0).sort()
                win.wallpapers = lines.map(p => ({
                    path: p,
                    name: p.split("/").pop()
                }))
            }
        }
    }

    readonly property var ignoredIds: [
        "avahi-discover", "bssh", "bvnc", "lstopo", "qv4l2", "qvidcap",
        "xgps", "xgpsspeed", "user-dirs-update-gtk", "xdg-desktop-portal-gtk",
        "org.freedesktop.Xwayland", "nautilus-autorun-software", "code-oss-url-handler",
        "code-url-handler", "kitty-open", "rofi-theme-selector"
    ]

    readonly property var allApps: DesktopEntries.applications.values.filter(a => {
        if (!a || a.noDisplay || !a.name) return false
        const id = (a.id || "").replace(/\.desktop$/, "").toLowerCase()
        return !win.ignoredIds.includes(id)
    })

    readonly property var filteredApps: {
        const q = filter.trim().toLowerCase()
        if (!q) return allApps
        return allApps.filter(a => (a.name || "").toLowerCase().includes(q) || (a.genericName || "").toLowerCase().includes(q))
    }

    readonly property var filteredWallpapers: {
        const q = filter.trim().toLowerCase()
        if (!q) return wallpapers
        return wallpapers.filter(w => w.name.toLowerCase().includes(q))
    }

    readonly property int contentHeight: {
        if (activeTab === "apps") {
            return filteredApps.length > 0 ? Math.min(305, filteredApps.length * 38 - 2) : 48
        }
        const rows = Math.ceil(filteredWallpapers.length / 2)
        return rows > 0 ? Math.min(305, rows * 120 + (rows - 1) * 8) : 48
    }

    function moveSelection(delta) {
        const list = activeTab === "apps" ? filteredApps : filteredWallpapers
        if (list.length === 0) return
        if (activeTab === "wallpapers" && !wallNav) {
            wallNav = true
            selectedIndex = 0
            return
        }
        selectedIndex = Math.max(0, Math.min(list.length - 1, selectedIndex + delta))
    }

    function applyWallpaper(wall) {
        if (!wall) return
        Hypr.currentWall = wall.path
        close()
        Quickshell.execDetached(["awww", "img", wall.path, "--transition-type", "wipe", "--transition-fps", "60"])
        Quickshell.execDetached(["ln", "-sf", wall.path, Hypr.home + "/.cache/current_wallpaper"])
        Quickshell.execDetached(["python3", "-B", Hypr.home + "/.config/quickshell/scripts/apply_theme.py", wall.path])
    }

    function launchSelected() {
        if (activeTab === "wallpapers") {
            const idx = wallNav ? selectedIndex : 0
            if (wallNav || filter.trim() !== "" || filteredWallpapers.length === 1) {
                applyWallpaper(filteredWallpapers[idx])
            }
            return
        }
        const app = filteredApps[selectedIndex]
        if (!app) return
        close()
        if (app.execute) app.execute()
        else Quickshell.execDetached(["gtk-launch", app.id || app.name])
    }

    MouseArea {
        anchors.fill: parent
        enabled: win.shown
        onClicked: win.close()
    }

    Rectangle {
        id: frame
        width: 460
        height: 75 + win.contentHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: win.barCardY
        radius: 3
        color: Theme.bg
        border.width: 1
        border.color: Theme.edge
        opacity: win.t
        transform: Translate { y: (1 - win.t) * -8 }

        Behavior on height { enabled: win.t === 1; Settle { duration: Theme.move } }

        MouseArea {
            anchors.fill: parent
        }

        component TabBtn: Rectangle {
            id: btn
            property string tab: ""
            property string glyph: ""
            readonly property bool active: win.activeTab === tab
            width: 28
            height: 34
            radius: 4
            color: active ? Theme.panel_hover : "transparent"
            border.width: 1
            border.color: active ? Theme.edge : "transparent"

            Label {
                anchors.centerIn: parent
                text: btn.glyph
                font.family: Theme.iconFont
                font.pixelSize: 13
                color: btn.active ? Theme.bright : Theme.dim
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: win.switchTab(btn.tab)
            }
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            opacity: Math.max(0, win.t * 2 - 1)
            Keys.onEscapePressed: win.close()

            Column {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

            Row {
                width: parent.width
                height: 34
                spacing: 6

                Rectangle {
                    width: parent.width - 66
                    height: 34
                    radius: 4
                    color: Theme.panel_hover
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.bright : Theme.edge

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: ""
                            font.family: Theme.iconFont
                            font.pixelSize: 12
                            color: searchInput.activeFocus ? Theme.bright : Theme.dim
                        }

                        TextInput {
                            id: searchInput
                            width: parent.width - 24
                            anchors.verticalCenter: parent.verticalCenter
                            font.family: Theme.sans
                            font.pixelSize: 12
                            color: Theme.bright
                            selectionColor: Theme.edge
                            selectedTextColor: Theme.bright
                            clip: true
                            onTextChanged: {
                                win.filter = text
                                win.selectedIndex = 0
                                win.wallNav = false
                            }

                            Keys.onEscapePressed: win.close()
                            Keys.onTabPressed: e => {
                                e.accepted = true
                                win.switchTab(win.activeTab === "apps" ? "wallpapers" : "apps")
                            }
                            Keys.onReturnPressed: win.launchSelected()
                            Keys.onDownPressed: win.moveSelection(win.activeTab === "wallpapers" ? 2 : 1)
                            Keys.onUpPressed: win.moveSelection(win.activeTab === "wallpapers" ? -2 : -1)
                            Keys.onRightPressed: e => {
                                if (win.activeTab === "wallpapers" && searchInput.text.length === 0) {
                                    e.accepted = true
                                    win.moveSelection(1)
                                }
                            }
                            Keys.onLeftPressed: e => {
                                if (win.activeTab === "wallpapers" && searchInput.text.length === 0) {
                                    e.accepted = true
                                    win.moveSelection(-1)
                                }
                            }
                        }
                    }
                }

                Row {
                    width: 60
                    height: 34
                    spacing: 4

                    TabBtn { tab: "apps"; glyph: "󰀻" }
                    TabBtn { tab: "wallpapers"; glyph: "󰸉" }
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.edge
            }

            ListView {
                id: appsList
                visible: win.activeTab === "apps" && win.filteredApps.length > 0
                width: parent.width
                height: parent.height - 51
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: win.filteredApps.length * 38 - 2 > height
                spacing: 2
                currentIndex: win.selectedIndex
                model: win.filteredApps

                delegate: Rectangle {
                    id: appRow
                    required property var modelData
                    required property int index
                    width: appsList.width
                    height: 36
                    radius: 4
                    color: {
                        if (index === win.selectedIndex) return Theme.panel_hover
                        return rowArea.containsMouse ? Theme.surface_container : "transparent"
                    }
                    border.width: index === win.selectedIndex ? 1 : 0
                    border.color: Theme.edge

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 12

                        Item {
                            width: 20
                            height: 20
                            anchors.verticalCenter: parent.verticalCenter

                            IconImage {
                                id: rawIcon
                                anchors.fill: parent
                                source: Quickshell.iconPath(appRow.modelData.icon, true) || Quickshell.iconPath("application-x-executable", true)
                                visible: false
                            }

                            MultiEffect {
                                anchors.fill: rawIcon
                                source: rawIcon
                                colorization: 1.0
                                colorizationColor: Theme.accent
                                brightness: 0.35
                                contrast: 0.25
                                opacity: (appRow.index === win.selectedIndex || rowArea.containsMouse) ? 1.0 : 0.78
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: (appRow.modelData.name || "").toLowerCase()
                                font.family: Theme.sans
                                font.pixelSize: 11
                                font.bold: true
                                color: appRow.index === win.selectedIndex ? Theme.bright : Theme.fg
                            }

                            Text {
                                visible: (appRow.modelData.genericName || "") !== ""
                                text: (appRow.modelData.genericName || "").toLowerCase()
                                font.family: Theme.sans
                                font.pixelSize: 9
                                color: Theme.dim
                                elide: Text.ElideRight
                                width: 320
                            }
                        }
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            win.selectedIndex = appRow.index
                            win.launchSelected()
                        }
                    }
                }
            }

            GridView {
                id: wallsGrid
                visible: win.activeTab === "wallpapers" && win.filteredWallpapers.length > 0
                width: parent.width
                height: parent.height - 51
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                interactive: Math.ceil(win.filteredWallpapers.length / 2) * cellHeight - 8 > height
                cellWidth: width / 2
                cellHeight: 128
                currentIndex: win.selectedIndex
                model: win.filteredWallpapers

                delegate: Item {
                    id: wallCell
                    required property var modelData
                    required property int index
                    readonly property bool isCurrent: modelData.path === Hypr.wallpaper
                    readonly property bool isSelected: win.wallNav && index === win.selectedIndex
                    width: wallsGrid.cellWidth
                    height: wallsGrid.cellHeight

                    Rectangle {
                        id: wallTile
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            leftMargin: (wallCell.index % 2) === 0 ? 0 : 4
                            rightMargin: (wallCell.index % 2) === 0 ? 4 : 0
                        }
                        height: 120
                        radius: 4
                        color: Theme.surface
                        border.width: 1
                        border.color: (wallHover.containsMouse || wallCell.isSelected || wallCell.isCurrent) ? Theme.bright : Theme.edge
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: "file://" + wallCell.modelData.path
                            sourceSize: Qt.size(428, 240)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            color: wallHover.containsMouse ? Theme.alpha(Theme.bright, 0.08) : "transparent"
                        }

                        Rectangle {
                            visible: wallCell.isCurrent
                            anchors { top: parent.top; right: parent.right; margins: 6 }
                            width: 18
                            height: 18
                            radius: 3
                            color: Theme.alpha(Theme.ink, 0.85)
                            border.width: 1
                            border.color: Theme.bright

                            Label {
                                anchors.centerIn: parent
                                text: "✓"
                                font.pixelSize: 10
                                color: Theme.bright
                            }
                        }

                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
                            height: 22
                            color: Theme.alpha(Theme.ink, 0.85)

                            Label {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                text: wallCell.modelData.name.toLowerCase()
                                font.pixelSize: 9
                                color: wallCell.isCurrent ? Theme.bright : Theme.fg
                                elide: Text.ElideMiddle
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }

                        MouseArea {
                            id: wallHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.applyWallpaper(wallCell.modelData)
                        }
                    }
                }
            }

            Item {
                visible: !appsList.visible && !wallsGrid.visible
                width: parent.width
                height: parent.height - 51

                Label {
                    anchors.centerIn: parent
                    text: win.activeTab === "apps" ? "no apps found" : "no wallpapers found"
                    font.pixelSize: 11
                    color: Theme.dim
                }
            }
            }
        }
    }
}
