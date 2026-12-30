import QtQuick
import qs.Components.Animations
import qs.Components.Core
import qs.Components.Effects
import qs.Components.Typography
import qs.Settings.User as UserSettings

StyledRect {
    id: root

    property string text: ""
    property bool checked: false
    property bool checkable: true
    property font textFont: UserSettings.Appearance.font
    property bool hovered: false
    property color activeColor: Colors.primary_container
    property color inactiveColor: Colors.surface_container_high
    property color activeTextColor: Colors.on_primary_container
    property color inactiveTextColor: Colors.on_surface
    signal clicked()
    signal toggled(bool checked)

    implicitWidth: label.implicitWidth + UserSettings.Appearance.padding * 2
    implicitHeight: label.implicitHeight + UserSettings.Appearance.padding
    radius: UserSettings.Appearance.radiusFull
    color: checked ? activeColor : (hovered ? Colors.surface_container_highest : inactiveColor)

    Behavior on color { CAnim {} }

    StyledText {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.checked ? root.activeTextColor : root.inactiveTextColor
        font: root.textFont
        renderType: Text.NativeRendering
        Behavior on color { CAnim {} }
    }

    StateLayer {
        anchors.fill: parent
        hovered: root.hovered
        pressed: mouse.pressed
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: root.hovered = true
        onExited: root.hovered = false
        onClicked: {
            if (root.checkable)
                root.checked = !root.checked
            root.clicked()
            root.toggled(root.checked)
        }
    }
}
