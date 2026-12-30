import QtQuick
import qs.Components.Typography
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Components.Core
import qs.Services

Scope {
    id: overviewScope

    property bool isOpen: false
    property string activeScreenName: ""
    property int selectedWorkspaceId: 1
    property int refreshTick: 0

    // Shared drag state for moving windows between workspace cards.
    property bool dragPending: false
    property bool dragActive: false
    property var dragWindow: null
    property string dragAddress: ""
    property string dragTitle: ""
    property int dragFromWorkspace: -1
    property int dragTargetWorkspace: -1
    property string dragScreenName: ""
    property real dragX: 0
    property real dragY: 0
    property real dragStartX: 0
    property real dragStartY: 0
    property real dragGrabX: 0
    property real dragGrabY: 0
    property real dragGhostWidth: 190
    property real dragGhostHeight: 126
    property real dragLiveX: 0
    property real dragLiveY: 0

    // Focusing a workspace restores the previously focused workspace while the
    // overlay surface is still unmapping, so defer the focus until it is gone.
    property int pendingFocusWorkspace: -1
    property string pendingFocusAddress: ""

    readonly property var allToplevels: {
        // Re-read the toplevel list whenever refreshTick changes.
        if (refreshTick < 0)
            return []
        const model = Hyprland.toplevels
        return (model && model.values) ? model.values : []
    }

    function open() {
        if (isOpen)
            return
        const mon = Hyprland.focusedMonitor
        activeScreenName = mon ? mon.name : (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
        let ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
        if (typeof ws !== "number" || ws < 1 || ws > 10)
            ws = 1
        selectedWorkspaceId = ws
        refreshTick++
        if (typeof Hyprland.refreshToplevels === "function")
            Hyprland.refreshToplevels()
        isOpen = true
    }

    function close() {
        isOpen = false
        cancelDrag()
    }

    function toggle() {
        if (isOpen)
            close()
        else
            open()
    }

    function cancelDrag() {
        dragPending = false
        dragActive = false
        dragWindow = null
        dragAddress = ""
        dragTitle = ""
        dragFromWorkspace = -1
        dragTargetWorkspace = -1
        dragScreenName = ""
    }

    function windowsFor(wsId) {
        const list = allToplevels
        const out = []
        for (let i = 0; i < list.length; i++) {
            const tl = list[i]
            if (!tl || !tl.workspace)
                continue
            if (Number(tl.workspace.id) !== wsId)
                continue
            const ipc = tl.lastIpcObject || {}
            if (ipc.mapped === false || ipc.hidden === true)
                continue
            out.push(tl)
        }
        // Larger windows paint first, smaller/floating windows stay on top.
        out.sort((a, b) => {
            const ai = a.lastIpcObject || {}
            const bi = b.lastIpcObject || {}
            const as = ai.size || [0, 0]
            const bs = bi.size || [0, 0]
            return (Number(bs[0]) * Number(bs[1])) - (Number(as[0]) * Number(as[1]))
        })
        return out
    }

    function appEntryFor(tl) {
        const ipc = tl && tl.lastIpcObject ? tl.lastIpcObject : ({})
        const cls = String(ipc.class || ipc.initialClass || "")
        if (!cls)
            return null

        if (typeof DesktopEntries !== "undefined" && typeof DesktopEntries.heuristicLookup === "function") {
            const direct = DesktopEntries.heuristicLookup(cls)
            if (direct)
                return direct
        }

        const entries = (typeof Apps !== "undefined" && Apps.allEntries) ? Apps.allEntries : []
        const needle = cls.toLowerCase()
        for (let i = 0; i < entries.length; ++i) {
            const entry = entries[i]
            if (!entry)
                continue
            const id = String(entry.id || "").toLowerCase()
            const startupClass = String(entry.startupClass || "").toLowerCase()
            const name = String(entry.name || "").toLowerCase()
            if (id === needle || id.endsWith("." + needle) || startupClass === needle || name === needle)
                return entry
        }
        return null
    }

    function appNameFor(tl) {
        const entry = appEntryFor(tl)
        if (entry && entry.name)
            return String(entry.name)
        const ipc = tl && tl.lastIpcObject ? tl.lastIpcObject : ({})
        return String(ipc.class || ipc.initialClass || "Application")
    }

    function appIconFor(tl) {
        const entry = appEntryFor(tl)
        const ipc = tl && tl.lastIpcObject ? tl.lastIpcObject : ({})
        const cls = String(ipc.class || ipc.initialClass || "")
        const resolved = entry && entry.icon ? String(entry.icon)
            : ((typeof Apps !== "undefined" && Apps.resolveIcon) ? String(Apps.resolveIcon(cls)) : cls)
        for (const candidate of [resolved, cls, "application-x-executable"]) {
            if (!candidate)
                continue
            const path = Quickshell.iconPath(candidate, true)
            if (path)
                return String(path)
        }
        return ""
    }

    function moveSelection(dx, dy) {
        let col = (selectedWorkspaceId - 1) % 5
        let row = Math.floor((selectedWorkspaceId - 1) / 5)
        col = Math.max(0, Math.min(4, col + dx))
        row = Math.max(0, Math.min(1, row + dy))
        selectedWorkspaceId = row * 5 + col + 1
    }

    function focusWorkspace(wsId) {
        Quickshell.execDetached([
            "hyprctl", "dispatch",
            "hl.dsp.focus({ workspace = " + wsId + " })"
        ])
    }

    function focusWindow(address, wsId) {
        if (wsId > 0)
            focusWorkspace(wsId)
        if (address) {
            Quickshell.execDetached([
                "hyprctl", "dispatch",
                "hl.dsp.focus({ window = \"address:" + address + "\" })"
            ])
        }
    }

    function dispatchHyprland(request) {
        if (!request)
            return
        try {
            if (typeof Hyprland !== "undefined" && Hyprland
                && typeof Hyprland.dispatch === "function") {
                Hyprland.dispatch(request)
                if (typeof Hyprland.refreshToplevels === "function")
                    Hyprland.refreshToplevels()
                return
            }
        } catch (e) {
            console.warn("[Overview] Hyprland dispatch failed:", e)
        }
        Quickshell.execDetached([
            "sh", "-c",
            'command -v hyprctl >/dev/null 2>&1 && hyprctl dispatch "$1" >/dev/null 2>&1 || true',
            "_", request
        ])
    }

    function normalizedAddress(address) {
        const value = String(address || "").trim()
        if (!value)
            return ""
        return value.startsWith("0x") ? value : "0x" + value
    }

    function moveWindowToWorkspace(address, wsId) {
        const addr = normalizedAddress(address)
        if (!addr || wsId <= 0)
            return
        const request = Hyprland.usingLua === true
            ? "hl.dsp.window.move({ window = " + JSON.stringify("address:" + addr)
                + ", workspace = " + Number(wsId) + ", follow = false })"
            : "movetoworkspacesilent " + Number(wsId) + ",address:" + addr
        dispatchHyprland(request)
        refreshTimer.restart()
    }

    function moveWindowInWorkspace(address, x, y) {
        const addr = normalizedAddress(address)
        if (!addr)
            return
        const request = Hyprland.usingLua === true
            ? "hl.dsp.window.move({ window = " + JSON.stringify("address:" + addr)
                + ", x = " + Math.round(x) + ", y = " + Math.round(y) + ", relative = false })"
            : "movewindowpixel exact " + Math.round(x) + " " + Math.round(y) + ",address:" + addr
        dispatchHyprland(request)
        refreshTimer.restart()
    }

    function closeWindow(toplevel) {
        const addr = normalizedAddress(toplevel ? toplevel.address : "")
        if (!addr)
            return
        const request = Hyprland.usingLua === true
            ? "hl.dsp.window.close({ window = " + JSON.stringify("address:" + addr) + " })"
            : "closewindow address:" + addr
        dispatchHyprland(request)
        refreshTimer.restart()
    }

    function activateSelection() {
        const ws = selectedWorkspaceId
        close()
        scheduleFocus(ws, "")
    }

    function scheduleFocus(wsId, address) {
        pendingFocusWorkspace = wsId
        pendingFocusAddress = address || ""
        focusAfterCloseTimer.restart()
    }

    function beginWindowPress(panel, preview, tl, rootX, rootY, localX, localY) {
        dragPending = true
        dragActive = false
        dragWindow = tl
        dragAddress = tl.address || ""
        dragTitle = tl.title || ""
        dragFromWorkspace = tl.workspace ? Number(tl.workspace.id) : -1
        dragTargetWorkspace = -1
        dragScreenName = panel.screenName
        dragStartX = rootX
        dragStartY = rootY
        dragX = rootX
        dragY = rootY
        dragGrabX = localX / Math.max(1, preview.width) * Number(preview.sz[0])
        dragGrabY = localY / Math.max(1, preview.height) * Number(preview.sz[1])
        const w = Math.max(120, Math.min(250, preview.width * 0.85))
        dragGhostWidth = w
        dragGhostHeight = Math.max(80, w * (preview.height / Math.max(1, preview.width)))
    }

    function updateWindowDrag(panel, rootX, rootY) {
        if (!dragPending)
            return
        if (!dragActive) {
            const dx = rootX - dragStartX
            const dy = rootY - dragStartY
            if (dx * dx + dy * dy < 36)
                return
            dragActive = true
        }
        dragX = rootX
        dragY = rootY
        dragTargetWorkspace = panel.workspaceAt(rootX, rootY)
        if (dragTargetWorkspace === dragFromWorkspace) {
            const position = panel.windowPositionAt(rootX, rootY, dragFromWorkspace, dragGrabX, dragGrabY)
            dragLiveX = position.x
            dragLiveY = position.y
            liveMoveTimer.restart()
        }
    }

    function endWindowDrag(panel, rootX, rootY) {
        if (!dragPending)
            return
        const wasActive = dragActive
        const address = dragAddress
        const fromWs = dragFromWorkspace
        const title = dragTitle
        const target = wasActive ? panel.workspaceAt(rootX, rootY) : -1
        const targetPosition = target > 0
            ? panel.windowPositionAt(rootX, rootY, target, dragGrabX, dragGrabY)
            : ({ x: 0, y: 0 })
        cancelDrag()
        if (wasActive) {
            if (target > 0 && target !== fromWs) {
                selectedWorkspaceId = target
                moveWindowToWorkspace(address, target)
            } else if (target === fromWs) {
                moveWindowInWorkspace(address, targetPosition.x, targetPosition.y)
            }
            return
        }
        // Plain click on a window preview focuses it and leaves the overview.
        if (address !== "") {
            close()
            scheduleFocus(fromWs, address)
            if (title === "")
                console.info("[Overview] focusing " + address)
        }
    }

    Timer {
        id: focusAfterCloseTimer
        interval: 220
        repeat: false
        onTriggered: {
            const ws = overviewScope.pendingFocusWorkspace
            const address = overviewScope.pendingFocusAddress
            overviewScope.pendingFocusWorkspace = -1
            overviewScope.pendingFocusAddress = ""
            if (overviewScope.isOpen)
                return
            if (address !== "")
                overviewScope.focusWindow(address, ws)
            else if (ws > 0)
                overviewScope.focusWorkspace(ws)
        }
    }

    GlobalShortcut {
        name: "overview"
        description: "Toggle Overview"
        onPressed: overviewScope.toggle()
    }

    Timer {
        id: refreshTimer
        interval: 90
        repeat: false
        onTriggered: {
            if (typeof Hyprland.refreshToplevels === "function")
                Hyprland.refreshToplevels()
            overviewScope.refreshTick++
        }
    }

    Timer {
        id: liveMoveTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (overviewScope.dragActive && overviewScope.dragTargetWorkspace === overviewScope.dragFromWorkspace)
                overviewScope.moveWindowInWorkspace(overviewScope.dragAddress,
                                                    overviewScope.dragLiveX, overviewScope.dragLiveY)
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event)
                return
            const n = event.name
            if (n === "openwindow" || n === "closewindow" || n === "movewindow"
                || n === "windowtitle" || n === "windowtitlev2"
                || n === "activewindow" || n === "activewindowv2"
                || n === "workspace" || n === "workspacev2"
                || n === "focusedmon" || n === "moveworkspace"
                || n === "createworkspace" || n === "destroyworkspace"
                || n === "fullscreen" || n === "changefloatingmode") {
                overviewScope.refreshTick++
                if (overviewScope.isOpen && typeof Hyprland.refreshToplevels === "function")
                    Hyprland.refreshToplevels()
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property string screenName: modelData ? modelData.name : ""
            readonly property real screenLogicalX: (modelData && modelData.x !== undefined) ? modelData.x : 0
            readonly property real screenLogicalY: (modelData && modelData.y !== undefined) ? modelData.y : 0
            readonly property real screenLogicalWidth: (modelData && modelData.width) ? modelData.width : width
            readonly property real screenLogicalHeight: (modelData && modelData.height) ? modelData.height : height

            readonly property bool isActiveScreen: win.screenName === overviewScope.activeScreenName
            readonly property real gridGap: 6
            readonly property real cardAspectRatio: 1.7
            readonly property real maxGridWidth: Math.min(1600, Math.max(320, width - 32))
            readonly property real heightLimitedGridWidth: ((height - 40 - gridGap) / 2) * cardAspectRatio * 5 + gridGap * 4
            readonly property real gridWidth: Math.max(320, Math.min(maxGridWidth, heightLimitedGridWidth))
            readonly property real cardWidth: (gridWidth - gridGap * 4) / 5
            readonly property real cardHeight: cardWidth / cardAspectRatio
            readonly property real gridHeight: cardHeight * 2 + gridGap
            readonly property real previewScaleX: cardWidth / Math.max(1, screenLogicalWidth)
            readonly property real previewScaleY: cardHeight / Math.max(1, screenLogicalHeight)

            readonly property color cBackdrop: "transparent"
            readonly property color cCard: Colors.surface_container_low
            readonly property color cCardHover: Colors.surface_container_high
            readonly property color cNumber: Colors.on_surface_variant
            readonly property color cOutline: Colors.on_surface

            function workspaceAt(px, py) {
                const gx = px - grid.x
                const gy = py - grid.y
                if (gx < 0 || gy < 0 || gx > grid.width || gy > grid.height)
                    return -1
                const col = Math.floor(gx / (cardWidth + gridGap))
                const row = Math.floor(gy / (cardHeight + gridGap))
                if (col < 0 || col > 4 || row < 0 || row > 1)
                    return -1
                const cellX = col * (cardWidth + gridGap)
                const cellY = row * (cardHeight + gridGap)
                if (gx > cellX + cardWidth || gy > cellY + cardHeight)
                    return -1
                return row * 5 + col + 1
            }

            function windowPositionAt(px, py, wsId, grabX, grabY) {
                const col = (wsId - 1) % 5
                const row = Math.floor((wsId - 1) / 5)
                const cardX = grid.x + col * (cardWidth + gridGap)
                const cardY = grid.y + row * (cardHeight + gridGap)
                return {
                    x: screenLogicalX + (px - cardX - grabX * previewScaleX) / previewScaleX,
                    y: screenLogicalY + (py - cardY - grabY * previewScaleY) / previewScaleY
                }
            }

            visible: (overviewScope.isOpen || backdrop.opacity > 0.01) && win.isActiveScreen
            anchors { top: true; bottom: true; left: true; right: true }
            margins { top: 0; bottom: 0; left: 0; right: 0 }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-overview"
            WlrLayershell.keyboardFocus: overviewScope.isOpen && win.isActiveScreen
                ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Timer {
                id: focusTimer
                interval: 30
                repeat: false
                onTriggered: {
                    if (overviewScope.isOpen && win.isActiveScreen)
                        keyCatcher.forceActiveFocus(Qt.PopupFocusReason)
                }
            }

            Connections {
                target: overviewScope
                function onIsOpenChanged() {
                    if (overviewScope.isOpen && win.isActiveScreen) {
                        keyCatcher.forceActiveFocus(Qt.PopupFocusReason)
                        focusTimer.restart()
                    }
                }
            }

            Connections {
                target: overviewScope
                function onSelectedWorkspaceIdChanged() {
                    // Keep keyboard selection visible.
                }
            }

            HyprlandFocusGrab {
                windows: [win]
                active: overviewScope.isOpen && win.isActiveScreen
            }

            Item {
                id: rootItem
                anchors.fill: parent

                Rectangle {
                    id: backdrop
                    anchors.fill: parent
                    color: win.cBackdrop
                    opacity: overviewScope.isOpen ? 1.0 : 0.0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 150
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: overviewScope.isOpen
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: overviewScope.close()
                }

                Item {
                    id: keyCatcher
                    anchors.fill: parent
                    focus: overviewScope.isOpen && win.isActiveScreen
                    enabled: overviewScope.isOpen && win.isActiveScreen

                    Keys.onEscapePressed: (event) => {
                        overviewScope.close()
                        event.accepted = true
                    }
                    Keys.onLeftPressed: (event) => {
                        if (!overviewScope.dragActive)
                            overviewScope.moveSelection(-1, 0)
                        event.accepted = true
                    }
                    Keys.onRightPressed: (event) => {
                        if (!overviewScope.dragActive)
                            overviewScope.moveSelection(1, 0)
                        event.accepted = true
                    }
                    Keys.onUpPressed: (event) => {
                        if (!overviewScope.dragActive)
                            overviewScope.moveSelection(0, -1)
                        event.accepted = true
                    }
                    Keys.onDownPressed: (event) => {
                        if (!overviewScope.dragActive)
                            overviewScope.moveSelection(0, 1)
                        event.accepted = true
                    }
                    Keys.onReturnPressed: (event) => {
                        if (!overviewScope.dragActive)
                            overviewScope.activateSelection()
                        event.accepted = true
                    }
                    Keys.onEnterPressed: (event) => {
                        if (!overviewScope.dragActive)
                            overviewScope.activateSelection()
                        event.accepted = true
                    }
                    Keys.onPressed: (event) => {
                        if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                            overviewScope.selectedWorkspaceId = event.key - Qt.Key_0
                            event.accepted = true
                        } else if (event.key === Qt.Key_0) {
                            overviewScope.selectedWorkspaceId = 10
                            event.accepted = true
                        }
                    }
                }

                Item {
                    id: grid
                    width: win.gridWidth
                    height: win.gridHeight
                    x: Math.round((rootItem.width - width) / 2)
                    y: Math.round((rootItem.height - height) / 2)
                    opacity: overviewScope.isOpen ? 1.0 : 0.0
                    scale: overviewScope.isOpen ? 1.0 : 0.97

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 170
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: 220
                            easing.type: Easing.OutQuint
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -8
                        radius: 26
                        color: Colors.surface_container
                        border.width: 1
                        border.color: Colors.outline_variant
                        z: -1
                    }

                    Repeater {
                        model: 10

                        Rectangle {
                            id: card
                            required property int index

                            readonly property int wsId: index + 1
                            readonly property var wsWindows: overviewScope.windowsFor(wsId)
                            readonly property bool isCurrentWs: {
                                const fw = Hyprland.focusedWorkspace
                                return fw ? Number(fw.id) === wsId : false
                            }
                            readonly property bool isSelected: overviewScope.selectedWorkspaceId === wsId
                            readonly property bool isDropTarget: overviewScope.dragActive
                                && overviewScope.dragTargetWorkspace === wsId
                            readonly property bool isDragSource: overviewScope.dragActive
                                && overviewScope.dragFromWorkspace === wsId

                            x: (index % 5) * (win.cardWidth + win.gridGap)
                            y: Math.floor(index / 5) * (win.cardHeight + win.gridGap)
                            width: win.cardWidth
                            height: win.cardHeight
                            radius: 11
                            color: cardMouse.containsMouse && !overviewScope.dragActive
                                ? win.cCardHover : win.cCard
                            border.width: (isSelected || isDropTarget) ? 2 : 1
                            border.color: isDropTarget
                                ? Colors.primary
                                : (isSelected ? win.cOutline
                                    : Qt.rgba(Colors.outline_variant.r, Colors.outline_variant.g,
                                              Colors.outline_variant.b, 0.22))
                            clip: true
                            z: isSelected || isDropTarget ? 2 : 0

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                            Behavior on border.color {
                                ColorAnimation { duration: 120 }
                            }

                            MouseArea {
                                id: cardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                z: 0
                                onEntered: {
                                    if (!overviewScope.dragActive)
                                        overviewScope.selectedWorkspaceId = card.wsId
                                }
                                onClicked: {
                                    overviewScope.close()
                                    overviewScope.scheduleFocus(card.wsId, "")
                                }
                            }

                            // Empty workspace shows its number, matching the reference.
                            StyledHeadline {
                                anchors.centerIn: parent
                                visible: card.wsWindows.length === 0
                                text: card.wsId
                                font.family: "Google Sans Flex"
                                font.pixelSize: Math.max(20, Math.round(card.height * 0.16))
                                font.weight: Font.Medium
                                color: win.cNumber
                            }

                            // Optional subtle workspace number while dragging over a non-empty card.
                            Rectangle {
                                visible: card.wsWindows.length > 0 && card.isDropTarget
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    margins: 8
                                }
                                width: dropLabel.implicitWidth + 14
                                height: 24
                                radius: 12
                                    color: Colors.primary_container
                                StyledText {
                                    id: dropLabel
                                    anchors.centerIn: parent
                                    text: "Move to " + card.wsId
                                    font.family: "Google Sans Flex"
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    color: Colors.on_primary_container
                                }
                            }

                            Item {
                                id: previewLayer
                                anchors.fill: parent
                                z: 1
                                opacity: card.isDragSource && overviewScope.dragActive ? 0.55 : 1.0

                                Repeater {
                                    model: card.wsWindows

                                    Item {
                                        id: preview
                                        required property var modelData

                                        readonly property var tl: modelData
                                        readonly property var ipc: tl && tl.lastIpcObject ? tl.lastIpcObject : ({})
                                        readonly property var at: ipc.at || [0, 0]
                                        readonly property var sz: ipc.size || [win.screenLogicalWidth, win.screenLogicalHeight]
                                        readonly property bool isDragged: overviewScope.dragActive
                                            && overviewScope.dragAddress === (tl ? tl.address : "")
                                        readonly property bool hasWayland: tl && tl.wayland !== null && tl.wayland !== undefined
                                        readonly property string iconSource: overviewScope.appIconFor(tl)
                                        readonly property string appName: overviewScope.appNameFor(tl)

                                        x: Math.round((Number(at[0]) - win.screenLogicalX) * win.previewScaleX)
                                        y: Math.round((Number(at[1]) - win.screenLogicalY) * win.previewScaleY)
                                        width: Math.max(2, Math.round(Number(sz[0]) * win.previewScaleX))
                                        height: Math.max(2, Math.round(Number(sz[1]) * win.previewScaleY))

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: 4
                                            color: Colors.surface_container_lowest
                                            clip: true

                                            Image {
                                                anchors.centerIn: parent
                                                width: Math.min(40, parent.width * 0.45)
                                                height: width
                                                source: preview.iconSource
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                visible: source !== "" && !capture.hasContent
                                            }
                                        }

                                        ScreencopyView {
                                            id: capture
                                            anchors.fill: parent
                                            captureSource: (overviewScope.isOpen && !preview.isDragged && preview.hasWayland)
                                                ? preview.tl.wayland : null
                                            live: true
                                            paintCursor: false
                                            visible: hasContent
                                        }

                                        Rectangle {
                                            id: appIconBadge
                                            anchors {
                                                top: parent.top
                                                left: parent.left
                                                margins: Math.max(4, Math.min(9, preview.width * 0.035))
                                            }
                                            width: Math.max(22, Math.min(34, preview.width * 0.14))
                                            height: width
                                            radius: Math.max(5, width * 0.22)
                                            color: Colors.surface_container_highest
                                            visible: true
                                            z: 2

                                            Image {
                                                anchors.fill: parent
                                                anchors.margins: 4
                                                source: preview.iconSource
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                                visible: preview.iconSource !== ""
                                            }

                                            StyledText {
                                                anchors.centerIn: parent
                                                text: "apps"
                                                font.family: "Material Symbols Rounded"
                                                font.pixelSize: Math.max(14, appIconBadge.width * 0.58)
                                                color: Colors.on_surface
                                                visible: preview.iconSource === ""
                                            }
                                        }

                                        Rectangle {
                                            id: titleBadge
                                            anchors {
                                                left: parent.left
                                                right: parent.right
                                                bottom: parent.bottom
                                                margins: 4
                                            }
                                            height: Math.max(20, Math.min(30, preview.height * 0.2))
                                            radius: 5
                                            color: Colors.surface_container_lowest
                                            visible: previewMouse.containsMouse && preview.appName !== ""
                                            z: 2

                                            StyledText {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                verticalAlignment: Text.AlignVCenter
                                                text: preview.appName
                                                color: Colors.on_surface
                                                font.family: "Google Sans Flex"
                                                font.pixelSize: 12
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: previewMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            preventStealing: true
                                            cursorShape: overviewScope.dragActive
                                                && overviewScope.dragAddress === preview.tl.address
                                                ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                            onPressed: (mouse) => {
                                                if (mouse.button !== Qt.LeftButton)
                                                    return
                                                const p = previewMouse.mapToItem(rootItem, mouse.x, mouse.y)
                                                const local = previewMouse.mapToItem(preview, mouse.x, mouse.y)
                                                overviewScope.beginWindowPress(win, preview, preview.tl, p.x, p.y, local.x, local.y)
                                            }
                                            onPositionChanged: (mouse) => {
                                                if (!pressed || !(mouse.buttons & Qt.LeftButton))
                                                    return
                                                const p = previewMouse.mapToItem(rootItem, mouse.x, mouse.y)
                                                overviewScope.updateWindowDrag(win, p.x, p.y)
                                            }
                                            onReleased: (mouse) => {
                                                if (mouse.button === Qt.MiddleButton) {
                                                    overviewScope.closeWindow(preview.tl)
                                                    return
                                                }
                                                const p = previewMouse.mapToItem(rootItem, mouse.x, mouse.y)
                                                overviewScope.endWindowDrag(win, p.x, p.y)
                                            }
                                            onCanceled: overviewScope.cancelDrag()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Floating drag preview rendered above all cards.
                Rectangle {
                    id: dragGhost
                    visible: overviewScope.dragActive && overviewScope.dragScreenName === win.screenName
                    x: Math.round(overviewScope.dragX - width / 2)
                    y: Math.round(overviewScope.dragY - height / 2)
                    width: overviewScope.dragGhostWidth
                    height: overviewScope.dragGhostHeight
                    radius: 10
                    color: Colors.surface_container_lowest
                    border.width: 2
                    border.color: (overviewScope.dragTargetWorkspace > 0
                        && overviewScope.dragTargetWorkspace !== overviewScope.dragFromWorkspace)
                        ? Colors.primary : Colors.outline
                    opacity: 0.94
                    clip: true
                    z: 100

                    Rectangle {
                        anchors.fill: parent
                        radius: 8
                        color: Colors.surface_container_high
                        clip: true

                        Image {
                            anchors.centerIn: parent
                            width: Math.min(44, parent.width * 0.4)
                            height: width
                            source: overviewScope.dragWindow ? overviewScope.appIconFor(overviewScope.dragWindow) : ""
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            visible: source !== "" && !dragCapture.hasContent
                        }
                    }

                    ScreencopyView {
                        id: dragCapture
                        anchors.fill: parent
                        captureSource: (overviewScope.dragActive && overviewScope.dragWindow
                            && overviewScope.dragWindow.wayland) ? overviewScope.dragWindow.wayland : null
                        live: true
                        paintCursor: false
                        visible: hasContent
                    }
                }
            }
        }
    }
}
