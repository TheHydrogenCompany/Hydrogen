//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DropExpensiveFonts
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import QtQuick
import Quickshell
import qs.Services
import qs.Modules.Bar
import qs.Modules.Osd
import qs.Modules.Notifications
import qs.Modules.Shell
import qs.Modules.Menus.AppLauncher
import qs.Modules.Menus.Overview
import qs.Modules.Dock

// Shell entry point.
ShellRoot {
    id: shell
    Component.onCompleted: {
        IPC.launcher = appLauncher;
        IPC.overview = overviewMenu;
        IPC.dock = dock;
    }
    
    Bar {
        visible: startupCeremony.shellUiVisible
        onToggleOverview: overviewMenu.toggle()
    }
    Dock {
        id: dock
        active: startupCeremony.shellUiVisible
    }
    readonly property string fontDir: "file://" + Quickshell.shellDir + "/Assets/Fonts/"

    FontLoader { id: googleSansFlex; source: shell.fontDir + "GoogleSansFlexVariable.ttf" }
    FontLoader { id: jetBrainsMono; source: shell.fontDir + "JetBrainsMono-Variable.ttf" }
    FontLoader { id: jetBrainsMonoItalic; source: shell.fontDir + "JetBrainsMono-Italic-Variable.ttf" }
    FontLoader { id: materialSymbolsRounded; source: shell.fontDir + "MaterialSymbolsRoundedVariable.ttf" }

    Startup {
        id: startupCeremony
    }
    FunctionKeys {
    }
    Osd {
        ceremonySuppressed: !startupCeremony.shellUiVisible
    }
    Launcher {
        id: appLauncher
    }
    Overview {
        id: overviewMenu
    }
    Notifications {
        ceremonySuppressed: !startupCeremony.shellUiVisible
    }
}
