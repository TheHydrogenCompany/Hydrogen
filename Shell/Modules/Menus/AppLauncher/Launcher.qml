import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Components.Typography
import QtQuick.Controls
import QtQuick.Layouts
import qs.Components.Core
import qs.Services

Scope {
    id: launcherScope

    property bool isOpen: false
    property bool isClosing: false
    property real cardOpacity: 0.0
    property real cardScale: 0.96
    property bool showFavouritesView: false
    property string activeTab: "Applications"

    function open() {
        isClosing = false
        activeTab = "Applications"
        isOpen = true
    }
    function close() { isOpen = false }
    function toggle() {
        if (isOpen) close()
        else open()
    }

    GlobalShortcut {
        name: "launcher"
        description: "Toggle App Launcher"
        onPressed: launcherScope.toggle()
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool isActiveScreen: modelData.name === ((Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) ? Hyprland.focusedMonitor.name : modelData.name)

            property string query: ""
            property int selectedIndex: 0
            property var allApps: []
            property var pinnedNames: []
            property var emojis: []
            property bool emojiLoading: false
            property int focusAttempts: 0

            readonly property int currentTabIndex: {
                if (launcherScope.activeTab === "Emojis") return 1
                if (launcherScope.activeTab === "Clipboard") return 2
                return 0
            }

            // Sizing matched to the reference layout
            readonly property int cardWidth: 480
            readonly property int rowHeight: 46
            readonly property int maxRows: 8
            readonly property int iconSize: 24

            // Dock geometry used as the morph origin and bottom anchor.
            readonly property var dockRef: IPC.dock
            readonly property real dockWidth: (dockRef && dockRef.morphWidth > 0) ? dockRef.morphWidth : cardWidth
            readonly property real dockHeight: (dockRef && dockRef.morphHeight > 0) ? dockRef.morphHeight : 52
            readonly property real dockRadius: (dockRef && dockRef.morphRadius > 0) ? dockRef.morphRadius : 22
            readonly property real dockBottomMargin: (dockRef && dockRef.morphBottomMargin >= 0) ? dockRef.morphBottomMargin : 14

            // One progress value drives both directions of the dock <-> launcher morph.
            property real morphProgress: 0.0
            readonly property real cardCurrentWidth: dockWidth + (cardWidth - dockWidth) * morphProgress
            readonly property real cardCurrentHeight: dockHeight + (cardHeight - dockHeight) * morphProgress
            readonly property real cardCurrentRadius: dockRadius + (18 - dockRadius) * morphProgress
            readonly property real contentOpacity: {
                const t = Math.max(0, Math.min(1, (morphProgress - 0.18) / 0.82))
                return t * t * (3 - 2 * t)
            }

            // Palette: surface_container_lowest card, elevated search pill
            readonly property color cLowest: (Colors.surface_container_lowest !== undefined && Colors.surface_container_lowest !== null) ? Colors.surface_container_lowest : "#0b0b0c"
            readonly property color cSearch: (Colors.surface_container_high !== undefined && Colors.surface_container_high !== null) ? Colors.surface_container_high : "#1b1b1d"
            readonly property color cText: (Colors.on_surface !== undefined && Colors.on_surface !== null) ? Colors.on_surface : "#f3ecec"
            readonly property color cSubText: (Colors.on_surface_variant !== undefined && Colors.on_surface_variant !== null) ? Colors.on_surface_variant : "#b5aaaa"
            readonly property color cFocusOutline: (Colors.outline_variant !== undefined && Colors.outline_variant !== null) ? Colors.outline_variant : "#3d3d42"
            readonly property color cSelected: Qt.rgba(cSearch.r, cSearch.g, cSearch.b, 0.62)
            readonly property color cAccent: (Colors.primary !== undefined && Colors.primary !== null) ? Colors.primary : "#c3cd7b"

            readonly property var pinnedApps: {
                const out = []
                for (let i = 0; i < win.pinnedNames.length; i++) {
                    const target = String(win.pinnedNames[i] || "").trim().toLowerCase()
                    for (let j = 0; j < win.allApps.length; j++) {
                        const app = win.allApps[j]
                        if (app && String(app.name || "").trim().toLowerCase() === target) {
                            out.push(app)
                            break
                        }
                    }
                }
                return out
            }

            readonly property var filteredApps: {
                const q = win.query.trim().toLowerCase()
                if (q.length === 0) {
                    if (launcherScope.showFavouritesView) return win.pinnedApps
                    const pinned = win.pinnedApps
                    const pinnedLower = win.pinnedNames.map(n => String(n || "").trim().toLowerCase())
                    const rest = []
                    for (let i = 0; i < win.allApps.length; i++) {
                        const app = win.allApps[i]
                        if (!app) continue
                        if (pinnedLower.indexOf(String(app.name || "").trim().toLowerCase()) === -1) {
                            rest.push(app)
                        }
                    }
                    return pinned.concat(rest)
                }

                const source = launcherScope.showFavouritesView ? win.pinnedApps : win.allApps
                const out = []
                for (let i = 0; i < source.length; i++) {
                    const app = source[i]
                    if (!app) continue
                    const name = String(app.name || "").toLowerCase()
                    const comment = String(app.comment || "").toLowerCase()
                    if (name.indexOf(q) !== -1 || comment.indexOf(q) !== -1) out.push(app)
                }
                out.sort((a, b) => {
                    const aS = String(a.name || "").toLowerCase().indexOf(q) === 0 ? 0 : 1
                    const bS = String(b.name || "").toLowerCase().indexOf(q) === 0 ? 0 : 1
                    return aS - bS
                })
                return out
            }

            readonly property int visibleRows: Math.min(win.maxRows, win.filteredApps.length)
            readonly property int listHeight: visibleRows * win.rowHeight
            // Shrink/grow exactly with the visible rows so filtering never leaves a blank gap.
            readonly property var visibleItems: launcherScope.activeTab === "Emojis"
                ? win.filteredEmojis
                : (launcherScope.activeTab === "Clipboard" ? win.filteredClipboard : win.filteredApps)
            readonly property int resultRows: launcherScope.activeTab === "Emojis"
                ? Math.ceil(win.visibleItems.length / 6)
                : win.visibleItems.length
            readonly property int cardHeight: launcherScope.activeTab === "Clipboard"
                ? 540
                : Math.min(win.maxRows, win.resultRows) * win.rowHeight
                    + (launcherScope.activeTab === "Emojis" ? 144 : 118)

            readonly property var filteredEmojis: {
                const q = win.query.trim().toLowerCase()
                return win.emojis.filter(item => !q || String(item.label || "").toLowerCase().includes(q)
                    || (item.tags || []).some(tag => String(tag).toLowerCase().includes(q)))
            }

            readonly property var filteredClipboard: {
                const q = win.query.trim().toLowerCase()
                return Clipboard.history.filter(item => !q || String(item.preview || "").toLowerCase().includes(q))
            }

            function loadEmojis() {
                if (win.emojis.length || win.emojiLoading) return
                win.emojiLoading = true
                const request = new XMLHttpRequest()
                request.open("GET", "https://cdn.jsdelivr.net/npm/emojibase-data@latest/en/data.json")
                request.onreadystatechange = function() {
                    if (request.readyState !== XMLHttpRequest.DONE) return
                    win.emojiLoading = false
                    if (request.status >= 200 && request.status < 300) {
                        try { win.emojis = JSON.parse(request.responseText) } catch (e) { win.emojis = [] }
                    }
                }
                request.send()
            }

            function emojiCharacter(item) {
                if (!item) return ""
                if (item.emoji) return String(item.emoji)
                if (item.unicode) return String(item.unicode)
                if (!item.hexcode) return ""
                try {
                    return String.fromCodePoint.apply(null, String(item.hexcode).split("-").map(code => parseInt(code, 16)))
                } catch (e) {
                    return ""
                }
            }

            function moveSelection(step, columns) {
                if (win.visibleItems.length === 0) return
                const amount = launcherScope.activeTab === "Emojis" ? step * (columns || 1) : step
                const next = Math.max(0, Math.min(win.visibleItems.length - 1, win.selectedIndex + amount))
                win.selectedIndex = next
                if (launcherScope.activeTab === "Applications") appList.positionViewAtIndex(next, ListView.Contain)
                else if (launcherScope.activeTab === "Emojis") emojiList.positionViewAtIndex(next, ListView.Contain)
                else clipboardList.positionViewAtIndex(next, ListView.Contain)
            }

            function cycleTab(forward) {
                const tabs = ["Applications", "Emojis", "Clipboard"]
                const current = Math.max(0, tabs.indexOf(launcherScope.activeTab))
                const step = forward ? 1 : -1
                launcherScope.activeTab = tabs[(current + step + tabs.length) % tabs.length]
                win.selectedIndex = 0
                if (launcherScope.activeTab === "Emojis") win.loadEmojis()
                if (launcherScope.activeTab === "Clipboard") Clipboard.refresh()
            }

            function handleSearchText(text) {
                const match = String(text).match(/^>(emoji|emojis|clip|clipboard)(?:\s+(.*))?$/i)
                if (match) {
                    const nextTab = match[1].toLowerCase().startsWith("clip") ? "Clipboard" : "Emojis"
                    launcherScope.activeTab = nextTab
                    win.selectedIndex = 0
                    win.query = match[2] || ""
                    searchInput.text = win.query
                    if (nextTab === "Emojis") win.loadEmojis()
                    else Clipboard.refresh()
                    return
                }
                win.query = text
                win.selectedIndex = 0
            }

            function activateSelection() {
                if (launcherScope.activeTab === "Emojis") {
                    const emoji = win.filteredEmojis[win.selectedIndex]
                    if (emoji) {
                        Quickshell.execDetached(["wl-copy", win.emojiCharacter(emoji)])
                        launcherScope.close()
                    }
                    return
                }
                if (launcherScope.activeTab === "Clipboard") {
                    const item = win.filteredClipboard[win.selectedIndex]
                    if (item) {
                        Clipboard.copyItem(item.id, item.mimeType)
                        launcherScope.close()
                    }
                    return
                }
                const item = win.filteredApps[win.selectedIndex]
                if (item) win.launchApp(item)
            }

            function togglePin(app) {
                if (!app || !app.name) return
                const list = win.pinnedNames.slice()
                const idx = list.indexOf(app.name)
                if (idx !== -1) list.splice(idx, 1)
                else list.push(app.name)
                win.pinnedNames = list
                savePinsProc.command = [
                    "python3", "-c",
                    "import json,os,sys; p=os.path.expanduser('~/.config/quickshell/Modules/Menus/AppLauncher/Favourites.json'); open(p,'w').write(json.dumps(json.loads(sys.argv[1]), indent=2))",
                    JSON.stringify(list)
                ]
                savePinsProc.running = true
            }

            Process { id: savePinsProc }

            Process {
                id: loadPinsProc
                command: ["python3", "-c", "import os; p=os.path.expanduser('~/.config/quickshell/Modules/Menus/AppLauncher/Favourites.json'); print(open(p).read() if os.path.exists(p) else '[]')"]
                running: true
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const arr = JSON.parse(this.text.trim())
                            if (Array.isArray(arr)) win.pinnedNames = arr
                        } catch (e) {}
                    }
                }
            }

            function syncApps() {
                loadPinsProc.running = false
                loadPinsProc.running = true
                desktopScanProc.running = false
                desktopScanProc.running = true
            }

            Process {
                id: desktopScanProc
                command: [
                    "python3", "-c",
                    "import glob, os, configparser, json\n" +
                    "dirs = ['/usr/share/applications', '/usr/local/share/applications', '/var/lib/flatpak/exports/share/applications', os.path.expanduser('~/.local/share/applications'), os.path.expanduser('~/.local/share/flatpak/exports/share/applications')]\n" +
                    "seen = {}\n" +
                    "for d in dirs:\n" +
                    "  for f in glob.glob(d + '/*.desktop'):\n" +
                    "    cp = configparser.ConfigParser(interpolation=None)\n" +
                    "    try:\n" +
                    "      cp.read(f, encoding='utf-8')\n" +
                    "      if 'Desktop Entry' not in cp: continue\n" +
                    "      e = cp['Desktop Entry']\n" +
                    "      if e.get('NoDisplay','').lower()=='true' or e.get('Hidden','').lower()=='true': continue\n" +
                    "      if e.get('Type','') != 'Application': continue\n" +
                    "      name = e.get('Name','').strip()\n" +
                    "      if not name: continue\n" +
                    "      exe = e.get('Exec','').replace('@@u','').replace('@@','').split('%')[0].strip()\n" +
                    "      seen[os.path.basename(f)] = {'name': name, 'comment': e.get('Comment', e.get('GenericName','')).strip(), 'icon': e.get('Icon','').strip(), 'exec': exe, 'terminal': e.get('Terminal','').lower()=='true'}\n" +
                    "    except Exception: pass\n" +
                    "print(json.dumps(sorted(seen.values(), key=lambda x: x['name'].lower())))"
                ]
                running: true
                stdout: StdioCollector {
                    onStreamFinished: {
                        try {
                            const parsed = JSON.parse(this.text.trim())
                            if (Array.isArray(parsed) && parsed.length > 0) win.allApps = parsed
                        } catch (e) {}
                    }
                }
            }

            Component.onCompleted: syncApps()

            function iconFor(app) {
                if (!app || !app.icon) return ""
                const p = Quickshell.iconPath(app.icon, true)
                if (!p) return ""
                const str = String(p)
                if (str.startsWith("/") || str.startsWith("file://") || str.startsWith("image://"))
                    return str.startsWith("/") ? ("file://" + str) : str
                return ""
            }

            function launchApp(app) {
                if (!app) return
                win.query = ""
                launcherScope.close()
                if (app.exec) {
                    if (app.terminal) Quickshell.execDetached(["sh", "-c", "kitty -e " + app.exec + " || foot " + app.exec])
                    else Quickshell.execDetached(["sh", "-c", app.exec + " &"])
                }
            }

            visible: (launcherScope.isOpen || launcherScope.isClosing || card.opacity > 0.01) && isActiveScreen
            anchors { top: true; bottom: true; left: true; right: true }
            margins { top: 0; bottom: 0; left: 0; right: 0 }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-launcher"
            WlrLayershell.keyboardFocus: launcherScope.isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Timer {
                id: focusTimer
                interval: 30
                repeat: true
                running: launcherScope.isOpen && win.focusAttempts > 0 && !searchInput.activeFocus
                onTriggered: {
                    if (!launcherScope.isOpen) {
                        win.focusAttempts = 0
                        return
                    }
                    win.focusAttempts--
                    searchInput.forceActiveFocus(Qt.PopupFocusReason)
                    if (searchInput.activeFocus)
                        win.focusAttempts = 0
                }
            }

            Connections {
                target: launcherScope
                function onIsOpenChanged() {
                    if (launcherScope.isOpen && win.isActiveScreen) {
                        win.syncApps()
                        launcherScope.activeTab = "Applications"
                        win.selectedIndex = 0
                        if (launcherScope.activeTab === "Emojis") win.loadEmojis()
                        if (launcherScope.activeTab === "Clipboard") Clipboard.refresh()
                        win.query = ""
                        win.selectedIndex = 0
                        Qt.callLater(() => {
                            appList.contentY = appList.originY
                            emojiList.contentY = emojiList.originY
                            clipboardList.contentY = clipboardList.originY
                        })
                        closeMorphAnim.stop()
                        openMorphAnim.stop()
                        win.morphProgress = 0.0
                        card.opacity = 1.0
                        openMorphAnim.start()
                        searchInput.text = win.query
                        win.focusAttempts = 30
                        focusTimer.restart()
                    } else {
                        win.query = ""
                        win.focusAttempts = 0
                        openMorphAnim.stop()
                        if (card.opacity > 0.001) {
                            openMorphAnim.stop()
                            launcherScope.isClosing = true
                            closeMorphAnim.from = win.morphProgress
                            closeMorphAnim.restart()
                        }
                    }
                }
            }

            NumberAnimation {
                id: openMorphAnim
                target: win
                property: "morphProgress"
                to: 1.0
                duration: 320
                easing.type: Easing.OutCubic

                onFinished: {
                    if (launcherScope.isOpen)
                        win.morphProgress = 1.0
                }
            }

            NumberAnimation {
                id: closeMorphAnim
                target: win
                property: "morphProgress"
                to: 0.0
                duration: 280
                easing.type: Easing.OutCubic

                onFinished: {
                    if (!launcherScope.isOpen) {
                        card.opacity = 0.0
                        launcherScope.isClosing = false
                    }
                }
            }

            HyprlandFocusGrab {
                windows: [win]
                active: launcherScope.isOpen && isActiveScreen
            }

            MouseArea {
                anchors.fill: parent
                enabled: launcherScope.isOpen
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (mouse) => {
                    if (!card.contains(card.mapFromItem(parent, mouse.x, mouse.y))) {
                        launcherScope.close()
                    }
                }
            }

            Rectangle {
                id: card
                width: win.cardCurrentWidth
                height: win.cardCurrentHeight
                x: Math.round((parent.width - width) / 2)
                y: Math.round(parent.height - win.dockBottomMargin - height)
                radius: win.cardCurrentRadius
                color: win.cLowest
                border.width: 1
                border.color: Qt.alpha(win.cFocusOutline, 0.35)
                clip: true
                opacity: 0
                scale: 1

                Behavior on height {
                    enabled: win.morphProgress >= 0.999
                    NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
                }

                ColumnLayout {
                    anchors {
                        fill: parent
                        leftMargin: 12
                        rightMargin: 12
                        topMargin: 12
                        bottomMargin: 12
                    }
                    spacing: 10
                    opacity: win.contentOpacity











                    Item {
                        id: tabStack
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Item {
                            id: appsLayer
                            anchors.fill: parent
                            readonly property int tabOrder: 0
                            readonly property bool active: win.currentTabIndex === tabOrder
                            visible: active || opacity > 0.001
                            enabled: active
                            opacity: active ? 1 : 0
                            x: active ? 0 : (tabOrder > win.currentTabIndex ? 24 : -24)
                            z: active ? 2 : 1
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                            ListView {
                                id: appList
                                clip: true
                                flickableDirection: Flickable.VerticalFlick
                                anchors.fill: parent
                                model: win.filteredApps
                                currentIndex: Math.min(win.selectedIndex, count - 1)
                                highlightFollowsCurrentItem: false
                                highlight: Rectangle {
                                    width: appList.width
                                    height: appList.currentItem ? appList.currentItem.height : win.rowHeight
                                    y: appList.currentItem ? appList.currentItem.y : 0
                                    radius: 7
                                    color: Qt.rgba(win.cText.r, win.cText.g, win.cText.b, 0.12)
                                    Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                }
                                spacing: 0
                                boundsBehavior: Flickable.StopAtBounds
                                flickDeceleration: 1800
                                maximumFlickVelocity: 1900
                                NumberAnimation {
                                    id: appWheelScroll
                                    target: appList
                                    property: "contentY"
                                    duration: 230
                                    easing.type: Easing.OutCubic
                                }
                                WheelHandler {
                                    onWheel: event => {
                                        const maxY = Math.max(appList.originY, appList.contentHeight - appList.height)
                                        const baseY = appWheelScroll.running ? appWheelScroll.to : appList.contentY
                                        appWheelScroll.stop()
                                        appWheelScroll.from = appList.contentY
                                        appWheelScroll.to = Math.max(appList.originY, Math.min(maxY, baseY - event.angleDelta.y * 0.45))
                                        appWheelScroll.start()
                                        event.accepted = true
                                    }
                                }

                                delegate: Rectangle {
                                    id: delegateRoot
                                    required property var modelData
                                    required property int index
                                    readonly property bool selected: index === win.selectedIndex

                                    width: appList.width
                                    height: win.rowHeight
                                    radius: 7
                                    color: "transparent"

                                    RowLayout {
                                        anchors { fill: parent; leftMargin: 12; rightMargin: 14 }
                                        spacing: 15

                                        Item {
                                            Layout.preferredWidth: win.iconSize
                                            Layout.preferredHeight: win.iconSize
                                            Image {
                                                id: appIcon
                                                anchors.fill: parent
                                                source: win.iconFor(delegateRoot.modelData)
                                                sourceSize: Qt.size(win.iconSize, win.iconSize)
                                                smooth: true
                                                asynchronous: true
                                                visible: status === Image.Ready
                                            }
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 6
                                                visible: appIcon.status !== Image.Ready
                                                color: win.cSearch
                                                StyledText {
                                                    anchors.centerIn: parent
                                                    text: (delegateRoot.modelData.name || "?").charAt(0).toUpperCase()
                                                    color: win.cText
                                                    font.family: "Google Sans Flex"
                                                    font.pixelSize: 11
                                                    font.weight: Font.DemiBold
                                                }
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            StyledText {
                                                Layout.fillWidth: true
                                                text: delegateRoot.modelData.name || "App"
                                                color: win.cText
                                                font.family: "Google Sans Flex"
                                                font.pixelSize: 14
                                                font.weight: Font.Medium
                                                elide: Text.ElideRight
                                            }
                                            StyledText {
                                                Layout.fillWidth: true
                                                visible: true
                                                opacity: (delegateRoot.modelData.comment || "").length > 0 ? 1 : 0
                                                text: (delegateRoot.modelData.comment && delegateRoot.modelData.comment.length > 0) ? delegateRoot.modelData.comment : " "
                                                color: win.cSubText
                                                font.family: "Google Sans Flex"
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                            }
                                        }
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: {
                                            // Hover selection must not fight the scroll position.
                                            if (!appList.moving && !appList.flicking)
                                                win.selectedIndex = delegateRoot.index
                                        }
                                        onClicked: (mouse) => {
                                            if (mouse.button === Qt.RightButton) win.togglePin(delegateRoot.modelData)
                                            else win.launchApp(delegateRoot.modelData)
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: emojisLayer
                            anchors.fill: parent
                            readonly property int tabOrder: 1
                            readonly property bool active: win.currentTabIndex === tabOrder
                            visible: active || opacity > 0.001
                            enabled: active
                            opacity: active ? 1 : 0
                            x: active ? 0 : (tabOrder > win.currentTabIndex ? 24 : -24)
                            z: active ? 2 : 1
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                            RowLayout {
                                id: emojiHeader
                                height: 30
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    text: "Emojis"
                                    color: win.cText
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 16
                                    font.weight: Font.Medium
                                }
                            }

                            GridView {
                                id: emojiList
                                clip: true
                                flickableDirection: Flickable.VerticalFlick
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: emojiHeader.bottom
                                    bottom: parent.bottom
                                    topMargin: 10
                                }
                                model: win.filteredEmojis
                                currentIndex: Math.min(win.selectedIndex, count - 1)
                                highlightFollowsCurrentItem: false
                                highlight: Rectangle {
                                    width: emojiList.cellWidth
                                    height: emojiList.currentItem ? emojiList.currentItem.height : win.rowHeight
                                    y: emojiList.currentItem ? emojiList.currentItem.y : 0
                                    x: emojiList.currentItem ? emojiList.currentItem.x : 0
                                    radius: 7
                                    color: Qt.rgba(win.cText.r, win.cText.g, win.cText.b, 0.12)
                                    Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                }
                                boundsBehavior: Flickable.StopAtBounds
                                cellWidth: width / 6
                                cellHeight: win.rowHeight
                                flickDeceleration: 1800
                                maximumFlickVelocity: 1900
                                NumberAnimation {
                                    id: emojiWheelScroll
                                    target: emojiList
                                    property: "contentY"
                                    duration: 230
                                    easing.type: Easing.OutCubic
                                }
                                WheelHandler {
                                    onWheel: event => {
                                        const maxY = Math.max(emojiList.originY, emojiList.contentHeight - emojiList.height)
                                        const baseY = emojiWheelScroll.running ? emojiWheelScroll.to : emojiList.contentY
                                        emojiWheelScroll.stop()
                                        emojiWheelScroll.from = emojiList.contentY
                                        emojiWheelScroll.to = Math.max(emojiList.originY, Math.min(maxY, baseY - event.angleDelta.y * 0.45))
                                        emojiWheelScroll.start()
                                        event.accepted = true
                                    }
                                }
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: emojiList.cellWidth
                                    height: emojiList.cellHeight
                                    radius: 7
                                    color: "transparent"
                                    StyledText {
                                        anchors.centerIn: parent
                                        text: win.emojiCharacter(modelData)
                                        font.family: "Noto Color Emoji"
                                        font.pixelSize: 25
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: win.selectedIndex = index
                                        onClicked: {
                                            win.selectedIndex = index
                                            Quickshell.execDetached(["wl-copy", win.emojiCharacter(modelData)])
                                            launcherScope.close()
                                        }
                                    }
                                }
                            }
                        }

                        Item {
                            id: clipboardLayer
                            anchors.fill: parent
                            readonly property int tabOrder: 2
                            readonly property bool active: win.currentTabIndex === tabOrder
                            visible: active || opacity > 0.001
                            enabled: active
                            opacity: active ? 1 : 0
                            x: active ? 0 : (tabOrder > win.currentTabIndex ? 24 : -24)
                            z: active ? 2 : 1
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                            RowLayout {
                                id: clipboardHeader
                                height: 34
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                }
                                StyledText {
                                    Layout.fillWidth: true
                                    text: "Clipboard"
                                    color: win.cText
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 14
                                    font.weight: Font.Medium
                                }
                                Rectangle {
                                    implicitWidth: clearAllLabel.implicitWidth + 14
                                    implicitHeight: 26
                                    radius: 13
                                    color: clearAllMouse.containsMouse ? win.cSelected : "transparent"
                                    StyledText {
                                        id: clearAllLabel
                                        anchors.centerIn: parent
                                        text: "Clear All"
                                        color: win.cSubText
                                        font.family: "Google Sans Flex"
                                        font.pixelSize: 11
                                    }
                                    MouseArea {
                                        id: clearAllMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: Clipboard.clearHistory()
                                    }
                                }
                            }

                            ListView {
                                id: clipboardList
                                clip: true
                                flickableDirection: Flickable.VerticalFlick
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: clipboardHeader.bottom
                                    bottom: parent.bottom
                                    topMargin: 10
                                }
                                model: win.filteredClipboard
                                currentIndex: Math.min(win.selectedIndex, count - 1)
                                footerPositioning: ListView.OverlayFooter
                                footer: Item {
                                    width: clipboardList.width
                                    height: win.filteredClipboard.length === 0 ? clipboardList.height : 0
                                    visible: win.filteredClipboard.length === 0
                                    StyledText {
                                        anchors.centerIn: parent
                                        text: win.query.length > 0 ? "No clipboard matches" : "Clipboard is empty"
                                        color: win.cSubText
                                        font.family: "Google Sans Flex"
                                        font.pixelSize: 14
                                    }
                                }
                                highlightFollowsCurrentItem: false
                                highlight: Rectangle {
                                    width: clipboardList.width
                                    height: clipboardList.currentItem ? clipboardList.currentItem.height : win.rowHeight
                                    y: clipboardList.currentItem ? clipboardList.currentItem.y : 0
                                    radius: 9
                                    color: win.cSelected
                                    Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                    Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }
                                boundsBehavior: Flickable.StopAtBounds
                                flickDeceleration: 1800
                                maximumFlickVelocity: 1900
                                NumberAnimation {
                                    id: clipboardWheelScroll
                                    target: clipboardList
                                    property: "contentY"
                                    duration: 230
                                    easing.type: Easing.OutCubic
                                }
                                WheelHandler {
                                    onWheel: event => {
                                        const maxY = Math.max(clipboardList.originY, clipboardList.contentHeight - clipboardList.height)
                                        const baseY = clipboardWheelScroll.running ? clipboardWheelScroll.to : clipboardList.contentY
                                        clipboardWheelScroll.stop()
                                        clipboardWheelScroll.from = clipboardList.contentY
                                        clipboardWheelScroll.to = Math.max(clipboardList.originY, Math.min(maxY, baseY - event.angleDelta.y * 0.45))
                                        clipboardWheelScroll.start()
                                        event.accepted = true
                                    }
                                }
                                delegate: Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: clipboardList.width
                                    height: modelData.isImage ? 154 : win.rowHeight
                                    radius: 9
                                    color: "transparent"
                                    Image {
                                        visible: modelData.isImage === true
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: 10
                                        anchors.topMargin: 8
                                        anchors.bottomMargin: 8
                                        anchors.rightMargin: 42
                                        width: parent.width - 52
                                        source: modelData.previewPath ? "file://" + modelData.previewPath : ""
                                        sourceSize: Qt.size(width, height)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                    StyledText {
                                        visible: modelData.isImage !== true
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 44
                                        verticalAlignment: Text.AlignVCenter
                                        text: modelData.preview || ""
                                        color: win.cText
                                        font.family: "Google Sans Flex"
                                        font.pixelSize: 13
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: win.selectedIndex = index
                                        onClicked: {
                                            win.selectedIndex = index
                                            Clipboard.copyItem(modelData.id, modelData.mimeType)
                                            launcherScope.close()
                                        }
                                    }
                                    Rectangle {
                                        width: 28
                                        height: 28
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.rightMargin: 8
                                        anchors.topMargin: 8
                                        radius: 7
                                        color: "transparent"
                                        z: 2
                                        StyledText {
                                            anchors.centerIn: parent
                                            text: "delete_outline"
                                            color: win.cSubText
                                            font.family: "Material Symbols Rounded"
                                            font.pixelSize: 17
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Clipboard.deleteItem(modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Search field stays at the bottom of the active view.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        radius: 10
                        color: win.cSearch

                        RowLayout {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 14 }
                            spacing: 15

                            Item {
                                Layout.preferredWidth: win.iconSize
                                Layout.preferredHeight: win.iconSize

                                StyledText {
                                    anchors.centerIn: parent
                                    text: launcherScope.activeTab === "Emojis" ? "sticker"
                                        : (launcherScope.activeTab === "Clipboard" ? "content_paste" : "search")
                                    color: win.cAccent
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 18
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                text: win.query
                                color: win.cText
                                font.family: "Google Sans Flex"
                                font.pixelSize: 14
                                clip: true
                                onTextEdited: {
                                    win.handleSearchText(text)
                                }
                                Keys.onEscapePressed: {
                                    if (launcherScope.activeTab !== "Applications") {
                                        launcherScope.activeTab = "Applications"
                                        win.query = ""
                                        win.selectedIndex = 0
                                        searchInput.text = ""
                                    } else {
                                        launcherScope.close()
                                    }
                                }
                                Keys.onDownPressed: win.moveSelection(1, 6)
                                Keys.onUpPressed: win.moveSelection(-1, 6)
                                Keys.onRightPressed: {
                                    if (launcherScope.activeTab === "Emojis") win.moveSelection(1)
                                }
                                Keys.onLeftPressed: {
                                    if (launcherScope.activeTab === "Emojis") win.moveSelection(-1)
                                }
                                Keys.onTabPressed: win.cycleTab(true)
                                Keys.onBacktabPressed: win.cycleTab(false)
                                Keys.onReturnPressed: win.activateSelection()
                                Keys.onEnterPressed: win.activateSelection()

                                StyledText {
                                    id: searchPlaceholder
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: searchInput.text.length === 0
                                    text: launcherScope.activeTab === "Emojis" ? "Search Emojis.."
                                        : (launcherScope.activeTab === "Clipboard" ? "Search Clipboard.." : "Search applications...")
                                    color: win.cSubText
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 14
                                }
                            }
                        }
                    }

                    // Keyboard controls stay below the result list.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: 22
                        spacing: 16

                        RowLayout {
                            spacing: 5
                            Rectangle {
                                radius: 4
                                color: Qt.alpha(win.cSearch, 0.85)
                                implicitWidth: 26
                                implicitHeight: 18
                                StyledText { anchors.centerIn: parent; text: "↑↓"; color: win.cText; font.pixelSize: 10; font.family: "Noto Sans Mono" }
                            }
                            StyledText { text: "Navigate"; color: win.cSubText; font.pixelSize: 11; font.family: "Google Sans Flex" }
                        }

                        RowLayout {
                            spacing: 5
                            Rectangle {
                                radius: 4
                                color: Qt.alpha(win.cSearch, 0.85)
                                implicitWidth: 38
                                implicitHeight: 18
                                StyledText { anchors.centerIn: parent; text: "Enter"; color: win.cText; font.pixelSize: 10; font.family: "Noto Sans Mono" }
                            }
                    StyledText { text: launcherScope.activeTab === "Applications" ? "Open" : "Copy"; color: win.cSubText; font.pixelSize: 11; font.family: "Google Sans Flex" }
                        }

                        RowLayout {
                            spacing: 5
                            Rectangle {
                                radius: 4
                                color: Qt.alpha(win.cSearch, 0.85)
                                implicitWidth: 30
                                implicitHeight: 18
                                StyledText { anchors.centerIn: parent; text: "Tab"; color: win.cText; font.pixelSize: 10; font.family: "Noto Sans Mono" }
                            }
                            StyledText { text: "Switch Tab"; color: win.cSubText; font.pixelSize: 11; font.family: "Google Sans Flex" }
                        }
                    }


                }
            }
        }
    }
}
