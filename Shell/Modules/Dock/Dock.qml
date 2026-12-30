pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Components.Animations
import qs.Components.Core
import qs.Components.Icons
import qs.Services
import qs.Modules.Dock

// Bottom dock: [drawer] [favourites apps].
// Hidden while the focused workspace has windows; hover the bottom edge to reveal.
Item {
    id: root

    property bool active: true
    property int windowTick: 0
    property int reloadTick: 0
    property bool edgeHovered: false
    property bool dockHovered: false
    property bool peek: false

    property var pinnedNames: []
    property var allApps: []

    readonly property int dockHeight: 52
    readonly property int dockRadius: 22
    readonly property int bottomMargin: 14
    readonly property int appButtonSize: 40
    readonly property int appIconSize: 26

    // Morph source geometry consumed by the launcher.
    readonly property real morphWidth: dockSurface.width
    readonly property real morphHeight: dockHeight
    readonly property real morphRadius: dockRadius
    readonly property real morphBottomMargin: bottomMargin
    readonly property bool launcherActive: IPC.launcher
        ? (Boolean(IPC.launcher.isOpen) || Boolean(IPC.launcher.isClosing))
        : false

    readonly property var activeWorkspace: Hyprland.focusedWorkspace
        ?? (Hyprland.focusedMonitor ? Hyprland.focusedMonitor.activeWorkspace : null)
    readonly property int activeWorkspaceId: {
        const id = activeWorkspace ? activeWorkspace.id : 1
        const n = Number(id)
        return isNaN(n) ? 1 : n
    }

    readonly property bool hasWindows: {
        if (windowTick < 0)
            return false
        const wsId = activeWorkspaceId
        const list = Hyprland.toplevels ? (Hyprland.toplevels.values || []) : []
        for (let i = 0; i < list.length; i++) {
            const tl = list[i]
            if (!tl) continue
            const ipc = tl.lastIpcObject || {}
            if (ipc.mapped === false || ipc.hidden === true) continue
            const ws = tl.workspace ? Number(tl.workspace.id) : -1
            if (ws === wsId) return true
        }
        return false
    }

    readonly property bool shown: active && !launcherActive && (!hasWindows || peek || dockHovered || edgeHovered)

    readonly property var pinnedApps: {
        const out = []
        for (let i = 0; i < pinnedNames.length; i++) {
            const target = String(pinnedNames[i] || "").trim().toLowerCase()
            if (!target) continue
            for (let j = 0; j < allApps.length; j++) {
                const app = allApps[j]
                if (app && String(app.name || "").trim().toLowerCase() === target) {
                    out.push(app)
                    break
                }
            }
        }
        return out
    }

    function armHide() {
        if (!root.hasWindows) {
            root.peek = false
            hideTimer.stop()
            return
        }
        if (!root.edgeHovered && !root.dockHovered)
            hideTimer.restart()
    }

    function toggleLauncher() {
        if (IPC.launcher && typeof IPC.launcher.toggle === "function")
            IPC.launcher.toggle()
        else
            Quickshell.execDetached(["qs", "ipc", "call", "launcher", "toggle"])
    }

    function iconFor(app) {
        if (!app || !app.icon)
            return ""
        const p = Quickshell.iconPath(app.icon, true)
        if (!p)
            return ""
        const str = String(p)
        if (str.startsWith("/"))
            return "file://" + str
        return str
    }

    function launchApp(app) {
        if (!app || !app.exec)
            return
        if (app.terminal) {
            Quickshell.execDetached(["sh", "-c", "kitty -e " + app.exec + " || foot " + app.exec])
        } else {
            Quickshell.execDetached(["sh", "-c", app.exec + " &"])
        }
    }

    function reload() {
        reloadTick++
        windowTick++
        favFile.reload()
        if (desktopScanProc.running)
            desktopScanProc.running = false
        desktopScanProc.running = true
    }

    onHasWindowsChanged: {
        if (!root.hasWindows) {
            root.peek = false
            root.edgeHovered = false
            hideTimer.stop()
        } else if (!root.dockHovered && !root.edgeHovered) {
            root.peek = false
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event) return
            const name = event.name
            if (name === "openwindow" || name === "closewindow" || name === "movewindow"
                || name === "workspace" || name === "workspacev2" || name === "focusedmon"
                || name === "activespecial" || name === "moveworkspace"
                || name === "createworkspace" || name === "destroyworkspace"
                || name === "activewindow" || name === "activewindowv2") {
                root.windowTick++
                if (typeof Hyprland.refreshToplevels === "function")
                    Hyprland.refreshToplevels()
            }
        }
    }

    FileView {
        id: favFile
        path: Quickshell.shellDir + "/Modules/Menus/AppLauncher/Favourites.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const arr = JSON.parse(text().trim() || "[]")
                if (Array.isArray(arr))
                    root.pinnedNames = arr
            } catch (e) {}
        }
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
                    if (Array.isArray(parsed) && parsed.length > 0)
                        root.allApps = parsed
                } catch (e) {}
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 300
        repeat: false
        onTriggered: {
            if (!root.edgeHovered && !root.dockHovered)
                root.peek = false
        }
    }

    // Bottom edge hover strip used to reveal the dock when windows are present.
    PanelWindow {
        id: edgeWindow
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 6
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-dock-edge"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        visible: root.active && root.hasWindows && !root.launcherActive

        Rectangle {
            anchors.fill: parent
            color: "transparent"

            HoverHandler {
                onHoveredChanged: {
                    root.edgeHovered = hovered
                    if (hovered) {
                        root.peek = true
                        hideTimer.stop()
                    } else {
                        root.armHide()
                    }
                }
            }
        }
    }

    PanelWindow {
        id: dockWindow
        anchors { bottom: true; left: true; right: true }
        implicitHeight: root.dockHeight + root.bottomMargin
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-dock"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        visible: root.active
        mask: Region {
            item: root.shown ? dockSurface : null
        }

        Rectangle {
            id: dockSurface
            width: dockRow.implicitWidth + 16
            height: root.dockHeight
            x: Math.round((parent.width - width) / 2)
            y: root.shown ? (parent.height - root.bottomMargin - height) : (parent.height + 8)
            radius: root.dockRadius
            color: Colors.surface_container_lowest
            border.width: 1
            border.color: Qt.alpha(Colors.outline_variant, 0.35)
            opacity: root.shown ? 1 : 0

            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on color { CAnim {} }

            HoverHandler {
                id: dockHover
                onHoveredChanged: {
                    root.dockHovered = hovered
                    if (hovered) {
                        root.peek = true
                        hideTimer.stop()
                    } else {
                        root.armHide()
                    }
                }
            }

            RowLayout {
                id: dockRow
                anchors.centerIn: parent
                spacing: 4

                // Drawer button — morphs the dock into the launcher.
                Item {
                    Layout.preferredWidth: root.appButtonSize
                    Layout.preferredHeight: root.appButtonSize
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: drawerMouse.containsMouse ? Colors.surface_container_low : "transparent"
                        Behavior on color { CAnim {} }
                    }

                    Icon {
                        anchors.centerIn: parent
                        name: "apps"
                        size: 22
                        color: drawerMouse.containsMouse ? Colors.primary : Colors.on_surface
                    }

                    MouseArea {
                        id: drawerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleLauncher()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 24
                    Layout.leftMargin: 3
                    Layout.rightMargin: 3
                    Layout.alignment: Qt.AlignVCenter
                    visible: dockApps.count > 0
                    color: Qt.alpha(Colors.outline_variant, 0.35)
                }

                Repeater {
                    id: dockApps
                    model: root.pinnedApps

                    delegate: DockAppButton {
                        required property var modelData
                        Layout.alignment: Qt.AlignVCenter
                        appData: modelData
                        iconSource: root.iconFor(modelData)
                        buttonSize: root.appButtonSize
                        iconSize: root.appIconSize
                        onActivated: root.launchApp(modelData)
                    }
                }
            }
        }
    }
}
