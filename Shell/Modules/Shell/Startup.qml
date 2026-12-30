import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root

    property bool runningCeremony: false
    property bool shellUiVisible: true
    property string mode: "boot"

    function startCeremony(targetMode) {
        root.runningCeremony = false
        ceremonySafetyTimer.stop()
        startDelayTimer.stop()
        settleDelayTimer.stop()

        root.mode = targetMode || "boot"
        root.runningCeremony = true
        root.shellUiVisible = false

        ceremonySafetyTimer.restart()
        // Let the session autostart finish wallpaper and color setup before showing widgets.
        startDelayTimer.restart()
    }

    function finishCeremony() {
        if (!root.runningCeremony)
            return
        ceremonySafetyTimer.stop()
        root.runningCeremony = false
        root.shellUiVisible = true
    }

    function resetCeremony() {
        root.runningCeremony = false
        ceremonySafetyTimer.stop()
        startDelayTimer.stop()
        settleDelayTimer.stop()
        root.shellUiVisible = true
    }

    IpcHandler {
        target: "startup"

        function run() { root.startCeremony("boot") }
        function reset() { root.resetCeremony() }
        function trigger(modeName: string) { root.startCeremony(modeName || "manual") }
        function isDone(): string { return root.runningCeremony ? "0" : "1" }
    }

    // Step 1: brief session settle; Hyprland autostart owns wallpaper and Matugen.
    Timer {
        id: startDelayTimer
        interval: 1000
        repeat: false
        onTriggered: {
            if (!root.runningCeremony)
                return
            settleDelayTimer.restart()
        }
    }

    // Reveal the widgets after the bounded session settle.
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

    Timer {
        id: ceremonySafetyTimer
        interval: 15000
        repeat: false
        onTriggered: root.resetCeremony()
    }


}
