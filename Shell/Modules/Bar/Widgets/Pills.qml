import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.SystemTray
import qs.Components.Animations
import qs.Components.Containers
import qs.Modules.Bar
import qs.Modules.Bar.Widgets.Left
import qs.Modules.Bar.Widgets.Center
import qs.Modules.Bar.Widgets.Right

Item {
    id: pillsRoot

    signal toggleDashboard()
    signal toggleOverview()
    property var screenRef: null

    readonly property int pillHeight: Variables.pillHeight
    readonly property bool trayExpanded: trayWidget.expanded

    implicitWidth: parent ? parent.width : floatingGroupRow.implicitWidth
    implicitHeight: pillsRoot.pillHeight

    Rectangle {
        id: unifiedBarSurface
        anchors.fill: floatingGroupRow
        height: pillsRoot.pillHeight
        radius: Variables.pillRadius
        color: Colors.surface_container_lowest
        z: 0

        Behavior on color { CAnim {} }
    }

    // Catch clicks on the empty desktop below normal windows while the tray is open.
    PanelWindow {
        screen: pillsRoot.screenRef || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
        visible: pillsRoot.trayExpanded
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "quickshell-tray-dismiss"

        MouseArea {
            anchors.fill: parent
            onClicked: trayWidget.closeAllPopouts()
        }
    }

    Item {
        id: floatingGroupRow
        z: 1
        anchors.centerIn: parent
        width: pillsRoot.implicitWidth
        implicitHeight: pillsRoot.pillHeight

        // Left group: Hydrogen, workspaces, active window.
        Pill {
            id: leftMainPill
            x: 0
            anchors.verticalCenter: parent.verticalCenter
            padding: Variables.pillPadding
            radius: Variables.pillRadius
            implicitWidth: leftItemsRow.implicitWidth + Variables.leftPillWidthExtra
            implicitHeight: pillsRoot.pillHeight
            height: pillsRoot.pillHeight
            color: "transparent"
            border.width: 0
            border.color: "transparent"

            Behavior on color { CAnim {} }

            Row {
                id: leftItemsRow
                anchors.centerIn: parent
                spacing: Positions.groupSpacing

                Item {
                    id: hydrogenHitArea
                    width: hydrogenWidget.implicitWidth + Positions.hydrogenHitAreaExtra
                    height: hydrogenWidget.implicitHeight + Positions.hydrogenHitAreaExtra
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.fill: parent
                        radius: Variables.iconButtonRadius
                        color: hydrogenHover.containsMouse ? Colors.surface_container_low
                                                         : "transparent"

                        Behavior on color { CAnim {} }
                    }

                    Hydrogen {
                        id: hydrogenWidget
                        anchors.centerIn: parent
                    }

                    MouseArea {
                        id: hydrogenHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                    }
                }

                Workspaces {
                    id: workspacesWidget
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.max(1, pillsRoot.pillHeight - Variables.pillPadding * 2)
                }

                Window {
                    id: windowWidget
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.max(1, pillsRoot.pillHeight - Variables.pillPadding * 2)
                }

            }
        }

        // Center group stays centered independently of left/right group widths.
        Pill {
            id: centerPill
            anchors.centerIn: parent
            padding: Variables.pillPadding
            radius: Variables.pillRadius
            implicitWidth: centerItemsRow.implicitWidth + Variables.pillPadding * 2
            implicitHeight: pillsRoot.pillHeight
            height: pillsRoot.pillHeight
            color: "transparent"
            border.width: 0
            border.color: "transparent"

            Behavior on color { CAnim {} }

            Row {
                id: centerItemsRow
                anchors.centerIn: parent
                spacing: Positions.groupSpacing

                Clock {
                    id: clockWidget
                    anchors.verticalCenter: parent.verticalCenter
                }

                Weather {
                    id: weatherWidget
                    anchors.verticalCenter: parent.verticalCenter
                }

                Media {
                    id: mediaPlayer
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.max(1, pillsRoot.pillHeight - Variables.pillPadding * 2)
                }
            }
        }

        // Right group: Tray, controls, lock and power.
        Rectangle {
            id: controlsPill
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            radius: Variables.pillRadius
            implicitWidth: Math.max(48, rightItemsRow.implicitWidth + Variables.pillPadding * 4)
            width: implicitWidth
            implicitHeight: pillsRoot.pillHeight
            height: pillsRoot.pillHeight
            color: "transparent"
            border.width: 0
            border.color: "transparent"

            Behavior on color { CAnim {} }

            Row {
                id: rightItemsRow
                anchors.centerIn: parent
                spacing: Positions.groupSpacing

                Tray {
                    id: trayWidget
                    anchors.verticalCenter: parent.verticalCenter
                }

                Controls {
                    id: controlsWidget
                    anchors.verticalCenter: parent.verticalCenter
                    height: Math.max(1, pillsRoot.pillHeight - Variables.pillPadding * 2)
                }

                Power {
                    id: powerWidget
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    Tools {
        id: toolsWidget
        visible: false
        width: 0
        height: 0
    }

}
