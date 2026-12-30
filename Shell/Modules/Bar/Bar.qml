import QtQuick
import Quickshell
import qs.Modules.Bar.Widgets

PanelWindow {
    id: bar

    property var modelData: null
    screen: modelData ?? null

    signal toggleDashboard()
    signal toggleOverview()

    anchors {
        top: true
        left: true
        right: true
    }
    margins {
        top: Variables.barTopMargin
        left: Variables.barSideMargin
        right: Variables.barSideMargin
    }

    color: "transparent"

    implicitHeight: barPills.implicitHeight
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: Positions.exclusiveZone

    Pills {
        id: barPills
        anchors.fill: parent
        screenRef: bar.screen
        onToggleDashboard: bar.toggleDashboard()
        onToggleOverview: bar.toggleOverview()
    }
}
