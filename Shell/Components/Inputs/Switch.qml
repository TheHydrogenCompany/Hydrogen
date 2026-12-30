import QtQuick
import qs.Components.Animations
import qs.Components.Core

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    property color activeColor: Colors.primary
    property color inactiveColor: Colors.surface_container_highest
    property color thumbColor: checked ? Colors.on_primary : Colors.on_surface_variant
    signal toggled(bool checked)

    implicitWidth: 46
    implicitHeight: 28

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? root.activeColor : root.inactiveColor
        opacity: root.enabled ? 1 : 0.48
        border.width: root.checked ? 0 : 2
        border.color: Colors.outline
        Behavior on color { CAnim {} }
        Behavior on opacity { NumberAnimation { duration: 140 } }
    }

    Rectangle {
        id: thumb
        width: root.checked ? 20 : 14
        height: width
        radius: height / 2
        y: (root.height - height) / 2
        x: root.checked ? root.width - width - 4 : 5
        color: root.thumbColor
        Behavior on x { SlideAnim {} }
        Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on color { CAnim {} }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            root.checked = !root.checked
            root.toggled(root.checked)
        }
    }
}
