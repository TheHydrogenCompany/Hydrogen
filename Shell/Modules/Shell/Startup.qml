import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.Components.Core

Scope {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string wallpaperPath: homeDir + "/Pictures/Wallpapers/.current_wallpaper"
    readonly property string audioPath: homeDir + "/.config/quickshell/Assets/Audio/startup.ogg"
    readonly property string runtimeDir: Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000"
    readonly property string waylandDisplay: Quickshell.env("WAYLAND_DISPLAY") || "wayland-1"
    readonly property string awwwSocket: runtimeDir + "/" + waylandDisplay + "-awww-daemon.sock"
    readonly property string cursorTheme: Quickshell.env("HYPRCURSOR_THEME") || "Bibata-Modern-Ice"
    readonly property string cursorSize: Quickshell.env("HYPRCURSOR_SIZE") || "24"
    readonly property string audioVolume: "0.2"

    property bool runningCeremony: false
    property bool shellUiVisible: true
    property real scrimOpacity: 0.0
    property string mode: "boot"

    function startCeremony(targetMode) {
        root.runningCeremony = false
        ceremonySafetyTimer.stop()
        startDelayTimer.stop()
        settleDelayTimer.stop()
        audioDelayTimer.stop()
        fadeOutAnim.stop()
        wallpaperAndMatugen.running = false
        startupSound.running = false

        root.mode = targetMode || "boot"
        root.runningCeremony = true
        root.shellUiVisible = false
        root.scrimOpacity = 1.0

        ceremonySafetyTimer.restart()
        // Step 1: 1-second delay before loading awww, matugen, and cursor
        startDelayTimer.restart()
    }

    function finishCeremony() {
        if (!root.runningCeremony || fadeOutAnim.running)
            return
        // Step 3: reveal Quickshell & Hyprland by fading out the overlay
        fadeOutAnim.restart()
    }

    function resetCeremony() {
        root.runningCeremony = false
        ceremonySafetyTimer.stop()
        startDelayTimer.stop()
        settleDelayTimer.stop()
        audioDelayTimer.stop()
        fadeOutAnim.stop()
        wallpaperAndMatugen.running = false
        startupSound.running = false
        root.scrimOpacity = 0.0
        root.shellUiVisible = true
    }

    IpcHandler {
        target: "startup"

        function run() { root.startCeremony("boot") }
        function reset() { root.resetCeremony() }
        function trigger(modeName: string) { root.startCeremony(modeName || "manual") }
        function isDone(): string { return root.runningCeremony ? "0" : "1" }
    }

    // Step 1: 1-second initial delay
    Timer {
        id: startDelayTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (!root.runningCeremony)
                return
            wallpaperAndMatugen.running = true
        }
    }

    // Step 2: awww wipe, matugen colors, and cursor
    Process {
        id: wallpaperAndMatugen
        command: [
            "sh", "-c",
            'wp="$1"; sock="$2"; ctheme="$3"; csize="$4"; ' +
            'restart_awww() { ' +
            '  pkill -x awww-daemon 2>/dev/null || true; ' +
            '  i=0; while [ "$i" -lt 20 ] && pgrep -x awww-daemon >/dev/null 2>&1; do sleep 0.1; i=$((i+1)); done; ' +
            '  pkill -9 -x awww-daemon 2>/dev/null || true; ' +
            '  rm -f "$sock"; ' +
            '  setsid -f awww-daemon >/tmp/awwwd.log 2>&1 || (awww-daemon >/tmp/awwwd.log 2>&1 &); ' +
            '  i=0; while [ "$i" -lt 30 ]; do awww query >/dev/null 2>&1 && break; sleep 0.1; i=$((i+1)); done; ' +
            '}; ' +
            'if [ -e "$wp" ] && command -v awww >/dev/null 2>&1; then ' +
            '  if ! awww img "$wp" --transition-type wipe --transition-wipe 10,10 --transition-fps 60 >/tmp/awww-img.log 2>&1; then ' +
            '    restart_awww; ' +
            '    awww img "$wp" --transition-type wipe --transition-wipe 10,10 --transition-fps 60 >>/tmp/awww-img.log 2>&1 || true; ' +
            '  fi; ' +
            'fi; ' +
            'if [ -e "$wp" ] && command -v matugen >/dev/null 2>&1; then ' +
            '  real_wp=$(readlink -f "$wp" 2>/dev/null || printf "%s" "$wp"); ' +
            '  matugen image "$real_wp" -m dark --source-color-index 0 >/tmp/matugen.log 2>&1 || true; ' +
            'fi; ' +
            'if command -v hyprctl >/dev/null 2>&1; then ' +
            '  hyprctl setcursor "$ctheme" "$csize" >/dev/null 2>&1 || true; ' +
            'fi',
            "_",
            root.wallpaperPath,
            root.awwwSocket,
            root.cursorTheme,
            root.cursorSize
        ]
        onExited: {
            if (!root.runningCeremony || fadeOutAnim.running)
                return
            settleDelayTimer.restart()
        }
    }

    // Short settle after wallpaper/matugen/cursor before revealing Quickshell
    Timer {
        id: settleDelayTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (!root.runningCeremony)
                return
            root.finishCeremony()
        }
    }

    // Step 4: low-volume startup audio via pw-play
    Timer {
        id: audioDelayTimer
        interval: 100
        repeat: false
        onTriggered: startupSound.running = true
    }

    Process {
        id: startupSound
        command: [
            "sh", "-c",
            'aud="$1"; vol="$2"; if [ -f "$aud" ] && command -v pw-play >/dev/null 2>&1; then pw-play --volume="$vol" "$aud" >/dev/null 2>&1 || true; fi',
            "_",
            root.audioPath,
            root.audioVolume
        ]
    }

    Timer {
        id: ceremonySafetyTimer
        interval: 15000
        repeat: false
        onTriggered: root.resetCeremony()
    }

    NumberAnimation {
        id: fadeOutAnim
        target: root
        property: "scrimOpacity"
        from: 1.0
        to: 0.0
        duration: 600
        easing.type: Easing.OutCubic
        onFinished: {
            ceremonySafetyTimer.stop()
            startDelayTimer.stop()
            settleDelayTimer.stop()
            wallpaperAndMatugen.running = false
            root.scrimOpacity = 0.0
            root.runningCeremony = false
            root.shellUiVisible = true
            audioDelayTimer.restart()
        }
    }

    PanelWindow {
        id: overlayWindow
        visible: root.runningCeremony || root.scrimOpacity > 0.001
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Rectangle {
            id: darkBackdrop
            anchors.fill: parent
            color: "#090b0e"
            opacity: root.scrimOpacity * 0.15
        }

        Rectangle {
            id: blurScrim
            anchors.fill: parent
            color: Colors.surface_container_lowest
            opacity: root.scrimOpacity * 0.35
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 0.85
                blurMax: 32
            }
        }
    }
}
