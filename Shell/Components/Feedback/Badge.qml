import QtQuick
import qs.Components.Containers
import qs.Components.Core
import qs.Components.Typography

Pill {
    id: root

    property string text: ""
    property color badgeColor: Colors.primary_container
    property color textColor: Colors.on_primary_container

    implicitWidth: label.implicitWidth + 14
    implicitHeight: label.implicitHeight + 8
    radius: height / 2
    color: badgeColor

    StyledText {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.textColor
        font.pixelSize: 11
        font.weight: Font.Medium
    }
}
